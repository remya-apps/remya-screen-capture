<p align="center">
  <img src="../assets/icons/app_icon-full.svg" width="128" alt="Remy'a Screen Capture icon">
</p>

<h1 align="center">Remy'a Screen Capture</h1>

<h3 align="center">Screenshot-, Texterkennungs-, Bildschirmaufnahme- und Farbwähler-Werkzeug für Hyprland</h3>

<p align="center">
  <img src="https://img.shields.io/badge/Platform-Linux%20%7C%20Hyprland-1793D1?style=flat-square&logo=linux&logoColor=white" alt="Plattform: Linux | Hyprland">
  <img src="https://img.shields.io/badge/Flutter-3.50.2-02569B?logo=flutter" alt="Flutter">
  <img src="https://img.shields.io/badge/Rust-2024-dea584?logo=rust" alt="Rust">
  <img src="https://img.shields.io/badge/License-PolyForm%20Noncommercial-blue" alt="Lizenz">
</p>

<p align="center">
  <a href="../README.md">English</a> ·
  <a href="README.zh-CN.md">简体中文</a> ·
  <a href="README.zh-TW.md">繁體中文</a> ·
  <a href="README.ru.md">Русский</a> ·
  <strong>Deutsch</strong> ·
  <a href="README.es.md">Español</a> ·
  <a href="README.ja.md">日本語</a>
</p>

Eine tastaturzentrierte Bildschirmaufnahme-Suite für Hyprland unter Linux. Sie verbindet Bereichs-, Fenster-, Scroll- und Direktaufnahmen des aktuellen Bildschirms mit Offline-Texterkennung, QR-Decodierung, Bildschirmaufnahme und Farbwahl. Entwickelt mit **Flutter**, **Material Design 3 Expressive** und **Rust** für einen schnellen, geschlossenen Ablauf von der Aufnahme bis zur Bearbeitung.

> [!WARNING]
> Diese Software befindet sich derzeit in der **Beta** und kann Fehler oder Instabilität enthalten. Funktionen, Verhalten, CLI-Optionen und Konfigurationsschnittstellen werden noch verfeinert und können sich ändern.

## 🚀 Installation

### 1a. Arch Linux über das AUR

Wählen Sie `remya-screen-capture`, um aus dem Quelltext zu bauen, oder `remya-screen-capture-bin` für das vorkompilierte Paket. Beide installieren automatisch eine passende Version von Remya Core.

```bash
# paru
paru -S remya-screen-capture

# oder yay
yay -S remya-screen-capture
```

### 1b. NixOS x86_64 über ein Flake

Fügen Sie das Release-Flake zu den Inputs Ihres NixOS-Flakes hinzu. Das Modul enthält Remya Core `0.5.0`.

```nix
inputs.remya-screen-capture.url = "tarball+https://github.com/remya-apps/remya-screen-capture/releases/download/v0.6.0/remya-screen-capture-0.6.0-nix-x86_64.tar.gz";
```

Fügen Sie `inputs.remya-screen-capture.nixosModules.default` zur `modules`-Liste des Systems hinzu und bauen Sie neu.

### 1c. Manuelle Arch-Linux-Installation aus dem Release-Archiv (x86_64)

Installieren Sie zuerst [Remya Core 0.5.0](https://github.com/remya-apps/remya-core/releases/tag/v0.5.0) oder neuer. Laden Sie das Linux-x86_64-Release-Archiv und `SHA256SUMS` von [Releases](https://github.com/remya-apps/remya-screen-capture/releases/tag/v0.6.0) herunter, prüfen Sie die Prüfsumme und führen Sie `tool/install.py` aus.

Schließen Sie vor dem Upgrade laufende Aufnahmen und Screen Capture. Wenn der schnelle Start läuft, beenden Sie ihn mit `systemctl --user stop top.remya.screen_capture.gui.service`. Das Installationsprogramm startet den Dienst in einer aktiven grafischen Sitzung erneut.

```bash
# Dateiprüfsumme prüfen
sha256sum -c SHA256SUMS --ignore-missing

# Entpacken und installieren
tar --zstd -xf remya_screen_capture-0.6.0-linux-x86_64.tar.zst
cd remya_screen_capture-0.6.0-linux-x86_64
python tool/install.py
```

### 2. Hyprland-Konfiguration

Fügen Sie Tastenkürzel zu Ihrer Hyprland-Konfiguration hinzu (verwenden Sie den absoluten Pfad der ausführbaren Datei, wenn `~/.local/bin` außerhalb des `PATH` der Sitzung liegt):

```lua
-- Screenshot (Bereichsüberlagerung)
hl.bind("SUPER + SHIFT + S", hl.dsp.exec_cmd("remya_screen_capture"))

-- Bildschirm unter dem Zeiger aufnehmen und die Ergebnisleiste anzeigen
hl.bind("Print", hl.dsp.exec_cmd("remya_screen_capture screen"))

-- Bildschirmaufnahme
hl.bind("SUPER + R", hl.dsp.exec_cmd("remya_screen_capture record"))

-- Farbwähler
hl.bind("SUPER + SHIFT + C", hl.dsp.exec_cmd("remya_screen_capture color"))

-- Bildschirmlineal
hl.bind("SUPER + SHIFT + M", hl.dsp.exec_cmd("remya_screen_capture ruler"))

-- Texterkennung
hl.bind("SUPER + SHIFT + T", hl.dsp.exec_cmd("remya_screen_capture text"))

-- QR-Code scannen
hl.bind("SUPER + SHIFT + Q", hl.dsp.exec_cmd("remya_screen_capture qr"))
```

## ✨ Funktionen

<p align="center">
  <img src="../showcase/images/image-editor.svg" alt="Anmerkungseditor von Remy'a Screen Capture" width="100%">
</p>

- **Aufnahme für alle Situationen**: Bereichsauswahl, Fensteraufnahme, direkter Screenshot des aktuellen Bildschirms und automatische vertikale Scroll-Aufnahme mit Zusammenfügen über `zwlr_virtual_pointer_v1`.
- **Eingebauter Anmerkungseditor**: Stift, Textmarker, Mosaikunschärfe, Spotlights, abgerundete Rechtecke, Pfeile, Schrittzähler, Text mit Live-Schriftvorschau, Zuschnitt mit Seitenverhältnis, Rückgängig/Wiederholen und eine Pipette im Editor.
- **Offline-Texterkennung und QR-Decodierung**: Lokale PP-OCRv6-Textextraktion in bis zu 50 Sprachen und sofortige QR-Decodierung mit Link-Aktionen.
- **Bildschirmaufnahme und Videoeditor**: GPU-beschleunigte Aufnahme mit Live-Anmerkungen auf dem Bildschirm, framegenauer Zuschnitt und Export in mehreren Formaten.
- **Farbwahl und Analyse**: Pixel-Lupe, mehrere Farbformate, WCAG-Kontrastprüfungen, Helligkeitsstufen, HSL-Anpassungen und ein dauerhafter Abtastverlauf.
- **Bildschirmlineal**: Entfernungen und Flächen anhand erkannter Kanten, in logischen oder physischen Pixeln.
- **Gemeinsames Remya-Design**: Oberfläche nach Material Design 3 Expressive, abgestimmt auf Thema, Schriften und Einstellungen von Remya Core.

### Aufnahmemodi

<table>
  <tr>
    <td width="45%" align="center"><img src="../showcase/images/capture-modes.svg" alt="Modusleiste der Aufnahmeüberlagerung" width="100%"></td>
    <td>
      <ul>
        <li><strong>Bereich</strong>: Freie oder verhältnisgesperrte Bereichsauswahl mit pixelgenauer Tastaturverschiebung, Kopieren in die Zwischenablage, Anmerkungseditor und automatischer Scroll-Aufnahme</li>
        <li><strong>Fenster</strong>: Sofortige Erkennung von Hyprland-Fenstern und Aufnahme in einem Schritt über mehrere Monitore</li>
        <li><strong>Text</strong>: Direkte Bereichs- oder Fensterauswahl für die Offline-OCR-Extraktion</li>
        <li><strong>QR-Code</strong>: Direktes Scannen eines Bereichs oder Fensters mit automatischem Kopieren in die Zwischenablage und Erkennen von Weblinks</li>
      </ul>
    </td>
  </tr>
</table>

<table>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/capture-region.svg" alt="Überlagerung der Bereichsauswahl" width="100%">
    </td>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/capture-qr.svg" alt="QR-Code-Aufnahmemodus" width="100%">
    </td>
  </tr>
  <tr>
    <td align="center"><sub><b>Bereichsauswahl</b>: Kopieren, annotieren oder die vertikale Scroll-Aufnahme mit Tastaturhinweisen starten</sub></td>
    <td align="center"><sub><b>QR-Code-Modus</b>: QR-Codes direkt aus einem beliebigen Bereich oder Fenster decodieren</sub></td>
  </tr>
</table>

### Texterkennung

<p align="center">
  <img src="../showcase/images/text-review.svg" alt="Prüfbereich für extrahierten Text" width="100%">
</p>

- **Offline-PP-OCRv6-Engine**: Läuft lokal auf `rten` mit den wählbaren Apache-2.0-Modellen Fast, Balanced und Accurate, die bei Bedarf heruntergeladen werden.
- **Strukturierte Layouts**: Wechselt zwischen den Layouts **Zeilen**, **Absatz** und **Code**, behält Einrückungen bei und stellt Codesymbole sowie ASCII-Satzzeichen wieder her.
- **Prüfung nebeneinander**: Zeigt erkannte Zeilenrahmen neben bearbeitbarem Text, springt schnell zu Zeichen mit geringer Konfidenz und wechselt das Modell in einem Schritt.

### Bildschirmaufnahme und Videoeditor

<table>
  <tr>
    <td width="45%" align="center"><img src="../showcase/images/recording-hud.svg" alt="HUD-Werkzeugleiste während der Aufnahme" width="100%"></td>
    <td>
      <ul>
        <li><strong>Sitzungssteuerung</strong>: Laufende Zeit, Pause/Fortsetzen und Stopp</li>
        <li><strong>Live-Anmerkungen</strong>: Ausblendender Laserpointer und Freihandmarkierungen mit Farb- und Breitensteuerung während der Aufnahme</li>
        <li><strong>Audio und Zeiger</strong>: Mikrofonauswahl vor der Aufnahme, mit getrennten Schaltern für Systemaudio, Mikrofon und Zeigersichtbarkeit</li>
      </ul>
    </td>
  </tr>
</table>

<p align="center">
  <img src="../showcase/images/video-editor.svg" alt="Eingebauter Videoeditor" width="100%">
</p>

- **Framegenauer Zuschnitt**: Filmstreifen-Vorschau der Zeitleiste, Einzelbildschritte und einstellbare Wiedergabe- und Exportgeschwindigkeit.
- **Export in mehreren Formaten**: Export nach **MP4** (H.264 / AAC), **WebM** (VP9 / Opus), **GIF** oder **MKV** mit Skalierung von Auflösung und Bildrate.
- **Zwei Audiospuren**: Schaltet aufgezeichnete Systemaudio- und Mikrofonspuren bei MP4-, WebM- und MKV-Exporten unabhängig ein und mischt sie.

### Farbwähler

<p align="center">
  <img src="../showcase/images/color-picker.svg" alt="Ergebnisfeld des Farbwählers" width="540">
</p>

- **Ausgabe in mehreren Formaten**: Echtzeitumrechnung zwischen HEX, RGB, HSL, OKLCH und weiteren konfigurierten Formaten, mit einstellbarer Groß- und Kleinschreibung.
- **Kontrast und Abstufungen**: Live-WCAG-Kontrastverhältnisse gegen helle und dunkle Flächen, Helligkeitsstreifen, direkte HSL-Anpassung und eine dauerhafte Farbhistorie.

### Bildschirmlineal

<p align="center">
  <img src="../showcase/images/screen-ruler.svg" alt="Bildschirmlineal mit einer Querfläche von 372 × 118 und einer gespeicherten QR-Kachel von 128 × 128 in logischen Pixeln" width="820">
</p>

Das Lineal erkennt die nächsten Kanten um den Zeiger und rastet ausgewählte Flächen an nahen Kanten ein. Messungen können zum Vergleich auf dem Bildschirm bleiben oder in die Zwischenablage kopiert werden. Auf skalierten Bildschirmen wechselt das Lineal zwischen logischen und physischen Pixeln.

### Einstellungen

<p align="center">
  <img src="../showcase/images/settings.svg" alt="Einstellungsfenster von Remy'a Screen Capture" width="100%">
</p>

Umfasst Dateinamensmuster für Bildschirmfotos, Aufnahmevorgaben, Formate und Verlauf des Farbwählers, Modelle und Layout-Einstellungen der Offline-Texterkennung, den vorgewärmten Start im Hintergrund und das gemeinsame Remya-Material-Thema. Alle Einstellungen speichert Remya Core, und sie gelten sofort.

## ⚡ Leistung

**v0.6.0**: Mit schnellem Start öffnet sich die Bereichsüberlagerung in 966 ms und bleibt im Leerlauf mit 101 MiB bei 0.0% eines CPU-Kerns resident, oder in 1352 ms auf Abruf (Median von 10 Öffnungen über 3 Bildschirme, Intel Core Ultra 7 255H).

## ⌨️ Entwicklung

### Technologiestack und Architektur

- **Flutter**: Über FVM auf `3.50.2` festgelegt, zusammen mit Material Design 3 Expressive (`material_ui`).
- **Rust**: Edition `2024`, als Cargo-Workspace mit der `rust-toolchain.toml` im Stammverzeichnis verwaltet.
- **FFI**: Die Crates `capture` und `ocr` sind über `flutter_rust_bridge` 2.13.0 angebunden.
- **Wayland**: Nativer Mehrfenster-Runner mit GTK / `gtk-layer-shell` für Überlagerungen je Monitor, schwebende HUDs sowie unverzierte Editor- und Einstellungsfenster.
- **Aufnahme und Video**: System-GPU Screen Recorder für die Aufnahme, `libmpv` (`media_kit`) für die Vorschau und FFmpeg für Vorschaubilder und Export.
- **Core-Anbindung**: Verbindet sich über den Sitzungs-D-Bus (`top.remya.Core1`) mit `remya-core`, über die Pakete `remya_client` und `remya_ui`, für gemeinsame Theme-Tokens, Schriften und App-Einstellungen.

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

- **Verzeichnisstruktur**:
  - `lib/main.dart` und `lib/app.dart`: Verteilung der Unterbefehle, residenter Start und Zusammensetzung des Wurzelthemas.
  - `lib/features/`: Feature-bezogene Flutter-Oberfläche, Zustand und Controller (`screenshot`, `image_editor`, `text_recognition`, `recording`, `video_editor`, `color_picker`, `ruler`, `settings`, `capture_controls`).
  - `lib/src/rust/`: Rust-Crates (`capture`, `ocr`, `core`).
  - `linux/`: Nativer GTK- / Wayland-Runner und Desktop-Paketierung (`remya-screen-capture.json`, `.desktop`).
  - `showcase/`: Generator der README-Bilder; siehe [showcase/README.md](../showcase/README.md).
  - `tool/install.py`: Hilfsskript für die XDG-Installation.

### Voraussetzungen und Einrichtung

- FVM mit dem in [`.fvmrc`](../.fvmrc) festgelegten Flutter-SDK
- Rust-Toolchain (Edition `2024`), verwaltet über `rustup`
- Während der Entwicklung ein benachbarter Checkout `../remya-core` auf `v0.5.0`, der `packages/remya_client` und `packages/remya_ui` bereitstellt (kompilierte Release-Bundles brauchen keinen benachbarten Quell-Checkout)
- **Remya Core** zur Laufzeit installiert und aktiviert
- Laufzeit- und native Build-Abhängigkeiten unter Arch Linux:

| Abhängigkeit | Zweck |
|:---------- |:------- |
| `grim`, `wl-clipboard` | Wayland-Fallback für Bildschirmaufnahmen und Zwischenablage |
| `gtk-layer-shell`, `wayland`, `wayland-protocols` | Layer-Shell-Überlagerungen und nativer Wayland-Runner |
| `fontconfig` | Systemschriftenerkennung für die Schriftauswahl im Editor |
| `gpu-screen-recorder` | Hardwarebeschleunigte Bildschirmaufnahme |
| `ffmpeg`, `mpv`, `libepoxy` | Videovorschau, Zeitleisten-Vorschaubilder und Export in mehreren Formaten |

```bash
fvm install
fvm flutter pub get
```

Nach Änderungen an der Rust-Bridge-API erzeugen Sie die Bindings mit `flutter_rust_bridge_codegen` 2.13.0 neu, indem Sie `flutter_rust_bridge_codegen generate --config-file flutter_rust_bridge.yaml` ausführen, und danach `cargo fmt --all` sowie `fvm dart format lib/src/rust_bridge`.

### Prüfung und lokale Installation

```bash
# Dart-Formatierung, statische Analyse und Tests
fvm dart format --output=none --set-exit-if-changed lib test
fvm flutter analyze
fvm flutter test

# Rust-Formatierung, Lints und Tests
cargo fmt --all -- --check
cargo clippy --workspace --all-targets -- -D warnings
cargo test --workspace

# Linux-Debug-Build
fvm flutter build linux --debug

# Release-Build und Installation in lokale XDG-Verzeichnisse
fvm flutter build linux --release
python tool/install.py
```

## 📜 Lizenz

Dieses Projekt wird unter der [PolyForm Noncommercial License 1.0.0](../LICENSE) veröffentlicht. Hinweise zu Drittanbietern liegen in `assets/licenses/`.
