<p align="center">
  <img src="../assets/icons/app_icon-full.svg" width="128" alt="Remy'a Screen Capture icon">
</p>

<h1 align="center">Remy'a Screen Capture</h1>

<h3 align="center">Hyprland 向けのスクリーンショット、文字認識、画面録画、カラーピッカー</h3>

<p align="center">
  <img src="https://img.shields.io/badge/Platform-Linux%20%7C%20Hyprland-1793D1?style=flat-square&logo=linux&logoColor=white" alt="プラットフォーム: Linux | Hyprland">
  <img src="https://img.shields.io/badge/Flutter-3.50.2-02569B?logo=flutter" alt="Flutter">
  <img src="https://img.shields.io/badge/Rust-2024-dea584?logo=rust" alt="Rust">
  <img src="https://img.shields.io/badge/License-PolyForm%20Noncommercial-blue" alt="ライセンス">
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

Linux 上の Hyprland 向けに、キーボード中心で使う画面キャプチャ一式です。領域、ウィンドウ、スクロール、現在の画面の直接撮影に、オフライン文字認識、QR デコード、画面録画、カラーピッカーを組み合わせています。**Flutter**、**Material Design 3 Expressive**、**Rust** で構築し、キャプチャから編集までを速くまとまった流れにしています。

> [!WARNING]
> このソフトウェアは現在 **Beta** であり、不具合や不安定な動作を含むことがあります。機能、挙動、CLI オプション、設定インターフェースは引き続き調整中で、変更されることがあります。

## 🚀 インストール

### 1a. AUR から Arch Linux にインストール

ソースからビルドするなら `remya-screen-capture`、ビルド済みパッケージなら `remya-screen-capture-bin` を選びます。どちらも互換性のある Remya Core を自動でインストールします。

```bash
# paru
paru -S remya-screen-capture

# または yay
yay -S remya-screen-capture
```

### 1b. flake から NixOS x86_64 にインストール

リリースの flake を NixOS flake の inputs に追加します。このモジュールには Remya Core `0.5.0` が含まれます。

```nix
inputs.remya-screen-capture.url = "tarball+https://github.com/remya-apps/remya-screen-capture/releases/download/v0.6.0/remya-screen-capture-0.6.0-nix-x86_64.tar.gz";
```

`inputs.remya-screen-capture.nixosModules.default` をシステムの `modules` リストに加え、再ビルドします。

### 1c. リリースアーカイブから Arch Linux を手動インストール（x86_64）

先に [Remya Core 0.5.0](https://github.com/remya-apps/remya-core/releases/tag/v0.5.0) 以降をインストールします。[Releases](https://github.com/remya-apps/remya-screen-capture/releases/tag/v0.6.0) から Linux x86_64 のリリースアーカイブと `SHA256SUMS` をダウンロードし、チェックサムを確認してから `tool/install.py` を実行します。

アップグレードする前に、進行中の録画を終えて Screen Capture を閉じてください。高速起動が動いている場合は `systemctl --user stop top.remya.screen_capture.gui.service` で停止します。インストーラーは、有効なグラフィカルセッションでサービスを再び起動します。

```bash
# ファイルのチェックサムを確認
sha256sum -c SHA256SUMS --ignore-missing

# 展開してインストール
tar --zstd -xf remya_screen_capture-0.6.0-linux-x86_64.tar.zst
cd remya_screen_capture-0.6.0-linux-x86_64
python tool/install.py
```

### 2. Hyprland の設定

Hyprland の設定にキーバインドを追加します（`~/.local/bin` がセッションの `PATH` に無い場合は、実行ファイルの絶対パスを使います）。

```lua
-- スクリーンショット（領域オーバーレイ）
hl.bind("SUPER + SHIFT + S", hl.dsp.exec_cmd("remya_screen_capture"))

-- ポインタ下の画面を撮り、結果バーを表示
hl.bind("Print", hl.dsp.exec_cmd("remya_screen_capture screen"))

-- 画面録画
hl.bind("SUPER + R", hl.dsp.exec_cmd("remya_screen_capture record"))

-- カラーピッカー
hl.bind("SUPER + SHIFT + C", hl.dsp.exec_cmd("remya_screen_capture color"))

-- 画面定規
hl.bind("SUPER + SHIFT + M", hl.dsp.exec_cmd("remya_screen_capture ruler"))

-- 文字認識
hl.bind("SUPER + SHIFT + T", hl.dsp.exec_cmd("remya_screen_capture text"))

-- QR コードをスキャン
hl.bind("SUPER + SHIFT + Q", hl.dsp.exec_cmd("remya_screen_capture qr"))
```

## ✨ 機能

<p align="center">
  <img src="../showcase/images/image-editor.svg" alt="Remy'a Screen Capture の注釈エディタ" width="100%">
</p>

- **場面を選ばないキャプチャ**: 領域選択、ウィンドウキャプチャ、現在の画面の直接撮影、および `zwlr_virtual_pointer_v1` による結合を使った自動または手動の縦スクロールキャプチャ。
- **内蔵の注釈エディタ**: ペン、蛍光ペン、モザイクぼかし、スポットライト、角丸の矩形、矢印、ステップカウンタ、ライブのフォントプレビュー付きテキスト、縦横比を保つ切り抜き、元に戻す/やり直す、エディタ内のスポイト。
- **オフライン文字認識と QR デコード**: ローカルの PP-OCRv6 で最大 50 言語のテキストを抽出し、QR コードを即座にデコードしてリンク操作を出します。
- **画面録画と動画エディタ**: GPU 加速の録画、録画中の画面注釈、フレーム単位のトリミング、複数形式への書き出し。
- **カラーピッカーと分析**: ピクセル拡大鏡、複数の色形式、WCAG コントラスト検査、明度のシェード、HSL 調整、残るサンプリング履歴。
- **画面定規**: エッジを検出して距離と面積を測り、論理ピクセルと物理ピクセルを切り替えます。
- **共通の Remya デザイン**: Remya Core のテーマ、フォント、設定と同期する Material Design 3 Expressive の UI。

### キャプチャモード

<table>
  <tr>
    <td width="45%" align="center"><img src="../showcase/images/capture-modes.svg" alt="キャプチャオーバーレイのモードバー" width="100%"></td>
    <td>
      <ul>
        <li><strong>領域</strong>: 自由または比率固定の領域選択。キーボードによるピクセル単位の微調整、クリップボードへのコピー、注釈エディタ、自動または手動のスクロールキャプチャ</li>
        <li><strong>ウィンドウ</strong>: Hyprland のウィンドウを即座に検出し、複数モニタにわたってワンステップでキャプチャ</li>
        <li><strong>テキスト</strong>: 領域またはウィンドウを直接選んで、オフライン OCR で抽出</li>
        <li><strong>QR コード</strong>: 領域またはウィンドウを直接スキャンし、クリップボードへ自動コピーしてウェブリンクを検出</li>
      </ul>
    </td>
  </tr>
</table>

<table>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/capture-region.svg" alt="領域選択オーバーレイ" width="100%">
    </td>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/capture-qr.svg" alt="QR コードのキャプチャモード" width="100%">
    </td>
  </tr>
  <tr>
    <td align="center"><sub><b>領域選択</b>: コピー、注釈、またはキーボードのヒントから縦スクロールキャプチャを開始</sub></td>
    <td align="center"><sub><b>QR コードモード</b>: 任意の領域またはウィンドウから QR コードを直接デコード</sub></td>
  </tr>
</table>

### 文字認識

<p align="center">
  <img src="../showcase/images/text-review.svg" alt="抽出テキストの確認パネル" width="100%">
</p>

- **オフライン PP-OCRv6 エンジン**: ローカルの `rten` 上で動作します。Apache-2.0 の Fast、Balanced、Accurate モデルを選び、必要になったときにダウンロードします。
- **構造化されたレイアウト**: **行**、**段落**、**コード** のレイアウトを切り替え、インデントを保ち、コード記号と ASCII 句読点を復元します。
- **並べて確認**: 検出した行枠を編集可能なテキストの横に表示し、信頼度の低い文字へ素早く移動でき、モデルもワンステップで切り替えられます。

### 画面録画と動画エディタ

<table>
  <tr>
    <td width="45%" align="center"><img src="../showcase/images/recording-hud.svg" alt="録画中の HUD ツールバー" width="100%"></td>
    <td>
      <ul>
        <li><strong>セッション操作</strong>: 経過時間のライブ表示、一時停止/再開、停止</li>
        <li><strong>ライブ注釈</strong>: 録画中にフェードするレーザーポインタと自由線のマーカー。色と太さを調整できます</li>
        <li><strong>音声とカーソル</strong>：録画前にマイク入力を選び、システム音声、マイク音声、カーソル表示を別々に制御します</li>
      </ul>
    </td>
  </tr>
</table>

<p align="center">
  <img src="../showcase/images/video-editor.svg" alt="内蔵の動画エディタ" width="100%">
</p>

- **フレーム単位のトリミング**: フィルムストリップのタイムラインプレビュー、1 フレームずつの移動、再生と書き出し速度の調整。
- **複数形式への書き出し**: **MP4**（H.264 / AAC）、**WebM**（VP9 / Opus）、**GIF**、**MKV**。解像度とフレームレートもスケールできます。
- **2 系統の音声**: MP4、WebM、MKV の書き出しで、録音済みのシステム音声とマイクを個別にオンオフし、ミックスします。

### カラーピッカー

<p align="center">
  <img src="../showcase/images/color-picker.svg" alt="カラーピッカーの結果パネル" width="540">
</p>

- **複数形式の出力**: HEX、RGB、HSL、OKLCH とその他の設定済み形式をリアルタイムに変換し、大文字と小文字も設定できます。
- **コントラストとシェード**: 明るい面と暗い面に対する WCAG コントラスト比、明度のシェード帯、その場での HSL 調整、残る色の履歴。

### 画面定規

<p align="center">
  <img src="../showcase/images/screen-ruler.svg" alt="論理ピクセルで 372 × 118 の横長領域と、保存した 128 × 128 の QR タイルを示す画面定規" width="820">
</p>

定規はポインタ周辺で最も近いエッジを検出し、選択した範囲を近くのエッジにスナップします。計測は比較用に画面へ残すことも、クリップボードへコピーすることもできます。拡大縮小されたディスプレイでは、論理ピクセルと物理ピクセルを切り替えます。

### 設定

<p align="center">
  <img src="../showcase/images/settings.svg" alt="Remy'a Screen Capture の設定ウィンドウ" width="100%">
</p>

スクリーンショットのファイル名パターン、録画の初期値、カラーピッカーの形式と履歴、オフライン文字認識のモデルとレイアウト、バックグラウンドの事前起動、共有の Remya Material テーマを扱います。設定はすべて Remya Core が保存し、すぐに反映されます。

## ⚡ パフォーマンス

**v0.6.0**: 高速起動では領域オーバーレイが 966 ms で開き、アイドル時は 101 MiB を常駐させ CPU 1 コアの 0.0% を使います。必要時の起動では 1352 ms です（ディスプレイ 3 台での 10 回オープンの中央値、Intel Core Ultra 7 255H）。

目的、方法、今回の結果: [ベンチマーク](https://apps.remya.top/ja/docs/screen-capture/benchmark).

## ⌨️ 開発

技術構成、準備、確認手順はドキュメントにあります。

- [開発](https://apps.remya.top/ja/docs/screen-capture/development): 技術構成、リポジトリ構成、ブリッジ再生成、確認
- [構成と内部](https://apps.remya.top/ja/docs/screen-capture/internals): 設定、処理経路、依存関係
- [コマンドライン](https://apps.remya.top/ja/docs/screen-capture/cli): サブコマンドとフラグ
- [ベンチマーク](https://apps.remya.top/ja/docs/screen-capture/benchmark): v0.6.0 のオーバーレイ起動、メモリ、CPU

## 📜 ライセンス

このプロジェクトは [PolyForm Noncommercial License 1.0.0](../LICENSE) の下で公開しています。サードパーティの表記は `assets/licenses/` に含まれます。
