use anyhow::{Context, Result};
use std::sync::Mutex;
use std::thread::{self, JoinHandle};

use crate::{api::StartupCapture, capture, rendering::hyprctl};

static PREFETCH: Mutex<Option<JoinHandle<Result<StartupCapture>>>> = Mutex::new(None);

// Called before GTK/Flutter startup; the runner already holds the capture lock.
#[unsafe(no_mangle)]
pub extern "C" fn remya_prefetch_capture() {
    let mut pending = PREFETCH.lock().unwrap();
    if pending.is_none() {
        *pending = Some(thread::spawn(capture));
    }
}

pub(crate) fn take() -> Option<StartupCapture> {
    let pending = PREFETCH.lock().ok()?.take()?;
    match pending.join() {
        Ok(Ok(snapshot)) => Some(snapshot),
        _ => None,
    }
}

pub(crate) fn clear() {
    drop(PREFETCH.lock().ok().and_then(|mut guard| guard.take()));
}

fn capture() -> Result<StartupCapture> {
    thread::scope(|scope| {
        let monitors = scope.spawn(|| hyprctl(&["-j", "monitors"]));
        let windows = scope.spawn(|| hyprctl(&["-j", "clients"]));
        let cursor = scope.spawn(|| hyprctl(&["-j", "cursorpos"]));
        let monitors = monitors.join().unwrap()?;
        let frames = capture::output_frames(output_names(&monitors)?)?;
        Ok(StartupCapture {
            monitors,
            windows: windows.join().unwrap()?,
            cursor: cursor.join().unwrap()?,
            frames,
        })
    })
}

fn output_names(monitors: &str) -> Result<Vec<String>> {
    let monitors: serde_json::Value = serde_json::from_str(monitors)?;
    monitors
        .as_array()
        .context("Invalid Hyprland monitors")?
        .iter()
        .filter(|monitor| monitor["disabled"] != true && monitor["mirrorOf"] == "none")
        .map(|monitor| {
            Ok(monitor["name"]
                .as_str()
                .filter(|name| !name.is_empty())
                .context("Missing output name")?
                .to_owned())
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::{
        api::{CapturedFrame, PixelBuffer},
        frame::Frame,
    };

    #[test]
    fn consumes_snapshot_once_and_falls_back_after_failure() {
        *PREFETCH.lock().unwrap() = Some(thread::spawn(|| {
            Ok(StartupCapture {
                monitors: "monitors".into(),
                windows: "windows".into(),
                cursor: "cursor".into(),
                frames: vec![CapturedFrame {
                    name: "DP-1".into(),
                    pixels: PixelBuffer::new(Frame::from_ppm(b"P6\n1 1\n255\n\x01\x02\x03")?),
                }],
            })
        }));
        let snapshot = take().unwrap();
        assert_eq!(snapshot.frames[0].name, "DP-1");
        assert_eq!(snapshot.frames[0].pixels.color_at(0, 0), 0xff010203);
        assert!(take().is_none());
        *PREFETCH.lock().unwrap() = Some(thread::spawn(|| anyhow::bail!("capture failed")));
        assert!(take().is_none());
    }

    #[test]
    fn uses_only_named_active_non_mirrored_outputs() -> Result<()> {
        assert_eq!(
            output_names(
                r#"[{"name":"DP-1","mirrorOf":"none"},{"name":"DP-2","disabled":true,"mirrorOf":"none"},{"name":"DP-3","mirrorOf":"DP-1"}]"#
            )?,
            ["DP-1"]
        );
        assert!(output_names(r#"[{"mirrorOf":"none"}]"#).is_err());
        assert!(output_names("{}").is_err());
        assert!(output_names("bad json").is_err());
        Ok(())
    }
}
