<p align="center">
  <img src="../assets/icons/app_icon-full.svg" width="128" alt="Remy'a Screen Capture icon">
</p>

<h1 align="center">Remy'a Screen Capture</h1>

<h3 align="center">Инструмент снимков экрана, распознавания текста, записи экрана и пипетки для Hyprland</h3>

<p align="center">
  <img src="https://img.shields.io/badge/Platform-Linux%20%7C%20Hyprland-1793D1?style=flat-square&logo=linux&logoColor=white" alt="Платформа: Linux | Hyprland">
  <img src="https://img.shields.io/badge/Flutter-3.50.2-02569B?logo=flutter" alt="Flutter">
  <img src="https://img.shields.io/badge/Rust-2024-dea584?logo=rust" alt="Rust">
  <img src="https://img.shields.io/badge/License-PolyForm%20Noncommercial-blue" alt="Лицензия">
</p>

<p align="center">
  <a href="../README.md">English</a> ·
  <a href="README.zh-CN.md">简体中文</a> ·
  <a href="README.zh-TW.md">繁體中文</a> ·
  <strong>Русский</strong> ·
  <a href="README.de.md">Deutsch</a> ·
  <a href="README.es.md">Español</a> ·
  <a href="README.ja.md">日本語</a>
</p>

Клавиатурный набор захвата экрана для Hyprland в Linux. Он сочетает снимки области, окна, прокрутки и текущего экрана с офлайн-распознаванием текста, декодированием QR, записью экрана и выбором цвета. Собран на **Flutter**, **Material Design 3 Expressive** и **Rust**, чтобы путь от захвата до правки был быстрым и цельным.

> [!WARNING]
> Это программа на стадии **Beta**: в ней могут быть ошибки и нестабильность. Возможности, поведение, параметры CLI и интерфейсы конфигурации ещё дорабатываются и могут измениться.

## 🚀 Установка

### 1a. Arch Linux через AUR

Выберите `remya-screen-capture`, чтобы собрать из исходников, или `remya-screen-capture-bin` для готового пакета. Оба варианта автоматически устанавливают совместимую версию Remya Core.

```bash
# paru
paru -S remya-screen-capture

# или yay
yay -S remya-screen-capture
```

### 1b. NixOS x86_64 через flake

Добавьте flake выпуска во входы flake NixOS. Модуль включает Remya Core `0.5.0`.

```nix
inputs.remya-screen-capture.url = "tarball+https://github.com/remya-apps/remya-screen-capture/releases/download/v0.6.0/remya-screen-capture-0.6.0-nix-x86_64.tar.gz";
```

Добавьте `inputs.remya-screen-capture.nixosModules.default` в список `modules` системы и пересоберите её.

### 1c. Ручная установка Arch Linux из архива выпуска (x86_64)

Сначала установите [Remya Core 0.5.0](https://github.com/remya-apps/remya-core/releases/tag/v0.5.0) или новее. Скачайте архив выпуска Linux x86_64 и `SHA256SUMS` со страницы [Releases](https://github.com/remya-apps/remya-screen-capture/releases/tag/v0.6.0), проверьте контрольную сумму и запустите `tool/install.py`.

Перед обновлением завершите запись и закройте Screen Capture. Если быстрый запуск работает, остановите его командой `systemctl --user stop top.remya.screen_capture.gui.service`. Установщик снова запускает службу в активном графическом сеансе.

```bash
# Проверить контрольную сумму файла
sha256sum -c SHA256SUMS --ignore-missing

# Распаковать и установить
tar --zstd -xf remya_screen_capture-0.6.0-linux-x86_64.tar.zst
cd remya_screen_capture-0.6.0-linux-x86_64
python tool/install.py
```

### 2. Настройка Hyprland

Добавьте сочетания клавиш в конфигурацию Hyprland (если `~/.local/bin` нет в `PATH` сеанса, укажите абсолютный путь к исполняемому файлу):

```lua
-- Снимок экрана (оверлей области)
hl.bind("SUPER + SHIFT + S", hl.dsp.exec_cmd("remya_screen_capture"))

-- Снять экран под указателем и показать панель результата
hl.bind("Print", hl.dsp.exec_cmd("remya_screen_capture screen"))

-- Запись экрана
hl.bind("SUPER + R", hl.dsp.exec_cmd("remya_screen_capture record"))

-- Пипетка
hl.bind("SUPER + SHIFT + C", hl.dsp.exec_cmd("remya_screen_capture color"))

-- Экранная линейка
hl.bind("SUPER + SHIFT + M", hl.dsp.exec_cmd("remya_screen_capture ruler"))

-- Распознавание текста
hl.bind("SUPER + SHIFT + T", hl.dsp.exec_cmd("remya_screen_capture text"))

-- Сканировать QR-код
hl.bind("SUPER + SHIFT + Q", hl.dsp.exec_cmd("remya_screen_capture qr"))
```

## ✨ Возможности

<p align="center">
  <img src="../showcase/images/image-editor.svg" alt="Редактор аннотаций Remy'a Screen Capture" width="100%">
</p>

- **Захват для разных сценариев**: выбор области, захват окна, прямой снимок текущего экрана и автоматический вертикальный захват с прокруткой и склейкой через `zwlr_virtual_pointer_v1`.
- **Встроенный редактор аннотаций**: перо, маркер, мозаичное размытие, прожекторы, скруглённые прямоугольники, стрелки, счётчики шагов, текст с живым предпросмотром шрифта, кадрирование с сохранением пропорций, отмена и повтор, а также пипетка в редакторе.
- **Офлайн-распознавание текста и декодирование QR**: локальное извлечение текста PP-OCRv6 максимум для 50 языков и мгновенное декодирование QR с действиями для ссылок.
- **Запись экрана и видеоредактор**: запись с ускорением на GPU, аннотации на экране во время записи, покадровая обрезка и экспорт в несколько форматов.
- **Пипетка и анализ**: лупа пикселей, несколько цветовых форматов, проверка контраста WCAG, оттенки светлоты, правки HSL и сохраняемая история образцов.
- **Экранная линейка**: расстояния и области по обнаруженным краям, в логических или физических пикселях.
- **Общий дизайн Remya**: интерфейс Material Design 3 Expressive, синхронизированный с темой, шрифтами и настройками Remya Core.

### Режимы захвата

<table>
  <tr>
    <td width="45%" align="center"><img src="../showcase/images/capture-modes.svg" alt="Панель режимов оверлея захвата" width="100%"></td>
    <td>
      <ul>
        <li><strong>Область</strong>: свободный выбор или выбор с фиксированным соотношением сторон, попиксельный сдвиг с клавиатуры, копирование в буфер обмена, редактор аннотаций и автоматический захват с прокруткой</li>
        <li><strong>Окно</strong>: мгновенное определение окон Hyprland и захват в один шаг на нескольких мониторах</li>
        <li><strong>Текст</strong>: прямой выбор области или окна для офлайн-извлечения OCR</li>
        <li><strong>QR-код</strong>: прямое сканирование области или окна с автоматическим копированием в буфер обмена и определением веб-ссылок</li>
      </ul>
    </td>
  </tr>
</table>

<table>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/capture-region.svg" alt="Оверлей выбора области" width="100%">
    </td>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/capture-qr.svg" alt="Режим захвата QR-кода" width="100%">
    </td>
  </tr>
  <tr>
    <td align="center"><sub><b>Выбор области</b>: копирование, аннотация или запуск вертикального захвата с прокруткой по подсказкам клавиатуры</sub></td>
    <td align="center"><sub><b>Режим QR-кода</b>: декодирование QR-кодов прямо из любой области или окна</sub></td>
  </tr>
</table>

### Распознавание текста

<p align="center">
  <img src="../showcase/images/text-review.svg" alt="Панель проверки извлечённого текста" width="100%">
</p>

- **Офлайн-движок PP-OCRv6**: работает локально на `rten`. Модели Apache-2.0 Fast, Balanced и Accurate выбираются и скачиваются по необходимости.
- **Структурированная вёрстка**: переключение между режимами **Строки**, **Абзац** и **Код**, с сохранением отступов и восстановлением символов кода и пунктуации ASCII.
- **Проверка рядом**: рамки найденных строк рядом с редактируемым текстом, быстрый переход к символам с низкой уверенностью и смена модели в один шаг.

### Запись экрана и видеоредактор

<table>
  <tr>
    <td width="45%" align="center"><img src="../showcase/images/recording-hud.svg" alt="Панель HUD во время записи" width="100%"></td>
    <td>
      <ul>
        <li><strong>Управление сеансом</strong>: живой таймер, пауза и продолжение, остановка</li>
        <li><strong>Аннотации в реальном времени</strong>: затухающая лазерная указка и свободные штрихи маркера с выбором цвета и толщины во время записи</li>
        <li><strong>Звук и курсор</strong>: выбор входа микрофона до записи и отдельные переключатели системного звука, звука микрофона и видимости курсора</li>
      </ul>
    </td>
  </tr>
</table>

<p align="center">
  <img src="../showcase/images/video-editor.svg" alt="Встроенный видеоредактор" width="100%">
</p>

- **Покадровая обрезка**: предпросмотр шкалы времени в виде ленты кадров, шаг по кадрам и настраиваемая скорость воспроизведения и экспорта.
- **Экспорт в несколько форматов**: **MP4** (H.264 / AAC), **WebM** (VP9 / Opus), **GIF** или **MKV**, с масштабированием разрешения и частоты кадров.
- **Две звуковые дорожки**: независимое включение и сведение записанных дорожек системного звука и микрофона в экспорте MP4, WebM и MKV.

### Пипетка

<p align="center">
  <img src="../showcase/images/color-picker.svg" alt="Панель результата пипетки" width="540">
</p>

- **Вывод в нескольких форматах**: преобразование в реальном времени между HEX, RGB, HSL, OKLCH и другими настроенными форматами, с выбором регистра.
- **Контраст и оттенки**: живые коэффициенты контраста WCAG на светлом и тёмном фоне, полосы светлоты, правка HSL на месте и сохраняемая история цветов.

### Экранная линейка

<p align="center">
  <img src="../showcase/images/screen-ruler.svg" alt="Экранная линейка с горизонтальной областью 372 × 118 и сохранённой QR-плиткой 128 × 128 в логических пикселях" width="820">
</p>

Линейка находит ближайшие края вокруг указателя и притягивает выделенные области к соседним краям. Измерения можно оставить на экране для сравнения или скопировать в буфер обмена. На масштабированных дисплеях линейка переключается между логическими и физическими пикселями.

### Настройки

<p align="center">
  <img src="../showcase/images/settings.svg" alt="Окно настроек Remy'a Screen Capture" width="100%">
</p>

Здесь задаются шаблоны имён файлов скриншотов, параметры записи по умолчанию, форматы и история пипетки, модели и вёрстка офлайн-распознавания текста, фоновый прогрев при запуске и общая тема Material Remya. Все настройки хранит Remya Core, и они применяются сразу.

## ⚡ Производительность

**v0.6.0**: При быстром запуске оверлей области открывается за 966 ms и в простое держит 101 MiB при 0.0% одного ядра CPU, либо за 1352 ms по запросу (медиана 10 открытий на 3 дисплеях, Intel Core Ultra 7 255H).

## ⌨️ Разработка

### Стек и архитектура

- **Flutter**: зафиксирован на `3.50.2` через FVM, вместе с Material Design 3 Expressive (`material_ui`).
- **Rust**: редакция `2024`, Cargo workspace с корневым `rust-toolchain.toml`.
- **FFI**: крейты `capture` и `ocr` связаны через `flutter_rust_bridge` 2.13.0.
- **Wayland**: нативный многооконный раннер GTK / `gtk-layer-shell` для оверлеев на каждом мониторе, плавающих HUD и окон редактора и настроек без оформления.
- **Запись и видео**: системный GPU Screen Recorder для захвата, `libmpv` (`media_kit`) для предпросмотра и FFmpeg для миниатюр и экспорта.
- **Интеграция с Core**: подключение к `remya-core` по сеансному D-Bus (`top.remya.Core1`) через пакеты `remya_client` и `remya_ui` для общих токенов темы, шрифтов и настроек приложения.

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

- **Структура каталогов**:
  - `lib/main.dart` и `lib/app.dart`: разбор подкоманд, резидентный запуск и сборка корневой темы.
  - `lib/features/`: интерфейс Flutter, состояние и контроллеры по функциям (`screenshot`, `image_editor`, `text_recognition`, `recording`, `video_editor`, `color_picker`, `ruler`, `settings`, `capture_controls`).
  - `lib/src/rust/`: крейты Rust (`capture`, `ocr`, `core`).
  - `linux/`: нативный раннер GTK / Wayland и упаковка для рабочего стола (`remya-screen-capture.json`, `.desktop`).
  - `showcase/`: генератор изображений README; см. [showcase/README.md](../showcase/README.md).
  - `tool/install.py`: вспомогательный скрипт установки XDG.

### Требования и подготовка

- FVM с SDK Flutter, зафиксированным в [`.fvmrc`](../.fvmrc)
- Инструменты Rust (редакция `2024`) под управлением `rustup`
- При разработке соседний checkout `../remya-core` на `v0.5.0`, откуда берутся `packages/remya_client` и `packages/remya_ui` (собранным выпускам соседний исходный checkout не нужен)
- Установленный и включённый **Remya Core** во время работы
- Зависимости выполнения и нативной сборки в Arch Linux:

| Зависимость | Назначение |
|:---------- |:------- |
| `grim`, `wl-clipboard` | Запасной захват экрана Wayland и работа с буфером обмена |
| `gtk-layer-shell`, `wayland`, `wayland-protocols` | Оверлеи layer-shell и нативный раннер Wayland |
| `fontconfig` | Поиск системных шрифтов для выбора шрифта в редакторе |
| `gpu-screen-recorder` | Аппаратно ускоренная запись экрана |
| `ffmpeg`, `mpv`, `libepoxy` | Предпросмотр видео, миниатюры шкалы времени и экспорт в несколько форматов |

```bash
fvm install
fvm flutter pub get
```

После изменения API моста Rust заново создайте привязки `flutter_rust_bridge_codegen` 2.13.0 командой `flutter_rust_bridge_codegen generate --config-file flutter_rust_bridge.yaml`, затем выполните `cargo fmt --all` и `fvm dart format lib/src/rust_bridge`.

### Проверка и локальная установка

```bash
# Форматирование Dart, статический анализ и тесты
fvm dart format --output=none --set-exit-if-changed lib test
fvm flutter analyze
fvm flutter test

# Форматирование Rust, линты и тесты
cargo fmt --all -- --check
cargo clippy --workspace --all-targets -- -D warnings
cargo test --workspace

# Отладочная сборка Linux
fvm flutter build linux --debug

# Выпускная сборка и установка в локальные каталоги XDG
fvm flutter build linux --release
python tool/install.py
```

## 📜 Лицензия

Проект публикуется по лицензии [PolyForm Noncommercial License 1.0.0](../LICENSE). Уведомления о сторонних компонентах лежат в `assets/licenses/`.
