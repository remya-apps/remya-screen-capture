<p align="center">
  <img src="../assets/icons/app_icon-full.svg" width="128" alt="Remy'a Screen Capture icon">
</p>

<h1 align="center">Remy'a Screen Capture</h1>

<h3 align="center">面向 Hyprland 的截图、文字识别、屏幕录制与取色工具</h3>

<p align="center">
  <img src="https://img.shields.io/badge/Platform-Linux%20%7C%20Hyprland-1793D1?style=flat-square&logo=linux&logoColor=white" alt="平台：Linux | Hyprland">
  <img src="https://img.shields.io/badge/Flutter-3.50.2-02569B?logo=flutter" alt="Flutter">
  <img src="https://img.shields.io/badge/Rust-2024-dea584?logo=rust" alt="Rust">
  <img src="https://img.shields.io/badge/License-PolyForm%20Noncommercial-blue" alt="许可证">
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

面向 Linux 上 Hyprland 的键盘优先屏幕采集套件，将区域、窗口、滚动与当前屏幕直截，同离线文字识别、二维码解码、屏幕录制和取色组合在一起。基于 **Flutter**、**Material Design 3 Expressive** 与 **Rust**，把采集到编辑连成快速、连贯的工作流。

> [!WARNING]
> 本软件目前处于 **Beta** 阶段，可能存在错误或不稳定。功能、行为、命令行选项与配置接口仍在完善中，可能发生变化。

## 🚀 安装

### 1a. 通过 AUR 安装（Arch Linux）

选择 `remya-screen-capture` 从源码构建，或选择 `remya-screen-capture-bin` 安装预编译包。两者都会自动安装兼容版本的 Remya Core。

```bash
# paru
paru -S remya-screen-capture

# 或 yay
yay -S remya-screen-capture
```

### 1b. 通过 flake 安装 NixOS（x86_64）

将发布版 flake 加入 NixOS flake 输入。该模块包含 Remya Core `0.5.0`。

```nix
inputs.remya-screen-capture.url = "tarball+https://github.com/remya-apps/remya-screen-capture/releases/download/v0.6.0/remya-screen-capture-0.6.0-nix-x86_64.tar.gz";
```

将 `inputs.remya-screen-capture.nixosModules.default` 加入系统的 `modules` 列表并重新构建。

### 1c. 从发布归档手动安装 Arch Linux（x86_64）

请先安装 [Remya Core 0.5.0](https://github.com/remya-apps/remya-core/releases/tag/v0.5.0) 或更高版本。从 [Releases](https://github.com/remya-apps/remya-screen-capture/releases/tag/v0.6.0) 下载 Linux x86_64 发布归档和 `SHA256SUMS`，验证校验和，然后运行 `tool/install.py`。

升级前请结束正在进行的录制并关闭 Screen Capture。如果快速启动正在运行，请用 `systemctl --user stop top.remya.screen_capture.gui.service` 停止它。安装程序会在活动的图形会话中重新启动该服务。

```bash
# 验证文件校验和
sha256sum -c SHA256SUMS --ignore-missing

# 解压并安装
tar --zstd -xf remya_screen_capture-0.6.0-linux-x86_64.tar.zst
cd remya_screen_capture-0.6.0-linux-x86_64
python tool/install.py
```

### 2. Hyprland 配置

将快捷键加入 Hyprland 配置（若 `~/.local/bin` 不在会话的 `PATH` 中，请使用可执行文件的绝对路径）：

```lua
-- 截图（区域选区浮层）
hl.bind("SUPER + SHIFT + S", hl.dsp.exec_cmd("remya_screen_capture"))

-- 截取指针所在屏幕并显示结果栏
hl.bind("Print", hl.dsp.exec_cmd("remya_screen_capture screen"))

-- 屏幕录制
hl.bind("SUPER + R", hl.dsp.exec_cmd("remya_screen_capture record"))

-- 取色器
hl.bind("SUPER + SHIFT + C", hl.dsp.exec_cmd("remya_screen_capture color"))

-- 屏幕标尺
hl.bind("SUPER + SHIFT + M", hl.dsp.exec_cmd("remya_screen_capture ruler"))

-- 文字识别
hl.bind("SUPER + SHIFT + T", hl.dsp.exec_cmd("remya_screen_capture text"))

-- 扫描二维码
hl.bind("SUPER + SHIFT + Q", hl.dsp.exec_cmd("remya_screen_capture qr"))
```

## ✨ 功能

<p align="center">
  <img src="../showcase/images/image-editor.svg" alt="Remy'a Screen Capture 标注编辑器" width="100%">
</p>

- **全场景捕获**：区域选择、窗口捕获、当前屏幕直截，以及基于 `zwlr_virtual_pointer_v1` 拼接的自动垂直滚动捕获。
- **内置标注编辑器**：画笔、荧光笔、马赛克模糊、聚光、圆角矩形、箭头、步骤计数、带实时字体预览的文字、按比例裁剪、撤销/重做，以及编辑器内吸管。
- **离线文字识别与二维码解码**：本地 PP-OCRv6 提取最多 50 种语言的文字，并即时解码二维码、提供链接操作。
- **屏幕录制与视频编辑器**：GPU 加速录制，支持录制中的屏幕标注、逐帧精确修剪和多格式导出。
- **取色与分析**：像素放大镜、多种颜色格式、WCAG 对比度检查、明度色阶、HSL 调节，以及持久的采样历史。
- **屏幕标尺**：按边缘检测距离和面积，单位为逻辑像素或物理像素。
- **共享的 Remya 设计**：Material Design 3 Expressive 界面与 Remya Core 的主题、字体和偏好保持同步。

### 捕获模式

<table>
  <tr>
    <td width="45%" align="center"><img src="../showcase/images/capture-modes.svg" alt="捕获浮层模式栏" width="100%"></td>
    <td>
      <ul>
        <li><strong>区域</strong>：自由或锁定比例的区域选择，支持键盘像素级微调、复制到剪贴板、标注编辑器，以及自动滚动捕获</li>
        <li><strong>窗口</strong>：即时识别 Hyprland 窗口，并跨显示器一步完成捕获</li>
        <li><strong>文字</strong>：直接选择区域或窗口，进行离线 OCR 提取</li>
        <li><strong>二维码</strong>：直接对区域或窗口扫描二维码，自动复制到剪贴板并识别网页链接</li>
      </ul>
    </td>
  </tr>
</table>

<table>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/capture-region.svg" alt="区域选择浮层" width="100%">
    </td>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/capture-qr.svg" alt="二维码捕获模式" width="100%">
    </td>
  </tr>
  <tr>
    <td align="center"><sub><b>区域选择</b>：复制、标注，或在键盘提示下开始垂直滚动捕获</sub></td>
    <td align="center"><sub><b>二维码模式</b>：直接从任意区域或窗口解码二维码</sub></td>
  </tr>
</table>

### 文字识别

<p align="center">
  <img src="../showcase/images/text-review.svg" alt="提取文字的校对面板" width="100%">
</p>

- **离线 PP-OCRv6 引擎**：在本地 `rten` 上运行，可选择 Fast、Balanced 与 Accurate 三档 Apache-2.0 模型，并按需下载。
- **结构化版式**：在**行**、**段落**和**代码**版式之间切换，保留缩进，并还原代码符号与 ASCII 标点。
- **并排校对**：在可编辑文字旁显示检测到的行框，可快速跳到低置信度字符，并一步切换模型。

### 屏幕录制与视频编辑

<table>
  <tr>
    <td width="45%" align="center"><img src="../showcase/images/recording-hud.svg" alt="录制中的 HUD 工具栏" width="100%"></td>
    <td>
      <ul>
        <li><strong>会话控制</strong>：实时计时、暂停/继续与停止</li>
        <li><strong>实时标注</strong>：录制期间使用会淡出的激光笔和手绘标记，并可调节颜色与粗细</li>
        <li><strong>音频与光标</strong>：录制前选择麦克风输入，并分别控制是否包含系统音频、麦克风音频和光标</li>
      </ul>
    </td>
  </tr>
</table>

<p align="center">
  <img src="../showcase/images/video-editor.svg" alt="内置视频编辑器" width="100%">
</p>

- **逐帧精确修剪**：胶片条时间线预览、逐帧步进，以及可调的播放与导出速度。
- **多格式导出**：导出为 **MP4**（H.264 / AAC）、**WebM**（VP9 / Opus）、**GIF** 或 **MKV**，并可缩放分辨率与帧率。
- **双音轨**：在 MP4、WebM 和 MKV 导出中独立开关并混合已录制的系统音频与麦克风音轨。

### 取色器

<p align="center">
  <img src="../showcase/images/color-picker.svg" alt="取色结果面板" width="540">
</p>

- **多格式输出**：在 HEX、RGB、HSL、OKLCH 以及其他已配置格式之间实时转换，大小写可配置。
- **对比度与色阶**：对照亮色与暗色表面实时计算 WCAG 对比度，提供明度色阶条、内联 HSL 调节和持久的颜色历史。

### 屏幕标尺

<p align="center">
  <img src="../showcase/images/screen-ruler.svg" alt="屏幕标尺显示一块 372 × 118 的横向区域，以及一块已保存的 128 × 128 二维码方块，单位为逻辑像素" width="820">
</p>

标尺会检测指针周围最近的边缘，并把选定区域吸附到附近的边缘。测量结果可以留在屏幕上对照，也可以复制到剪贴板。在缩放的显示器上，标尺可在逻辑像素和物理像素之间切换。

### 设置

<p align="center">
  <img src="../showcase/images/settings.svg" alt="Remy'a Screen Capture 设置窗口" width="100%">
</p>

涵盖截图文件名模式、录制默认值、取色格式与历史、离线文字识别模型与版式偏好、后台预热启动，以及共享的 Remya Material 主题。所有偏好由 Remya Core 存储，并立即生效。

## ⚡ 性能

**v0.6.0**：快速启动时，区域选区浮层在 966 ms 内打开，并在空闲时驻留 101 MiB、占用单核 CPU 的 0.0%；按需打开则为 1352 ms（10 次打开的中位数，共 3 台显示器，Intel Core Ultra 7 255H）。

## ⌨️ 开发

### 技术栈与架构

- **Flutter**：通过 FVM 固定为 `3.50.2`，配合 Material Design 3 Expressive（`material_ui`）。
- **Rust**：`2024` edition，由根目录 `rust-toolchain.toml` 管理的 Cargo workspace。
- **FFI**：`capture` 与 `ocr` crate 通过 `flutter_rust_bridge` 2.13.0 桥接。
- **Wayland**：原生 GTK / `gtk-layer-shell` 多窗口运行器，用于每显示器浮层、浮动 HUD，以及无装饰的编辑器和设置窗口。
- **录制与视频**：系统 GPU Screen Recorder 负责捕获，`libmpv`（`media_kit`）负责预览，FFmpeg 负责缩略图与导出。
- **Core 集成**：经会话 D-Bus（`top.remya.Core1`），通过 `remya_client` 与 `remya_ui` 连接 `remya-core`，共享主题令牌、字体和应用偏好。

```
┌────────────────────────────────────────────────────────┐
│                   Flutter UI Layer                     │
│  - Capture overlays, editors, OCR review, color & HUD  │
└───────────────────────────▲────────────────────────────┘
                            │ flutter_rust_bridge
┌───────────────────────────▼────────────────────────────┐
│                    Rust Workspace                      │
│  - capture: Wayland capture, PNG, QR, scroll stitching │
│  - ocr: Offline PP-OCRv6 text detection & recognition  │
└───────────────────────────▲────────────────────────────┘
                            │ D-Bus (top.remya.Core1)
┌───────────────────────────▼────────────────────────────┐
│                   Remya Core (remyad)                  │
│  - Shared theme tokens, fonts & app preferences        │
└────────────────────────────────────────────────────────┘
```

- **目录结构**：
  - `lib/main.dart` 与 `lib/app.dart`：子命令分发、常驻启动，以及根主题组合。
  - `lib/features/`：按功能划分的 Flutter UI、状态与控制器（`screenshot`、`image_editor`、`text_recognition`、`recording`、`video_editor`、`color_picker`、`ruler`、`settings`、`capture_controls`）。
  - `lib/src/rust/`：Rust crate（`capture`、`ocr`、`core`）。
  - `linux/`：原生 GTK / Wayland 运行器与桌面打包（`remya-screen-capture.json`、`.desktop`）。
  - `showcase/`：README 配图生成器，见 [showcase/README.md](../showcase/README.md)。
  - `tool/install.py`：XDG 安装辅助脚本。

### 环境准备

- 安装 [`.fvmrc`](../.fvmrc) 中固定的 Flutter SDK 的 FVM
- 由 `rustup` 管理的 Rust 工具链（`2024` edition）
- 开发时需要同级的 `../remya-core` 检出，版本为 `v0.5.0`，以提供 `packages/remya_client` 与 `packages/remya_ui`（已编译的发布包不需要同级源码检出）
- 运行时需要已安装并启用的 **Remya Core**
- Arch Linux 运行时与原生构建依赖：

| 依赖 | 用途 |
|:---------- |:------- |
| `grim`、`wl-clipboard` | Wayland 屏幕捕获回退与剪贴板集成 |
| `gtk-layer-shell`、`wayland`、`wayland-protocols` | layer-shell 浮层与 Wayland 原生运行器 |
| `fontconfig` | 为编辑器字体选择器发现系统字体 |
| `gpu-screen-recorder` | 硬件加速屏幕录制 |
| `ffmpeg`、`mpv`、`libepoxy` | 视频预览、时间线缩略图与多格式导出 |

```bash
fvm install
fvm flutter pub get
```

修改 Rust bridge API 后，使用 `flutter_rust_bridge_codegen` 2.13.0 重新生成绑定：运行 `flutter_rust_bridge_codegen generate --config-file flutter_rust_bridge.yaml`，然后执行 `cargo fmt --all` 与 `fvm dart format lib/src/rust_bridge`。

### 验证与本地安装

```bash
# Dart 格式化、静态分析与测试
fvm dart format --output=none --set-exit-if-changed lib test
fvm flutter analyze
fvm flutter test

# Rust 格式化、lint 与测试
cargo fmt --all -- --check
cargo clippy --workspace --all-targets -- -D warnings
cargo test --workspace

# Linux 调试构建
fvm flutter build linux --debug

# 发布构建并安装到本地 XDG 目录
fvm flutter build linux --release
python tool/install.py
```

## 📜 许可证

本项目根据 [PolyForm Noncommercial License 1.0.0](../LICENSE) 发布。第三方声明收录于 `assets/licenses/`。
