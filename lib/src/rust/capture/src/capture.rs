use anyhow::{Context, Result, ensure};
use image::codecs::png::{CompressionType, FilterType, PngEncoder};
use image::{
    ExtendedColorType, GenericImageView, ImageEncoder, ImageFormat, ImageReader, RgbaImage,
};
use std::io::Cursor;
use std::process::Command;
use std::thread;
use std::time::Duration;

use crate::{
    api::{CapturedFrame, PixelBuffer},
    frame::Frame,
    rendering, screencopy,
};

pub(crate) fn output_frames(names: Vec<String>) -> Result<Vec<CapturedFrame>> {
    ensure!(
        !names.is_empty() && names.iter().all(|name| !name.is_empty()),
        "Select a display to capture"
    );
    rendering::suspended(|| {
        capture_batch(names, screencopy::capture, |name| {
            Frame::from_ppm(&grim(["-t", "ppm", "-o", name, "-"])?)
        })
    })
}

fn capture_batch(
    names: Vec<String>,
    direct: fn(&[String]) -> Result<Vec<CapturedFrame>>,
    fallback: fn(&str) -> Result<Frame>,
) -> Result<Vec<CapturedFrame>> {
    // Retry the entire desktop so frames from two different captures never mix.
    direct(&names).or_else(|error| {
        thread::scope(|scope| {
            let frames = names
                .into_iter()
                .map(|name| {
                    scope.spawn(move || {
                        Ok(CapturedFrame {
                            pixels: PixelBuffer::new(fallback(&name)?),
                            name,
                        })
                    })
                })
                .collect::<Vec<_>>();
            frames
                .into_iter()
                .map(|frame| frame.join().unwrap())
                .collect::<Result<Vec<_>>>()
        })
        .map_err(|fallback| anyhow::anyhow!("{fallback} (Wayland screencopy: {error})"))
    })
}

pub(crate) fn window_png(stable_id: &str) -> Result<Vec<u8>> {
    ensure!(
        !stable_id.is_empty() && stable_id.bytes().all(|byte| byte.is_ascii_hexdigit()),
        "The selected window has no valid Hyprland identifier"
    );
    let png = grim(["-t", "png", "-l", "1", "-T", stable_id, "-"])?;
    check_png(&png)?;
    Ok(png)
}

pub(crate) fn scroll_frame(name: &str) -> Result<RgbaImage> {
    ensure!(!name.is_empty(), "Select a display to capture");
    let ppm = grim(["-t", "ppm", "-o", name, "-"])?;
    decode(&ppm, ImageFormat::Pnm)
}

fn grim<const N: usize>(arguments: [&str; N]) -> Result<Vec<u8>> {
    let mut command = Command::new("grim");
    command.args(arguments);
    let output = crate::process::capture(command, Duration::from_secs(10)).map_err(|error| {
        if error.kind() == std::io::ErrorKind::NotFound {
            anyhow::anyhow!("Could not launch grim. Install grim 1.5 or newer")
        } else {
            anyhow::anyhow!("Screenshot failed (grim): {error}")
        }
    })?;
    ensure!(
        output.status.success(),
        "Screenshot failed (grim {}): {}",
        output.status,
        String::from_utf8_lossy(&output.stderr).trim()
    );
    Ok(output.stdout)
}

pub(crate) fn crop(image: &RgbaImage, [x, y, width, height]: [u32; 4]) -> Result<RgbaImage> {
    ensure!(
        width > 0
            && height > 0
            && x.checked_add(width)
                .is_some_and(|right| right <= image.width())
            && y.checked_add(height)
                .is_some_and(|bottom| bottom <= image.height()),
        "The selection is outside the captured image"
    );
    Ok(image.view(x, y, width, height).to_image())
}

pub(crate) fn decode(bytes: &[u8], format: ImageFormat) -> Result<RgbaImage> {
    let image = ImageReader::with_format(Cursor::new(bytes), format)
        .decode()
        .context("Could not decode the captured image")?;
    Ok(image.into_rgba8())
}

pub(crate) fn encode_png(image: &RgbaImage) -> Result<Vec<u8>> {
    encode_rgba_png(image.width(), image.height(), image.as_raw())
}

pub(crate) fn encode_rgba_png(width: u32, height: u32, pixels: &[u8]) -> Result<Vec<u8>> {
    let mut png = Vec::new();
    PngEncoder::new_with_quality(&mut png, CompressionType::Fast, FilterType::Adaptive)
        .write_image(pixels, width, height, ExtendedColorType::Rgba8)
        .context("Could not encode the screenshot as PNG")?;
    Ok(png)
}

pub(crate) fn check_png(png: &[u8]) -> Result<()> {
    ImageReader::with_format(Cursor::new(png), ImageFormat::Png)
        .into_dimensions()
        .context("The screenshot is not a valid PNG")?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn retries_all_outputs_in_caller_order_if_one_is_unsupported() -> Result<()> {
        let frames = capture_batch(
            vec!["DP-2".into(), "DP-1".into()],
            |names| {
                assert_eq!(names, ["DP-2", "DP-1"]);
                anyhow::bail!("Unsupported transform on DP-1")
            },
            |name| match name {
                "DP-1" => Frame::from_ppm(b"P6\n1 1\n255\n\x01\x02\x03"),
                "DP-2" => Frame::from_ppm(b"P6\n1 1\n255\n\x04\x05\x06"),
                _ => unreachable!(),
            },
        )?;
        assert_eq!(frames.len(), 2);
        assert_eq!(frames[0].name, "DP-2");
        assert_eq!(frames[0].pixels.color_at(0, 0), 0xff040506);
        assert_eq!(frames[1].name, "DP-1");
        assert_eq!(frames[1].pixels.color_at(0, 0), 0xff010203);
        Ok(())
    }
}
