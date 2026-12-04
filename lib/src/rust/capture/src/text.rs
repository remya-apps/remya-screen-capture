//! Text recognition for the screenshot selection tools.

use anyhow::Result;
use image::{DynamicImage, ImageFormat, RgbImage};
use remya_ocr::{Dictionary, TextBox};
use std::path::Path;

use crate::api::{TextLine, TextRegion};
use crate::capture::decode;

pub(crate) fn detect(png: &[u8], model: &str) -> Result<Vec<TextRegion>> {
    let boxes = remya_ocr::detect(&remya_ocr::load_model(Path::new(model))?, &rgb(png)?)?;
    Ok(boxes
        .into_iter()
        .map(|text| TextRegion {
            x: text.x,
            y: text.y,
            width: text.width,
            height: text.height,
        })
        .collect())
}

/// Reads the regions; regions without text are left out.
pub(crate) fn recognize(
    png: &[u8],
    regions: Vec<TextRegion>,
    model: &str,
    tiny: bool,
) -> Result<Vec<TextLine>> {
    let image = rgb(png)?;
    let boxes: Vec<_> = regions
        .iter()
        .map(|region| TextBox {
            x: region.x,
            y: region.y,
            width: region.width,
            height: region.height,
        })
        .collect();
    let dictionary = if tiny {
        Dictionary::tiny()
    } else {
        Dictionary::multilingual()
    };
    let model = remya_ocr::load_model(Path::new(model))?;
    let lines = remya_ocr::recognize(&model, &dictionary, &image, &boxes)?;
    Ok(regions
        .into_iter()
        .zip(lines)
        .filter(|(_, glyphs)| glyphs.iter().any(|glyph| !glyph.text.trim().is_empty()))
        .map(|(region, glyphs)| TextLine {
            region,
            centers: glyphs.iter().map(|glyph| glyph.center).collect(),
            scores: glyphs.iter().map(|glyph| glyph.score).collect(),
            glyphs: glyphs.into_iter().map(|glyph| glyph.text).collect(),
        })
        .collect())
}

fn rgb(png: &[u8]) -> Result<RgbImage> {
    Ok(DynamicImage::ImageRgba8(decode(png, ImageFormat::Png)?).into_rgb8())
}
