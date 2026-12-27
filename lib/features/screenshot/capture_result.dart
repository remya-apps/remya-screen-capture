import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../capture_controls/capture_buttons.dart';
import '../capture_controls/capture_icon.dart';

class CaptureResult extends StatefulWidget {
  const CaptureResult._({
    required this.image,
    required this.copyError,
    required this.onCopy,
    required this.onSave,
    required this.onEdit,
    required this.onClose,
  });

  static Future<CaptureResult> copyScreenshot({
    required ui.Image image,
    required Future<void> Function() onCopy,
    required Future<String> Function() onSave,
    required VoidCallback onEdit,
    required VoidCallback onClose,
  }) async => CaptureResult._(
    image: image,
    copyError: await _copy(onCopy),
    onCopy: onCopy,
    onSave: onSave,
    onEdit: onEdit,
    onClose: onClose,
  );

  final ui.Image image;
  final String? copyError;
  final Future<void> Function() onCopy;
  final Future<String> Function() onSave;
  final VoidCallback onEdit;
  final VoidCallback onClose;

  static Future<String?> _copy(Future<void> Function() copy) async {
    try {
      await copy();
      return null;
    } catch (error) {
      return _actionError(error);
    }
  }

  @override
  State<CaptureResult> createState() => _CaptureResultState();
}

class _CaptureResultState extends State<CaptureResult> {
  late String? _copyError;
  String? _saveError;
  String? _path;
  Timer? _expiry;
  bool _busy = false;
  bool _hovered = false;
  bool _focused = false;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _copyError = widget.copyError;
    _scheduleExpiry();
  }

  @override
  void dispose() {
    _expiry?.cancel();
    super.dispose();
  }

  void _scheduleExpiry() {
    _expiry?.cancel();
    if (!_busy &&
        !_hovered &&
        !_focused &&
        !_leaving &&
        _copyError == null &&
        _saveError == null) {
      _expiry = Timer(const Duration(seconds: 4), () => _leave(widget.onClose));
    }
  }

  bool _beginAction() {
    if (_busy || _leaving) return false;
    _expiry?.cancel();
    setState(() => _busy = true);
    return true;
  }

  void _endAction(VoidCallback update) {
    if (!mounted) return;
    setState(() {
      update();
      _busy = false;
    });
    _scheduleExpiry();
  }

  Future<void> _retryCopy() async {
    if (_copyError == null || !_beginAction()) return;
    final error = await CaptureResult._copy(widget.onCopy);
    _endAction(() => _copyError = error);
  }

  Future<void> _save() async {
    if (_path != null || !_beginAction()) return;
    try {
      final path = await widget.onSave();
      _endAction(() {
        _path = path;
        _saveError = null;
      });
    } catch (error) {
      _endAction(() => _saveError = _actionError(error));
    }
  }

  void _leave(VoidCallback action) {
    if (_busy || _leaving) return;
    _leaving = true;
    _expiry?.cancel();
    action();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final image = widget.image;
    final path = _path;
    final label = switch ((_copyError, _saveError, path)) {
      (_, String(), _) => l10n.saveFailed,
      (String(), _, String()) => l10n.savedCopyFailed,
      (String(), _, _) => l10n.copyFailed,
      (_, _, String()) => l10n.copiedAndSaved,
      _ => l10n.copiedToClipboard,
    };
    final size = 'PNG (${image.width} × ${image.height})';
    final details = path == null ? size : '$size, $path';
    final bar = CaptureSurface(
      child: Row(
        spacing: 8,
        children: [
          ClipRRect(
            borderRadius: .circular(8),
            child: RawImage(image: image, fit: .cover, width: 92, height: 46),
          ),
          Expanded(
            child: Column(
              mainAxisSize: .min,
              crossAxisAlignment: .start,
              spacing: 2,
              children: [
                Tooltip(
                  message: [
                    if (_copyError case final error?)
                      l10n.copyFailedBecause(error: error),
                    if (_saveError case final error?)
                      l10n.saveFailedBecause(error: error),
                  ].join('\n'),
                  child: Text(
                    label,
                    style: theme.textTheme.labelLarge,
                    overflow: .ellipsis,
                  ),
                ),
                Tooltip(
                  message: details,
                  child: Text(
                    details,
                    maxLines: 1,
                    overflow: .ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          if (_copyError != null)
            CaptureIconButton(
              icon: .copy,
              label: l10n.retryCopy,
              onPressed: _busy ? null : _retryCopy,
            ),
          CaptureButton(
            label: l10n.edit,
            icon: const CaptureIcon(.edit),
            variant: .tonal,
            onPressed: _busy ? null : () => _leave(widget.onEdit),
          ),
          if (path == null)
            CaptureButton(
              label: _saveError == null ? l10n.save : l10n.retrySave,
              icon: const CaptureIcon(.save),
              onPressed: _busy ? null : _save,
            ),
          CaptureIconButton(
            icon: .close,
            label: l10n.dismiss,
            onPressed: _busy ? null : () => _leave(widget.onClose),
          ),
        ],
      ),
    );
    return Shortcuts(
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
      },
      child: Actions(
        actions: {
          DismissIntent: CallbackAction<DismissIntent>(
            onInvoke: (_) {
              _leave(widget.onClose);
              return null;
            },
          ),
        },
        child: Focus(
          autofocus: true,
          child: MouseRegion(
            onEnter: (_) {
              _hovered = true;
              _scheduleExpiry();
            },
            onExit: (_) {
              _hovered = false;
              _scheduleExpiry();
            },
            child: Focus(
              canRequestFocus: false,
              onFocusChange: (focused) {
                _focused = focused;
                _scheduleExpiry();
              },
              child: bar,
            ),
          ),
        ),
      ),
    );
  }
}

String _actionError(Object error) =>
    error.toString().replaceFirst('Bad state: ', '');
