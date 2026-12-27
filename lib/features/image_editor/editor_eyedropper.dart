part of 'image_editor.dart';

/// Picks annotation colors from the original pixels of the current crop.
mixin _Eyedropper on State<ImageEditor> {
  final _recent = <Color>[];
  bool _picking = false;

  /// The unsaved color of the color dialog that picking returns to.
  Color? _dialogColor;
  ByteData? _pixels;
  int _loupeZoom = 12;
  ColorFormat _colorFormat = .hex;

  FocusNode get _focus;
  FocusNode get _textFocus;
  ValueNotifier<Offset?> get _cursor;
  _Drag? get _drag;
  set _pan(Offset pan);
  bool get _typing;
  _Style get _style;
  void _changeStyle(_Style style);
  void _notify(String message);

  Future<void> _chooseColor([Color? initial]) async {
    if (_picking) setState(_stopPicking);
    final color = await showCaptureColorPicker(
      context,
      color: initial ?? _style.color,
      recentColors: _recent,
      onEyedropper: (color) => _startPicking(dialogColor: color),
    );
    if (mounted && color != null) _useColor(color);
  }

  void _useColor(Color color) {
    _recent.remove(color);
    _recent.insert(0, color);
    if (_recent.length > 5) _recent.removeLast();
    _changeStyle(_style.copyWith(color: color));
  }

  Future<void> _startPicking({Color? dialogColor}) async {
    setState(() {
      _picking = true;
      _dialogColor = dialogColor;
    });
    // Keys must not reach unfinished annotation text while picking.
    _textFocus.skipTraversal = true;
    _focus.requestFocus();
    if (_pixels != null) return;
    try {
      final pixels = await widget.image.toByteData();
      if (!mounted) return;
      if (pixels == null) throw StateError('The image has no pixel data.');
      setState(() => _pixels = pixels);
    } catch (error) {
      if (!mounted) return;
      if (_picking) _endPicking();
      _notify(l10n.couldNotReadTheImageColors(error: error));
    }
  }

  void _stopPicking() {
    _picking = false;
    _dialogColor = null;
    _textFocus.skipTraversal = false;
  }

  void _endPicking([Color? picked]) {
    final dialogColor = _dialogColor;
    setState(_stopPicking);
    (_typing ? _textFocus : _focus).requestFocus();
    if (dialogColor != null) {
      _chooseColor(picked ?? dialogColor);
    } else if (picked != null) {
      _useColor(picked);
    }
  }

  void _applyPick(_View view) {
    final pixel = _pixelAt(view, _cursor.value);
    if (pixel != null) _endPicking(_colorAt(pixel));
  }

  Offset? _pixelAt(_View view, Offset? position) {
    if (_pixels == null || position == null) return null;
    final point = view.toImage(position);
    if (!view.crop.contains(point)) return null;
    return Offset(point.dx.floorToDouble(), point.dy.floorToDouble());
  }

  Color _colorAt(Offset pixel) {
    final pixels = _pixels!;
    final i = (pixel.dy.toInt() * widget.image.width + pixel.dx.toInt()) * 4;
    return .fromARGB(
      255,
      pixels.getUint8(i),
      pixels.getUint8(i + 1),
      pixels.getUint8(i + 2),
    );
  }

  String? _pickValue(_View view, Offset? position) {
    final pixel = _picking ? _pixelAt(view, position) : null;
    return pixel == null ? null : _colorFormat.format(_colorAt(pixel));
  }

  Future<void> _copyPickValue(_View view) async {
    final value = _pickValue(view, _cursor.value);
    final copy = widget.onCopyText;
    if (value == null || copy == null) return;
    try {
      await copy(value);
      if (mounted) _notify(l10n.copied(value: value));
    } catch (error) {
      if (mounted) _notify(l10n.copyFailedWithError(error: error));
    }
  }

  void _cycleColorFormat() {
    const formats = <ColorFormat>[.hex, .rgb, .hsl, .oklch];
    setState(() {
      _colorFormat =
          formats[(formats.indexOf(_colorFormat) + 1) % formats.length];
    });
  }

  void _zoomLoupe(bool increase) {
    const levels = [4, 6, 8, 12, 16, 24, 32];
    final index = levels.indexOf(_loupeZoom) + (increase ? 1 : -1);
    setState(() => _loupeZoom = levels[index.clamp(0, levels.length - 1)]);
  }

  void _nudgePick(_View view, Offset delta) {
    final crop = view.crop;
    final center = Offset(
      crop.center.dx.floorToDouble(),
      crop.center.dy.floorToDouble(),
    );
    final pixel = _clampPoint(
      (_pixelAt(view, _cursor.value) ?? center) + delta,
      Rect.fromLTRB(crop.left, crop.top, crop.right - 1, crop.bottom - 1),
    );
    final screen = view.toScreen(pixel + const Offset(.5, .5));
    final visible = _clampPoint(screen, Offset.zero & view.size);
    if (visible != screen) {
      setState(() => _pan = view.pan + visible - screen);
    }
    _cursor.value = visible;
  }

  KeyEventResult _onPickKey(KeyEvent event, _View view) {
    if (_drag != null) return .ignored;
    final keyboard = HardwareKeyboard.instance;
    bool pressed(LogicalKeyboardKey key, {bool control = false}) =>
        SingleActivator(
          key,
          control: control,
          includeRepeats: false,
        ).accepts(event, keyboard);

    final nudge = _cropNudges[event.logicalKey];
    if (nudge != null &&
        !keyboard.isControlPressed &&
        !keyboard.isAltPressed &&
        !keyboard.isMetaPressed) {
      _nudgePick(view, nudge * (keyboard.isShiftPressed ? 10 : 1));
    } else if (pressed(.escape) || pressed(.keyI)) {
      _endPicking();
    } else if (_focus.hasPrimaryFocus &&
        (pressed(.enter) || pressed(.numpadEnter) || pressed(.space))) {
      _applyPick(view);
    } else if (pressed(.keyF)) {
      _cycleColorFormat();
    } else if (pressed(.keyC, control: true)) {
      _copyPickValue(view);
    } else {
      return .ignored;
    }
    return .handled;
  }

  Widget _loupe(_View view) => ValueListenableBuilder(
    valueListenable: _cursor,
    builder: (context, position, child) {
      final pixel = _pixelAt(view, position);
      if (pixel == null) return const SizedBox.shrink();
      return ColorLoupe(
        bounds: view.crop,
        colorAt: _colorAt,
        pointer: position!,
        pixel: pixel,
        position: pixel - view.crop.topLeft,
        viewport: view.size,
        zoom: _loupeZoom,
        format: _colorFormat,
        uppercase: true,
      );
    },
  );
}

class _EyedropperHints extends StatelessWidget {
  const _EyedropperHints();

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: _FloatingTools(
      radius: 20,
      child: Wrap(
        alignment: .center,
        spacing: 12,
        runSpacing: 6,
        children: [
          for (final (key, label) in [
            (l10n.clickEnter, l10n.apply),
            ('Ctrl+C', l10n.copyValue),
            ('F', l10n.format),
            (l10n.scroll, l10n.zoom),
            ('←↑→↓', l10n.nudge1Px),
            ('Esc', l10n.cancel),
          ])
            Row(
              mainAxisSize: .min,
              spacing: 6,
              children: [
                CaptureKeycap(key),
                Text(label, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
        ],
      ),
    ),
  );
}
