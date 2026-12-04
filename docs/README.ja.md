<p align="center">
  <img src="../assets/icons/app_icon-full.svg" width="128" alt="Remy'a Screen Capture icon">
</p>

<h1 align="center">Remy'a Screen Capture</h1>

<h3 align="center">Arch Linux Hyprland 向けのスクリーンショット・録画・カラーピッカーツール</h3>

<p align="center">
  <img src="https://img.shields.io/badge/Platform-Arch%20Linux%20%7C%20Hyprland-1793D1?logo=archlinux" alt="Platform">
  <img src="https://img.shields.io/badge/Flutter-3.47.9-02569B?logo=flutter" alt="Flutter">
  <img src="https://img.shields.io/badge/Rust-2024-dea584?logo=rust" alt="Rust">
  <img src="https://img.shields.io/badge/License-PolyForm%20Noncommercial-blue" alt="License">
</p>

<p align="center">
  <a href="../README.md">English</a> ·
  <a href="README.zh-CN.md">简体中文</a> ·
  <a href="README.zh-TW.md">繁體中文</a> ·
  <a href="README.ru.md">Русский</a> ·
  <a href="README.de.md">Deutsch</a> ·
  <a href="README.es.md">Español</a> ·
  <strong>日本語</strong>
</p>

**Material Design 3 Expressive** で構築されたモダンで洗練された UI に、**キーボード中心（Keyboard-centric）**の高速な操作性と**豊富な内蔵編集機能**を融合し、キャプチャから仕上げまでをシームレスにつなぎます。

- **キーボード中心の操作性**：充実したショートカットにより、効率的なワークフローを実現します。
- **洗練された MD3E デザイン**：Material Design 3 Expressive に準拠した滑らかなアニメーションと明快な視覚階層が、Hyprland デスクトップに自然に溶け込みます。
- **豊富な内蔵編集機能**：スクリーンショットの注釈、動画のトリミング、高機能なカラーピッカーパネルを備えています。

> [!WARNING]
> 本ソフトウェアは現在 **Beta** 段階にあり、不具合や不安定な挙動が含まれる可能性があります。機能や仕様は継続的に改善中です。

## 🚀 インストール

### Arch Linux（AUR）

```bash
paru -S remya-screen-capture || yay -S remya-screen-capture
```

### NixOS (x86_64)

NixOS の flake に以下の入力を追加し、ホストのモジュール一覧に `inputs.remya-screen-capture.nixosModules.default` を追加してから、システムを再構築してください。このモジュールには Remya Core `0.3.0` が含まれます。

```nix
inputs.remya-screen-capture.url = "tarball+https://github.com/remyhuang03/remya-screen-capture/releases/download/v0.4.0/remya-screen-capture-0.4.0-nix-x86_64.tar.gz";
```

### Arch Linux（アーカイブから手動インストール）

手動でインストールする場合は、先に Remya Core `0.3.0` をインストールし、[GitHub Releases](https://github.com/remyhuang03/remya-screen-capture/releases) から x86_64 アーカイブと `SHA256SUMS` をダウンロードしてください。

```bash
sha256sum -c SHA256SUMS
tar --zstd -xf remya_screen_capture-0.4.0-linux-x86_64.tar.zst
cd remya_screen_capture-0.4.0-linux-x86_64
python tool/install.py
```

### Hyprland ショートカット設定

以下のキーバインドを Hyprland 設定に追加してください（`~/.local/bin` がセッションの `PATH` に含まれない場合は、実行ファイルの絶対パスを指定してください）：

```lua
-- スクリーンショット
hl.bind("SUPER + SHIFT + S", hl.dsp.exec_cmd("remya_screen_capture"))

-- ポインターがある画面全体を撮影し、結果バーを表示
hl.bind("Print", hl.dsp.exec_cmd("remya_screen_capture screen"))

-- 画面録画
hl.bind("SUPER + R", hl.dsp.exec_cmd("remya_screen_capture record"))

-- カラーピッカー
hl.bind("SUPER + SHIFT + C", hl.dsp.exec_cmd("remya_screen_capture color"))

-- 文字認識
hl.bind("SUPER + SHIFT + T", hl.dsp.exec_cmd("remya_screen_capture text"))
```

## ✨ 機能一覧

### スクリーンショット

| コピーまたは編集 | QRコードを読み取る |
| :---: | :---: |
| ![コピーまたは編集](../showcase/region-copy-edit.png) | ![QRコードを読み取る](../showcase/region-scan-qr.png) |

<p align="center">
  <img src="../showcase/demo-screenshot-editor.png" alt="スクリーンショットと注釈エディタ" width="100%">
</p>

<p align="center">
  <img src="../showcase/demo-screenshot-tools.png" alt="注釈編集ツールバー" width="100%">
</p>

- **あらゆる撮影シーンに対応**：ウィンドウ撮影、カスタム領域選択、および `zwlr_virtual_pointer_v1` プロトコルによる自動縦スクロール撮影に対応。
- **精密な範囲選択**：マウスドラッグとキーボードによるピクセル単位の微調整が可能。
- **キャプチャモード**：上部バーで範囲・ウィンドウ・テキスト・QR コードを切り替えます（Tab / Shift+Tab で順に切り替え）。範囲モードでは範囲をドラッグし、Ctrl+C でコピー、Enter でエディターを開きます。テキストと QR コードのモードでは、ドラッグまたはウィンドウのクリックですぐに文字を抽出、または QR コードを読み取ります。QR コードの結果はデコードしたテキストをコピーし、リンクを開く操作を提示します。ドラッグ中に Shift を押すと、先に範囲を調整できます。
- **文字認識**：任意の範囲の文字をオフラインで抽出します。約 50 言語に対応し、行・段落・コード（インデントを保持）の形式で整形できます。モデルは初回使用時にダウンロードされ、設定ウィンドウで管理できます。`remya_screen_capture text` で直接起動できます。
- **内蔵エディタ**：豊富な描画・注釈ツールに加え、画像から色を取得できるスポイト（I）を搭載。

### 画面録画

<p align="center">
  <img src="../showcase/demo-video-editor.png" alt="画面録画と動画エディタ" width="100%">
</p>

- **録画中のリアルタイム注釈**：録画しながらマーカーやレーザーポインターで描画可能。
- **内蔵動画トリミング＆マルチフォーマット書き出し**：コマ送りプレビューと正確な区間トリミングに対応し、MP4 / WebM / GIF / MKV へ書き出せます。MP4、WebM、MKV ではシステム音声とマイク音声をミックスできます。

### カラーピッカー

<p align="center">
  <img src="../showcase/demo-color-picker.png" alt="カラーピッカーと結果パネル" width="540">
</p>

- **高度なカラー解析と編集**：複数のカラー形式・コントラスト・シェードをリアルタイム表示し、HSL 微調整や取得履歴の参照に対応。

## ⌨️ 開発ガイド

### 技術スタックとアーキテクチャ

- **Flutter**：FVM でバージョンを固定し、Material Design 3 Expressive（`material_ui`）を採用。
- **Rust**：`2024` エディション、ルートの `rust-toolchain.toml` とともに Cargo workspace として管理。
- **FFI**：`flutter_rust_bridge`。Linux ビルドには Rust 製スクリーンショットライブラリを同梱。
- **録画と動画**：キャプチャにシステムの GPU Screen Recorder、プレビューに libmpv、書き出しに FFmpeg を使用。
- 共有テーマ、録画・カラーピッカー・文字認識の設定に Remya Core の `remya_client` と `remya_ui` を使用します。`remya_screen_capture --settings` で設定ウィンドウを開きます。
- **構成**：
  - `lib/main.dart` / `lib/app.dart`: 起動処理とテーマ。
  - `lib/features/`: スクリーンショット UI、画像エディタ、再利用可能なキャプチャコントロール。
  - `lib/src/rust/capture/`: Wayland キャプチャコマンド、PNG 処理、QR コードのデコード、自動スクロールキャプチャ（`wayland-client`、`wayland-protocols-wlr`、`rqrr` を使用）。Rust 依存ライブラリのライセンスはサードパーティ表記を参照してください。
  - `lib/src/rust/ocr/`: `rten` と PP-OCRv6 によるオフライン文字認識。Apache-2.0 ライセンスのモデルは同梱せず、初回使用時にダウンロードします。
  - `linux/`: Linux GTK ランナーおよびデスクトップパッケージング。
  - `assets/icons/`: アプリアイコン。
  - `tool/install.py`: XDG インストール補助スクリプト。

### ビルド環境の準備

- Flutter SDK `3.47.9` が入った FVM
- `rustup` で管理された Rust ツールチェイン
- Flutter Linux ビルド依存パッケージ
- Arch Linux で実行およびネイティブビルド依存パッケージをインストール：

```bash
sudo pacman -S grim wl-clipboard gtk-layer-shell wayland wayland-protocols fontconfig
# 録画・動画編集用の依存パッケージ
sudo pacman -S gpu-screen-recorder ffmpeg mpv libepoxy
```

- `packages/remya_client` と `packages/remya_ui` を提供する隣接チェックアウト `../remya-core` の `v0.3.0`。

```bash
fvm install
fvm flutter pub get
```

Rust ブリッジ API を変更した後は、`flutter_rust_bridge_codegen` 2.13.0 でバインディングを再生成し、`fvm dart format lib/src/rust_bridge` を実行してください。

### 検証とローカルインストール

```bash
# Dart フォーマット、解析、テスト
fvm dart format --output=none --set-exit-if-changed lib test
fvm flutter analyze
fvm flutter test

# Rust フォーマット、リント、テスト
cargo fmt --all -- --check
cargo clippy --workspace --all-targets -- -D warnings
cargo test --workspace

# Linux デバッグビルド
fvm flutter build linux --debug

# リリースビルドとローカル XDG ディレクトリへのインストール
fvm flutter build linux --release
python3 tool/install.py
```

## 📜 ライセンス

本プロジェクトは [PolyForm Noncommercial License 1.0.0](../LICENSE) の下でライセンスされています。
