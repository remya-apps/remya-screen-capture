<p align="center">
  <img src="../assets/icons/app_icon-full.svg" width="128" alt="Remy'a Screen Capture icon">
</p>

<h1 align="center">Remy'a Screen Capture</h1>

<h3 align="center">面向 Hyprland 的截图、录制、文字识别、取色与像素测量</h3>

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

Remy'a Screen Capture 可以截取区域、窗口、滚动页面，或指针所在的屏幕。其键盘快捷键贯穿捕获浮层、标注编辑器和文字校对面板。它还可以录制并修剪视频、解码二维码、采样颜色，并在屏幕上测量距离。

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

将发布版 flake 加入 NixOS flake 输入。该模块包含 Remya Core `0.7.0`。

```nix
inputs.remya-screen-capture.url = "tarball+https://github.com/remya-apps/remya-screen-capture/releases/download/v0.8.0/remya-screen-capture-0.8.0-nix-x86_64.tar.gz";
```

将 `inputs.remya-screen-capture.nixosModules.default` 加入系统的 `modules` 列表并重新构建。

### 1c. 从发布归档手动安装 Arch Linux（x86_64）

请先安装 [Remya Core 0.7.0](https://github.com/remya-apps/remya-core/releases/tag/v0.7.0) 或更高版本。从 [Releases](https://github.com/remya-apps/remya-screen-capture/releases/tag/v0.8.0) 下载 Linux x86_64 发布归档和 `SHA256SUMS`，验证校验和，然后运行 `tool/install.py`。

升级前请结束正在进行的录制并关闭 Screen Capture。如果快速启动正在运行，请用 `systemctl --user stop top.remya.screen_capture.gui.service` 停止它。安装程序会在活动的图形会话中重新启动该服务。

```bash
# 验证文件校验和
sha256sum -c SHA256SUMS --ignore-missing

# 解压并安装
tar --zstd -xf remya_screen_capture-0.8.0-linux-x86_64.tar.zst
cd remya_screen_capture-0.8.0-linux-x86_64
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
  <img src="../showcase/images/image-editor.svg" alt="Remy'a Screen Capture 标注编辑器" width="1280">
</p>

- **全场景捕获**：区域选择、窗口捕获、当前屏幕直截，以及基于 `zwlr_virtual_pointer_v1` 拼接的自动或手动垂直滚动捕获。
- **内置标注编辑器**：画笔、荧光笔、马赛克模糊、聚光、圆角矩形、箭头、步骤计数、带实时字体预览的文字、按比例裁剪、撤销/重做，以及编辑器内吸管。
- **离线文字识别与二维码解码**：本地 PP-OCRv6 提取最多 50 种语言的文字，并即时解码二维码、提供链接操作。
- **屏幕录制与视频编辑器**：GPU 加速录制，支持录制中的屏幕标注、逐帧精确修剪和多格式导出。
- **取色与分析**：像素放大镜、多种颜色格式、WCAG 对比度检查、明度色阶、HSL 调节，以及持久的采样历史。
- **屏幕标尺**：按边缘检测距离和面积，单位为逻辑像素或物理像素。
- **共享的 Remya 设计**：Material Design 3 Expressive 界面与 Remya Core 的主题、字体和偏好保持同步。

### 捕获模式

<p align="center">
  <img src="../showcase/images/capture-modes.svg" alt="捕获浮层模式栏" width="605">
</p>

浮层可在区域、窗口、文字识别和二维码模式之间切换。窗口检测可跨显示器工作。

<p align="center">
  <img src="../showcase/images/capture-region.svg" alt="区域选择浮层" width="820">
</p>

**区域选择**支持固定宽高比、键盘逐像素微调和垂直滚动捕获。选区可直接复制到剪贴板或进入标注编辑器。

<p align="center">
  <img src="../showcase/images/capture-qr.svg" alt="二维码捕获模式" width="820">
</p>

**二维码扫描**会解码区域或窗口，将结果复制到剪贴板，并识别网页链接。

### 文字识别

<p align="center">
  <img src="../showcase/images/text-review.svg" alt="提取文字的校对面板" width="1080">
</p>

- **离线 PP-OCRv6 引擎**：在本地 `rten` 上运行，可选择 Fast、Balanced 与 Accurate 三档 Apache-2.0 模型，并按需下载。
- **结构化版式**：在**行**、**段落**和**代码**版式之间切换，保留缩进，并还原代码符号与 ASCII 标点。
- **并排校对**：在可编辑文字旁显示检测到的行框，可快速跳到低置信度字符，并一步切换模型。

### 屏幕录制与视频编辑

<p align="center">
  <img src="../showcase/images/recording-hud.svg" alt="录制中的 HUD 工具栏" width="496">
</p>

- **会话控制**：实时计时、暂停/继续与停止。
- **实时标注**：录制期间使用会淡出的激光笔和手绘标记，并可调节颜色与粗细。
- **音频与光标**：录制前选择麦克风输入，并分别控制是否包含系统音频、麦克风音频和光标。

<p align="center">
  <img src="../showcase/images/video-editor.svg" alt="内置视频编辑器" width="1280">
</p>

- **逐帧精确修剪**：胶片条时间线预览、逐帧步进，以及可调的播放与导出速度。
- **多格式导出**：导出为 **MP4**（H.264 / AAC）、**WebM**（VP9 / Opus）、**GIF** 或 **MKV**，并可缩放分辨率与帧率。
- **双音轨**：在 MP4、WebM 和 MKV 导出中独立开关并混合已录制的系统音频与麦克风音轨。

### 取色器

<p align="center">
  <img src="../showcase/images/color-picker.svg" alt="取色结果面板" width="640">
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
  <img src="../showcase/images/settings.svg" alt="Remy'a Screen Capture 设置窗口" width="1280">
</p>

设置窗口涵盖截图文件名、录制默认值、颜色格式与历史、OCR 模型与文字版式，以及启动行为。

Screen Capture 支持 20 种界面语言。它通过 Remya Core 与 Bar 和 Launcher 共享语言和 Material 主题。界面默认跟随系统语言。

## ⚡ 性能

**v0.8.0**：快速启动时，区域选区浮层在 201 ms 内打开，并在空闲时驻留 74 MiB、占用单核 CPU 的 0.1%；按需打开则为 371 ms（10 次打开的中位数，共 3 台显示器，Intel Core Ultra 7 255H）。

## ⌨️ 开发

技术栈、环境与检查写在文档里：

- [开发](https://apps.remya.top/zh-CN/docs/screen-capture/development): 技术栈、仓库结构、桥接再生与检查
- [配置与内部机制](https://apps.remya.top/zh-CN/docs/screen-capture/internals): 偏好、管线与依赖
- [命令行](https://apps.remya.top/zh-CN/docs/screen-capture/cli): 子命令与参数
- [性能测试](https://apps.remya.top/zh-CN/docs/screen-capture/benchmark): 覆盖层启动、内存与 CPU

## 📜 许可证

本项目根据 [PolyForm Noncommercial License 1.0.0](../LICENSE) 发布。第三方声明收录于 `assets/licenses/`。
