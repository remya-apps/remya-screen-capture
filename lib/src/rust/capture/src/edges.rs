use std::{cmp::Reverse, ops::Range};

const EDGE: u8 = 6;

pub(crate) struct Pixels<'a> {
    pub width: usize,
    pub height: usize,
    pub pixels: &'a [u8],
}

impl Pixels<'_> {
    fn contrast(&self, a: (usize, usize), b: (usize, usize)) -> u8 {
        let a = (a.1 * self.width + a.0) * 4;
        let b = (b.1 * self.width + b.0) * 4;
        self.pixels[a]
            .abs_diff(self.pixels[b])
            .max(self.pixels[a + 1].abs_diff(self.pixels[b + 1]))
            .max(self.pixels[a + 2].abs_diff(self.pixels[b + 2]))
    }

    pub(crate) fn around(&self, x: usize, y: usize) -> [u32; 4] {
        let scan = |start: usize, size, point: fn(usize, usize) -> (usize, usize), fixed| {
            let contrast = |a, b| self.contrast(point(a, fixed), point(b, fixed));
            // Comparing two steps apart crosses gentle gradients and catches antialiased edges.
            let low = (0..start)
                .rev()
                .find(|&p| contrast(p, p.saturating_add(2).min(start)) > EDGE)
                .map_or(0, |p| p + 1);
            let high = (start + 1..size)
                .find(|&p| contrast(p, p.saturating_sub(2).max(start)) > EDGE)
                .unwrap_or(size);
            [low as u32, high as u32]
        };
        let [left, right] = scan(x, self.width, |p, fixed| (p, fixed), y);
        let [top, bottom] = scan(y, self.height, |p, fixed| (fixed, p), x);
        [left, top, right, bottom]
    }

    pub(crate) fn snap(&self, rect: [u32; 4], reach: u32) -> [u32; 4] {
        let [left, top, right, bottom] = rect.map(|position| position as usize);
        let reach = reach as usize;
        let scan = |size: usize,
                    axis: Range<usize>,
                    orthogonal: Range<usize>,
                    point: fn(usize, usize) -> (usize, usize)| {
            let midpoint = axis.start + axis.len() / 2;
            let minimum_score = orthogonal.len().div_ceil(2);
            let side = |original: usize, min: usize, max: usize| {
                // A side on the screen border is already exact.
                if original == 0 || original == size {
                    return original as u32;
                }
                let first = original.saturating_sub(reach).max(min).max(1);
                let last = original.saturating_add(reach).min(max).min(size - 1);
                (first..=last)
                    .filter_map(|boundary| {
                        let score = orthogonal
                            .clone()
                            .filter(|&p| {
                                self.contrast(point(boundary - 1, p), point(boundary, p)) > EDGE / 2
                            })
                            .count();
                        (score >= minimum_score).then_some((
                            Reverse(score),
                            original.abs_diff(boundary),
                            boundary,
                        ))
                    })
                    .min()
                    .map_or(original as u32, |(_, _, boundary)| boundary as u32)
            };
            [
                side(axis.start, 1, midpoint),
                side(axis.end, midpoint + 1, size - 1),
            ]
        };
        let [snapped_left, snapped_right] =
            scan(self.width, left..right, top..bottom, |p, orthogonal| {
                (p, orthogonal)
            });
        let [top, bottom] = scan(self.height, top..bottom, left..right, |p, orthogonal| {
            (orthogonal, p)
        });
        [snapped_left, top, snapped_right, bottom]
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn with_image(
        width: usize,
        height: usize,
        value: impl Fn(usize, usize) -> u8,
        check: impl FnOnce(Pixels<'_>),
    ) {
        let pixels = (0..width * height)
            .flat_map(|i| {
                let v = value(i % width, i / width);
                [0, v, 0, i as u8]
            })
            .collect::<Vec<_>>();
        check(Pixels {
            width,
            height,
            pixels: &pixels,
        });
    }

    #[test]
    fn around_finds_a_card_and_the_gap_between_cards() {
        with_image(
            18,
            12,
            |x, y| {
                10 * u8::from(((2..7).contains(&x) || (11..16).contains(&x)) && (3..9).contains(&y))
            },
            |pixels| {
                assert_eq!(pixels.around(4, 5), [2, 3, 7, 9]);
                assert_eq!(pixels.around(9, 5), [7, 0, 11, 12]);
            },
        );
    }

    #[test]
    fn around_crosses_gentle_gradients_and_finds_two_step_edges() {
        with_image(
            16,
            3,
            |x, _| x as u8,
            |pixels| {
                assert_eq!(pixels.around(7, 1), [0, 0, 16, 3]);
            },
        );
        with_image(
            16,
            3,
            |x, _| match x {
                4 | 10 => 5,
                5..=9 => 10,
                _ => 0,
            },
            |pixels| {
                assert_eq!(pixels.around(7, 1), [4, 0, 11, 3]);
            },
        );
    }

    #[test]
    fn snap_finds_rounded_card_sides_within_reach() {
        with_image(
            30,
            28,
            |x, y| {
                let horizontal = (6..23).contains(&x);
                let vertical = (7..21).contains(&y);
                let corner = matches!(x, 6 | 22) && matches!(y, 7 | 20);
                10 * u8::from(horizontal && vertical && !corner)
            },
            |pixels| {
                assert_eq!(pixels.snap([3, 4, 26, 24], 3), [6, 7, 23, 21]);
                assert_eq!(pixels.snap([2, 4, 26, 24], 3), [2, 7, 23, 21]);
                assert_eq!(pixels.snap([0, 4, 30, 24], 8), [0, 7, 30, 21]);
            },
        );
    }

    #[test]
    fn snap_keeps_a_flat_region_and_handles_a_single_pixel_image() {
        with_image(
            30,
            28,
            |_, _| 0,
            |pixels| {
                assert_eq!(pixels.snap([3, 4, 26, 24], 3), [3, 4, 26, 24]);
            },
        );
        with_image(
            1,
            1,
            |_, _| 0,
            |pixels| {
                assert_eq!(pixels.snap([0, 0, 1, 1], u32::MAX), [0, 0, 1, 1]);
                assert_eq!(pixels.around(0, 0), [0, 0, 1, 1]);
            },
        );
    }
}
