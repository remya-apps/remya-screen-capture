import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_client/settings_contract.dart';
import 'package:remya_ui/preview_ui.dart';

import '../../src/rust_bridge/api.dart' show TextLine;
import '../capture_controls/capture_buttons.dart';
import '../capture_controls/capture_icon.dart';
import '../capture_controls/capture_labels.dart';
import 'text_layout.dart';
import 'text_models.dart';
import 'text_result.dart';

/// Shows extracted text next to its picture for corrections.
class TextReviewPanel extends StatefulWidget {
  const TextReviewPanel({
    super.key,
    required this.png,
    required this.imageSize,
    required this.lines,
    required this.layout,
    required this.restoreSymbols,
    required this.model,
    required this.models,
    this.error,
    required this.onRecognize,
    required this.onCopy,
    required this.onOpenSettings,
    required this.onClose,
    required this.onMoveWindow,
  });

  static const size = Size(1080, 640);

  final Uint8List png;
  final Size imageSize;
  final List<TextLine> lines;
  final TextLayout layout;
  final bool restoreSymbols;
  final TextModel model;

  /// Installed models, including [model].
  final List<TextModel> models;
  final String? error;
  final Future<List<TextLine>> Function(TextModel model) onRecognize;
  final Future<void> Function(String text) onCopy;
  final Future<void> Function() onOpenSettings;
  final VoidCallback onClose;
  final VoidCallback onMoveWindow;

  @override
  State<TextReviewPanel> createState() => _TextReviewPanelState();
}

class _TextReviewPanelState extends State<TextReviewPanel> {
  final _focus = FocusNode(debugLabel: 'Extracted text');
  late List<TextLine> _lines = widget.lines;
  late TextLayout _layout = widget.layout;
  late TextModel _model = widget.model;
  late ArrangedText _arranged = _arrange();
  late final _text = _ReviewController(_arranged);
  late String? _error = widget.error;
  bool _busy = false;
  bool _copied = false;
  Timer? _feedback;

  /// The editor text last sent for highlighting, after edits settle.
  late String _settled = _text.text;
  Timer? _settle;

  @override
  void initState() {
    super.initState();
    _text.addListener(_onEdit);
  }

  void _onEdit() {
    if (_text.text == _settled) return;
    _settle?.cancel();
    _settle = Timer(const Duration(milliseconds: 150), () {
      if (mounted) setState(() => _settled = _text.text);
    });
  }

  /// Highlights only the code layout, where the detector has real code.
  CodeHighlight? _highlight() {
    if (_layout != .code) return null;
    return RemyaCodeHighlighter.maybeOf(context)?.lookup((
      text: _settled,
      path: null,
      language: null,
      dark: Theme.of(context).brightness == .dark,
    ));
  }

  @override
  void dispose() {
    _settle?.cancel();
    _feedback?.cancel();
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  ArrangedText _arrange() =>
      arrangeText(_lines, _layout, restoreSymbols: widget.restoreSymbols);

  void _replaceText() {
    _arranged = _arrange();
    // An ordinary edit, so undo brings manual corrections back.
    _text.show(_arranged);
    _copied = false;
    _focus.requestFocus();
  }

  void _changeLayout(TextLayout layout) => setState(() {
    _layout = layout;
    _replaceText();
  });

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error.toString().replaceFirst('Bad state: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _changeModel(TextModel model) => unawaited(
    _run(() async {
      final lines = await widget.onRecognize(model);
      if (!mounted) return;
      if (lines.isEmpty) throw StateError('${model.product} found no text');
      setState(() {
        _model = model;
        _lines = lines;
        _replaceText();
      });
    }),
  );

  void _nextModel() {
    final models = widget.models;
    if (models.length < 2) return;
    _changeModel(models[(models.indexOf(_model) + 1) % models.length]);
  }

  void _copy({bool close = false}) {
    final selection = _text.selection;
    final text = close || !selection.isValid || selection.isCollapsed
        ? _text.text
        : selection.textInside(_text.text);
    unawaited(
      _run(() async {
        await widget.onCopy(text);
        if (!mounted) return;
        if (close) {
          widget.onClose();
          return;
        }
        setState(() => _copied = true);
        _feedback?.cancel();
        _feedback = Timer(const Duration(milliseconds: 1200), () {
          if (mounted) setState(() => _copied = false);
        });
      }),
    );
  }

  void _selectUncertain(int step) {
    final marks = _text.uncertain;
    if (marks.isEmpty) return;
    final at = _text.selection.isValid ? _text.selection.start : 0;
    final next = step > 0
        ? marks.firstWhere((mark) => mark.start > at, orElse: () => marks.first)
        : marks.lastWhere((mark) => mark.start < at, orElse: () => marks.last);
    _text.selection = TextSelection(
      baseOffset: next.start,
      extentOffset: next.end,
    );
    _focus.requestFocus();
  }

  void _selectLine(int line) {
    for (final source in _arranged.sources) {
      if (source.line == line && _text.text == _arranged.text) {
        _text.selection = TextSelection(
          baseOffset: source.start,
          extentOffset: source.end,
        );
        _focus.requestFocus();
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final error = _error;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(.escape, includeRepeats: false): widget.onClose,
        const SingleActivator(.enter, control: true): () => _copy(close: true),
        const SingleActivator(.keyC, control: true): _copy,
        const SingleActivator(.keyM, control: true): _nextModel,
        const SingleActivator(.f8): () => _selectUncertain(1),
        const SingleActivator(.f8, shift: true): () => _selectUncertain(-1),
        for (final (index, key) in const [
          LogicalKeyboardKey.digit1,
          LogicalKeyboardKey.digit2,
          LogicalKeyboardKey.digit3,
        ].indexed)
          SingleActivator(key, control: true): () =>
              _changeLayout(layoutSegments[index].value),
      },
      child: Material(
        color: colors.surfaceContainer,
        child: Padding(
          padding: const .all(17),
          child: Column(
            crossAxisAlignment: .stretch,
            spacing: 14,
            children: [
              _header(theme),
              Expanded(
                child: Row(
                  crossAxisAlignment: .stretch,
                  spacing: 12,
                  children: [
                    Expanded(
                      flex: 46,
                      child: ListenableBuilder(
                        listenable: _text,
                        builder: (context, _) => _Picture(
                          png: widget.png,
                          imageSize: widget.imageSize,
                          lines: _lines,
                          current: _text.currentLine,
                          onLine: _selectLine,
                        ),
                      ),
                    ),
                    Expanded(flex: 54, child: _editor(colors)),
                  ],
                ),
              ),
              if (error != null)
                Text(
                  error,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.error,
                  ),
                ),
              _actions(colors),
              Wrap(
                spacing: 14,
                runSpacing: 4,
                children: [
                  const CaptureHint('Ctrl+Enter', 'Copy & close'),
                  const CaptureHint('Ctrl+C', 'Copy selection or all'),
                  const CaptureHint('Ctrl+1–3', 'Layout'),
                  const CaptureHint('F8', 'Next uncertain'),
                  if (widget.models.length > 1)
                    const CaptureHint('Ctrl+M', 'Model'),
                  const CaptureHint('Esc', 'Close'),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(ThemeData theme) {
    final colors = theme.colorScheme;
    return Row(
      spacing: 8,
      children: [
        Expanded(
          child: Listener(
            behavior: .opaque,
            onPointerDown: (event) {
              if (event.buttons == kPrimaryButton) widget.onMoveWindow();
            },
            child: Row(
              spacing: 12,
              children: [
                SizedBox.square(
                  dimension: 40,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: .circular(14),
                    ),
                    child: IconTheme.merge(
                      data: IconThemeData(color: colors.onPrimaryContainer),
                      child: const Center(child: CaptureIcon(.extractText)),
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: .start,
                    children: [
                      Text(
                        'Extracted text',
                        style: theme.textTheme.titleMedium,
                        overflow: .ellipsis,
                      ),
                      Text(
                        '${_lines.length} '
                        '${_lines.length == 1 ? 'line' : 'lines'}'
                        ' · ${_model.product}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                        overflow: .ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        CaptureSegmentedControl(
          segments: layoutSegments,
          value: _layout,
          onChanged: _busy ? null : _changeLayout,
        ),
        CaptureIconButton(
          icon: .settings,
          label: 'Text recognition settings',
          onPressed: _busy ? null : () => _run(widget.onOpenSettings),
        ),
        CaptureIconButton(
          icon: .close,
          label: 'Close',
          shortcut: 'Esc',
          onPressed: widget.onClose,
        ),
      ],
    );
  }

  Widget _editor(ColorScheme colors) {
    final highlight = _text.highlight = switch (_highlight()) {
      final result? => (text: _settled, result: result),
      null => null,
    };
    final theme = highlight?.result.theme;
    return TextField(
      controller: _text,
      focusNode: _focus,
      autofocus: true,
      readOnly: _busy,
      expands: true,
      maxLines: null,
      textAlignVertical: .top,
      style: recognizedTextStyle(
        context,
        _layout,
        (Theme.of(context).textTheme.bodyMedium ?? const TextStyle()).copyWith(
          fontSize: 13,
          height: 1.6,
          color: theme == null ? null : Color(theme.foreground),
        ),
      ),
      decoration: InputDecoration(
        filled: true,
        fillColor: theme == null
            ? colors.surfaceContainerLowest
            : Color(theme.background),
        counterText: highlight?.result.language,
        contentPadding: const .all(16),
        border: OutlineInputBorder(
          borderSide: .none,
          borderRadius: .circular(20),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: BorderSide(color: colors.primary),
          borderRadius: .circular(20),
        ),
      ),
    );
  }

  Widget _actions(ColorScheme colors) => Row(
    spacing: 8,
    children: [
      ListenableBuilder(
        listenable: _text,
        builder: (context, _) {
          final count = _text.uncertain.length;
          if (count == 0) return const SizedBox.shrink();
          return Tooltip(
            message: 'Characters the model was not sure about',
            child: ActionChip(
              avatar: Icon(
                Icons.warning_rounded,
                size: 18,
                color: colors.tertiary,
              ),
              label: Text('$count uncertain'),
              onPressed: () => _selectUncertain(1),
            ),
          );
        },
      ),
      if (widget.models.length > 1)
        CaptureDropdown<TextModel>(
          label: 'Recognition model',
          options: {for (final model in widget.models) model: model.product},
          value: _model,
          onChanged: _changeModel,
        ),
      if (_busy)
        const SizedBox.square(
          dimension: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      const Spacer(),
      CaptureButton(
        label: _copied ? 'Copied' : 'Copy',
        icon: CaptureIcon(_copied ? .check : .copy),
        variant: .tonal,
        onPressed: _busy ? null : _copy,
      ),
      CaptureButton(
        label: 'Copy & close',
        icon: const CaptureIcon(.check),
        onPressed: _busy ? null : () => _copy(close: true),
      ),
    ],
  );
}

/// Underlines uncertain characters until the text around them is edited.
class _ReviewController extends TextEditingController {
  _ReviewController(ArrangedText arranged) : super(text: arranged.text) {
    _arranged = arranged;
    selection = const TextSelection.collapsed(offset: 0);
  }

  late ArrangedText _arranged;

  /// Core's highlight of [text] when it was taken; ignored once edits move
  /// past it.
  ({String text, CodeHighlight result})? highlight;

  void show(ArrangedText arranged) {
    _arranged = arranged;
    value = TextEditingValue(
      text: arranged.text,
      selection: const TextSelection.collapsed(offset: 0),
    );
  }

  /// Marks before the first edit keep their offsets; later ones shift with
  /// the edit, and marks inside it are gone.
  List<({int start, int end})> get uncertain {
    final original = _arranged.text;
    final shortest = math.min(original.length, text.length);
    var prefix = 0;
    while (prefix < shortest && original[prefix] == text[prefix]) {
      prefix++;
    }
    var suffix = 0;
    while (suffix < shortest - prefix &&
        original[original.length - 1 - suffix] ==
            text[text.length - 1 - suffix]) {
      suffix++;
    }
    final shift = text.length - original.length;
    return [
      for (final mark in _arranged.uncertain)
        if (mark.end <= prefix)
          mark
        else if (mark.start >= original.length - suffix)
          (start: mark.start + shift, end: mark.end + shift),
    ];
  }

  int? get currentLine => text == _arranged.text && selection.isValid
      ? _arranged.lineAt(selection.extentOffset)
      : null;

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final marks = uncertain;
    final styles = _codeStyles(Theme.of(context).colorScheme);
    if ((marks.isEmpty && styles == null) ||
        value.isComposingRangeValid && withComposing) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: withComposing,
      );
    }
    final color = Theme.of(context).colorScheme.tertiary;
    // Uncertain characters keep the code color and add the underline.
    final marked = TextStyle(
      color: styles == null ? color : null,
      decoration: .underline,
      decorationColor: color,
    );
    final cuts = {
      0,
      text.length,
      for (final mark in marks) ...[mark.start, mark.end],
      ...?styles?.map((piece) => piece.start),
    }.toList()..sort();
    final children = <TextSpan>[];
    var piece = 0;
    for (final (i, start) in cuts.indexed.take(cuts.length - 1)) {
      final end = cuts[i + 1];
      if (start == end) continue;
      while (styles != null &&
          piece + 1 < styles.length &&
          styles[piece + 1].start <= start) {
        piece++;
      }
      final inMark = marks.any((m) => m.start <= start && end <= m.end);
      final code = styles?[piece].style;
      children.add(
        TextSpan(
          text: text.substring(start, end),
          style: inMark ? (code ?? const TextStyle()).merge(marked) : code,
        ),
      );
    }
    return TextSpan(style: style, children: children);
  }

  /// Start offsets and styles of the highlight, when it still matches [text].
  List<({int start, TextStyle style})>? _codeStyles(ColorScheme colors) {
    final highlight = this.highlight;
    if (highlight == null ||
        highlight.text != text ||
        highlight.result.language == null) {
      return null;
    }
    final result = highlight.result;
    final pieces = <({int start, TextStyle style})>[];
    var at = 0;
    for (final (index, line) in result.lines.indexed) {
      if (index > 0) at++; // the newline
      for (final (piece, style) in line) {
        pieces.add((
          start: at,
          style: remyaCodeTextStyle(result.styles[style], colors),
        ));
        at += piece.length;
      }
    }
    // Core splits lines like the editor; anything else is a stale reply.
    if (at != text.length && at + 1 != text.length) return null;
    return pieces.isEmpty ? null : pieces;
  }
}

/// The captured picture with its text lines; clicking one selects its text.
class _Picture extends StatelessWidget {
  const _Picture({
    required this.png,
    required this.imageSize,
    required this.lines,
    required this.current,
    required this.onLine,
  });

  final Uint8List png;
  final Size imageSize;
  final List<TextLine> lines;
  final int? current;
  final ValueChanged<int> onLine;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: .circular(20),
      child: ColoredBox(
        color: colors.surfaceContainerLowest,
        child: Padding(
          padding: const .all(12),
          child: InteractiveViewer(
            maxScale: 8,
            child: Center(
              child: AspectRatio(
                aspectRatio: imageSize.aspectRatio,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final scale = constraints.maxWidth / imageSize.width;
                    return Stack(
                      fit: .expand,
                      children: [
                        Image.memory(
                          png,
                          fit: .fill,
                          gaplessPlayback: true,
                          filterQuality: .medium,
                        ),
                        for (final (index, line) in lines.indexed)
                          Positioned(
                            left: line.region.x * scale,
                            top: line.region.y * scale,
                            width: line.region.width * scale,
                            height: line.region.height * scale,
                            child: _LineBox(
                              selected: index == current,
                              onPressed: () => onLine(index),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LineBox extends StatelessWidget {
  const _LineBox({required this.selected, required this.onPressed});

  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: .opaque,
        onTap: onPressed,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: primary.withValues(alpha: selected ? .25 : .08),
            borderRadius: .circular(3),
            border: selected ? .all(color: primary) : null,
          ),
        ),
      ),
    );
  }
}
