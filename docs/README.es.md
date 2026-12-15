<p align="center">
  <img src="../assets/icons/app_icon-full.svg" width="128" alt="Remy'a Screen Capture icon">
</p>

<h1 align="center">Remy'a Screen Capture</h1>

<h3 align="center">Herramienta de capturas, reconocimiento de texto, grabación de pantalla y selector de color para Hyprland</h3>

<p align="center">
  <img src="https://img.shields.io/badge/Platform-Linux%20%7C%20Hyprland-1793D1?style=flat-square&logo=linux&logoColor=white" alt="Plataforma: Linux | Hyprland">
  <img src="https://img.shields.io/badge/Flutter-3.50.2-02569B?logo=flutter" alt="Flutter">
  <img src="https://img.shields.io/badge/Rust-2024-dea584?logo=rust" alt="Rust">
  <img src="https://img.shields.io/badge/License-PolyForm%20Noncommercial-blue" alt="Licencia">
</p>

<p align="center">
  <a href="../README.md">English</a> ·
  <a href="README.zh-CN.md">简体中文</a> ·
  <a href="README.zh-TW.md">繁體中文</a> ·
  <a href="README.ru.md">Русский</a> ·
  <a href="README.de.md">Deutsch</a> ·
  <strong>Español</strong> ·
  <a href="README.ja.md">日本語</a>
</p>

Una suite de captura de pantalla centrada en el teclado para Hyprland en Linux. Combina capturas de región, de ventana, con desplazamiento y directas de la pantalla actual con reconocimiento de texto sin conexión, decodificación de códigos QR, grabación de pantalla y selección de color. Creada con **Flutter**, **Material Design 3 Expressive** y **Rust** para un flujo rápido y coherente desde la captura hasta la edición.

> [!WARNING]
> Este software está en **Beta** y puede contener errores o inestabilidad. Las funciones, el comportamiento, las opciones de la CLI y las interfaces de configuración siguen refinándose y pueden cambiar.

## 🚀 Instalación

### 1a. Arch Linux mediante AUR

Elige `remya-screen-capture` para compilar desde el código o `remya-screen-capture-bin` para el paquete precompilado. Ambos instalan automáticamente una versión compatible de Remya Core.

```bash
# paru
paru -S remya-screen-capture

# o yay
yay -S remya-screen-capture
```

### 1b. NixOS x86_64 mediante flake

Añade el flake de la versión a las entradas del flake de NixOS. El módulo incluye Remya Core `0.5.0`.

```nix
inputs.remya-screen-capture.url = "tarball+https://github.com/remya-apps/remya-screen-capture/releases/download/v0.6.0/remya-screen-capture-0.6.0-nix-x86_64.tar.gz";
```

Añade `inputs.remya-screen-capture.nixosModules.default` a la lista `modules` del sistema y vuelve a construir.

### 1c. Instalación manual de Arch Linux desde el archivo de la versión (x86_64)

Instala primero [Remya Core 0.5.0](https://github.com/remya-apps/remya-core/releases/tag/v0.5.0) o posterior. Descarga el archivo de la versión para Linux x86_64 y `SHA256SUMS` desde [Releases](https://github.com/remya-apps/remya-screen-capture/releases/tag/v0.6.0), verifica la suma de comprobación y ejecuta `tool/install.py`.

Antes de actualizar, termina cualquier grabación y cierra Screen Capture. Si el arranque rápido está en marcha, detenlo con `systemctl --user stop top.remya.screen_capture.gui.service`. El instalador vuelve a iniciar el servicio en una sesión gráfica activa.

```bash
# Verificar la suma de comprobación
sha256sum -c SHA256SUMS --ignore-missing

# Extraer e instalar
tar --zstd -xf remya_screen_capture-0.6.0-linux-x86_64.tar.zst
cd remya_screen_capture-0.6.0-linux-x86_64
python tool/install.py
```

### 2. Configuración de Hyprland

Añade atajos a la configuración de Hyprland (usa la ruta absoluta del ejecutable si `~/.local/bin` queda fuera del `PATH` de la sesión):

```lua
-- Captura (superposición de región)
hl.bind("SUPER + SHIFT + S", hl.dsp.exec_cmd("remya_screen_capture"))

-- Capturar la pantalla bajo el puntero y mostrar la barra de resultados
hl.bind("Print", hl.dsp.exec_cmd("remya_screen_capture screen"))

-- Grabación de pantalla
hl.bind("SUPER + R", hl.dsp.exec_cmd("remya_screen_capture record"))

-- Selector de color
hl.bind("SUPER + SHIFT + C", hl.dsp.exec_cmd("remya_screen_capture color"))

-- Regla de pantalla
hl.bind("SUPER + SHIFT + M", hl.dsp.exec_cmd("remya_screen_capture ruler"))

-- Reconocimiento de texto
hl.bind("SUPER + SHIFT + T", hl.dsp.exec_cmd("remya_screen_capture text"))

-- Escanear código QR
hl.bind("SUPER + SHIFT + Q", hl.dsp.exec_cmd("remya_screen_capture qr"))
```

## ✨ Funciones

<p align="center">
  <img src="../showcase/images/image-editor.svg" alt="Editor de anotaciones de Remy'a Screen Capture" width="100%">
</p>

- **Captura para todo tipo de escenas**: selección de región, captura de ventana, captura directa de la pantalla actual y captura vertical automática con desplazamiento, unida mediante `zwlr_virtual_pointer_v1`.
- **Editor de anotaciones integrado**: lápiz, resaltador, desenfoque de mosaico, focos, rectángulos redondeados, flechas, contadores de pasos, texto con vista previa de la fuente en vivo, recorte con relación de aspecto, deshacer/rehacer y un cuentagotas dentro del editor.
- **Reconocimiento de texto sin conexión y decodificación de QR**: extracción local de texto con PP-OCRv6 en hasta 50 idiomas y decodificación instantánea de códigos QR con acciones de enlace.
- **Grabación de pantalla y editor de vídeo**: grabación acelerada por GPU con anotaciones en pantalla en vivo, recorte con precisión de fotograma y exportación en varios formatos.
- **Selector de color y análisis**: lupa de píxeles, varios formatos de color, comprobaciones de contraste WCAG, tonos de luminosidad, ajustes HSL e historial de muestras persistente.
- **Regla de pantalla**: distancias y áreas detectando bordes, en píxeles lógicos o físicos.
- **Diseño compartido de Remya**: interfaz Material Design 3 Expressive sincronizada con el tema, las fuentes y las preferencias de Remya Core.

### Modos de captura

<table>
  <tr>
    <td width="45%" align="center"><img src="../showcase/images/capture-modes.svg" alt="Barra de modos de la superposición de captura" width="100%"></td>
    <td>
      <ul>
        <li><strong>Región</strong>: selección libre o con relación bloqueada, ajuste píxel a píxel con el teclado, copia al portapapeles, editor de anotaciones y captura automática con desplazamiento</li>
        <li><strong>Ventana</strong>: detección instantánea de ventanas de Hyprland y captura en un paso entre monitores</li>
        <li><strong>Texto</strong>: selección directa de una región o ventana para la extracción OCR sin conexión</li>
        <li><strong>Código QR</strong>: escaneo directo de una región o ventana, con copia automática al portapapeles y detección de enlaces web</li>
      </ul>
    </td>
  </tr>
</table>

<table>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/capture-region.svg" alt="Superposición de selección de región" width="100%">
    </td>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/capture-qr.svg" alt="Modo de captura de código QR" width="100%">
    </td>
  </tr>
  <tr>
    <td align="center"><sub><b>Selección de región</b>: copiar, anotar o iniciar la captura vertical con desplazamiento mediante las indicaciones del teclado</sub></td>
    <td align="center"><sub><b>Modo de código QR</b>: decodificar códigos QR directamente desde cualquier región o ventana</sub></td>
  </tr>
</table>

### Reconocimiento de texto

<p align="center">
  <img src="../showcase/images/text-review.svg" alt="Panel de revisión del texto extraído" width="100%">
</p>

- **Motor PP-OCRv6 sin conexión**: se ejecuta en local sobre `rten`, con los modelos Apache-2.0 Fast, Balanced y Accurate, que se descargan cuando hacen falta.
- **Diseños estructurados**: cambia entre los diseños **Líneas**, **Párrafo** y **Código**, conserva la sangría y restaura los símbolos de código y la puntuación ASCII.
- **Revisión en paralelo**: muestra los recuadros de línea detectados junto al texto editable, salta rápido a los caracteres de baja confianza y cambia de modelo en un paso.

### Grabación de pantalla y editor de vídeo

<table>
  <tr>
    <td width="45%" align="center"><img src="../showcase/images/recording-hud.svg" alt="Barra HUD de la grabación en vivo" width="100%"></td>
    <td>
      <ul>
        <li><strong>Controles de la sesión</strong>: temporizador en vivo, pausa/reanudación y detención</li>
        <li><strong>Anotaciones en vivo</strong>: puntero láser que se desvanece y trazos a mano alzada, con controles de color y grosor durante la grabación</li>
        <li><strong>Audio y cursor</strong>: selección de la entrada del micrófono antes de grabar, con controles separados para el audio del sistema, el audio del micrófono y la visibilidad del cursor</li>
      </ul>
    </td>
  </tr>
</table>

<p align="center">
  <img src="../showcase/images/video-editor.svg" alt="Editor de vídeo integrado" width="100%">
</p>

- **Recorte con precisión de fotograma**: vista previa de la línea de tiempo en tira de fotogramas, avance fotograma a fotograma y velocidad ajustable de reproducción y exportación.
- **Exportación en varios formatos**: exporta a **MP4** (H.264 / AAC), **WebM** (VP9 / Opus), **GIF** o **MKV**, con escalado de resolución y de velocidad de fotogramas.
- **Audio de doble pista**: activa y mezcla por separado las pistas grabadas de audio del sistema y de micrófono en las exportaciones MP4, WebM y MKV.

### Selector de color

<p align="center">
  <img src="../showcase/images/color-picker.svg" alt="Panel de resultados del selector de color" width="540">
</p>

- **Salida en varios formatos**: conversión en tiempo real entre HEX, RGB, HSL, OKLCH y otros formatos configurados, con mayúsculas y minúsculas configurables.
- **Contraste y tonos**: relaciones de contraste WCAG en vivo frente a superficies claras y oscuras, tiras de tonos de luminosidad, ajuste HSL en línea e historial de color persistente.

### Regla de pantalla

<p align="center">
  <img src="../showcase/images/screen-ruler.svg" alt="Regla de pantalla con un área horizontal de 372 × 118 y un recuadro QR guardado de 128 × 128 en píxeles lógicos" width="820">
</p>

La regla detecta los bordes más cercanos alrededor del puntero y ajusta las áreas seleccionadas a los bordes próximos. Las medidas pueden quedarse en pantalla para compararlas o copiarse al portapapeles. En pantallas escaladas, la regla cambia entre píxeles lógicos y físicos.

### Ajustes

<p align="center">
  <img src="../showcase/images/settings.svg" alt="Ventana de ajustes de Remy'a Screen Capture" width="100%">
</p>

Cubre los patrones de nombre de los archivos de captura, los valores predeterminados de grabación, los formatos y el historial del selector de color, los modelos y las preferencias de diseño del reconocimiento de texto sin conexión, el arranque con precalentamiento en segundo plano y el tema Material compartido de Remya. Remya Core guarda todas las preferencias y se aplican de inmediato.

## ⚡ Rendimiento

**v0.6.0**: Con el arranque rápido, la superposición de región se abre en 966 ms y mantiene 101 MiB residentes al 0.0% de un núcleo de CPU en reposo, o en 1352 ms bajo demanda (mediana de 10 aperturas en 3 pantallas, Intel Core Ultra 7 255H).

## ⌨️ Desarrollo

### Pila tecnológica y arquitectura

- **Flutter**: fijado en `3.50.2` mediante FVM, junto con Material Design 3 Expressive (`material_ui`).
- **Rust**: edición `2024`, gestionada como un workspace de Cargo con el `rust-toolchain.toml` de la raíz.
- **FFI**: los crates `capture` y `ocr` se conectan mediante `flutter_rust_bridge` 2.13.0.
- **Wayland**: ejecutor nativo de varias ventanas con GTK / `gtk-layer-shell` para superposiciones por monitor, HUD flotantes y ventanas de editor y ajustes sin decoración.
- **Grabación y vídeo**: GPU Screen Recorder del sistema para la captura, `libmpv` (`media_kit`) para la vista previa y FFmpeg para miniaturas y exportación.
- **Integración con Core**: se conecta a `remya-core` por el D-Bus de sesión (`top.remya.Core1`) mediante los paquetes `remya_client` y `remya_ui`, para compartir tokens de tema, fuentes y preferencias de la aplicación.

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

- **Estructura de directorios**:
  - `lib/main.dart` y `lib/app.dart`: reparto de subcomandos, arranque residente y composición del tema raíz.
  - `lib/features/`: interfaz Flutter, estado y controladores por función (`screenshot`, `image_editor`, `text_recognition`, `recording`, `video_editor`, `color_picker`, `ruler`, `settings`, `capture_controls`).
  - `lib/src/rust/`: crates de Rust (`capture`, `ocr`, `core`).
  - `linux/`: ejecutor nativo GTK / Wayland y empaquetado de escritorio (`remya-screen-capture.json`, `.desktop`).
  - `showcase/`: generador de imágenes del README; consulta [showcase/README.md](../showcase/README.md).
  - `tool/install.py`: script auxiliar de instalación XDG.

### Requisitos y preparación

- FVM con el SDK de Flutter fijado en [`.fvmrc`](../.fvmrc)
- Cadena de herramientas de Rust (edición `2024`) gestionada con `rustup`
- Durante el desarrollo, un checkout hermano `../remya-core` en `v0.5.0` que aporte `packages/remya_client` y `packages/remya_ui` (los paquetes de versión compilados no necesitan un checkout de fuentes hermano)
- **Remya Core** instalado y activado en tiempo de ejecución
- Dependencias de ejecución y de compilación nativa en Arch Linux:

| Dependencia | Uso |
|:---------- |:------- |
| `grim`, `wl-clipboard` | Respaldo de captura de pantalla en Wayland e integración con el portapapeles |
| `gtk-layer-shell`, `wayland`, `wayland-protocols` | Superposiciones layer-shell y ejecutor nativo de Wayland |
| `fontconfig` | Descubrimiento de fuentes del sistema para el selector de fuentes del editor |
| `gpu-screen-recorder` | Grabación de pantalla acelerada por hardware |
| `ffmpeg`, `mpv`, `libepoxy` | Vista previa de vídeo, miniaturas de la línea de tiempo y exportación en varios formatos |

```bash
fvm install
fvm flutter pub get
```

Tras cambiar la API del puente de Rust, regenera los bindings con `flutter_rust_bridge_codegen` 2.13.0 mediante `flutter_rust_bridge_codegen generate --config-file flutter_rust_bridge.yaml` y, después, ejecuta `cargo fmt --all` y `fvm dart format lib/src/rust_bridge`.

### Validación e instalación local

```bash
# Formato de Dart, análisis estático y pruebas
fvm dart format --output=none --set-exit-if-changed lib test
fvm flutter analyze
fvm flutter test

# Formato de Rust, lints y pruebas
cargo fmt --all -- --check
cargo clippy --workspace --all-targets -- -D warnings
cargo test --workspace

# Compilación de depuración para Linux
fvm flutter build linux --debug

# Compilación de versión e instalación en los directorios XDG locales
fvm flutter build linux --release
python tool/install.py
```

## 📜 Licencia

Este proyecto se publica bajo la [PolyForm Noncommercial License 1.0.0](../LICENSE). Los avisos de terceros están en `assets/licenses/`.
