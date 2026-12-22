//! One short-lived connection captures all requested outputs into their frozen backgrounds.

use anyhow::{Context, Result, bail, ensure};
use rustix::event::{PollFd, PollFlags, poll};
use std::os::fd::AsFd;
use std::time::{Duration, Instant};
use wayland_client::protocol::{
    wl_buffer::WlBuffer,
    wl_callback::WlCallback,
    wl_output::{self, WlOutput},
    wl_registry::{self, WlRegistry},
    wl_shm::{Format, WlShm},
    wl_shm_pool::WlShmPool,
};
use wayland_client::{Connection, Dispatch, EventQueue, QueueHandle, WEnum, delegate_noop};
use wayland_protocols_wlr::screencopy::v1::client::{
    zwlr_screencopy_frame_v1::{Event, Flags, ZwlrScreencopyFrameV1},
    zwlr_screencopy_manager_v1::ZwlrScreencopyManagerV1,
};

use crate::{
    api::{CapturedFrame, PixelBuffer},
    frame::Frame,
};

#[derive(Default)]
struct State {
    shm: Option<WlShm>,
    manager: Option<ZwlrScreencopyManagerV1>,
    outputs: Vec<Output>,
    frames: Vec<Pending>,
    synced: bool,
    error: Option<anyhow::Error>,
}

struct Output {
    output: WlOutput,
    name: String,
    normal: bool,
}

#[derive(Default)]
struct Pending {
    frame: Option<Frame>,
    swap_rb: bool,
    inverted: bool,
    ready: bool,
}

pub(crate) fn capture(names: &[String]) -> Result<Vec<CapturedFrame>> {
    let connection = Connection::connect_to_env()?;
    let mut queue = connection.new_event_queue();
    let qh = queue.handle();
    let mut state = State::default();
    let deadline = Instant::now() + Duration::from_secs(1);
    connection.display().get_registry(&qh, ());
    // Bound both discovery round trips (globals, then output names) by the same deadline.
    for _ in 0..2 {
        state.synced = false;
        connection.display().sync(&qh, ());
        wait(&mut queue, &mut state, deadline, |s| s.synced)?;
    }
    let manager = state
        .manager
        .as_ref()
        .context("Missing wlr screencopy protocol")?;
    for (index, name) in names.iter().enumerate() {
        let target = state
            .outputs
            .iter()
            .find(|o| o.name == *name)
            .with_context(|| format!("Output {name} unavailable for screencopy"))?;
        ensure!(target.normal, "Unsupported transform on {name}");
        state.frames.push(Pending::default());
        manager.capture_output(0, &target.output, &qh, index);
    }
    wait(&mut queue, &mut state, deadline, |s| {
        s.frames.iter().all(|f| f.ready)
    })?;
    names
        .iter()
        .zip(state.frames)
        .map(|(name, pending)| {
            let mut frame = pending.frame.context("No screencopy buffer")?;
            normalize(&mut frame, pending.swap_rb, pending.inverted);
            Ok(CapturedFrame {
                name: name.clone(),
                pixels: PixelBuffer::new(frame),
            })
        })
        .collect()
}

fn wait(
    queue: &mut EventQueue<State>,
    state: &mut State,
    deadline: Instant,
    done: impl Fn(&State) -> bool,
) -> Result<()> {
    loop {
        queue.dispatch_pending(state)?;
        if let Some(error) = state.error.take() {
            return Err(error);
        }
        if done(state) {
            return Ok(());
        }
        queue.flush()?;
        let remaining = deadline
            .checked_duration_since(Instant::now())
            .context("Wayland screencopy timed out")?;
        let Some(guard) = queue.prepare_read() else {
            continue;
        };
        let fd = guard.connection_fd();
        let mut fds = [PollFd::new(&fd, PollFlags::IN)];
        match poll(&mut fds, Some(&remaining.try_into()?)) {
            Err(rustix::io::Errno::INTR) => continue,
            Err(error) => return Err(error.into()),
            Ok(0) => bail!("Wayland screencopy timed out"),
            Ok(_) => {
                guard.read()?;
            }
        }
    }
}

impl Dispatch<WlCallback, ()> for State {
    fn event(
        state: &mut Self,
        _: &WlCallback,
        _: wayland_client::protocol::wl_callback::Event,
        _: &(),
        _: &Connection,
        _: &QueueHandle<Self>,
    ) {
        state.synced = true;
    }
}

impl Dispatch<WlRegistry, ()> for State {
    fn event(
        state: &mut Self,
        registry: &WlRegistry,
        event: wl_registry::Event,
        _: &(),
        _: &Connection,
        qh: &QueueHandle<Self>,
    ) {
        let wl_registry::Event::Global {
            name,
            interface,
            version,
        } = event
        else {
            return;
        };
        match interface.as_str() {
            "wl_shm" => state.shm = Some(registry.bind(name, 1, qh, ())),
            // Version 2 guarantees a wl_shm buffer and has no buffer_done event.
            "zwlr_screencopy_manager_v1" => {
                state.manager = Some(registry.bind(name, version.min(2), qh, ()))
            }
            "wl_output" if version >= 4 => state.outputs.push(Output {
                output: registry.bind(name, 4, qh, state.outputs.len()),
                name: String::new(),
                normal: false,
            }),
            _ => {}
        }
    }
}

impl Dispatch<WlOutput, usize> for State {
    fn event(
        state: &mut Self,
        _: &WlOutput,
        event: wl_output::Event,
        &index: &usize,
        _: &Connection,
        _: &QueueHandle<Self>,
    ) {
        let output = &mut state.outputs[index];
        match event {
            wl_output::Event::Name { name } => output.name = name,
            wl_output::Event::Geometry { transform, .. } => {
                output.normal = transform == WEnum::Value(wl_output::Transform::Normal)
            }
            _ => {}
        }
    }
}

impl Dispatch<ZwlrScreencopyFrameV1, usize> for State {
    fn event(
        state: &mut Self,
        source: &ZwlrScreencopyFrameV1,
        event: Event,
        &index: &usize,
        _: &Connection,
        qh: &QueueHandle<Self>,
    ) {
        if state.error.is_some() {
            return;
        }
        let pending = &mut state.frames[index];
        state.error = pending.handle(source, event, state.shm.as_ref(), qh).err();
    }
}

impl Pending {
    fn handle(
        &mut self,
        source: &ZwlrScreencopyFrameV1,
        event: Event,
        shm: Option<&WlShm>,
        qh: &QueueHandle<State>,
    ) -> Result<()> {
        match event {
            Event::Buffer {
                format,
                width,
                height,
                stride,
            } => {
                let shm = shm.context("Missing Wayland shared memory")?;
                let format = format.into_result()?;
                self.swap_rb = match format {
                    Format::Xrgb8888 | Format::Argb8888 => false,
                    Format::Xbgr8888 | Format::Abgr8888 => true,
                    _ => bail!("Unsupported screencopy format {format:?}"),
                };
                ensure!(
                    width.checked_mul(4) == Some(stride),
                    "Unsupported screencopy stride {stride}"
                );
                let frame = Frame::allocate(width, height)?;
                let pool = shm.create_pool(frame.as_fd(), (stride * height) as i32, qh, ());
                let buffer = pool.create_buffer(
                    0,
                    width as i32,
                    height as i32,
                    stride as i32,
                    format,
                    qh,
                    (),
                );
                pool.destroy();
                source.copy(&buffer);
                self.frame = Some(frame);
            }
            Event::Flags { flags } => {
                self.inverted = flags.into_result()?.contains(Flags::YInvert);
            }
            Event::Ready { .. } => {
                self.ready = true;
                source.destroy();
            }
            Event::Failed => bail!("The compositor failed to capture an output"),
            _ => {}
        }
        Ok(())
    }
}

delegate_noop!(State: ignore WlShm);
delegate_noop!(State: WlShmPool);
delegate_noop!(State: ignore WlBuffer);
delegate_noop!(State: ZwlrScreencopyManagerV1);

fn normalize(frame: &mut Frame, swap_rb: bool, inverted: bool) {
    // Both the background and pixel consumers ignore X in BGRX.
    if !swap_rb && !inverted {
        return;
    }
    let stride = frame.width() as usize * 4;
    let bytes = frame.bytes_mut();
    if inverted {
        let half = bytes.len() / stride / 2 * stride;
        let (top, rest) = bytes.split_at_mut(half);
        for (a, b) in top
            .chunks_exact_mut(stride)
            .zip(rest.rchunks_exact_mut(stride))
        {
            a.swap_with_slice(b);
        }
    }
    if swap_rb {
        for pixel in bytes.as_chunks_mut::<4>().0 {
            pixel.swap(0, 2);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn silent_compositor_times_out() -> Result<()> {
        let (client, _server) = std::os::unix::net::UnixStream::pair()?;
        let connection = Connection::from_socket(client)?;
        let mut queue = connection.new_event_queue();
        let deadline = Instant::now() + Duration::from_millis(10);
        let err = wait(&mut queue, &mut State::default(), deadline, |s| s.synced).unwrap_err();
        assert_eq!(err.to_string(), "Wayland screencopy timed out");
        Ok(())
    }

    #[test]
    fn preserves_bgr_and_ignores_unused_x() -> Result<()> {
        let mut frame = Frame::allocate(2, 1)?;
        frame.bytes_mut().copy_from_slice(&[1, 2, 3, 0, 4, 5, 6, 7]);
        normalize(&mut frame, false, false);
        assert_eq!(frame.bytes(), [1, 2, 3, 0, 4, 5, 6, 7]);
        let pixels = PixelBuffer::new(frame);
        assert_eq!(pixels.color_at(0, 0), 0xff030201);
        assert_eq!(pixels.color_at(1, 0), 0xff060504);
        Ok(())
    }

    #[test]
    fn converts_inverted_rgbx_to_bgrx() -> Result<()> {
        let mut frame = Frame::allocate(1, 3)?;
        frame
            .bytes_mut()
            .copy_from_slice(&[1, 2, 3, 0, 4, 5, 6, 7, 8, 9, 10, 11]);
        normalize(&mut frame, true, true);
        assert_eq!(frame.bytes(), [10, 9, 8, 11, 6, 5, 4, 7, 3, 2, 1, 0]);
        Ok(())
    }

    #[test]
    fn rejects_invalid_buffer_dimensions() {
        for (w, h) in [(0, 1), (1, 0), (u32::MAX, 2), (1, 1 << 29)] {
            assert!(Frame::allocate(w, h).is_err());
        }
    }
}
