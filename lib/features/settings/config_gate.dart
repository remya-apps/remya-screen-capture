import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_client/remya_client.dart';
import 'package:remya_ui/remya_ui.dart';

import '../../capture_windows.dart';
import '../capture_controls/capture_buttons.dart';
import 'config_errors.dart';

/// Reports rejected settings in a window before it starts a capture session.
class ConfigGate extends StatefulWidget {
  const ConfigGate({
    super.key,
    required this.preferences,
    required this.builder,
    required this.onHeldUp,
    this.onFinished,
    this.onStartupRetryChanged,
  });

  final AppPreferences preferences;
  final WidgetBuilder builder;

  /// Runs before a session that starts after the window was shown.
  final Future<void> Function() onHeldUp;
  final Future<void> Function()? onFinished;
  final ValueChanged<VoidCallback?>? onStartupRetryChanged;

  @override
  State<ConfigGate> createState() => _ConfigGateState();
}

class _ConfigGateState extends State<ConfigGate> with WidgetsBindingObserver {
  List<String> _errors = const [];
  int? _window;
  bool _ready = false;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_check());
  }

  @override
  void dispose() {
    clearCaptureWindowEventHandler(_nativeEvent);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Shows the window's content once its view exists.
  @override
  void didChangeMetrics() => setState(() {});

  Future<void> _check() async {
    final errors = await readConfigErrors(widget.preferences);
    if (!mounted || _leaving) return;
    if (errors.isEmpty) return _continue();
    debugPrint('Screen Capture settings are invalid.\n${errors.join('\n')}');
    try {
      setCaptureWindowEventHandler(_nativeEvent);
      final id = _window ?? await openCaptureWindow('editor');
      if (!mounted) return;
      setState(() {
        _window = id;
        _errors = errors;
      });
      await changeCaptureWindow('show', id);
      // Running the same command again picks up a repaired file.
      widget.onStartupRetryChanged?.call(() => unawaited(_check()));
    } catch (error) {
      debugPrint('Showing the configuration error: $error');
      await _continue();
    }
  }

  Future<Object?> _nativeEvent(MethodCall call) async {
    if (call.method == 'closeRequested' || call.method == 'closed') {
      await _quit();
    }
    return null;
  }

  Future<void> _continue() async {
    if (_leaving) return;
    _leaving = true;
    widget.onStartupRetryChanged?.call(null);
    if (await _closeWindow()) {
      await widget.onHeldUp();
      // Keeps the closing animation out of the picture.
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    if (!mounted) return;
    setState(() => _ready = true);
    // No view is visible yet to drive a normal frame.
    WidgetsBinding.instance.scheduleWarmUpFrame();
  }

  Future<void> _quit() async {
    if (_leaving) return;
    _leaving = true;
    await _closeWindow();
    if (widget.onFinished case final finish?) {
      await finish();
    } else {
      await captureWindows.invokeMethod<void>('quit');
    }
  }

  /// Whether there was a window.
  Future<bool> _closeWindow() async {
    final id = _window;
    if (id == null) return false;
    clearCaptureWindowEventHandler(_nativeEvent);
    if (mounted) setState(() => _window = null);
    try {
      await changeCaptureWindow('close', id);
    } catch (error) {
      debugPrint('Closing the configuration error: $error');
    }
    return true;
  }

  @override
  Widget build(BuildContext context) => _ready
      ? widget.builder(context)
      : CaptureViews({
          ?_window: ConfigErrorView(
            errors: _errors,
            path: captureConfigPath(),
            onContinue: () => unawaited(_continue()),
            onReleaseNotes: () => unawaited(_openReleaseNotes()),
            onClose: () => unawaited(_quit()),
          ),
        });
}

Future<void> _openReleaseNotes() async {
  try {
    await Process.start('xdg-open', [
      '$captureRepository/releases',
    ], mode: .detached);
  } catch (error) {
    debugPrint('Opening the release notes: $error');
  }
}

class ConfigErrorView extends StatelessWidget {
  const ConfigErrorView({
    super.key,
    required this.errors,
    required this.path,
    required this.onContinue,
    required this.onReleaseNotes,
    required this.onClose,
  });

  final List<String> errors;
  final String path;
  final VoidCallback onContinue;
  final VoidCallback onReleaseNotes;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return CallbackShortcuts(
      bindings: {const SingleActivator(.escape): onClose},
      child: Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              padding: const .all(24),
              child: Column(
                mainAxisSize: .min,
                crossAxisAlignment: .start,
                spacing: 16,
                children: [
                  Row(
                    spacing: 12,
                    children: [
                      Icon(Icons.error_rounded, color: colors.error),
                      Expanded(
                        child: Text(
                          'Configuration error',
                          style: theme.textTheme.headlineSmall,
                        ),
                      ),
                    ],
                  ),
                  Text('These settings in $path are not valid:'),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.errorContainer,
                      borderRadius: .circular(16),
                    ),
                    child: Padding(
                      padding: const .all(16),
                      child: SizedBox(
                        width: double.infinity,
                        child: SelectableText(
                          errors.join('\n'),
                          style: RemyaFonts.of(context).monospace.copyWith(
                            fontSize: 13,
                            color: colors.onErrorContainer,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const Text(
                    'Just upgraded? Check the release notes for breaking '
                    'changes. Older settings are not converted.',
                  ),
                  const Text(
                    'If you continue, affected features use their defaults or '
                    'stay off.',
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      CaptureButton(
                        label: 'Continue',
                        autofocus: true,
                        onPressed: onContinue,
                      ),
                      CaptureButton(
                        label: 'Release notes',
                        variant: .tonal,
                        onPressed: onReleaseNotes,
                      ),
                      CaptureButton(
                        label: 'Close',
                        variant: .text,
                        onPressed: onClose,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
