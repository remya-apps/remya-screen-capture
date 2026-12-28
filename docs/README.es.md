<p align="center">
  <img src="../assets/icons/app_icon-full.svg" width="128" alt="Remy'a Screen Capture icon">
</p>

<h1 align="center">Remy'a Screen Capture</h1>

<h3 align="center">Capturas, grabación, reconocimiento de texto, selección de color y medición de píxeles para Hyprland</h3>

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

Remy'a Screen Capture puede capturar una región, una ventana, una página con desplazamiento o la pantalla bajo el puntero. Sus atajos de teclado funcionan en la superposición de captura, el editor de anotaciones y el panel de revisión de texto. También graba y recorta vídeo, decodifica códigos QR, toma muestras de color y mide distancias en pantalla.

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

Añade el flake de la versión a las entradas del flake de NixOS. El módulo incluye Remya Core `0.6.0`.

```nix
inputs.remya-screen-capture.url = "tarball+https://github.com/remya-apps/remya-screen-capture/releases/download/v0.7.1/remya-screen-capture-0.7.1-nix-x86_64.tar.gz";
```

Añade `inputs.remya-screen-capture.nixosModules.default` a la lista `modules` del sistema y vuelve a construir.

### 1c. Instalación manual de Arch Linux desde el archivo de la versión (x86_64)

Instala primero [Remya Core 0.6.0](https://github.com/remya-apps/remya-core/releases/tag/v0.6.0) o posterior. Descarga el archivo de la versión para Linux x86_64 y `SHA256SUMS` desde [Releases](https://github.com/remya-apps/remya-screen-capture/releases/tag/v0.7.1), verifica la suma de comprobación y ejecuta `tool/install.py`.

Antes de actualizar, termina cualquier grabación y cierra Screen Capture. Si el arranque rápido está en marcha, detenlo con `systemctl --user stop top.remya.screen_capture.gui.service`. El instalador vuelve a iniciar el servicio en una sesión gráfica activa.

```bash
# Verificar la suma de comprobación
sha256sum -c SHA256SUMS --ignore-missing

# Extraer e instalar
tar --zstd -xf remya_screen_capture-0.7.1-linux-x86_64.tar.zst
cd remya_screen_capture-0.7.1-linux-x86_64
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
  <img src="../showcase/images/image-editor.svg" alt="Editor de anotaciones de Remy'a Screen Capture" width="1280">
</p>

- **Captura para todo tipo de escenas**: selección de región, captura de ventana, captura directa de la pantalla actual y captura vertical automática o manual con desplazamiento, unida mediante `zwlr_virtual_pointer_v1`.
- **Editor de anotaciones integrado**: lápiz, resaltador, desenfoque de mosaico, focos, rectángulos redondeados, flechas, contadores de pasos, texto con vista previa de la fuente en vivo, recorte con relación de aspecto, deshacer/rehacer y un cuentagotas dentro del editor.
- **Reconocimiento de texto sin conexión y decodificación de QR**: extracción local de texto con PP-OCRv6 en hasta 50 idiomas y decodificación instantánea de códigos QR con acciones de enlace.
- **Grabación de pantalla y editor de vídeo**: grabación acelerada por GPU con anotaciones en pantalla en vivo, recorte con precisión de fotograma y exportación en varios formatos.
- **Selector de color y análisis**: lupa de píxeles, varios formatos de color, comprobaciones de contraste WCAG, tonos de luminosidad, ajustes HSL e historial de muestras persistente.
- **Regla de pantalla**: distancias y áreas detectando bordes, en píxeles lógicos o físicos.
- **Diseño compartido de Remya**: interfaz Material Design 3 Expressive sincronizada con el tema, las fuentes y las preferencias de Remya Core.

### Modos de captura

<p align="center">
  <img src="../showcase/images/capture-modes.svg" alt="Barra de modos de la superposición de captura" width="605">
</p>

La superposición cambia entre los modos de región, ventana, reconocimiento de texto y código QR. La detección de ventanas funciona entre monitores.

<p align="center">
  <img src="../showcase/images/capture-region.svg" alt="Superposición de selección de región" width="820">
</p>

**Selección de región** admite una relación de aspecto fija, ajustes píxel a píxel con el teclado y captura vertical con desplazamiento. La selección puede ir directamente al portapapeles o al editor de anotaciones.

<p align="center">
  <img src="../showcase/images/capture-qr.svg" alt="Modo de captura de código QR" width="820">
</p>

**Escaneo de QR** decodifica una región o ventana, copia el resultado al portapapeles y reconoce enlaces web.

### Reconocimiento de texto

<p align="center">
  <img src="../showcase/images/text-review.svg" alt="Panel de revisión del texto extraído" width="1080">
</p>

- **Motor PP-OCRv6 sin conexión**: se ejecuta en local sobre `rten`, con los modelos Apache-2.0 Fast, Balanced y Accurate, que se descargan cuando hacen falta.
- **Diseños estructurados**: cambia entre los diseños **Líneas**, **Párrafo** y **Código**, conserva la sangría y restaura los símbolos de código y la puntuación ASCII.
- **Revisión en paralelo**: muestra los recuadros de línea detectados junto al texto editable, salta rápido a los caracteres de baja confianza y cambia de modelo en un paso.

### Grabación de pantalla y editor de vídeo

<p align="center">
  <img src="../showcase/images/recording-hud.svg" alt="Barra HUD de la grabación en vivo" width="496">
</p>

- **Controles de la sesión**: temporizador en vivo, pausa/reanudación y detención.
- **Anotaciones en vivo**: puntero láser que se desvanece y trazos a mano alzada, con controles de color y grosor durante la grabación.
- **Audio y cursor**: selección de la entrada del micrófono antes de grabar, con controles separados para el audio del sistema, el audio del micrófono y la visibilidad del cursor.

<p align="center">
  <img src="../showcase/images/video-editor.svg" alt="Editor de vídeo integrado" width="1280">
</p>

- **Recorte con precisión de fotograma**: vista previa de la línea de tiempo en tira de fotogramas, avance fotograma a fotograma y velocidad ajustable de reproducción y exportación.
- **Exportación en varios formatos**: exporta a **MP4** (H.264 / AAC), **WebM** (VP9 / Opus), **GIF** o **MKV**, con escalado de resolución y de velocidad de fotogramas.
- **Audio de doble pista**: activa y mezcla por separado las pistas grabadas de audio del sistema y de micrófono en las exportaciones MP4, WebM y MKV.

### Selector de color

<p align="center">
  <img src="../showcase/images/color-picker.svg" alt="Panel de resultados del selector de color" width="640">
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
  <img src="../showcase/images/settings.svg" alt="Ventana de ajustes de Remy'a Screen Capture" width="1280">
</p>

La ventana de ajustes cubre los nombres de archivo de las capturas, los valores predeterminados de grabación, los formatos y el historial de color, los modelos OCR y el diseño del texto, y el comportamiento de arranque.

Screen Capture admite 20 idiomas de interfaz. Comparte el idioma y el tema Material con Bar y Launcher a través de Remya Core. La interfaz sigue el idioma del sistema de forma predeterminada.

## ⚡ Rendimiento

**v0.7.1**: Con el arranque rápido, la superposición de región se abre en 194 ms y mantiene 65 MiB residentes al 0.1% de un núcleo de CPU en reposo, o en 391 ms bajo demanda (mediana de 10 aperturas en 3 pantallas, Intel Core Ultra 7 255H).

## ⌨️ Desarrollo

La pila, la preparación y las comprobaciones están en la documentación:

- [Desarrollo](https://apps.remya.top/es/docs/screen-capture/development): pila, diseño del repositorio, regeneración del puente y comprobaciones
- [Configuración e internos](https://apps.remya.top/es/docs/screen-capture/internals): preferencias, canal y dependencias
- [Línea de comandos](https://apps.remya.top/es/docs/screen-capture/cli): subcomandos y opciones
- [Evaluación](https://apps.remya.top/es/docs/screen-capture/benchmark): arranque de la capa, memoria y CPU

## 📜 Licencia

Este proyecto se publica bajo la [PolyForm Noncommercial License 1.0.0](../LICENSE). Los avisos de terceros están en `assets/licenses/`.
