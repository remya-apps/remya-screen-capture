use anyhow::{Context, Result, ensure};
use image::codecs::png::{CompressionType, FilterType, PngEncoder};
use image::{ExtendedColorType, ImageEncoder};
use rustix::fs::{MemfdFlags, ftruncate, memfd_create};
use rustix::mm::{MapFlags, ProtFlags, mmap, munmap};
use std::os::fd::{AsFd, AsRawFd, BorrowedFd, OwnedFd, RawFd};
use std::ptr::{self, NonNull};
use std::slice;

/// A screen image in shared memory: tightly packed rows of B, G, R, X bytes.
pub(crate) struct Frame {
    width: u32,
    height: u32,
    file: OwnedFd,
    pixels: NonNull<u8>,
    length: usize,
}

// SAFETY: A frame owns its mapping. All writes finish before it is shared.
unsafe impl Send for Frame {}
// SAFETY: Shared frames have read-only access to the mapping.
unsafe impl Sync for Frame {}

impl AsFd for Frame {
    fn as_fd(&self) -> BorrowedFd<'_> {
        self.file.as_fd()
    }
}

impl Frame {
    pub(crate) fn from_ppm(ppm: &[u8]) -> Result<Self> {
        let mut body = ppm.strip_prefix(b"P6").context("Invalid PPM magic")?;
        let mut number = || -> Result<u32> {
            ensure!(
                body.first().is_some_and(u8::is_ascii_whitespace),
                "Invalid PPM header"
            );
            body = body.trim_ascii_start();
            let end = body
                .iter()
                .position(u8::is_ascii_whitespace)
                .context("Invalid PPM header")?;
            let (token, rest) = body.split_at(end);
            ensure!(token.iter().all(u8::is_ascii_digit), "Invalid PPM header");
            body = rest;
            Ok(std::str::from_utf8(token)?.parse()?)
        };
        let width = number()?;
        let height = number()?;
        ensure!(number()? == 255, "Unsupported PPM maxval");
        let body = &body[1..];
        ensure!(
            width.checked_mul(height).and_then(|n| n.checked_mul(3))
                == Some(body.len().try_into()?),
            "Invalid PPM body length"
        );
        let mut frame = Self::allocate(width, height)?;
        let (rgb, bgrx) = (
            body.as_chunks::<3>().0,
            frame.bytes_mut().as_chunks_mut::<4>().0,
        );
        for (&[r, g, b], pixel) in rgb.iter().zip(bgrx) {
            *pixel = [b, g, r, 255];
        }
        Ok(frame)
    }

    pub(crate) fn allocate(width: u32, height: u32) -> Result<Self> {
        let length = width
            .checked_mul(height)
            .and_then(|count| count.checked_mul(4))
            .filter(|&length| length > 0 && length <= i32::MAX as u32)
            .context("Invalid frame dimensions")? as usize;

        let file = memfd_create("remya-frozen-frame", MemfdFlags::CLOEXEC)?;
        ftruncate(&file, length as u64)?;
        // SAFETY: The newly sized file covers the entire mapping, which is exclusively owned.
        let mapping = unsafe {
            mmap(
                ptr::null_mut(),
                length,
                ProtFlags::READ | ProtFlags::WRITE,
                MapFlags::SHARED,
                &file,
                0,
            )?
        };
        let Some(pixels) = NonNull::new(mapping.cast::<u8>()) else {
            // SAFETY: mmap succeeded for this address and length.
            unsafe { munmap(mapping, length)? };
            anyhow::bail!("Could not map the frozen frame");
        };
        Ok(Self {
            width,
            height,
            file,
            pixels,
            length,
        })
    }

    pub(crate) fn width(&self) -> u32 {
        self.width
    }

    pub(crate) fn height(&self) -> u32 {
        self.height
    }

    pub(crate) fn fd(&self) -> RawFd {
        self.file.as_raw_fd()
    }

    pub(crate) fn bytes(&self) -> &[u8] {
        // SAFETY: The initialized mapping is valid for length bytes until self is dropped.
        unsafe { slice::from_raw_parts(self.pixels.as_ptr(), self.length) }
    }

    pub(crate) fn bytes_mut(&mut self) -> &mut [u8] {
        // SAFETY: The frame owns the full mapping and is exclusively borrowed.
        unsafe { slice::from_raw_parts_mut(self.pixels.as_ptr(), self.length) }
    }

    pub(crate) fn crop_png(&self, [x, y, width, height]: [u32; 4]) -> Result<Vec<u8>> {
        ensure!(
            width > 0
                && height > 0
                && x.checked_add(width)
                    .is_some_and(|right| right <= self.width)
                && y.checked_add(height)
                    .is_some_and(|bottom| bottom <= self.height),
            "The selection is outside the captured image"
        );
        let mut rgb = Vec::with_capacity(width as usize * height as usize * 3);
        for row in y..y + height {
            let start = (row as usize * self.width as usize + x as usize) * 4;
            let end = start + width as usize * 4;
            for pixel in self.bytes()[start..end].as_chunks::<4>().0 {
                rgb.extend_from_slice(&[pixel[2], pixel[1], pixel[0]]);
            }
        }
        let mut png = Vec::new();
        PngEncoder::new_with_quality(&mut png, CompressionType::Fast, FilterType::Adaptive)
            .write_image(&rgb, width, height, ExtendedColorType::Rgb8)
            .context("Could not encode the screenshot as PNG")?;
        Ok(png)
    }
}

impl Drop for Frame {
    fn drop(&mut self) {
        // SAFETY: This frame owns the mapping, and no borrowed slices remain.
        let _ = unsafe { munmap(self.pixels.as_ptr().cast(), self.length) };
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ppm_round_trip_and_crop_bounds() -> Result<()> {
        let mut ppm = b"P6\n4 3\n255\n".to_vec();
        for y in 0..3 {
            for x in 0..4 {
                ppm.extend_from_slice(&[x + 32, y, 17]);
            }
        }
        let frame = Frame::from_ppm(&ppm)?;
        assert_eq!((frame.width(), frame.height()), (4, 3));
        assert_eq!(&frame.bytes()[..4], &[17, 0, 32, 255]);
        let mut shared = [0; 4];
        assert_eq!(rustix::io::pread(&frame.file, &mut shared[..], 0)?, 4);
        assert_eq!(shared, [17, 0, 32, 255]);
        let cropped = image::load_from_memory(&frame.crop_png([2, 1, 2, 2])?)?;
        assert_eq!(cropped.color(), image::ColorType::Rgb8);
        let cropped = cropped.into_rgb8();
        assert_eq!(cropped.dimensions(), (2, 2));
        assert_eq!(
            cropped.as_raw(),
            &[34, 1, 17, 35, 1, 17, 34, 2, 17, 35, 2, 17]
        );
        for rect in [[1, 0, u32::MAX, 2], [1, 0, 0, 2], [3, 2, 2, 1]] {
            assert_eq!(
                frame.crop_png(rect).unwrap_err().to_string(),
                "The selection is outside the captured image"
            );
        }
        Ok(())
    }

    #[test]
    fn rejects_malformed_ppm() {
        for ppm in [
            b"not an image".as_slice(),
            b"P3\n1 1\n255\n123",
            b"P61 1\n255\n123",
            b"P6\n0 1\n255\n",
            b"P6\n4294967295 2\n255\n",
            b"P6\n536870912 1\n255\n",
            b"P6\n1 1\n256\n123",
            b"P6\n1 1\n255",
            b"P6\n1 1\n255\n12",
            b"P6\n1 1\n255\n 123",
        ] {
            assert!(Frame::from_ppm(ppm).is_err(), "{ppm:?}");
        }
    }
}
