use anyhow::{Context, Result};
use flutter_rust_bridge::frb;
use std::sync::Mutex;

use crate::{capture, edges::Pixels, files, frame::Frame, qr, scroll::ScrollSession, text};

/// Captures the named outputs at once, without cursor and screen shader.
pub fn capture_outputs(names: Vec<String>) -> Result<Vec<CapturedFrame>> {
    capture::output_frames(names)
}

pub fn capture_window(stable_id: String) -> Result<Vec<u8>> {
    capture::window_png(&stable_id)
}

pub fn copy_png(png: Vec<u8>) -> Result<()> {
    files::copy_png(&png)
}

pub fn copy_text(text: String) -> Result<()> {
    files::copy_text(&text)
}

/// Text of every readable QR code in the PNG; empty when none is found.
pub fn scan_qr(png: Vec<u8>) -> Result<Vec<String>> {
    qr::scan_png(&png)
}

/// Text lines found in the PNG, in reading order.
pub fn detect_text(png: Vec<u8>, model: String) -> Result<Vec<TextRegion>> {
    text::detect(&png, &model)
}

/// Reads detected lines. `tiny` selects the dictionary of the tiny model.
pub fn recognize_text(
    png: Vec<u8>,
    regions: Vec<TextRegion>,
    model: String,
    tiny: bool,
) -> Result<Vec<TextLine>> {
    text::recognize(&png, regions, &model, tiny)
}

/// A pixel rectangle inside the recognized image.
pub struct TextRegion {
    pub x: u32,
    pub y: u32,
    pub width: u32,
    pub height: u32,
}

/// One recognized line. The lists hold one entry per character.
pub struct TextLine {
    pub region: TextRegion,
    pub glyphs: Vec<String>,
    /// Horizontal pixel positions of the character centers.
    pub centers: Vec<f32>,
    /// Probabilities from 0 to 1.
    pub scores: Vec<f32>,
}

pub fn save_png(png: Vec<u8>, path: String, replace: bool, unique: bool) -> Result<String> {
    files::save_png(&png, &path, replace, unique)
}

pub fn begin_scroll(
    output: String,
    x: u32,
    y: u32,
    width: u32,
    height: u32,
) -> Result<ScrollCapture> {
    Ok(ScrollCapture(Mutex::new(ScrollSession::start(
        output,
        [x, y, width, height],
    )?)))
}

#[frb(opaque)]
pub struct ScrollCapture(Mutex<ScrollSession>);

impl ScrollCapture {
    /// The selection as captured before scrolling.
    pub fn seed(&self) -> Result<ScrollUpdate> {
        self.session()?.seed()
    }

    /// Scrolls once at an output pixel inside the selection and stitches what
    /// that reveals.
    pub fn step(&self, x: u32, y: u32) -> Result<ScrollUpdate> {
        self.session()?.step([x, y])
    }

    /// Lets steps move the pointer again after the user has moved it.
    pub fn accept_pointer(&self) -> Result<()> {
        self.session()?.accept_cursor()
    }

    /// Stitches what the user reveals by scrolling, waiting briefly for it.
    pub fn observe(&self) -> Result<ScrollUpdate> {
        self.session()?.observe()
    }

    pub fn finish(&self) -> Result<Vec<u8>> {
        self.session()?.finish()
    }

    fn session(&self) -> Result<std::sync::MutexGuard<'_, ScrollSession>> {
        self.0
            .lock()
            .map_err(|_| anyhow::anyhow!("The scrolling capture stopped unexpectedly"))
    }
}

pub struct ScrollUpdate {
    pub frames: u32,
    pub width: u32,
    pub height: u32,
    /// Set when new content was stitched.
    pub preview: Option<Vec<u8>>,
    pub status: ScrollStatus,
}

#[derive(Clone, Copy)]
pub enum ScrollStatus {
    /// New content was stitched; keep scrolling.
    Appended,
    /// Scrolling no longer moves the content.
    End,
    /// The image reached its maximum size.
    Full,
    /// The scrolled content could not be aligned with the capture.
    NoMatch,
    /// Nothing new was found; keep going.
    Unchanged,
    /// The user moved the pointer, so nothing was scrolled.
    PointerMoved,
    /// Nothing changed on screen while observing.
    Idle,
}

/// Consumes the launch snapshot with frozen output frames once.
/// Returns None if the prefetch is unavailable or failed.
pub fn take_startup_capture() -> Option<StartupCapture> {
    crate::startup::take()
}

/// Drops any unconsumed startup snapshot if initialization aborted early.
pub fn clear_startup_capture() {
    crate::startup::clear();
}

pub struct StartupCapture {
    pub monitors: String,
    pub windows: String,
    pub cursor: String,
    pub frames: Vec<CapturedFrame>,
}

#[frb(non_opaque)]
pub struct CapturedFrame {
    pub name: String,
    pub pixels: PixelBuffer,
}

/// A pixel rectangle; `right` and `bottom` are exclusive.
pub struct PixelEdges {
    pub left: u32,
    pub top: u32,
    pub right: u32,
    pub bottom: u32,
}

/// Shared-memory frozen frame for color picking, cropping and deterministic release.
#[frb(opaque)]
pub struct PixelBuffer {
    width: u32,
    height: u32,
    frame: Mutex<Option<Frame>>,
}

impl PixelBuffer {
    pub(crate) fn new(frame: Frame) -> Self {
        Self {
            width: frame.width(),
            height: frame.height(),
            frame: Mutex::new(Some(frame)),
        }
    }

    /// Shared memory with B, G, R, X rows of width * 4 bytes; valid until `clear`.
    #[frb(sync)]
    pub fn fd(&self) -> Option<i32> {
        self.frame.lock().ok()?.as_ref().map(Frame::fd)
    }

    pub fn crop_png(&self, x: u32, y: u32, width: u32, height: u32) -> Result<Vec<u8>> {
        let frame = self.frame.lock().ok();
        frame
            .as_deref()
            .and_then(Option::as_ref)
            .context("The captured image is no longer available")?
            .crop_png([x, y, width, height])
    }

    #[frb(sync)]
    pub fn width(&self) -> u32 {
        self.width
    }

    #[frb(sync)]
    pub fn height(&self) -> u32 {
        self.height
    }

    #[frb(sync)]
    pub fn color_at(&self, x: u32, y: u32) -> u32 {
        let Ok(frame) = self.frame.lock() else {
            return 0;
        };
        let Some(frame) = frame.as_ref() else {
            return 0;
        };
        let cx = x.min(self.width - 1);
        let cy = y.min(self.height - 1);
        let i = ((cy as usize) * (self.width as usize) + (cx as usize)) * 4;
        let pixels = frame.bytes();
        u32::from_be_bytes([pixels[i + 3], pixels[i + 2], pixels[i + 1], pixels[i]])
    }

    #[frb(sync)]
    pub fn edges_around(&self, x: u32, y: u32) -> Option<PixelEdges> {
        self.find_edges(|pixels| {
            pixels.around(
                (x as usize).min(pixels.width - 1),
                (y as usize).min(pixels.height - 1),
            )
        })
    }

    #[frb(sync)]
    pub fn snap_edges(
        &self,
        left: u32,
        top: u32,
        right: u32,
        bottom: u32,
        reach: u32,
    ) -> Option<PixelEdges> {
        let left = left.min(self.width);
        let top = top.min(self.height);
        let right = right.min(self.width);
        let bottom = bottom.min(self.height);
        if left >= right || top >= bottom {
            return None;
        }
        self.find_edges(|pixels| pixels.snap([left, top, right, bottom], reach))
    }

    fn find_edges(&self, find: impl FnOnce(Pixels<'_>) -> [u32; 4]) -> Option<PixelEdges> {
        let frame = self.frame.lock().ok()?;
        let frame = frame.as_ref()?;
        let [left, top, right, bottom] = find(Pixels {
            width: self.width as usize,
            height: self.height as usize,
            pixels: frame.bytes(),
        });
        Some(PixelEdges {
            left,
            top,
            right,
            bottom,
        })
    }

    #[frb(sync)]
    pub fn clear(&self) {
        if let Ok(mut frame) = self.frame.lock() {
            *frame = None;
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn pixel_buffer_clamps_and_clears() -> Result<()> {
        let mut ppm = b"P6\n2 2\n255\n".to_vec();
        ppm.extend_from_slice(&[10, 20, 30, 40, 50, 60, 70, 80, 90, 100, 110, 120]);
        let buffer = PixelBuffer::new(Frame::from_ppm(&ppm)?);
        assert!(buffer.fd().is_some());
        assert!(buffer.crop_png(0, 0, 1, 1).is_ok());
        assert_eq!(buffer.width(), 2);
        assert_eq!(buffer.height(), 2);
        assert_eq!(buffer.color_at(0, 0), 0xFF0A141E);
        assert_eq!(buffer.color_at(1, 0), 0xFF28323C);
        assert_eq!(buffer.color_at(99, 99), 0xFF646E78);
        assert!(matches!(
            buffer.edges_around(99, 99),
            Some(PixelEdges {
                left: 1,
                top: 1,
                right: 2,
                bottom: 2,
            })
        ));
        assert!(matches!(
            buffer.snap_edges(0, 0, 99, 99, 0),
            Some(PixelEdges {
                left: 0,
                top: 0,
                right: 2,
                bottom: 2,
            })
        ));
        assert!(buffer.snap_edges(99, 0, 100, 2, 1).is_none());
        buffer.clear();
        assert!(buffer.fd().is_none());
        assert_eq!(
            buffer.crop_png(0, 0, 1, 1).unwrap_err().to_string(),
            "The captured image is no longer available"
        );
        assert_eq!(buffer.color_at(0, 0), 0);
        assert!(buffer.edges_around(0, 0).is_none());
        assert!(buffer.snap_edges(0, 0, 2, 2, 1).is_none());
        Ok(())
    }
}
