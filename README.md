<p align="center">
  <img src="assets/icons/app_icon-full.svg" width="128" alt="Remy'a Screen Capture icon">
</p>

<h1 align="center">Remy'a Screen Capture</h1>

<h3 align="center">Screenshots, recording, text recognition, color picking, and pixel measurement for Hyprland</h3>

<p align="center">
  <img src="https://img.shields.io/badge/Platform-Linux%20%7C%20Hyprland-1793D1?style=flat-square&logo=linux&logoColor=white" alt="Platform: Linux | Hyprland">
  <img src="https://img.shields.io/badge/Flutter-3.50.2-02569B?logo=flutter" alt="Flutter">
  <img src="https://img.shields.io/badge/Rust-2024-dea584?logo=rust" alt="Rust">
  <img src="https://img.shields.io/badge/License-PolyForm%20Noncommercial-blue" alt="License">
</p>

<p align="center">
  <strong>English</strong> ·
  <a href="docs/README.zh-CN.md">简体中文</a> ·
  <a href="docs/README.zh-TW.md">繁體中文</a> ·
  <a href="docs/README.ru.md">Русский</a> ·
  <a href="docs/README.de.md">Deutsch</a> ·
  <a href="docs/README.es.md">Español</a> ·
  <a href="docs/README.ja.md">日本語</a>
</p>

Remy'a Screen Capture can grab a region, a window, a scrolling page, or the screen under the pointer. Its keyboard shortcuts work across the capture overlay, annotation editor, and text review panel. It also records and trims video, decodes QR codes, samples colors, and measures distances on screen.

> [!WARNING]
> This software is currently in **Beta** and may contain bugs or instability. Features, behavior, CLI options, and configuration interfaces are still being refined and are subject to change.

## 🚀 Installation

### 1a. Arch Linux via AUR

Choose `remya-screen-capture` to build from source or `remya-screen-capture-bin` for the prebuilt package. Both install a compatible version of Remya Core automatically.

```bash
# paru
paru -S remya-screen-capture

# or yay
yay -S remya-screen-capture
```

### 1b. NixOS x86_64 via flake

Add the release flake to your NixOS flake inputs. The module includes Remya Core `0.6.0`.

```nix
inputs.remya-screen-capture.url = "tarball+https://github.com/remya-apps/remya-screen-capture/releases/download/v0.7.1/remya-screen-capture-0.7.1-nix-x86_64.tar.gz";
```

Add `inputs.remya-screen-capture.nixosModules.default` to your system’s `modules` list and rebuild.

### 1c. Manual Arch Linux installation from the release archive (x86_64)

First install [Remya Core 0.6.0](https://github.com/remya-apps/remya-core/releases/tag/v0.6.0) or later. Download the Linux x86_64 release archive and `SHA256SUMS` from [Releases](https://github.com/remya-apps/remya-screen-capture/releases/tag/v0.7.1), verify the checksum, and run `tool/install.py`.

Before upgrading, finish any recording and close Screen Capture. If Fast startup is running, stop it with `systemctl --user stop top.remya.screen_capture.gui.service`. The installer starts the service again in an active graphical session.

```bash
# Verify file checksum
sha256sum -c SHA256SUMS --ignore-missing

# Extract and install
tar --zstd -xf remya_screen_capture-0.7.1-linux-x86_64.tar.zst
cd remya_screen_capture-0.7.1-linux-x86_64
python tool/install.py
```

### 2. Hyprland Configuration

Add keybindings to your Hyprland configuration (use the executable's absolute path if `~/.local/bin` is outside your session's `PATH`):

```lua
-- Screenshot (region overlay)
hl.bind("SUPER + SHIFT + S", hl.dsp.exec_cmd("remya_screen_capture"))

-- Capture the screen under the pointer and show the result bar
hl.bind("Print", hl.dsp.exec_cmd("remya_screen_capture screen"))

-- Screen recording
hl.bind("SUPER + R", hl.dsp.exec_cmd("remya_screen_capture record"))

-- Color picker
hl.bind("SUPER + SHIFT + C", hl.dsp.exec_cmd("remya_screen_capture color"))

-- Screen ruler
hl.bind("SUPER + SHIFT + M", hl.dsp.exec_cmd("remya_screen_capture ruler"))

-- Text recognition
hl.bind("SUPER + SHIFT + T", hl.dsp.exec_cmd("remya_screen_capture text"))

-- Scan QR code
hl.bind("SUPER + SHIFT + Q", hl.dsp.exec_cmd("remya_screen_capture qr"))
```

## ✨ Features

<p align="center">
  <img src="showcase/images/image-editor.svg" alt="Remy'a Screen Capture annotation editor" width="1280">
</p>

- **Full-scenario capture**: Region selection, window capture, direct current-screen screenshots, and automatic or manual vertical scrolling capture powered by `zwlr_virtual_pointer_v1` stitching.
- **Built-in annotation editor**: Pen, highlighter, mosaic blur, spotlights, rounded rectangles, arrows, step counters, text with live font preview, aspect-ratio crop, undo/redo, and an in-editor eyedropper.
- **Offline text recognition and QR decoding**: Local PP-OCRv6 text extraction in up to 50 languages and instant QR code decoding with link actions.
- **Screen recording and video editor**: GPU-accelerated recording with live on-screen annotations, frame-accurate trimming, and multi-format export.
- **Color picker and analysis**: Pixel magnifier loupe, multiple color formats, WCAG contrast checks, lightness shades, HSL adjustments, and persistent sampling history.
- **Screen ruler**: Edge-detecting distances and areas in logical or physical pixels.
- **Shared Remya design**: Material Design 3 Expressive UI synced with Remya Core's theme, fonts, and preferences.

### Capture Modes

<p align="center">
  <img src="showcase/images/capture-modes.svg" alt="Capture overlay mode bar" width="605">
</p>

The overlay switches between region, window, text recognition, and QR code modes. Window detection works across monitors.

<p align="center">
  <img src="showcase/images/capture-region.svg" alt="Region selection overlay" width="820">
</p>

**Region selection** supports a fixed aspect ratio, pixel-by-pixel keyboard adjustments, and vertical scrolling capture. The selection can go straight to the clipboard or the annotation editor.

<p align="center">
  <img src="showcase/images/capture-qr.svg" alt="QR code capture mode" width="820">
</p>

**QR scanning** decodes a region or window, copies the result to the clipboard, and recognizes web links.

### Text Recognition

<p align="center">
  <img src="showcase/images/text-review.svg" alt="Extracted text review panel" width="1080">
</p>

- **Offline PP-OCRv6 engine**: Runs locally on `rten` with selectable Fast, Balanced, and Accurate Apache-2.0 models downloaded on demand.
- **Structured layouts**: Switches between **Lines**, **Paragraph**, and **Code** layouts, preserving indentation and restoring code symbols and ASCII punctuation.
- **Side-by-side review**: Displays detected line boxes alongside editable text, with quick jumps to low-confidence characters and one-step model switching.

### Screen Recording & Video Editor

<p align="center">
  <img src="showcase/images/recording-hud.svg" alt="Live recording HUD toolbar" width="496">
</p>

- **Session controls**: Live elapsed timer, pause/resume, and stop.
- **Live annotations**: Fading laser pointer and freehand marker strokes with color and width controls during recording.
- **Audio and cursor**: Microphone input selection before recording, with separate controls for system audio, microphone audio, and cursor visibility.

<p align="center">
  <img src="showcase/images/video-editor.svg" alt="Built-in video editor" width="1280">
</p>

- **Frame-accurate trimming**: Filmstrip timeline preview, frame-by-frame stepping, and adjustable playback and export speed.
- **Multi-format export**: Exports to **MP4** (H.264 / AAC), **WebM** (VP9 / Opus), **GIF**, or **MKV** with resolution and frame-rate scaling.
- **Dual-track audio**: Independently toggles and mixes recorded system audio and microphone tracks on MP4, WebM, and MKV exports.

### Color Picker

<p align="center">
  <img src="showcase/images/color-picker.svg" alt="Color picker result panel" width="640">
</p>

- **Multi-format output**: Real-time conversion across HEX, RGB, HSL, OKLCH, and other configured formats with configurable casing.
- **Contrast and shades**: Live WCAG contrast ratios against light and dark surfaces, lightness shade strips, inline HSL adjustment, and persistent color history.

### Screen Ruler

<p align="center">
  <img src="showcase/images/screen-ruler.svg" alt="Screen ruler showing a 372 × 118 landscape and a saved 128 × 128 QR tile in logical pixels" width="820">
</p>

The ruler detects the nearest edges around the pointer and snaps selected areas to nearby edges. Measurements can stay on screen for comparison or be copied to the clipboard. On scaled displays, the ruler switches between logical and physical pixels.

### Settings

<p align="center">
  <img src="showcase/images/settings.svg" alt="Remy'a Screen Capture settings window" width="1280">
</p>

The settings window covers screenshot filenames, recording defaults, color formats and history, OCR models and text layout, and startup behavior.

Screen Capture supports 20 interface languages. It shares its language and Material theme with Bar and Launcher through Remya Core. The interface follows the system language by default.

## ⚡ Performance

**v0.7.1**: The region overlay opens in 194 ms with fast startup, which keeps 65 MiB resident at 0.1% of one CPU core while idle, or in 391 ms on demand (median of 10 opens across 3 displays, Intel Core Ultra 7 255H).

## ⌨️ Development

Stack, setup and checks are in the documentation:

- [Development](https://apps.remya.top/docs/screen-capture/development): stack, repository layout, bridge regeneration and checks
- [Configuration and internals](https://apps.remya.top/docs/screen-capture/internals): preferences, pipeline and dependencies
- [Command line](https://apps.remya.top/docs/screen-capture/cli): subcommands and flags
- [Benchmark](https://apps.remya.top/docs/screen-capture/benchmark): overlay startup, memory and CPU

## 📜 License

This project is released under the [PolyForm Noncommercial License 1.0.0](LICENSE). Third-party notices are included in `assets/licenses/`.
