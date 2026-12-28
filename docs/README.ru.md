<p align="center">
  <img src="../assets/icons/app_icon-full.svg" width="128" alt="Remy'a Screen Capture icon">
</p>

<h1 align="center">Remy'a Screen Capture</h1>

<h3 align="center">Снимки экрана, запись, распознавание текста, выбор цвета и измерение в пикселях для Hyprland</h3>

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

Remy'a Screen Capture снимает область, окно, прокручиваемую страницу или экран под указателем. Сочетания клавиш работают в оверлее захвата, редакторе аннотаций и панели проверки текста. Программа также записывает и обрезает видео, декодирует QR-коды, берёт образцы цвета и измеряет расстояния на экране.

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

Добавьте flake выпуска во входы flake NixOS. Модуль включает Remya Core `0.6.0`.

```nix
inputs.remya-screen-capture.url = "tarball+https://github.com/remya-apps/remya-screen-capture/releases/download/v0.7.1/remya-screen-capture-0.7.1-nix-x86_64.tar.gz";
```

Добавьте `inputs.remya-screen-capture.nixosModules.default` в список `modules` системы и пересоберите её.

### 1c. Ручная установка Arch Linux из архива выпуска (x86_64)

Сначала установите [Remya Core 0.6.0](https://github.com/remya-apps/remya-core/releases/tag/v0.6.0) или новее. Скачайте архив выпуска Linux x86_64 и `SHA256SUMS` со страницы [Releases](https://github.com/remya-apps/remya-screen-capture/releases/tag/v0.7.1), проверьте контрольную сумму и запустите `tool/install.py`.

Перед обновлением завершите запись и закройте Screen Capture. Если быстрый запуск работает, остановите его командой `systemctl --user stop top.remya.screen_capture.gui.service`. Установщик снова запускает службу в активном графическом сеансе.

```bash
# Проверить контрольную сумму файла
sha256sum -c SHA256SUMS --ignore-missing

# Распаковать и установить
tar --zstd -xf remya_screen_capture-0.7.1-linux-x86_64.tar.zst
cd remya_screen_capture-0.7.1-linux-x86_64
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
  <img src="../showcase/images/image-editor.svg" alt="Редактор аннотаций Remy'a Screen Capture" width="1280">
</p>

- **Захват для разных сценариев**: выбор области, захват окна, прямой снимок текущего экрана и автоматический или ручной вертикальный захват с прокруткой и склейкой через `zwlr_virtual_pointer_v1`.
- **Встроенный редактор аннотаций**: перо, маркер, мозаичное размытие, прожекторы, скруглённые прямоугольники, стрелки, счётчики шагов, текст с живым предпросмотром шрифта, кадрирование с сохранением пропорций, отмена и повтор, а также пипетка в редакторе.
- **Офлайн-распознавание текста и декодирование QR**: локальное извлечение текста PP-OCRv6 максимум для 50 языков и мгновенное декодирование QR с действиями для ссылок.
- **Запись экрана и видеоредактор**: запись с ускорением на GPU, аннотации на экране во время записи, покадровая обрезка и экспорт в несколько форматов.
- **Пипетка и анализ**: лупа пикселей, несколько цветовых форматов, проверка контраста WCAG, оттенки светлоты, правки HSL и сохраняемая история образцов.
- **Экранная линейка**: расстояния и области по обнаруженным краям, в логических или физических пикселях.
- **Общий дизайн Remya**: интерфейс Material Design 3 Expressive, синхронизированный с темой, шрифтами и настройками Remya Core.

### Режимы захвата

<p align="center">
  <img src="../showcase/images/capture-modes.svg" alt="Панель режимов оверлея захвата" width="605">
</p>

Оверлей переключается между режимами области, окна, распознавания текста и QR-кода. Определение окон работает на нескольких мониторах.

<p align="center">
  <img src="../showcase/images/capture-region.svg" alt="Оверлей выбора области" width="820">
</p>

**Выбор области** поддерживает фиксированное соотношение сторон, попиксельную правку с клавиатуры и вертикальный захват с прокруткой. Выделение можно сразу отправить в буфер обмена или в редактор аннотаций.

<p align="center">
  <img src="../showcase/images/capture-qr.svg" alt="Режим захвата QR-кода" width="820">
</p>

**Сканирование QR** декодирует область или окно, копирует результат в буфер обмена и распознаёт веб-ссылки.

### Распознавание текста

<p align="center">
  <img src="../showcase/images/text-review.svg" alt="Панель проверки извлечённого текста" width="1080">
</p>

- **Офлайн-движок PP-OCRv6**: работает локально на `rten`. Модели Apache-2.0 Fast, Balanced и Accurate выбираются и скачиваются по необходимости.
- **Структурированная вёрстка**: переключение между режимами **Строки**, **Абзац** и **Код**, с сохранением отступов и восстановлением символов кода и пунктуации ASCII.
- **Проверка рядом**: рамки найденных строк рядом с редактируемым текстом, быстрый переход к символам с низкой уверенностью и смена модели в один шаг.

### Запись экрана и видеоредактор

<p align="center">
  <img src="../showcase/images/recording-hud.svg" alt="Панель HUD во время записи" width="496">
</p>

- **Управление сеансом**: живой таймер, пауза и продолжение, остановка.
- **Аннотации в реальном времени**: затухающая лазерная указка и свободные штрихи маркера с выбором цвета и толщины во время записи.
- **Звук и курсор**: выбор входа микрофона до записи и отдельные переключатели системного звука, звука микрофона и видимости курсора.

<p align="center">
  <img src="../showcase/images/video-editor.svg" alt="Встроенный видеоредактор" width="1280">
</p>

- **Покадровая обрезка**: предпросмотр шкалы времени в виде ленты кадров, шаг по кадрам и настраиваемая скорость воспроизведения и экспорта.
- **Экспорт в несколько форматов**: **MP4** (H.264 / AAC), **WebM** (VP9 / Opus), **GIF** или **MKV**, с масштабированием разрешения и частоты кадров.
- **Две звуковые дорожки**: независимое включение и сведение записанных дорожек системного звука и микрофона в экспорте MP4, WebM и MKV.

### Пипетка

<p align="center">
  <img src="../showcase/images/color-picker.svg" alt="Панель результата пипетки" width="640">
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
  <img src="../showcase/images/settings.svg" alt="Окно настроек Remy'a Screen Capture" width="1280">
</p>

Окно настроек охватывает имена файлов снимков, параметры записи по умолчанию, форматы и историю цветов, модели OCR и вёрстку текста, а также поведение при запуске.

Screen Capture поддерживает 20 языков интерфейса. Он разделяет язык и тему Material с Bar и Launcher через Remya Core. Интерфейс по умолчанию следует языку системы.

## ⚡ Производительность

**v0.7.1**: При быстром запуске оверлей области открывается за 194 ms и в простое держит 65 MiB при 0.1% одного ядра CPU, либо за 391 ms по запросу (медиана 10 открытий на 3 дисплеях, Intel Core Ultra 7 255H).

## ⌨️ Разработка

Стек, подготовка и проверки описаны в документации:

- [Разработка](https://apps.remya.top/ru/docs/screen-capture/development): стек, структура репозитория, перегенерация моста и проверки
- [Конфигурация и внутреннее устройство](https://apps.remya.top/ru/docs/screen-capture/internals): настройки, конвейер и зависимости
- [Командная строка](https://apps.remya.top/ru/docs/screen-capture/cli): подкоманды и флаги
- [Замер](https://apps.remya.top/ru/docs/screen-capture/benchmark): запуск оверлея, память и CPU

## 📜 Лицензия

Проект публикуется по лицензии [PolyForm Noncommercial License 1.0.0](../LICENSE). Уведомления о сторонних компонентах лежат в `assets/licenses/`.
