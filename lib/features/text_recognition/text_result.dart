import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/remya_ui.dart';

import '../../l10n/l10n.dart';
import '../../src/rust_bridge/api.dart' show TextLine;
import '../capture_controls/capture_buttons.dart';
import '../capture_controls/capture_icon.dart';
import '../capture_controls/capture_labels.dart';
import '../screenshot/qr_result.dart';
import 'text_layout.dart';

List<CaptureSegment<TextLayout>> get layoutSegments => [
  CaptureSegment(TextLayout.lines, l10n.lines, icon: const CaptureIcon(.lines)),
  CaptureSegment(
    TextLayout.paragraph,
    l10n.paragraph,
    icon: const CaptureIcon(.paragraph),
  ),
  CaptureSegment(TextLayout.code, l10n.code, icon: const CaptureIcon(.code)),
];

/// Result bar shown after extracted text was copied. Changing the layout
/// copies the text again.
class TextResult extends StatefulWidget {
  const TextResult({
    super.key,
    required this.lines,
    required this.layout,
    required this.restoreSymbols,
    required this.copyError,
    required this.onCopy,
    required this.onEdit,
    required this.onOpen,
    required this.onClose,
  });

  static const double height = 110;
  static const double width = 820;

  final List<TextLine> lines;
  final TextLayout layout;
  final bool restoreSymbols;
  final String? copyError;
  final Future<void> Function(String text) onCopy;
  final ValueChanged<TextLayout> onEdit;
  final ValueChanged<Uri> onOpen;
  final VoidCallback onClose;

  @override
  State<TextResult> createState() => _TextResultState();
}

class _TextResultState extends State<TextResult> {
  late TextLayout _layout = widget.layout;
  late String? _copyError = widget.copyError;
  late String _text = _arrange();
  Timer? _expiry;
  bool _hovered = false;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _keepOpen();
  }

  @override
  void dispose() {
    _expiry?.cancel();
    super.dispose();
  }

  String _arrange() => arrangeText(
    widget.lines,
    _layout,
    restoreSymbols: widget.restoreSymbols,
  ).text;

  /// Starts the countdown again, unless the bar is in use.
  void _keepOpen() {
    _expiry?.cancel();
    // Keep a failed copy on screen so the text can still be read.
    if (_hovered || _copyError != null) return;
    _expiry = Timer(const Duration(seconds: 6), widget.onClose);
  }

  Future<void> _changeLayout(TextLayout layout) async {
    setState(() {
      _layout = layout;
      _text = _arrange();
    });
    _keepOpen();
    final text = _text;
    String? failure;
    try {
      await widget.onCopy(text);
    } catch (error) {
      failure = error.toString().replaceFirst('Bad state: ', '');
    }
    if (!mounted || text != _text) return;
    setState(() => _copyError = failure);
    _keepOpen();
  }

  void _edit() {
    _expiry?.cancel();
    widget.onEdit(_layout);
  }

  Uri? get _link => webLink(_text);

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    for (final (key, action) in [
      (LogicalKeyboardKey.escape, widget.onClose),
      (LogicalKeyboardKey.keyE, _edit),
      for (final (index, segment) in layoutSegments.indexed)
        (
          [
            LogicalKeyboardKey.digit1,
            LogicalKeyboardKey.digit2,
            LogicalKeyboardKey.digit3,
          ][index],
          () => _changeLayout(segment.value),
        ),
      if (_link case final link?)
        (LogicalKeyboardKey.keyO, () => widget.onOpen(link)),
    ]) {
      if (SingleActivator(
        key,
        includeRepeats: false,
      ).accepts(event, keyboard)) {
        action();
        return .handled;
      }
    }
    return .ignored;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final count = '\n'.allMatches(_text).length + 1;
    final lines = l10n.lineCount(count: count);
    final error = _copyError;
    final link = _link;
    return MouseRegion(
      onEnter: (_) {
        _hovered = true;
        _expiry?.cancel();
      },
      onExit: (_) {
        _hovered = false;
        _keepOpen();
      },
      child: Focus(
        autofocus: true,
        onKeyEvent: _key,
        onFocusChange: (focused) => setState(() => _focused = focused),
        child: LayoutBuilder(
          builder: (context, constraints) => Column(
            mainAxisAlignment: .end,
            spacing: 8,
            children: [
              if (_focused) _Hints(link: link != null),
              CaptureSurface(
                child: Row(
                  spacing: 8,
                  children: [
                    SizedBox.square(
                      dimension: 46,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.secondaryContainer,
                          borderRadius: .circular(12),
                        ),
                        child: IconTheme.merge(
                          data: IconThemeData(
                            color: colors.onSecondaryContainer,
                          ),
                          child: const Center(child: CaptureIcon(.extractText)),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        mainAxisSize: .min,
                        crossAxisAlignment: .start,
                        spacing: 2,
                        children: [
                          Tooltip(
                            message: error ?? '',
                            child: Text(
                              error == null
                                  ? l10n.textCopied(lines: lines)
                                  : l10n.textFoundCopyFailed,
                              style: theme.textTheme.labelLarge,
                              overflow: .ellipsis,
                            ),
                          ),
                          Text(
                            _text.trimLeft().split('\n').first,
                            maxLines: 1,
                            overflow: .ellipsis,
                            style: recognizedTextStyle(
                              context,
                              _layout,
                              theme.textTheme.bodySmall ?? const TextStyle(),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (constraints.maxWidth >= 800) ...[
                      CaptureSegmentedControl(
                        segments: layoutSegments,
                        value: _layout,
                        onChanged: _changeLayout,
                      ),
                      const CaptureDivider(),
                    ],
                    if (link != null)
                      CaptureButton(
                        label: l10n.open,
                        variant: .text,
                        icon: const CaptureIcon(.openInNew),
                        onPressed: () {
                          _expiry?.cancel();
                          widget.onOpen(link);
                        },
                      ),
                    CaptureButton(
                      label: l10n.edit,
                      variant: .text,
                      icon: const CaptureIcon(.edit),
                      onPressed: _edit,
                    ),
                    CaptureIconButton(
                      icon: .close,
                      label: l10n.dismiss,
                      shortcut: 'Esc',
                      onPressed: widget.onClose,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Hints extends StatelessWidget {
  const _Hints({required this.link});

  final bool link;

  @override
  Widget build(BuildContext context) => CaptureSurface(
    padding: const .symmetric(horizontal: 14, vertical: 7),
    child: Row(
      mainAxisSize: .min,
      spacing: 12,
      children: [
        for (final (index, segment) in layoutSegments.indexed)
          CaptureHint('${index + 1}', segment.label),
        if (link) CaptureHint('O', l10n.open),
        CaptureHint('E', l10n.edit),
        CaptureHint('Esc', l10n.dismiss),
      ],
    ),
  );
}

/// Prose uses the shared display fonts. Code uses the shared monospace fonts,
/// with those display fonts behind them so missing glyphs still match.
TextStyle recognizedTextStyle(
  BuildContext context,
  TextLayout layout,
  TextStyle metrics,
) {
  final fonts = RemyaFonts.of(context);
  final family = layout == TextLayout.code
      ? fonts.monospace
      : TextStyle(
          fontFamily: fonts.display.first,
          fontFamilyFallback: fonts.display.sublist(1),
        );
  return metrics.copyWith(
    fontFamily: family.fontFamily,
    fontFamilyFallback: family.fontFamilyFallback,
  );
}
