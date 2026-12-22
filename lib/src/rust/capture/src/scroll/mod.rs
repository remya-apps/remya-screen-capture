//! Scrolling capture: turn the wheel over the selection, or watch the user
//! scroll it, and stitch each newly exposed part below what came before.

mod pointer;
mod stitch;

use anyhow::{Context, Result, ensure};
use image::RgbaImage;
use std::thread::sleep;
use std::time::{Duration, Instant};

use crate::api::{ScrollStatus, ScrollUpdate};
use crate::capture::{crop, encode_png, encode_rgba_png, scroll_frame};
use crate::rendering::hyprctl;
use pointer::VirtualPointer;
use stitch::{Fold, Stitch};

const MAX_SCROLL_PIXELS: u32 = 40_000_000;
const MAX_HEIGHT: u32 = 20_000;
const PREVIEW_WIDTH: u32 = 320;
const PREVIEW_HEIGHT: u32 = 640;
const MAX_NOTCHES: i32 = 10;
/// Consecutive steps without a fitting frame before giving up.
const ATTEMPTS: u32 = 6;
/// Consecutive scrolls without movement that mean the end was reached.
const END_AFTER: u32 = 2;
/// How long one observation waits for the user to scroll.
const OBSERVE_FOR: Duration = Duration::from_millis(500);

pub(crate) struct ScrollSession {
    output: String,
    rect: [u32; 4],
    output_size: (u32, u32),
    pointer: VirtualPointer,
    stitch: Stitch,
    notches: i32,
    pixels_per_notch: Option<f32>,
    frames: u32,
    /// Consecutive steps without movement, and without a usable frame.
    stalled: u32,
    missed: u32,
    /// Where the cursor was left. It is elsewhere once the user moves it,
    /// which is known here before the overlay hears of it.
    rest: Option<String>,
    /// A scroll to take back, put off because the user moved the cursor.
    rewind: Option<([u32; 2], i32)>,
    /// The last frame seen while the user scrolls.
    observed: Option<RgbaImage>,
}

impl ScrollSession {
    pub(crate) fn start(output: String, rect: [u32; 4]) -> Result<Self> {
        let pointer = VirtualPointer::new(&output)?;
        let output_size = scroll_frame(&output)?.dimensions();
        let seed = settled(&output, rect, output_size)?;
        let max_height = MAX_HEIGHT.min(MAX_SCROLL_PIXELS / seed.width());
        ensure!(
            seed.height() < max_height,
            "The scroll selection is too large"
        );
        let stitch = Stitch::new(seed.width(), seed.height(), seed.into_raw(), max_height);
        Ok(Self {
            output,
            rect,
            output_size,
            pointer,
            stitch,
            notches: 1,
            pixels_per_notch: None,
            frames: 1,
            stalled: 0,
            missed: 0,
            rest: None,
            rewind: None,
            observed: None,
        })
    }

    /// The seed frame, before any scrolling.
    pub(crate) fn seed(&self) -> Result<ScrollUpdate> {
        self.update(ScrollStatus::Appended)
    }

    /// Scrolls once at `at`, in output pixels, and appends the newly exposed
    /// content. [`ScrollStatus::Unchanged`] asks for another step. Leaves the
    /// cursor alone if the user has moved it.
    pub(crate) fn step(&mut self, at: [u32; 2]) -> Result<ScrollUpdate> {
        let [x, y, width, height] = self.rect;
        ensure!(
            (x..x + width).contains(&at[0]) && (y..y + height).contains(&at[1]),
            "The scroll position is outside the selection"
        );
        if self.cursor_moved()? {
            return self.update(ScrollStatus::PointerMoved);
        }
        if let Some((at, notches)) = self.rewind.take() {
            self.scroll(at, notches)?;
            settled(&self.output, self.rect, self.output_size)?;
            return self.update(ScrollStatus::Unchanged);
        }
        self.scroll(at, self.notches)?;
        let frame = settled(&self.output, self.rect, self.output_size)?;
        let expected = self
            .pixels_per_notch
            .map(|pixels| (pixels * self.notches as f32).round() as u32);
        match self.stitch.push(frame.as_raw(), expected) {
            Fold::Appended(dy) => {
                self.frames += 1;
                (self.stalled, self.missed) = (0, 0);
                let pixels = dy as f32 / self.notches as f32;
                self.pixels_per_notch = Some(pixels);
                // Aim for half a selection per step: plenty of overlap.
                self.notches = ((self.rect[3] as f32 * 0.5 / pixels) as i32).clamp(1, MAX_NOTCHES);
                return self.update(ScrollStatus::Appended);
            }
            Fold::Full => return self.update(ScrollStatus::Full),
            Fold::Unchanged => {
                self.stalled += 1;
                if self.stalled >= END_AFTER {
                    (self.stalled, self.missed) = (0, 0);
                    return self.update(ScrollStatus::End);
                }
                return self.update(ScrollStatus::Unchanged);
            }
            // The user scrolled back between steps: catch up.
            Fold::Behind => {}
            Fold::NoMatch => {
                // Return to the last stitched position and try a smaller step.
                if self.cursor_moved()? {
                    self.rewind = Some((at, -self.notches));
                } else {
                    self.scroll(at, -self.notches)?;
                    settled(&self.output, self.rect, self.output_size)?;
                }
                self.notches = (self.notches / 2).max(1);
            }
        }
        self.stalled = 0;
        self.missed += 1;
        if self.missed >= ATTEMPTS {
            self.missed = 0;
            return self.update(ScrollStatus::NoMatch);
        }
        self.update(ScrollStatus::Unchanged)
    }

    /// Waits briefly for the user to scroll and appends what that exposes.
    /// Frames are used while the content still moves: each one is a valid view.
    pub(crate) fn observe(&mut self) -> Result<ScrollUpdate> {
        // The user moves both the cursor and the content from here on.
        (self.rest, self.rewind) = (None, None);
        let deadline = Instant::now() + OBSERVE_FOR;
        loop {
            let frame = grab(&self.output, self.rect, self.output_size)?;
            if self.observed.as_ref() != Some(&frame) {
                let fold = self.stitch.observe(frame.as_raw());
                self.observed = Some(frame);
                let status = match fold {
                    Fold::Appended(_) => {
                        self.frames += 1;
                        ScrollStatus::Appended
                    }
                    Fold::Unchanged | Fold::Behind => ScrollStatus::Unchanged,
                    Fold::NoMatch => ScrollStatus::NoMatch,
                    Fold::Full => ScrollStatus::Full,
                };
                return self.update(status);
            }
            if Instant::now() >= deadline {
                return self.update(ScrollStatus::Idle);
            }
            sleep(Duration::from_millis(30));
        }
    }

    pub(crate) fn finish(&self) -> Result<Vec<u8>> {
        let (width, height) = self.stitch.dimensions();
        encode_rgba_png(width, height, self.stitch.pixels())
    }

    fn scroll(&mut self, [x, y]: [u32; 2], notches: i32) -> Result<()> {
        let (width, height) = self.output_size;
        self.pointer.scroll([x, y, width, height], notches)?;
        self.accept_cursor()
    }

    /// Lets the next step take the cursor from where the user left it.
    pub(crate) fn accept_cursor(&mut self) -> Result<()> {
        self.rest = Some(hyprctl(&["cursorpos"])?);
        Ok(())
    }

    fn cursor_moved(&self) -> Result<bool> {
        Ok(match &self.rest {
            Some(rest) => hyprctl(&["cursorpos"])? != *rest,
            None => false,
        })
    }

    fn update(&self, status: ScrollStatus) -> Result<ScrollUpdate> {
        let (width, height) = self.stitch.dimensions();
        // Only an append changes the picture.
        let preview = matches!(status, ScrollStatus::Appended)
            .then(|| encode_png(&self.stitch.preview(PREVIEW_WIDTH, PREVIEW_HEIGHT)))
            .transpose()?;
        Ok(ScrollUpdate {
            frames: self.frames,
            width,
            height,
            preview,
            status,
        })
    }
}

fn grab(output: &str, rect: [u32; 4], size: (u32, u32)) -> Result<RgbaImage> {
    let source = scroll_frame(output)?;
    ensure!(
        source.dimensions() == size,
        "The display size changed during scrolling capture"
    );
    crop(&source, rect).context("Could not crop the scrolling frame")
}

/// Captures the selection once it stops changing, so smooth-scroll
/// animations and repaints have finished.
fn settled(output: &str, rect: [u32; 4], size: (u32, u32)) -> Result<RgbaImage> {
    sleep(Duration::from_millis(60));
    let deadline = Instant::now() + Duration::from_secs(1);
    let mut previous = grab(output, rect, size)?;
    loop {
        sleep(Duration::from_millis(40));
        let frame = grab(output, rect, size)?;
        if frame == previous || Instant::now() >= deadline {
            return Ok(frame);
        }
        previous = frame;
    }
}
