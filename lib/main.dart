import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_client/remya_client.dart';
import 'package:remya_ui/remya_ui.dart';
import 'package:remya_ui/settings_ui.dart';

import 'app.dart';
import 'capture_windows.dart';
import 'features/recording/recording_host.dart';
import 'features/recording/recording_shortcut.dart';
import 'features/screenshot/capture_host.dart';
import 'features/screenshot/capture_session.dart';
import 'features/settings/config_gate.dart';
import 'features/settings/preference_controller.dart';
import 'features/settings/settings_window.dart';
import 'features/settings/startup_mode.dart';

/// Subcommands of the `remya_screen_capture` executable.
///
/// The names are the CLI words and the resident D-Bus modes. The Linux runner
/// parses and validates the command line (`linux/runner/capture_command.h`)
/// and passes Dart `--background`, `COMMAND` or `settings [PAGE]`.
enum CaptureEntrypoint {
  region,
  window,
  text,
  qr,
  screen,
  color,
  ruler,
  record,
  settings,
}

CaptureEntrypoint parseEntrypoint(List<String> args) =>
    switch (args.firstOrNull) {
      null || '--background' => .region,
      final command => CaptureEntrypoint.values.byName(command),
    };

/// Core app registration page ID; null opens the first page.
String? settingsPage(List<String> args) {
  final page = args.elementAtOrNull(1) ?? '';
  if (page.isNotEmpty &&
      page != remyaMaterialThemePageId &&
      page != remyaLanguagePageId &&
      !settingsPages.any((entry) => entry.id == page)) {
    throw ArgumentError.value(page, 'page', 'Unknown settings page');
  }
  return page.isEmpty ? null : page;
}

Future<void> main(List<String> args) async {
  final entrypoint = parseEntrypoint(args);
  String? page;
  if (entrypoint == .settings) {
    try {
      page = settingsPage(args);
    } on ArgumentError catch (error) {
      stderr.writeln(error);
      exit(64);
    }
  }
  final recording = entrypoint == .record;
  if (recording &&
      Platform.environment['XDG_RUNTIME_DIR']?.startsWith('/') == true) {
    if (await forwardRecordingShortcut(recordingShortcutPath())) exit(0);
  }
  WidgetsFlutterBinding.ensureInitialized();
  if (entrypoint != .settings) setCaptureWindowEventHandler(null);
  final background = args.firstOrNull == '--background';
  final preferences = background ? AppPreferences(capturePreferencesId) : null;
  if (preferences != null) {
    try {
      final reply = await preferences
          .get(residentStartupKey)
          .timeout(const Duration(seconds: 3));
      if (reply['value'] != true) {
        await captureWindows.invokeMethod<void>('quit');
        return;
      }
    } catch (error) {
      debugPrint('Reading Screen Capture startup mode: $error');
      await captureWindows.invokeMethod<void>('quit');
      return;
    }
  }
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      "Remy'a Screen Capture",
    ], await rootBundle.loadString('LICENSE'));
    yield LicenseEntryWithLineBreaks([
      'Google Material Symbols Rounded',
    ], await rootBundle.loadString('assets/licenses/material-symbols.txt'));
    yield LicenseEntryWithLineBreaks(
      ['Screenshot backend and third-party libraries'],
      await rootBundle.loadString(
        'lib/src/rust/capture/THIRD_PARTY_NOTICES.txt',
      ),
    );
  });
  await Future.wait([
    themeController.start(),
    RemyaLanguageController(client: coreClient).start(),
  ]);
  if (entrypoint == .settings) {
    runApp(ScreenCaptureSettingsApp(page: page));
    return;
  }
  runWidget(
    preferences == null
        ? _captureHost(entrypoint)
        : _ResidentCapture(preferences: preferences),
  );
}

Widget _captureHost(
  CaptureEntrypoint entrypoint, {
  Future<void> Function()? onFinished,
  ValueChanged<VoidCallback?>? onStartupRetryChanged,
}) => ConfigGate(
  preferences: AppPreferences(capturePreferencesId, client: coreClient),
  onFinished: onFinished,
  onStartupRetryChanged: onStartupRetryChanged,
  onHeldUp: CaptureHost.dropStartupCapture,
  builder: (_) => switch (entrypoint) {
    .settings => throw StateError('Settings is not a capture session'),
    .screen => CaptureHost(
      captureCurrentScreen: true,
      onFinished: onFinished,
      onStartupRetryChanged: onStartupRetryChanged,
    ),
    .record => RecordingHost(onFinished: onFinished),
    .region || .window || .text || .qr || .color || .ruler => CaptureHost(
      initialMode: CaptureMode.values.byName(entrypoint.name),
      onFinished: onFinished,
      onStartupRetryChanged: onStartupRetryChanged,
    ),
  },
);

class _ResidentCapture extends StatefulWidget {
  const _ResidentCapture({required this.preferences});

  final AppPreferences preferences;

  @override
  State<_ResidentCapture> createState() => _ResidentCaptureState();
}

class _ResidentCaptureState extends State<_ResidentCapture> {
  late final _startup = PreferenceController<bool>(
    preferences: widget.preferences,
    key: residentStartupKey,
    parse: (value) => value as bool,
    save: (_) async {},
  );
  CaptureEntrypoint? _entrypoint;
  VoidCallback? _retryStartup;
  bool _finishing = false;
  bool _quitting = false;

  @override
  void initState() {
    super.initState();
    captureSessions.setMethodCallHandler((call) async {
      if (call.method != 'startSession' || _finishing || _quitting) {
        return false;
      }
      final mode = CaptureEntrypoint.values.byName(call.arguments as String);
      if (_entrypoint != null) {
        final retry = _retryStartup;
        if (retry != null && mode == _entrypoint) {
          retry();
          return true;
        }
        return mode == .record &&
            _entrypoint == .record &&
            await forwardRecordingShortcut(recordingShortcutPath());
      }
      if (_startup.value == false) {
        return false;
      }
      unawaited(
        SystemChannels.skia
            .invokeMethod<void>(
              'Skia.setResourceCacheMaxBytes',
              24 * 1024 * 1024,
            )
            .catchError((Object _) {}),
      );
      setState(() => _entrypoint = mode);
      // The hidden bootstrap view cannot drive a normal frame.
      WidgetsBinding.instance.scheduleWarmUpFrame();
      return true;
    });
    _startup.addListener(_startupChanged);
    _startup.start();
    unawaited(_ready());
  }

  Future<void> _ready() async {
    try {
      await captureWindows.invokeMethod<void>('residentReady');
    } catch (error) {
      debugPrint('Registering Screen Capture startup service: $error');
      await _quit();
    }
  }

  void _startupChanged() {
    if (_startup.value == false && _entrypoint == null && !_finishing) {
      unawaited(_quit());
    }
  }

  Future<void> _quit() async {
    if (_quitting) return;
    _quitting = true;
    await captureWindows.invokeMethod<void>('quit');
  }

  Future<void> _finish() async {
    _finishing = true;
    _retryStartup = null;
    if (!mounted) return;
    setState(() => _entrypoint = null);
    final binding = WidgetsBinding.instance;
    final closed = binding.endOfFrame;
    binding.scheduleWarmUpFrame();
    await closed;
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    await SystemChannels.skia
        .invokeMethod<void>('Skia.setResourceCacheMaxBytes', 0)
        .catchError((Object _) {});
    await captureWindows.invokeMethod<void>('finishSession');
    _finishing = false;
    if (_startup.value == false) await _quit();
  }

  @override
  void dispose() {
    captureSessions.setMethodCallHandler(null);
    _startup.dispose();
    unawaited(widget.preferences.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _entrypoint == null
      ? const ViewCollection(views: [])
      : _captureHost(
          _entrypoint!,
          onFinished: _finish,
          onStartupRetryChanged: (retry) => _retryStartup = retry,
        );
}
