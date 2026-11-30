//! Text line recognition: a CTC model that reads 48 pixel high lines.

use anyhow::{Result, ensure};
use image::{RgbImage, imageops};
use rten::Model;
use rten_tensor::NdTensor;
use rten_tensor::prelude::*;

use crate::{Glyph, TextBox, bgr};

const HEIGHT: u32 = 48;
const MIN_WIDTH: u32 = 160;
const BATCH: usize = 8;

/// Characters the recognition model can output, in class order.
pub struct Dictionary(Vec<&'static str>);

impl Dictionary {
    /// Shared by the small and medium models.
    pub fn multilingual() -> Self {
        Self(include_str!("../dict/multilingual.txt").lines().collect())
    }

    pub fn tiny() -> Self {
        Self(include_str!("../dict/tiny.txt").lines().collect())
    }

    /// The model adds a blank before and a space after the dictionary.
    fn classes(&self) -> usize {
        self.0.len() + 2
    }

    fn text(&self, class: usize) -> &'static str {
        self.0.get(class - 1).copied().unwrap_or(" ")
    }
}

/// Reads every box; the result matches `boxes` one to one.
pub fn recognize(
    model: &Model,
    dictionary: &Dictionary,
    image: &RgbImage,
    boxes: &[TextBox],
) -> Result<Vec<Vec<Glyph>>> {
    let lines: Vec<_> = boxes.iter().map(|text| line(image, text)).collect();
    let mut order: Vec<_> = (0..lines.len()).collect();
    // Similar widths share a batch, so short lines are not padded much.
    order.sort_by_key(|&index| lines[index].width());
    let mut glyphs = vec![Vec::new(); boxes.len()];
    for batch in order.chunks(BATCH) {
        let width = batch
            .iter()
            .map(|&index| lines[index].width())
            .fold(MIN_WIDTH, u32::max);
        let input = input(batch.iter().map(|&index| &lines[index]), width);
        let output: NdTensor<f32, 3> = model.run_one(input.view().into(), None)?.try_into()?;
        let [count, steps, classes] = output.shape();
        ensure!(
            count == batch.len() && steps > 0 && classes == dictionary.classes(),
            "The recognition model does not match its dictionary"
        );
        let probabilities = output.to_vec();
        for (row, &index) in probabilities.chunks(steps * classes).zip(batch) {
            let text = &boxes[index];
            let line_width = lines[index].width();
            let step = width as f32 / steps as f32 / line_width as f32 * text.width as f32;
            glyphs[index] = decode(row, dictionary)
                .into_iter()
                .map(|(text_glyph, at, score)| Glyph {
                    text: text_glyph.to_owned(),
                    center: text.x as f32 + ((at + 0.5) * step).min(text.width as f32),
                    score,
                })
                .collect();
        }
    }
    Ok(glyphs)
}

/// The box scaled to the model's line height.
fn line(image: &RgbImage, text: &TextBox) -> RgbImage {
    let width = (text.width * HEIGHT).div_ceil(text.height).max(16);
    let filter = if text.height < HEIGHT {
        imageops::FilterType::CatmullRom
    } else {
        imageops::FilterType::Triangle
    };
    let crop = imageops::crop_imm(image, text.x, text.y, text.width, text.height);
    imageops::resize(&*crop, width, HEIGHT, filter)
}

fn input<'a>(lines: impl ExactSizeIterator<Item = &'a RgbImage>, width: u32) -> NdTensor<f32, 4> {
    let mut input = NdTensor::zeros([lines.len(), 3, HEIGHT as usize, width as usize]);
    for (index, line) in lines.enumerate() {
        for y in 0..line.height() {
            for x in 0..line.width() {
                for (channel, value) in bgr(line, x, y).into_iter().enumerate() {
                    input[[index, channel, y as usize, x as usize]] =
                        f32::from(value) / 127.5 - 1.0;
                }
            }
        }
    }
    input
}

/// CTC greedy decoding: character, mean time step and highest probability.
fn decode(row: &[f32], dictionary: &Dictionary) -> Vec<(&'static str, f32, f32)> {
    let mut found = Vec::new();
    let mut run: Option<(usize, usize, f32)> = None;
    let mut finish = |run: Option<(usize, usize, f32)>, end: usize| {
        if let Some((class, start, score)) = run
            && class > 0
        {
            found.push((
                dictionary.text(class),
                (start + end - 1) as f32 / 2.0,
                score,
            ));
        }
    };
    let steps = row.len() / dictionary.classes();
    for (step, classes) in row.chunks(dictionary.classes()).enumerate() {
        let (class, score) = classes
            .iter()
            .copied()
            .enumerate()
            .max_by(|a, b| a.1.total_cmp(&b.1))
            .unwrap_or((0, 0.0));
        match &mut run {
            Some((current, _, best)) if *current == class => *best = best.max(score),
            _ => {
                finish(run.take(), step);
                run = Some((class, step, score));
            }
        }
    }
    finish(run, steps);
    found
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn dictionaries_match_the_published_models() {
        assert_eq!(Dictionary::multilingual().classes(), 18710);
        assert_eq!(Dictionary::tiny().classes(), 6906);
        let dictionary = Dictionary::multilingual();
        assert_eq!(dictionary.text(1), "!");
        assert_eq!(dictionary.text(18709), " ");
    }

    #[test]
    fn decoding_collapses_repeats_and_blanks() {
        let dictionary = Dictionary(vec!["a", "b"]);
        // blank, a, b, space
        let row = [
            [0.1, 0.9, 0.0, 0.0],
            [0.2, 0.8, 0.0, 0.0],
            [0.9, 0.1, 0.0, 0.0],
            [0.3, 0.7, 0.0, 0.0],
            [0.0, 0.0, 0.0, 1.0],
            [0.4, 0.0, 0.6, 0.0],
        ]
        .concat();
        assert_eq!(
            decode(&row, &dictionary),
            [
                ("a", 0.5, 0.9),
                ("a", 3.0, 0.7),
                (" ", 4.0, 1.0),
                ("b", 5.0, 0.6)
            ]
        );
    }
}
