<p align="center">
  <img src="../assets/icons/app_icon-full.svg" width="128" alt="Remy'a Screen Capture icon">
</p>

<h1 align="center">Remy'a Screen Capture</h1>

<h3 align="center">面向 Hyprland 的截圖、文字辨識、螢幕錄製與取色工具</h3>

<p align="center">
  <img src="https://img.shields.io/badge/Platform-Linux%20%7C%20Hyprland-1793D1?style=flat-square&logo=linux&logoColor=white" alt="平台：Linux | Hyprland">
  <img src="https://img.shields.io/badge/Flutter-3.50.2-02569B?logo=flutter" alt="Flutter">
  <img src="https://img.shields.io/badge/Rust-2024-dea584?logo=rust" alt="Rust">
  <img src="https://img.shields.io/badge/License-PolyForm%20Noncommercial-blue" alt="授權">
</p>

<p align="center">
  <a href="../README.md">English</a> ·
  <a href="README.zh-CN.md">简体中文</a> ·
  <strong>繁體中文</strong> ·
  <a href="README.ru.md">Русский</a> ·
  <a href="README.de.md">Deutsch</a> ·
  <a href="README.es.md">Español</a> ·
  <a href="README.ja.md">日本語</a>
</p>

面向 Linux 上 Hyprland 的鍵盤優先螢幕擷取套件，將區域、視窗、捲動與目前螢幕直截，同離線文字辨識、QR code 解碼、螢幕錄製和取色組合在一起。基於 **Flutter**、**Material Design 3 Expressive** 與 **Rust**，把擷取到編輯連成快速、連貫的工作流程。

> [!WARNING]
> 本軟體目前處於 **Beta** 階段，可能存在錯誤或不穩定。功能、行為、命令列選項與設定介面仍在完善中，可能發生變化。

## 🚀 安裝

### 1a. 透過 AUR 安裝（Arch Linux）

選擇 `remya-screen-capture` 從原始碼建置，或選擇 `remya-screen-capture-bin` 安裝預先編譯的套件。兩者都會自動安裝相容版本的 Remya Core。

```bash
# paru
paru -S remya-screen-capture

# 或 yay
yay -S remya-screen-capture
```

### 1b. 透過 flake 安裝 NixOS（x86_64）

將發行版 flake 加入 NixOS flake 輸入。該模組包含 Remya Core `0.5.0`。

```nix
inputs.remya-screen-capture.url = "tarball+https://github.com/remya-apps/remya-screen-capture/releases/download/v0.6.0/remya-screen-capture-0.6.0-nix-x86_64.tar.gz";
```

將 `inputs.remya-screen-capture.nixosModules.default` 加入系統的 `modules` 清單並重新建置。

### 1c. 從發行封存手動安裝 Arch Linux（x86_64）

請先安裝 [Remya Core 0.5.0](https://github.com/remya-apps/remya-core/releases/tag/v0.5.0) 或更新版本。從 [Releases](https://github.com/remya-apps/remya-screen-capture/releases/tag/v0.6.0) 下載 Linux x86_64 發行封存和 `SHA256SUMS`，驗證總和檢查碼，然後執行 `tool/install.py`。

升級前請結束正在進行的錄製並關閉 Screen Capture。如果快速啟動正在執行，請用 `systemctl --user stop top.remya.screen_capture.gui.service` 停止它。安裝程式會在使用中的圖形工作階段重新啟動該服務。

```bash
# 驗證檔案總和檢查碼
sha256sum -c SHA256SUMS --ignore-missing

# 解壓並安裝
tar --zstd -xf remya_screen_capture-0.6.0-linux-x86_64.tar.zst
cd remya_screen_capture-0.6.0-linux-x86_64
python tool/install.py
```

### 2. Hyprland 設定

將快捷鍵加入 Hyprland 設定（若 `~/.local/bin` 不在工作階段的 `PATH` 中，請使用執行檔的絕對路徑）：

```lua
-- 截圖（區域選取浮層）
hl.bind("SUPER + SHIFT + S", hl.dsp.exec_cmd("remya_screen_capture"))

-- 截取指標所在螢幕並顯示結果列
hl.bind("Print", hl.dsp.exec_cmd("remya_screen_capture screen"))

-- 螢幕錄製
hl.bind("SUPER + R", hl.dsp.exec_cmd("remya_screen_capture record"))

-- 取色器
hl.bind("SUPER + SHIFT + C", hl.dsp.exec_cmd("remya_screen_capture color"))

-- 螢幕標尺
hl.bind("SUPER + SHIFT + M", hl.dsp.exec_cmd("remya_screen_capture ruler"))

-- 文字辨識
hl.bind("SUPER + SHIFT + T", hl.dsp.exec_cmd("remya_screen_capture text"))

-- 掃描 QR code
hl.bind("SUPER + SHIFT + Q", hl.dsp.exec_cmd("remya_screen_capture qr"))
```

## ✨ 功能

<p align="center">
  <img src="../showcase/images/image-editor.svg" alt="Remy'a Screen Capture 標註編輯器" width="100%">
</p>

- **全場景擷取**：區域選取、視窗擷取、目前螢幕直截，以及基於 `zwlr_virtual_pointer_v1` 拼接的自動垂直捲動擷取。
- **內建標註編輯器**：畫筆、螢光筆、馬賽克模糊、聚光、圓角矩形、箭頭、步驟計數、帶即時字型預覽的文字、按比例裁切、復原/重做，以及編輯器內滴管。
- **離線文字辨識與 QR code 解碼**：本機 PP-OCRv6 擷取最多 50 種語言的文字，並即時解碼 QR code、提供連結操作。
- **螢幕錄製與影片編輯器**：GPU 加速錄製，支援錄製中的螢幕標註、逐幀精確修剪和多格式匯出。
- **取色與分析**：像素放大鏡、多種色彩格式、WCAG 對比檢查、明度色階、HSL 調整，以及持久的取樣歷史。
- **螢幕標尺**：依邊緣偵測距離與面積，單位為邏輯像素或實體像素。
- **共享的 Remya 設計**：Material Design 3 Expressive 介面與 Remya Core 的主題、字型和偏好保持同步。

### 擷取模式

<table>
  <tr>
    <td width="45%" align="center"><img src="../showcase/images/capture-modes.svg" alt="擷取浮層模式列" width="100%"></td>
    <td>
      <ul>
        <li><strong>區域</strong>：自由或鎖定比例的區域選取，支援鍵盤像素級微調、複製到剪貼簿、標註編輯器，以及自動捲動擷取</li>
        <li><strong>視窗</strong>：即時辨識 Hyprland 視窗，並跨顯示器一步完成擷取</li>
        <li><strong>文字</strong>：直接選取區域或視窗，進行離線 OCR 擷取</li>
        <li><strong>QR code</strong>：直接對區域或視窗掃描 QR code，自動複製到剪貼簿並辨識網頁連結</li>
      </ul>
    </td>
  </tr>
</table>

<table>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/capture-region.svg" alt="區域選取浮層" width="100%">
    </td>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/capture-qr.svg" alt="QR code 擷取模式" width="100%">
    </td>
  </tr>
  <tr>
    <td align="center"><sub><b>區域選取</b>：複製、標註，或在鍵盤提示下開始垂直捲動擷取</sub></td>
    <td align="center"><sub><b>QR code 模式</b>：直接從任意區域或視窗解碼 QR code</sub></td>
  </tr>
</table>

### 文字辨識

<p align="center">
  <img src="../showcase/images/text-review.svg" alt="擷取文字的校對面板" width="100%">
</p>

- **離線 PP-OCRv6 引擎**：在本機 `rten` 上執行，可選擇 Fast、Balanced 與 Accurate 三檔 Apache-2.0 模型，並按需下載。
- **結構化版面**：在**行**、**段落**和**程式碼**版面之間切換，保留縮排，並還原程式碼符號與 ASCII 標點。
- **並排校對**：在可編輯文字旁顯示偵測到的行框，可快速跳到低信賴度字元，並一步切換模型。

### 螢幕錄製與影片編輯

<table>
  <tr>
    <td width="45%" align="center"><img src="../showcase/images/recording-hud.svg" alt="錄製中的 HUD 工具列" width="100%"></td>
    <td>
      <ul>
        <li><strong>工作階段控制</strong>：即時計時、暫停/繼續與停止</li>
        <li><strong>即時標註</strong>：錄製期間使用會淡出的雷射筆和手繪標記，並可調整顏色與粗細</li>
        <li><strong>音訊與游標</strong>：錄製前選擇麥克風輸入，並分別控制系統音訊、麥克風音訊和游標可見性</li>
      </ul>
    </td>
  </tr>
</table>

<p align="center">
  <img src="../showcase/images/video-editor.svg" alt="內建影片編輯器" width="100%">
</p>

- **逐幀精確修剪**：底片條時間軸預覽、逐幀步進，以及可調的播放與匯出速度。
- **多格式匯出**：匯出為 **MP4**（H.264 / AAC）、**WebM**（VP9 / Opus）、**GIF** 或 **MKV**，並可縮放解析度與幀率。
- **雙音軌**：在 MP4、WebM 和 MKV 匯出中獨立開關並混合已錄製的系統音訊與麥克風音軌。

### 取色器

<p align="center">
  <img src="../showcase/images/color-picker.svg" alt="取色結果面板" width="540">
</p>

- **多格式輸出**：在 HEX、RGB、HSL、OKLCH 以及其他已設定格式之間即時轉換，大小寫可設定。
- **對比與色階**：對照亮色與暗色表面即時計算 WCAG 對比，提供明度色階條、內嵌 HSL 調整和持久的顏色歷史。

### 螢幕標尺

<p align="center">
  <img src="../showcase/images/screen-ruler.svg" alt="螢幕標尺顯示一塊 372 × 118 的橫向區域，以及一塊已儲存的 128 × 128 二維碼方塊，單位為邏輯像素" width="820">
</p>

標尺會偵測指標周圍最近的邊緣，並把選取區域吸附到附近的邊緣。測量結果可以留在螢幕上對照，也可以複製到剪貼簿。在有縮放的顯示器上，標尺可在邏輯像素和實體像素之間切換。

### 設定

<p align="center">
  <img src="../showcase/images/settings.svg" alt="Remy'a Screen Capture 設定視窗" width="100%">
</p>

涵蓋截圖檔名模式、錄製預設值、取色格式與歷史、離線文字辨識模型與版面偏好、背景預熱啟動，以及共享的 Remya Material 主題。所有偏好由 Remya Core 儲存，並立即生效。

## ⚡ 效能

**v0.6.0**：快速啟動時，區域選區浮層在 966 ms 內開啟，並在閒置時駐留 101 MiB、占用單核 CPU 的 0.0%；依需求開啟則為 1352 ms（10 次開啟的中位數，共 3 台顯示器，Intel Core Ultra 7 255H）。

## ⌨️ 開發

### 技術堆疊與架構

- **Flutter**：透過 FVM 固定為 `3.50.2`，搭配 Material Design 3 Expressive（`material_ui`）。
- **Rust**：`2024` edition，由根目錄 `rust-toolchain.toml` 管理的 Cargo workspace。
- **FFI**：`capture` 與 `ocr` crate 透過 `flutter_rust_bridge` 2.13.0 橋接。
- **Wayland**：原生 GTK / `gtk-layer-shell` 多視窗執行器，用於每部顯示器浮層、浮動 HUD，以及無裝飾的編輯器和設定視窗。
- **錄製與影片**：系統 GPU Screen Recorder 負責擷取，`libmpv`（`media_kit`）負責預覽，FFmpeg 負責縮圖與匯出。
- **Core 整合**：經工作階段 D-Bus（`top.remya.Core1`），透過 `remya_client` 與 `remya_ui` 連接 `remya-core`，共享主題 token、字型和應用程式偏好。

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

- **目錄結構**：
  - `lib/main.dart` 與 `lib/app.dart`：子命令分派、常駐啟動，以及根主題組合。
  - `lib/features/`：依功能劃分的 Flutter UI、狀態與控制器（`screenshot`、`image_editor`、`text_recognition`、`recording`、`video_editor`、`color_picker`、`ruler`、`settings`、`capture_controls`）。
  - `lib/src/rust/`：Rust crate（`capture`、`ocr`、`core`）。
  - `linux/`：原生 GTK / Wayland 執行器與桌面封裝（`remya-screen-capture.json`、`.desktop`）。
  - `showcase/`：README 配圖產生器，見 [showcase/README.md](../showcase/README.md)。
  - `tool/install.py`：XDG 安裝輔助指令碼。

### 環境準備

- 安裝 [`.fvmrc`](../.fvmrc) 中固定的 Flutter SDK 的 FVM
- 由 `rustup` 管理的 Rust 工具鏈（`2024` edition）
- 開發時需要同層的 `../remya-core` 檢出，版本為 `v0.5.0`，以提供 `packages/remya_client` 與 `packages/remya_ui`（已編譯的發行套件不需要同層原始碼檢出）
- 執行時需要已安裝並啟用的 **Remya Core**
- Arch Linux 執行時與原生建置依賴：

| 依賴 | 用途 |
|:---------- |:------- |
| `grim`、`wl-clipboard` | Wayland 螢幕擷取備援與剪貼簿整合 |
| `gtk-layer-shell`、`wayland`、`wayland-protocols` | layer-shell 浮層與 Wayland 原生執行器 |
| `fontconfig` | 為編輯器字型選擇器探索系統字型 |
| `gpu-screen-recorder` | 硬體加速螢幕錄製 |
| `ffmpeg`、`mpv`、`libepoxy` | 影片預覽、時間軸縮圖與多格式匯出 |

```bash
fvm install
fvm flutter pub get
```

修改 Rust bridge API 後，使用 `flutter_rust_bridge_codegen` 2.13.0 重新產生繫結：執行 `flutter_rust_bridge_codegen generate --config-file flutter_rust_bridge.yaml`，然後執行 `cargo fmt --all` 與 `fvm dart format lib/src/rust_bridge`。

### 驗證與本機安裝

```bash
# Dart 格式化、靜態分析與測試
fvm dart format --output=none --set-exit-if-changed lib test
fvm flutter analyze
fvm flutter test

# Rust 格式化、lint 與測試
cargo fmt --all -- --check
cargo clippy --workspace --all-targets -- -D warnings
cargo test --workspace

# Linux 偵錯建置
fvm flutter build linux --debug

# 發行建置並安裝到本機 XDG 目錄
fvm flutter build linux --release
python tool/install.py
```

## 📜 授權

本專案根據 [PolyForm Noncommercial License 1.0.0](../LICENSE) 發布。第三方聲明收錄於 `assets/licenses/`。
