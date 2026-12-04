<p align="center">
  <img src="../assets/icons/app_icon-full.svg" width="128" alt="Remy'a Screen Capture icon">
</p>

<h1 align="center">Remy'a Screen Capture</h1>

<h3 align="center">适用于 Arch Linux Hyprland 的截图、录屏与颜色选取工具</h3>

<p align="center">
  <img src="https://img.shields.io/badge/Platform-Arch%20Linux%20%7C%20Hyprland-1793D1?logo=archlinux" alt="Platform">
  <img src="https://img.shields.io/badge/Flutter-3.47.9-02569B?logo=flutter" alt="Flutter">
  <img src="https://img.shields.io/badge/Rust-2024-dea584?logo=rust" alt="Rust">
  <img src="https://img.shields.io/badge/License-PolyForm%20Noncommercial-blue" alt="License">
</p>

<p align="center">
  <a href="../README.md">English</a> ·
  <strong>简体中文</strong> ·
  <a href="README.zh-TW.md">繁體中文</a> ·
  <a href="README.ru.md">Русский</a> ·
  <a href="README.de.md">Deutsch</a> ·
  <a href="README.es.md">Español</a> ·
  <a href="README.ja.md">日本語</a>
</p>

以 **Material Design 3 Expressive** 打造的现代优雅界面，兼顾**键盘优先**的高效交互与**丰富的内置编辑能力**——从采集到后期处理一气呵成。

- **键盘优先体验**：完备的快捷键支持，打造高效工作流。
- **MD3E 优雅设计**：遵循 Material Design 3 Expressive 规范，具备细腻流畅的动效与清晰克制的视觉层次，原生融入 Hyprland 桌面美学。
- **丰富内置编辑**：完整覆盖截图批注、视频剪辑与取色器面板功能。

> [!WARNING]
> 本软件目前处于 **Beta** 阶段，可能存在错误与不稳定性，部分功能与行为仍在持续完善中。

## 🚀 安装

### Arch Linux（AUR）

```bash
paru -S remya-screen-capture || yay -S remya-screen-capture
```

### NixOS (x86_64)

在 NixOS flake 中添加以下输入，将 `inputs.remya-screen-capture.nixosModules.default` 加入主机的模块列表，然后重新构建系统。该模块包含 Remya Core `0.3.0`。

```nix
inputs.remya-screen-capture.url = "tarball+https://github.com/remyhuang03/remya-screen-capture/releases/download/v0.4.0/remya-screen-capture-0.4.0-nix-x86_64.tar.gz";
```

### Arch Linux（从归档手动安装）

手动安装时，请先安装 Remya Core `0.3.0`，再从 [GitHub Releases](https://github.com/remyhuang03/remya-screen-capture/releases) 下载 x86_64 归档和 `SHA256SUMS`。

```bash
sha256sum -c SHA256SUMS
tar --zstd -xf remya_screen_capture-0.4.0-linux-x86_64.tar.zst
cd remya_screen_capture-0.4.0-linux-x86_64
python tool/install.py
```

### Hyprland 快捷键配置

将快捷键绑定添加到 Hyprland 配置中（若 `~/.local/bin` 不在会话的 `PATH` 中，请填写可执行文件的绝对路径），以下为配置示例：

```lua
-- 屏幕截图
hl.bind("SUPER + SHIFT + S", hl.dsp.exec_cmd("remya_screen_capture"))

-- 截取鼠标指针所在的整个屏幕并显示结果栏
hl.bind("Print", hl.dsp.exec_cmd("remya_screen_capture screen"))

-- 屏幕录制
hl.bind("SUPER + R", hl.dsp.exec_cmd("remya_screen_capture record"))

-- 取色器
hl.bind("SUPER + SHIFT + C", hl.dsp.exec_cmd("remya_screen_capture color"))

-- 文字识别
hl.bind("SUPER + SHIFT + T", hl.dsp.exec_cmd("remya_screen_capture text"))
```

## ✨ 功能一览

### 屏幕截图

| 复制或编辑 | 扫描二维码 |
| :---: | :---: |
| ![复制或编辑](../showcase/region-copy-edit.png) | ![扫描二维码](../showcase/region-scan-qr.png) |

<p align="center">
  <img src="../showcase/demo-screenshot-editor.png" alt="屏幕截图与标注编辑器" width="100%">
</p>

<p align="center">
  <img src="../showcase/demo-screenshot-tools.png" alt="标注编辑工具栏" width="100%">
</p>

- **全场景捕获**：支持窗口截图、自定义区域截图以及自动垂直滚动长截图（基于 `zwlr_virtual_pointer_v1` 协议自动滚动并拼接）。
- **精细化选区**：支持鼠标拖拽与键盘像素级微调。
- **捕获模式**：顶部栏可在区域、窗口、文字和二维码之间切换（Tab 与 Shift+Tab 循环切换）。在区域模式中拖出选区后，按 Ctrl+C 复制或按 Enter 在编辑器中打开。在文字和二维码模式中，拖出选区或点击窗口即可立即提取文字或扫描二维码；二维码结果会复制解码后的文本，并提供打开链接的选项。拖动时按住 Shift 可先调整选区。
- **文字识别**：离线提取任意区域中的文字，支持约 50 种语言，可按行、段落或代码（保留缩进）排版。模型在首次使用时下载，可在设置窗口中管理。运行 `remya_screen_capture text` 可直接开始识别。
- **内置编辑器**：提供丰富的绘图与标注工具，并可用吸管（I）从图像中取色。

### 屏幕录制

<p align="center">
  <img src="../showcase/demo-video-editor.png" alt="屏幕录制与视频编辑器" width="100%">
</p>

- **录制中实时标注**：支持录屏过程中使用画笔与激光笔工具。
- **内置视频剪辑与多格式导出**：支持逐帧步进预览与精确区间裁剪；支持导出为 MP4、WebM、GIF 或 MKV。MP4、WebM 和 MKV 可混合输出系统音频与麦克风音轨。

### 取色器

<p align="center">
  <img src="../showcase/demo-color-picker.png" alt="取色器与结果面板" width="540">
</p>

- **专业色彩分析与编辑**：实时展示多种颜色格式、对比度与色阶，支持 HSL 色彩微调与历史记录回溯。

## ⌨️ 开发指南

### 技术栈与架构

- **Flutter**：通过 FVM 锁定，采用 Material Design 3 Expressive（`material_ui`）。
- **Rust**：`2024` edition，通过根目录 `rust-toolchain.toml` 以 Cargo workspace 管理。
- **FFI**：`flutter_rust_bridge`，Linux 构建会打包 Rust 截图库。
- **录屏与视频**：使用系统 GPU Screen Recorder 采集画面，libmpv 进行预览，FFmpeg 负责导出。
- 共享主题以及录屏、取色和文字识别偏好通过 Remya Core 的 `remya_client` 与 `remya_ui` 提供。运行 `remya_screen_capture --settings` 打开设置窗口。
- **目录结构**：
  - `lib/main.dart` 与 `lib/app.dart`：应用启动与主题配置。
  - `lib/features/`：截图 UI、图像编辑器及可复用采集控件。
  - `lib/src/rust/capture/`：Wayland 采集命令、PNG 处理、二维码解码与自动滚动捕获（使用 `wayland-client`、`wayland-protocols-wlr` 和 `rqrr`）。Rust 依赖许可请参见其中的第三方声明。
  - `lib/src/rust/ocr/`：基于 `rten` 与 PP-OCRv6 的离线文字识别。模型采用 Apache-2.0 许可，不随应用打包，首次使用时下载。
  - `linux/`：Linux GTK 运行器与桌面打包配置。
  - `assets/icons/`：应用图标。
  - `tool/install.py`：XDG 安装辅助脚本。

### 构建环境准备

- 安装有 Flutter SDK `3.47.9` 的 FVM
- 通过 `rustup` 管理的 Rust 工具链
- Flutter Linux 构建依赖
- 在 Arch Linux 上安装运行与原生构建依赖：

```bash
sudo pacman -S grim wl-clipboard gtk-layer-shell wayland wayland-protocols fontconfig
# 录屏与视频编辑依赖
sudo pacman -S gpu-screen-recorder ffmpeg mpv libepoxy
```

- 此版本需要同级的 `../remya-core` 仓库检出 `v0.3.0`，以提供 `packages/remya_client` 和 `packages/remya_ui`。

```bash
fvm install
fvm flutter pub get
```

修改 Rust 桥接 API 后，请使用 `flutter_rust_bridge_codegen` 2.13.0 重新生成绑定，并运行 `fvm dart format lib/src/rust_bridge`。

### 验证与本地安装

```bash
# Dart 格式化、静态分析与测试
fvm dart format --output=none --set-exit-if-changed lib test
fvm flutter analyze
fvm flutter test

# Rust 格式化、Lint 与测试
cargo fmt --all -- --check
cargo clippy --workspace --all-targets -- -D warnings
cargo test --workspace

# Linux 应用调试构建
fvm flutter build linux --debug

# 发布构建并安装到本地 XDG 目录
fvm flutter build linux --release
python3 tool/install.py
```

## 📜 许可证

本项目基于 [PolyForm Noncommercial License 1.0.0](../LICENSE) 开源。
