part of 'image_editor.dart';

/// Size slider with an in-place editable value, shared by every sized tool.
class _SizeField extends StatefulWidget {
  const _SizeField({
    required this.editor,
    required this.style,
    required this.tool,
    required this.min,
    required this.max,
  });

  final _ImageEditorState editor;
  final _Style style;
  final _Tool tool;
  final double min;
  final double max;

  @override
  State<_SizeField> createState() => _SizeFieldState();
}

class _SizeFieldState extends State<_SizeField> {
  final _focus = FocusNode(debugLabel: 'Size value');
  late final _text = TextEditingController(text: _digits);

  String get _digits => '${widget.style.size.round()}';

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (_focus.hasFocus) {
        _text.selection = TextSelection(
          baseOffset: 0,
          extentOffset: _text.text.length,
        );
      } else {
        _apply();
      }
      setState(() {});
    });
  }

  @override
  void didUpdateWidget(_SizeField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_focus.hasFocus && _text.text != _digits) _text.text = _digits;
  }

  @override
  void dispose() {
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  /// Applies a typed size, or restores the current one if it is not valid.
  void _apply() {
    final value = int.tryParse(_text.text.trim())?.toDouble();
    final style = widget.editor._style;
    if (value != null &&
        // Typed sizes may go past the slider; the field allows up to 999.
        value >= 1 &&
        value != style.size) {
      widget.editor._changeStyle(style.copyWith(size: value));
    }
    _text.text = '${widget.editor._style.size.round()}';
  }

  /// Steps the typed value and applies it at once, like a number field.
  void _step(int delta) {
    final current =
        int.tryParse(_text.text.trim()) ?? widget.editor._style.size.round();
    final next = (current + delta).clamp(1, 999);
    _text.value = TextEditingValue(
      text: '$next',
      selection: .collapsed(offset: '$next'.length),
    );
    final style = widget.editor._style;
    if (next != style.size) {
      widget.editor._changeStyle(style.copyWith(size: next.toDouble()));
    }
  }

  void _leave({bool apply = true}) {
    if (!apply) _text.text = _digits;
    widget.editor._focus.requestFocus();
  }

  static const _cursorWidth = 2.0;

  /// Fits the longest value so the toolbar never shifts as digits change.
  static double _digitsWidth(TextStyle? style) {
    final painter = TextPainter(
      text: TextSpan(text: '000', style: style),
      textDirection: .ltr,
    )..layout();
    // RenderEditable reserves the cursor width and a one-pixel gap.
    final width = painter.width + _cursorWidth + 1;
    painter.dispose();
    return width;
  }

  String _describe(double value) {
    final size = '${value.round()} px';
    if (widget.tool != .mosaic) return size;
    return widget.style.mosaic == .blur
        ? l10n.blurRadius(size: size)
        : l10n.blockSize(size: size);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // Tabular figures give every digit the same advance width.
    final textStyle = Theme.of(context).textTheme.titleSmall?.copyWith(
      fontSize: 15,
      color: colors.onSurface,
      fontFeatures: const [.tabularFigures()],
    );
    final editing = _focus.hasFocus;
    final editor = widget.editor;
    return Row(
      mainAxisSize: .min,
      spacing: 8,
      children: [
        SizedBox(
          width: 160,
          child: Listener(
            onPointerDown: (_) =>
                editor._styleGestureRevision = editor._revision,
            onPointerUp: (_) => editor._styleGestureRevision = null,
            onPointerCancel: (_) => editor._styleGestureRevision = null,
            child: CaptureSlider(
              label: l10n.size,
              value: widget.style.size.clamp(widget.min, widget.max),
              min: widget.min,
              max: widget.max,
              onChanged: (value) {
                final size = value.roundToDouble();
                if (size != widget.style.size) {
                  editor._changeStyle(widget.style.copyWith(size: size));
                }
              },
              formatValue: _describe,
            ),
          ),
        ),
        // Fixed width with right-aligned digits keeps "px" in place.
        GestureDetector(
          onTap: _focus.requestFocus,
          child: MouseRegion(
            cursor: SystemMouseCursors.text,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              padding: const .symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                // Always filled so short values read as a field, not a gap.
                color: colors.surfaceContainerHighest,
                // Fully rounded like the segmented buttons beside it.
                borderRadius: .circular(100),
                border: Border.all(
                  color: editing ? colors.primary : Colors.transparent,
                  width: 2,
                ),
              ),
              child: Row(
                mainAxisSize: .min,
                spacing: 4,
                children: [
                  SizedBox(
                    width: _digitsWidth(textStyle),
                    child: CallbackShortcuts(
                      bindings: {
                        const SingleActivator(
                          .escape,
                          includeRepeats: false,
                        ): () =>
                            _leave(apply: false),
                        const SingleActivator(.arrowUp): () => _step(1),
                        const SingleActivator(.arrowDown): () => _step(-1),
                        const SingleActivator(.arrowUp, shift: true): () =>
                            _step(10),
                        const SingleActivator(.arrowDown, shift: true): () =>
                            _step(-10),
                      },
                      child: TextField(
                        focusNode: _focus,
                        controller: _text,
                        style: textStyle,
                        textAlign: .end,
                        keyboardType: .number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(3),
                        ],
                        cursorColor: colors.primary,
                        cursorWidth: _cursorWidth,
                        decoration: const InputDecoration.collapsed(
                          hintText: null,
                        ),
                        onSubmitted: (_) => _leave(),
                        onTapOutside: (_) {
                          if (_focus.hasFocus) _leave();
                        },
                      ),
                    ),
                  ),
                  Text(
                    'px',
                    style: textStyle?.copyWith(color: colors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
