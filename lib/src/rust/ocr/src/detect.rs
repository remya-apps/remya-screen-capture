//! Text line detection with the differentiable-binarization (DB) model.

use anyhow::{Result, ensure};
use image::{RgbImage, imageops};
use rten::Model;
use rten_tensor::NdTensor;
use rten_tensor::prelude::*;

use crate::{TextBox, bgr};

// Post-processing values published with the models.
const PIXEL_THRESHOLD: f32 = 0.2;
const BOX_THRESHOLD: f32 = 0.45;
const UNCLIP_RATIO: f32 = 1.4;
const MIN_SIDE: usize = 3;

const STRIDE: u32 = 32;
/// Space around the image, so text that touches the selection edge is found.
const MARGIN: u32 = 16;
/// Larger images are scaled down to bound memory and time.
const MAX_SIDE: u32 = 3200;

/// Text line boxes in reading order.
///
/// shortcut: boxes are axis-aligned, so rotated text is not read; use minimum
/// area rectangles when photos have to be supported.
pub fn detect(model: &Model, image: &RgbImage) -> Result<Vec<TextBox>> {
    let (width, height) = image.dimensions();
    ensure!(width > 0 && height > 0, "The selected image is empty");
    let scale = (MAX_SIDE as f32 / width.max(height) as f32).min(1.0);
    let scaled;
    let image = if scale < 1.0 {
        let size = |side: u32| ((side as f32 * scale) as u32).max(1);
        scaled = imageops::resize(
            image,
            size(width),
            size(height),
            imageops::FilterType::Triangle,
        );
        &scaled
    } else {
        image
    };
    let (map_width, map_height) = (padded(image.width()), padded(image.height()));
    let input = input(image, map_width, map_height);
    let output: NdTensor<f32, 4> = model.run_one(input.view().into(), None)?.try_into()?;
    ensure!(
        output.shape() == [1, 1, map_height as usize, map_width as usize],
        "The detection model returned an unexpected shape"
    );
    let map = output.to_vec();
    let mut boxes: Vec<_> = components(&map, map_width as usize, map_height as usize)
        .into_iter()
        .filter_map(|region| region.unclip(scale, width, height))
        .collect();
    boxes.sort_by_key(|text| (text.y, text.x));
    Ok(boxes)
}

fn padded(side: u32) -> u32 {
    (side + 2 * MARGIN).next_multiple_of(STRIDE)
}

/// Normalized planes; the margin repeats the nearest image pixel.
fn input(image: &RgbImage, width: u32, height: u32) -> NdTensor<f32, 4> {
    const MEAN: [f32; 3] = [0.485, 0.456, 0.406];
    const DEVIATION: [f32; 3] = [0.229, 0.224, 0.225];
    let clamp = |at: usize, side: u32| (at as u32).saturating_sub(MARGIN).min(side - 1);
    NdTensor::from_fn(
        [1, 3, height as usize, width as usize],
        |[_, channel, y, x]| {
            let pixel = bgr(image, clamp(x, image.width()), clamp(y, image.height()));
            (f32::from(pixel[channel]) / 255.0 - MEAN[channel]) / DEVIATION[channel]
        },
    )
}

struct Region {
    left: usize,
    top: usize,
    right: usize,
    bottom: usize,
    total: f32,
    pixels: usize,
}

impl Region {
    /// The text box in image pixels. DB marks a shrunken core of each line.
    fn unclip(&self, scale: f32, width: u32, height: u32) -> Option<TextBox> {
        let core_width = self.right - self.left;
        let core_height = self.bottom - self.top;
        if core_width.min(core_height) < MIN_SIDE
            || self.total / (self.pixels as f32) < BOX_THRESHOLD
        {
            return None;
        }
        let (w, h) = (core_width as f32, core_height as f32);
        let grow = w * h * UNCLIP_RATIO / (2.0 * (w + h));
        let edge = |at: f32, side: u32| ((at - MARGIN as f32) / scale).clamp(0.0, side as f32);
        let x = edge(self.left as f32 - grow, width).floor() as u32;
        let y = edge(self.top as f32 - grow, height).floor() as u32;
        let right = edge(self.right as f32 + grow, width).ceil() as u32;
        let bottom = edge(self.bottom as f32 + grow, height).ceil() as u32;
        (right > x && bottom > y).then(|| TextBox {
            x,
            y,
            width: right - x,
            height: bottom - y,
        })
    }
}

/// Connected areas of the probability map above the pixel threshold.
fn components(map: &[f32], width: usize, height: usize) -> Vec<Region> {
    let mut seen = vec![false; map.len()];
    let mut stack = Vec::new();
    let mut regions = Vec::new();
    for start in 0..map.len() {
        if seen[start] || map[start] <= PIXEL_THRESHOLD {
            continue;
        }
        seen[start] = true;
        stack.push(start);
        let mut region = Region {
            left: width,
            top: height,
            right: 0,
            bottom: 0,
            total: 0.0,
            pixels: 0,
        };
        while let Some(at) = stack.pop() {
            let (x, y) = (at % width, at / width);
            region.left = region.left.min(x);
            region.top = region.top.min(y);
            region.right = region.right.max(x + 1);
            region.bottom = region.bottom.max(y + 1);
            region.total += map[at];
            region.pixels += 1;
            for next_y in y.saturating_sub(1)..(y + 2).min(height) {
                for next_x in x.saturating_sub(1)..(x + 2).min(width) {
                    let next = next_y * width + next_x;
                    if !seen[next] && map[next] > PIXEL_THRESHOLD {
                        seen[next] = true;
                        stack.push(next);
                    }
                }
            }
        }
        regions.push(region);
    }
    regions
}

#[cfg(test)]
mod tests {
    use super::*;

    fn map(areas: &[[usize; 4]], value: f32) -> Vec<f32> {
        let mut map = vec![0.0; 64 * 64];
        for &[left, top, right, bottom] in areas {
            for y in top..bottom {
                map[y * 64 + left..y * 64 + right].fill(value);
            }
        }
        map
    }

    #[test]
    fn components_become_unclipped_boxes_inside_the_image() {
        let map = map(&[[20, 20, 50, 26], [16, 40, 46, 46]], 0.9);
        let boxes: Vec<_> = components(&map, 64, 64)
            .iter()
            .filter_map(|region| region.unclip(1.0, 32, 32))
            .collect();
        // Both cores grow by 3.5 pixels; the margin moves them to the image origin.
        assert_eq!(
            boxes,
            [
                TextBox {
                    x: 0,
                    y: 0,
                    width: 32,
                    height: 14
                },
                TextBox {
                    x: 0,
                    y: 20,
                    width: 32,
                    height: 12
                },
            ]
        );
    }

    #[test]
    fn faint_and_tiny_areas_are_ignored() {
        for map in [map(&[[20, 20, 50, 26]], 0.3), map(&[[20, 20, 50, 22]], 0.9)] {
            let found = components(&map, 64, 64);
            assert_eq!(found.len(), 1);
            assert!(found[0].unclip(1.0, 32, 32).is_none());
        }
    }
}
