<p align="center">
  <img src="assets/icons/app_icon-full.svg" width="128" alt="Remy'a Screen Capture icon">
</p>

<h1 align="center">Remy'a Screen Capture</h1>

<h3 align="center">Screenshot, text recognition, screen recording, and color picker tool for Hyprland</h3>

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

A keyboard-centric screen capture suite for Hyprland on Linux, combining region, window, scrolling, and direct-screen screenshots with offline text recognition, QR decoding, screen recording, and color picking. Built with **Flutter**, **Material Design 3 Expressive**, and **Rust** for a fast, cohesive capture-to-edit workflow.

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

Add the release flake to your NixOS flake inputs. The module includes Remya Core `0.5.0`.

```nix
inputs.remya-screen-capture.url = "tarball+https://github.com/remya-apps/remya-screen-capture/releases/download/v0.6.0/remya-screen-capture-0.6.0-nix-x86_64.tar.gz";
```

Add `inputs.remya-screen-capture.nixosModules.default` to your system’s `modules` list and rebuild.

### 1c. Manual Arch Linux installation from the release archive (x86_64)

First install [Remya Core 0.5.0](https://github.com/remya-apps/remya-core/releases/tag/v0.5.0) or later. Download the Linux x86_64 release archive and `SHA256SUMS` from [Releases](https://github.com/remya-apps/remya-screen-capture/releases/tag/v0.6.0), verify the checksum, and run `tool/install.py`.

Before upgrading, finish any recording and close Screen Capture. If Fast startup is running, stop it with `systemctl --user stop top.remya.screen_capture.gui.service`. The installer starts the service again in an active graphical session.

```bash
# Verify file checksum
sha256sum -c SHA256SUMS --ignore-missing

# Extract and install
tar --zstd -xf remya_screen_capture-0.6.0-linux-x86_64.tar.zst
cd remya_screen_capture-0.6.0-linux-x86_64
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
  <img src="showcase/images/image-editor.svg" alt="Remy'a Screen Capture annotation editor" width="100%">
</p>

- **Full-scenario capture**: Region selection, window capture, direct current-screen screenshots, and automatic or manual vertical scrolling capture powered by `zwlr_virtual_pointer_v1` stitching.
- **Built-in annotation editor**: Pen, highlighter, mosaic blur, spotlights, rounded rectangles, arrows, step counters, text with live font preview, aspect-ratio crop, undo/redo, and an in-editor eyedropper.
- **Offline text recognition and QR decoding**: Local PP-OCRv6 text extraction in up to 50 languages and instant QR code decoding with link actions.
- **Screen recording and video editor**: GPU-accelerated recording with live on-screen annotations, frame-accurate trimming, and multi-format export.
- **Color picker and analysis**: Pixel magnifier loupe, multiple color formats, WCAG contrast checks, lightness shades, HSL adjustments, and persistent sampling history.
- **Screen ruler**: Edge-detecting distances and areas in logical or physical pixels.
- **Shared Remya design**: Material Design 3 Expressive UI synced with Remya Core's theme, fonts, and preferences.

### Capture Modes

<table>
  <tr>
    <td width="45%" align="center"><img src="showcase/images/capture-modes.svg" alt="Capture overlay mode bar" width="100%"></td>
    <td>
      <ul>
        <li><strong>Region</strong>: Freehand or ratio-locked area selection with pixel-level keyboard nudging, clipboard copy, annotation editor, and automatic or manual scrolling capture</li>
        <li><strong>Window</strong>: Instant Hyprland window detection and one-step capture across monitors</li>
        <li><strong>Text</strong>: Direct region or window selection for offline OCR extraction</li>
        <li><strong>QR code</strong>: Direct region or window QR scanning with automatic clipboard copy and web link detection</li>
      </ul>
    </td>
  </tr>
</table>

<table>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="showcase/images/capture-region.svg" alt="Region selection overlay" width="100%">
    </td>
    <td width="50%" align="center" valign="top">
      <img src="showcase/images/capture-qr.svg" alt="QR code capture mode" width="100%">
    </td>
  </tr>
  <tr>
    <td align="center"><sub><b>Region selection</b>: Copy, annotate, or start vertical scrolling capture with keyboard hints</sub></td>
    <td align="center"><sub><b>QR code mode</b>: Decode QR codes directly from any region or window</sub></td>
  </tr>
</table>

### Text Recognition

<p align="center">
  <img src="showcase/images/text-review.svg" alt="Extracted text review panel" width="100%">
</p>

- **Offline PP-OCRv6 engine**: Runs locally on `rten` with selectable Fast, Balanced, and Accurate Apache-2.0 models downloaded on demand.
- **Structured layouts**: Switches between **Lines**, **Paragraph**, and **Code** layouts, preserving indentation and restoring code symbols and ASCII punctuation.
- **Side-by-side review**: Displays detected line boxes alongside editable text, with quick jumps to low-confidence characters and one-step model switching.

### Screen Recording & Video Editor

<table>
  <tr>
    <td width="45%" align="center"><img src="showcase/images/recording-hud.svg" alt="Live recording HUD toolbar" width="100%"></td>
    <td>
      <ul>
        <li><strong>Session controls</strong>: Live elapsed timer, pause/resume, and stop</li>
        <li><strong>Live annotations</strong>: Fading laser pointer and freehand marker strokes with color and width controls during recording</li>
        <li><strong>Audio and cursor</strong>: Microphone input selection before recording, with separate controls for system audio, microphone audio, and cursor visibility</li>
      </ul>
    </td>
  </tr>
</table>

<p align="center">
  <img src="showcase/images/video-editor.svg" alt="Built-in video editor" width="100%">
</p>

- **Frame-accurate trimming**: Filmstrip timeline preview, frame-by-frame stepping, and adjustable playback and export speed.
- **Multi-format export**: Exports to **MP4** (H.264 / AAC), **WebM** (VP9 / Opus), **GIF**, or **MKV** with resolution and frame-rate scaling.
- **Dual-track audio**: Independently toggles and mixes recorded system audio and microphone tracks on MP4, WebM, and MKV exports.

### Color Picker

<p align="center">
  <img src="showcase/images/color-picker.svg" alt="Color picker result panel" width="540">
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
  <img src="showcase/images/settings.svg" alt="Remy'a Screen Capture settings window" width="100%">
</p>

Covers screenshot filename patterns, recording defaults, color picker formats and history, offline text recognition models and layout preferences, background prewarm startup, and the shared Remya Material theme. All preferences are stored by Remya Core and apply immediately.

## ⚡ Performance

**v0.6.0**: The region overlay opens in 966 ms with fast startup, which keeps 101 MiB resident at 0.0% of one CPU core while idle, or in 1352 ms on demand (median of 10 opens across 3 displays, Intel Core Ultra 7 255H).

Purpose, method and this result: [Benchmark](https://apps.remya.top/docs/screen-capture/benchmark).

## ⌨️ Development

Stack, setup and checks are in the documentation:

- [Development](https://apps.remya.top/docs/screen-capture/development): stack, repository layout, bridge regeneration and checks
- [Configuration and internals](https://apps.remya.top/docs/screen-capture/internals): preferences, pipeline and dependencies
- [Command line](https://apps.remya.top/docs/screen-capture/cli): subcommands and flags
- [Benchmark](https://apps.remya.top/docs/screen-capture/benchmark): overlay startup, memory and CPU for v0.6.0

## 📜 License

This project is released under the [PolyForm Noncommercial License 1.0.0](LICENSE). Third-party notices are included in `assets/licenses/`.
