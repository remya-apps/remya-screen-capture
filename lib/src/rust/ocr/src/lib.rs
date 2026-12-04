//! Offline text recognition for screenshots with PP-OCRv6 models.

mod detect;
mod recognize;

use anyhow::{Context, Result};
use image::RgbImage;
use rten::{Model, ModelOptions};
use std::path::Path;

pub use detect::detect;
pub use recognize::{Dictionary, recognize};

/// A pixel rectangle inside the recognized image.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct TextBox {
    pub x: u32,
    pub y: u32,
    pub width: u32,
    pub height: u32,
}

/// One recognized character. `center` is its horizontal pixel position.
#[derive(Clone, Debug, PartialEq)]
pub struct Glyph {
    pub text: String,
    pub center: f32,
    /// Probability the model gave this character, from 0 to 1.
    pub score: f32,
}

pub fn load_model(path: &Path) -> Result<Model> {
    ModelOptions::with_all_ops()
        .load_file(path)
        .with_context(|| format!("Could not load {}", path.display()))
}

/// The models expect blue, green, red planes.
fn bgr(image: &RgbImage, x: u32, y: u32) -> [u8; 3] {
    let [r, g, b] = image.get_pixel(x, y).0;
    [b, g, r]
}
