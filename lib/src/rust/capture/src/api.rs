use anyhow::Result;
use flutter_rust_bridge::frb;
use std::sync::Mutex;

use crate::{capture, edges::Pixels, files, qr, scroll::ScrollSession, text};

pub fn capture_output(name: String) -> Result<Vec<u8>> {
    capture::output_png(&name)
}

pub fn capture_window(stable_id: String) -> Result<Vec<u8>> {
    capture::window_png(&stable_id)
}

pub fn crop_png(png: Vec<u8>, x: u32, y: u32, width: u32, height: u32) -> Result<Vec<u8>> {
    capture::crop_png(&png, [x, y, width, height])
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

    /// Scrolls the selection once and stitches what it reveals.
    pub fn step(&self) -> Result<ScrollUpdate> {
        self.session()?.step()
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
    pub preview: Vec<u8>,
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
}

/// Consumes the launch snapshot once. Unavailable or failed prefetches use the
/// normal Dart capture path, including shader/software-cursor suspension.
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
    pub frames: Vec<StartupFrame>,
}

pub struct StartupFrame {
    pub name: String,
    pub png: Vec<u8>,
}

/// A pixel rectangle; `right` and `bottom` are exclusive.
pub struct PixelEdges {
    pub left: u32,
    pub top: u32,
    pub right: u32,
    pub bottom: u32,
}

/// RGBA8 pixel buffer decoded in Rust for instant color picking and deterministic release.
#[frb(opaque)]
pub struct PixelBuffer {
    width: u32,
    height: u32,
    rgba: Mutex<Vec<u8>>,
}

pub fn decode_rgba(png: Vec<u8>) -> Result<PixelBuffer> {
    let image = image::load_from_memory_with_format(&png, image::ImageFormat::Png)?.to_rgba8();
    let (width, height) = image.dimensions();
    Ok(PixelBuffer {
        width,
        height,
        rgba: Mutex::new(image.into_raw()),
    })
}

impl PixelBuffer {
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
        if self.width == 0 || self.height == 0 {
            return 0;
        }
        let Ok(rgba) = self.rgba.lock() else {
            return 0;
        };
        if rgba.is_empty() {
            return 0;
        }
        let cx = x.min(self.width - 1);
        let cy = y.min(self.height - 1);
        let i = ((cy as usize) * (self.width as usize) + (cx as usize)) * 4;
        if i + 3 >= rgba.len() {
            return 0;
        }
        u32::from_be_bytes([rgba[i + 3], rgba[i], rgba[i + 1], rgba[i + 2]])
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
        let rgba = self.rgba.lock().ok()?;
        if self.width == 0 || self.height == 0 || rgba.is_empty() {
            return None;
        }
        let [left, top, right, bottom] = find(Pixels {
            width: self.width as usize,
            height: self.height as usize,
            rgba: &rgba,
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
        if let Ok(mut rgba) = self.rgba.lock() {
            *rgba = Vec::new();
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use image::{ImageEncoder, codecs::png::PngEncoder};

    #[test]
    fn pixel_buffer_decodes_clamps_and_clears() {
        let mut encoded = Vec::new();
        let encoder = PngEncoder::new(&mut encoded);
        let raw = [
            10, 20, 30, 255, // (0, 0)
            40, 50, 60, 128, // (1, 0)
            70, 80, 90, 255, // (0, 1)
            100, 110, 120, 200, // (1, 1)
        ];
        encoder
            .write_image(&raw, 2, 2, image::ExtendedColorType::Rgba8)
            .expect("encode png");
        let buffer = decode_rgba(encoded).expect("decode png");
        assert_eq!(buffer.width(), 2);
        assert_eq!(buffer.height(), 2);
        assert_eq!(buffer.color_at(0, 0), 0xFF0A141E);
        assert_eq!(buffer.color_at(1, 0), 0x8028323C);
        assert_eq!(buffer.color_at(99, 99), 0xC8646E78);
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
        assert_eq!(buffer.color_at(0, 0), 0);
        assert!(buffer.edges_around(0, 0).is_none());
        assert!(buffer.snap_edges(0, 0, 2, 2, 1).is_none());
    }
}
