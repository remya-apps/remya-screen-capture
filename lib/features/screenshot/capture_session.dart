import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color, Offset, Rect, Size;
import 'package:flutter/widgets.dart' show FocusNode;

import '../../src/rust_bridge/api.dart' as rust;
import '../color_picker/color_data.dart';
import '../ruler/measurement.dart';
import '../text_recognition/text_models.dart';
import 'capture_geometry.dart';

enum CaptureMode {
  region,
  window,

  /// Like [region], but a finished drag extracts its text right away.
  text,

  /// Like [region], but a finished drag scans it for QR codes right away.
  qr,
  color,

  /// Measures the space around the pointer, or a dragged area.
  ruler;

  bool get draws => this == region || this == text || this == qr;

  bool get drags => draws || this == ruler;

  /// Whether the mode reads pixels of the undimmed picture.
  bool get samples => this == color || this == ruler;

  /// What a finished drag or click runs, or null to keep the selection.
  CaptureAction? get action => switch (this) {
    text => .extractText,
    qr => .scanQr,
    _ => null,
  };
}

/// The modes on the top bar, in Tab order.
const toolbarModes = [
  CaptureMode.region,
  CaptureMode.window,
  CaptureMode.text,
  CaptureMode.qr,
];

class FrozenOutput {
  FrozenOutput(
    this.monitor,
    this.image,
    this.pixels, {
    this.pixelBuffer,
    Size? size,
  }) : size =
           size ??
           (image != null
               ? Size(image.width.toDouble(), image.height.toDouble())
               : pixelBuffer != null
               ? Size(
                   pixelBuffer.width().toDouble(),
                   pixelBuffer.height().toDouble(),
                 )
               : monitor.bounds.size);

  final CaptureMonitor monitor;

  /// Set only when the compositor cannot show [pixelBuffer] itself.
  ui.Image? image;
  ByteData? pixels;
  rust.PixelBuffer? pixelBuffer;
  final Size size;

  /// Keyboard focus of this output's overlay.
  final focus = FocusNode(debugLabel: 'Screenshot overlay');

  String get name => monitor.name;

  void dispose() {
    focus.dispose();
    image?.dispose();
    image = null;
    pixels = null;
    pixelBuffer?.clear();
    pixelBuffer?.dispose();
    pixelBuffer = null;
  }

  /// The pixels in [rect], or the whole picture.
  Future<Uint8List> cropPng([Rect? rect]) {
    final area = rect ?? Offset.zero & size;
    return pixelBuffer!.cropPng(
      x: area.left.toInt(),
      y: area.top.toInt(),
      width: area.width.toInt(),
      height: area.height.toInt(),
    );
  }

  Offset clampPixel(Offset position) => Offset(
    position.dx.floor().clamp(0, size.width.toInt() - 1).toDouble(),
    position.dy.floor().clamp(0, size.height.toInt() - 1).toDouble(),
  );

  Offset pixelAt(Offset position, Size viewport) => clampPixel(
    Offset(
      position.dx * size.width / viewport.width,
      position.dy * size.height / viewport.height,
    ),
  );

  Offset logicalAt(Offset pixel, Size viewport) => Offset(
    pixel.dx * viewport.width / size.width,
    pixel.dy * viewport.height / size.height,
  );

  Color colorAt(Offset position) {
    final width = size.width.toInt();
    final height = size.height.toInt();
    if (width <= 0 || height <= 0) return const Color(0x00000000);
    final x = position.dx.floor().clamp(0, width - 1);
    final y = position.dy.floor().clamp(0, height - 1);
    final buffer = pixels;
    if (buffer != null) {
      final i = (y * width + x) * 4;
      return .fromARGB(
        buffer.getUint8(i + 3),
        buffer.getUint8(i),
        buffer.getUint8(i + 1),
        buffer.getUint8(i + 2),
      );
    }
    final rustBuffer = pixelBuffer;
    if (rustBuffer != null && !rustBuffer.isDisposed) {
      return Color(rustBuffer.colorAt(x: x, y: y));
    }
    return const Color(0x00000000);
  }

  /// The free space to the nearest edges around [pixel].
  Measurement? measureAround(Offset pixel) {
    final edges = pixelBuffer?.edgesAround(
      x: pixel.dx.toInt(),
      y: pixel.dy.toInt(),
    );
    return edges == null ? null : _measurement(edges.rect, at: pixel);
  }

  Measurement measureArea(Rect rect, {bool snap = false}) {
    final edges = snap
        ? pixelBuffer?.snapEdges(
            left: rect.left.toInt(),
            top: rect.top.toInt(),
            right: rect.right.toInt(),
            bottom: rect.bottom.toInt(),
            reach: (8 * monitor.scale).round(),
          )
        : null;
    return _measurement(edges?.rect ?? rect);
  }

  Measurement _measurement(Rect rect, {Offset? at}) =>
      Measurement(output: name, scale: monitor.scale, rect: rect, at: at);
}

extension on rust.PixelEdges {
  Rect get rect => .fromLTRB(
    left.toDouble(),
    top.toDouble(),
    right.toDouble(),
    bottom.toDouble(),
  );
}

/// What a confirmed capture does with its pixels.
enum CaptureAction { copy, edit, scanQr, extractText }

typedef CaptureRequest = ({
  FrozenOutput output,
  Rect rect,
  CaptureAction action,
  CaptureWindow? window,
});

/// Text extraction shown next to the selection.
sealed class TextExtraction {
  const TextExtraction();
}

class RecognizingText extends TextExtraction {
  const RecognizingText([this.lines = const []]);

  /// Detected lines in pixels of the selection.
  final List<Rect> lines;
}

/// No recognition model is installed yet.
class TextModelNeeded extends TextExtraction {
  const TextModelNeeded(this.model, {this.progress, this.error});

  final TextModel model;

  /// From 0 to 1 while the model downloads.
  final double? progress;
  final String? error;
}

typedef ScrollPreview = ({
  PanelPlacement panel,

  /// The output pixel where the wheel turns.
  Offset anchor,

  /// Whether the user scrolls instead of the app.
  bool manual,
  int frames,
  int width,
  int height,
  Uint8List? png,
  String message,
  bool ready,
});

class CaptureSession extends ChangeNotifier {
  CaptureSession(
    this.outputs,
    this.windows,
    this.active, {
    this._mode = .region,
    this.uppercaseHex = true,
  });

  final List<FrozenOutput> outputs;
  final List<CaptureWindow> windows;
  bool uppercaseHex;
  FrozenOutput active;
  CaptureMode _mode;
  CaptureMode get mode => _mode;
  Rect? _selection;
  ({FrozenOutput output, Offset position})? _hover;
  Offset? pointer;
  Offset? colorPixel;
  ColorFormat colorFormat = .hex;
  int zoom = 12;
  RulerUnit rulerUnit = .logical;
  Measurement? measurement;
  final keptMeasurements = <Measurement>[];

  /// Whether [measurement] is on the clipboard.
  bool copied = false;
  CaptureWindow? hoveredWindow;
  bool busy = false;
  String? message;
  ScrollPreview? scroll;
  TextExtraction? extraction;

  ({FrozenOutput output, Offset start, bool confine})? _drag;
  Rect? draft;

  final _toolbarPositions = <FrozenOutput, Offset>{};
  FrozenOutput? toolbarDragSource;
  Offset? _toolbarGrab;

  Rect? get selection => _selection;

  bool get dragging => _drag != null || toolbarDragSource != null;
  FrozenOutput? get confinedOutput =>
      _drag?.confine == true ? _drag?.output : null;
  Offset? toolbarPosition(FrozenOutput output) => _toolbarPositions[output];

  void setUppercaseHex(bool value) {
    if (uppercaseHex == value) return;
    uppercaseHex = value;
    notifyListeners();
  }

  void hover(FrozenOutput output, Offset position, Size viewport) {
    if (_drag != null) return;
    final local = _outputPoint(output, position, viewport);
    _hover = (output: output, position: local);
    if (busy ||
        scroll != null ||
        selection != null ||
        toolbarDragSource != null) {
      return;
    }
    _updatePointer(output, local);
    notifyListeners();
  }

  void _updatePointer(FrozenOutput output, Offset local) {
    active = output;
    pointer = local;
    if (mode.samples) {
      final pixel = output.pixelAt(local, output.monitor.bounds.size);
      colorPixel = pixel;
      if (mode == .ruler) measurement = output.measureAround(pixel);
    } else if (mode == .window || mode.action != null) {
      hoveredWindow = windowAt(
        output.monitor,
        windows,
        output.monitor.bounds.topLeft + local,
      );
    }
  }

  void changeMode(CaptureMode value) {
    if (busy ||
        scroll != null ||
        dragging ||
        selection != null ||
        mode == value ||
        !toolbarModes.contains(mode) ||
        !toolbarModes.contains(value)) {
      return;
    }
    _mode = value;
    hoveredWindow = null;
    message = null;
    if (pointer case final local?) _updatePointer(active, local);
    notifyListeners();
  }

  void cycleMode({bool backward = false}) {
    final step = backward ? toolbarModes.length - 1 : 1;
    changeMode(
      toolbarModes[(toolbarModes.indexOf(mode) + step) % toolbarModes.length],
    );
  }

  void startToolbarDrag(
    FrozenOutput output,
    Offset position,
    Offset toolbarOrigin,
    Size viewport,
  ) {
    if (busy || active != output || dragging) return;
    toolbarDragSource = output;
    _toolbarGrab = _outputPoint(output, position - toolbarOrigin, viewport);
  }

  void updateToolbarDrag(Offset position, Size viewport) {
    final source = toolbarDragSource;
    if (source == null) return;
    final global = _desktopPoint(source, position, viewport);
    final target = _outputAt(global);
    if (target == null) return;
    final local = global - target.monitor.bounds.topLeft;
    _updatePointer(target, local);
    _toolbarPositions[target] = local - _toolbarGrab!;
    notifyListeners();
  }

  void endToolbarDrag() {
    if (toolbarDragSource == null) return;
    toolbarDragSource = null;
    _toolbarGrab = null;
    notifyListeners();
  }

  void cycleColorFormat() {
    const formats = <ColorFormat>[.hex, .rgb, .hsl, .oklch];
    colorFormat = formats[(formats.indexOf(colorFormat) + 1) % formats.length];
    notifyListeners();
  }

  void zoomColor(bool increase) {
    const levels = [4, 6, 8, 12, 16, 24, 32];
    zoom =
        levels[(levels.indexOf(zoom) + (increase ? 1 : -1)).clamp(
          0,
          levels.length - 1,
        )];
    notifyListeners();
  }

  void nudgeColor(Offset delta) {
    final pixel = active.clampPixel(
      (colorPixel ?? active.size.center(Offset.zero)) + delta,
    );
    colorPixel = pixel;
    if (mode == .ruler) measurement = active.measureAround(pixel);
    pointer = active.logicalAt(
      pixel + const Offset(.5, .5),
      active.monitor.bounds.size,
    );
    notifyListeners();
  }

  Offset get colorPosition {
    final local = pointer ?? active.monitor.bounds.size.center(Offset.zero);
    return Offset(local.dx.floorToDouble(), local.dy.floorToDouble());
  }

  PickedColor get colorSample {
    final pixel =
        colorPixel ?? active.clampPixel(active.size.center(Offset.zero));
    return PickedColor(
      color: active.colorAt(pixel),
      output: active.name,
      position: colorPosition,
      time: DateTime.now(),
    );
  }

  bool startDrag(
    FrozenOutput output,
    Offset position,
    Size viewport, {
    bool confinePointer = false,
  }) {
    if (busy || dragging || selection != null || scroll != null) return false;
    final local = _outputPoint(output, position, viewport);
    _hover = (output: output, position: local);
    _updatePointer(output, local);
    _drag = (
      output: output,
      start: output.monitor.bounds.topLeft + local,
      confine: mode.drags && confinePointer,
    );
    message = null;
    notifyListeners();
    return true;
  }

  void updateDrag(FrozenOutput output, Offset position, Size viewport) {
    final drag = _drag;
    if (drag == null || !mode.drags) return;
    final global = _desktopPoint(output, position, viewport);
    final bounds = drag.output.monitor.bounds;
    final bounded = Offset(
      global.dx.clamp(bounds.left, bounds.right),
      global.dy.clamp(bounds.top, bounds.bottom),
    );
    final local = bounded - bounds.topLeft;
    _hover = (output: drag.output, position: local);
    _updatePointer(drag.output, local);
    if ((global - drag.start).distance >= 4 || draft != null) {
      draft = Rect.fromPoints(
        _selectionEdge(drag.start - bounds.topLeft, bounds.size),
        _selectionEdge(local, bounds.size),
      );
      if (mode == .ruler) measurement = _measureDraft(drag.output);
    }
    notifyListeners();
  }

  /// [adjust] keeps a finished text or QR drag open for changes.
  CaptureRequest? endDrag(
    FrozenOutput output,
    Offset position,
    Size viewport, {
    bool adjust = false,
  }) {
    final drag = _drag;
    if (drag == null) return null;
    final global = _desktopPoint(output, position, viewport);
    updateDrag(output, position, viewport);
    final rect = draft;
    _drag = null;
    draft = null;
    if (rect != null && !rect.isEmpty) {
      final source = drag.output;
      setSelection(scaleRect(rect, source.monitor.bounds.size, source.size));
      final action = mode.action;
      return action == null || adjust ? null : request(action);
    }
    if (drag.output.monitor.bounds.contains(global) &&
        (global - drag.start).distance < 4 &&
        (mode != .window || hoveredWindow != null)) {
      notifyListeners();
      return request(mode.action ?? .copy);
    }
    notifyListeners();
    return null;
  }

  Measurement? _measureDraft(FrozenOutput output, {bool snap = false}) {
    final rect = draft;
    if (rect == null || rect.isEmpty) return null;
    final size = output.size;
    return output.measureArea(
      pixelRect(scaleRect(rect, output.monitor.bounds.size, size), size),
      snap: snap,
    );
  }

  /// Ends a ruler click or drag. A dragged area snaps to nearby edges.
  Measurement? endMeasuring(
    FrozenOutput output,
    Offset position,
    Size viewport,
  ) {
    final source = _drag?.output;
    if (source == null) return null;
    updateDrag(output, position, viewport);
    if (draft != null) measurement = _measureDraft(source, snap: true);
    cancelDrag();
    return measurement;
  }

  void keepMeasurement(Measurement value) {
    keptMeasurements.add(value);
    notifyListeners();
  }

  void showCopied() {
    copied = true;
    notifyListeners();
  }

  void setRulerUnit(RulerUnit value) {
    if (busy) return;
    rulerUnit = value;
    notifyListeners();
  }

  void cancelDrag() {
    _drag = null;
    draft = null;
    notifyListeners();
  }

  void setSelection(Rect value) {
    _selection = pixelRect(value, active.size);
    message = null;
    notifyListeners();
  }

  void clearSelection() {
    _selection = null;
    message = null;
    if (_hover case final hover?) _updatePointer(hover.output, hover.position);
    notifyListeners();
  }

  FrozenOutput? _outputAt(Offset global) {
    for (final output in outputs) {
      if (output.monitor.bounds.contains(global)) return output;
    }
    return null;
  }

  Offset _outputPoint(FrozenOutput output, Offset local, Size viewport) {
    final bounds = output.monitor.bounds;
    return Offset(
      local.dx * bounds.width / viewport.width,
      local.dy * bounds.height / viewport.height,
    );
  }

  Offset _desktopPoint(FrozenOutput output, Offset local, Size viewport) =>
      output.monitor.bounds.topLeft + _outputPoint(output, local, viewport);

  // Hyprland stops at the last logical pixel. The crop edge is exclusive.
  Offset _selectionEdge(Offset point, Size size) => Offset(
    point.dx >= size.width - 1 ? size.width : point.dx,
    point.dy >= size.height - 1 ? size.height : point.dy,
  );

  CaptureRequest request(CaptureAction action) => (
    output: active,
    rect: selection ?? Offset.zero & active.size,
    action: action,
    window: mode == .window ? hoveredWindow : null,
  );

  /// Turns a click on a window or display into a selection, so text and QR
  /// codes are read from the frozen picture.
  void selectClicked() {
    if (selection != null) return;
    final bounds = active.monitor.bounds;
    final rect = hoveredWindow?.bounds.intersect(bounds);
    setSelection(
      rect == null || rect.isEmpty
          ? Offset.zero & active.size
          : scaleRect(rect.shift(-bounds.topLeft), bounds.size, active.size),
    );
  }

  void setExtraction(TextExtraction? value) {
    extraction = value;
    notifyListeners();
  }

  void setBusy(bool value, {String? error}) {
    busy = value;
    message = error;
    if (!value) extraction = null;
    notifyListeners();
  }

  /// Whether the user is using the pointer, which automatic scrolling shares.
  bool get scrollPaused =>
      _scrollPointerInUse ||
      _sinceScrollPointer.isRunning &&
          _sinceScrollPointer.elapsed < const Duration(milliseconds: 700);
  final _sinceScrollPointer = Stopwatch();
  bool _scrollPointerInUse = false;

  /// Notes pointer input by the user; [inUse] while it holds a button or rests
  /// on the scrolling panel.
  void trackScrollPointer({required bool inUse}) {
    _scrollPointerInUse = inUse;
    _sinceScrollPointer
      ..reset()
      ..start();
  }

  void setScroll(ScrollPreview? value) {
    if (value == null || value.manual) {
      _scrollPointerInUse = false;
      _sinceScrollPointer
        ..stop()
        ..reset();
    }
    scroll = value;
    notifyListeners();
  }
}
