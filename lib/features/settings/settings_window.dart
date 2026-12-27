import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_client/remya_client.dart';
import 'package:remya_ui/remya_ui.dart';
import 'package:remya_ui/settings_ui.dart';

import '../../app.dart';
import '../../l10n/l10n.dart';
import '../color_picker/color_data.dart';
import '../recording/recording_backend.dart';
import '../screenshot/screenshot_name.dart';
import '../text_recognition/text_models.dart';
import '../text_recognition/text_preferences.dart';
import 'config_errors.dart';
import 'preference_controller.dart';
import 'settings_pages.dart';
import 'startup_mode.dart';
import 'text_settings_page.dart';

/// App-owned pages from linux/packaging/remya-screen-capture.json.
List<({RemyaSettingsCategory category, IconData icon, String id, String title})>
get settingsPages => [
  (
    id: 'recording',
    title: l10n.recording,
    icon: Icons.videocam_rounded,
    category: RemyaSettingsCategory.system,
  ),
  (
    id: 'color-picker',
    title: l10n.colorPicker,
    icon: Icons.colorize_rounded,
    category: RemyaSettingsCategory.system,
  ),
  (
    id: 'text-recognition',
    title: l10n.textRecognition,
    icon: Icons.document_scanner_rounded,
    category: RemyaSettingsCategory.system,
  ),
  (
    id: 'screenshot',
    title: l10n.screenshots,
    icon: Icons.screenshot_monitor_rounded,
    category: RemyaSettingsCategory.system,
  ),
  (
    id: 'startup',
    title: l10n.startup,
    icon: Icons.bolt_rounded,
    category: RemyaSettingsCategory.system,
  ),
];

const _appName = "Remy'a Screen Capture";

/// Moves and closes the undecorated settings window (linux/runner).
const _window = MethodChannel('top.remya.screen_capture/settings');

class ScreenCaptureSettingsApp extends StatelessWidget {
  const ScreenCaptureSettingsApp({super.key, this.page});

  final String? page;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: themeController,
    builder: (context, _) => MaterialApp(
      title: l10n.remyaScreenCaptureSettings,
      debugShowCheckedModeBanner: false,
      locale: remyaLocale,
      supportedLocales: remyaSupportedLocales,
      localizationsDelegates: remyaLocalizationsDelegates,
      theme: remyaCaptureTheme(.light),
      darkTheme: remyaCaptureTheme(.dark),
      themeMode: themeController.theme.mode,
      home: Column(
        children: [
          RemyaTitleBar(
            icon: Image.asset('assets/icons/app_icon.png'),
            title: l10n.appSettings(app: _appName),
            onClose: () => unawaited(_window.invokeMethod('close')),
            dragArea: (child) => Listener(
              behavior: .opaque,
              onPointerDown: (event) {
                if (event.buttons == kPrimaryButton) {
                  unawaited(_window.invokeMethod('beginMove'));
                }
              },
              child: child,
            ),
          ),
          Expanded(child: SettingsWindow(initialPage: page)),
        ],
      ),
    ),
  );
}

class SettingsWindow extends StatefulWidget {
  const SettingsWindow({
    super.key,
    this.initialPage,
    this.preferences,
    this.colorStore,
    this.textModels,
    this.microphones = listMicrophones,
  });

  final String? initialPage;

  /// Injected by tests; the window otherwise owns its remyad connection.
  final AppPreferences? preferences;
  final ColorPickerStore? colorStore;
  final TextModelStore? textModels;
  final Future<Map<String, String>> Function() microphones;

  @override
  State<SettingsWindow> createState() => _SettingsWindowState();
}

class _SettingsWindowState extends State<SettingsWindow> {
  late final SettingsClient? _client = widget.preferences == null
      ? SettingsClient()
      : null;
  late final AppPreferences _preferences =
      widget.preferences ??
      AppPreferences(capturePreferencesId, client: _client);
  late final _startup = PreferenceController<bool>(
    preferences: _preferences,
    key: residentStartupKey,
    parse: (value) => value as bool,
    save: (value) => widget.preferences == null
        ? saveResidentStartup(_preferences, value)
        : _preferences.set(residentStartupKey, value),
  )..start();
  late final _recording = PreferenceController<RecordingOptions>(
    preferences: _preferences,
    key: 'recording',
    parse: RecordingOptions.fromValue,
    save: (value) => value.save(preferences: _preferences),
  )..start();
  late final _colorPicker = PreferenceController<ColorPickerPreferences>(
    preferences: _preferences,
    key: 'color-picker',
    parse: ColorPickerPreferences.fromJson,
    save: (widget.colorStore ?? ColorPickerStore(preferences: _preferences))
        .writePreferences,
  )..start();
  late final _text = PreferenceController<TextPreferences>(
    preferences: _preferences,
    key: textPreferencesKey,
    parse: TextPreferences.fromJson,
    save: (value) => _preferences.set(textPreferencesKey, value.toJson()),
  )..start();
  late final _screenshot = PreferenceController<String>(
    preferences: _preferences,
    key: screenshotPreferencesKey,
    parse: parseScreenshotPreferences,
    save: (value) => _preferences.set(
      screenshotPreferencesKey,
      screenshotPreferencesJson(value),
    ),
  )..start();
  final _version = remyaAppVersion();
  StreamSubscription<bool>? _service;
  late String _page = widget.initialPage ?? settingsPages.first.id;

  @override
  void initState() {
    super.initState();
    // Resume watching once remyad (re)appears on the session bus.
    _service = _client?.serviceAvailableChanges.listen((available) {
      if (!available) return;
      _recording.start();
      _colorPicker.start();
      _text.start();
      _screenshot.start();
      _startup.start();
    });
  }

  @override
  void dispose() {
    _service?.cancel();
    _recording.dispose();
    _colorPicker.dispose();
    _text.dispose();
    _screenshot.dispose();
    _startup.dispose();
    _client?.close();
    super.dispose();
  }

  PreferenceController<Object>? get _controller => switch (_page) {
    'recording' => _recording,
    'color-picker' => _colorPicker,
    'text-recognition' => _text,
    'screenshot' => _screenshot,
    'startup' => _startup,
    _ => null,
  };

  void _select(String id) => setState(() => _page = id);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      _recording,
      _colorPicker,
      _text,
      _screenshot,
      _startup,
    ]),
    builder: (context, _) {
      final controller = _controller;
      return RemyaSettingsScaffold(
        selected: _page,
        onSelected: _select,
        loading:
            controller != null &&
            controller.value == null &&
            controller.error == null,
        pages: [
          for (final page in settingsPages)
            RemyaSettingsPage(
              id: page.id,
              title: page.title,
              icon: page.icon,
              category: page.category,
              builder: (_) => switch (page.id) {
                'recording' => RecordingSettingsPage(
                  _recording,
                  microphones: widget.microphones,
                ),
                'text-recognition' => TextSettingsPage(
                  _text,
                  models: widget.textModels,
                ),
                'screenshot' => ScreenshotSettingsPage(_screenshot),
                'startup' => StartupSettingsPage(_startup),
                _ => ColorPickerSettingsPage(_colorPicker),
              },
            ),
          remyaMaterialThemePage(client: _client),
          remyaLanguagePage(client: _client),
        ],
        footerPages: [
          RemyaSettingsPage(
            id: 'about',
            title: l10n.about,
            icon: Icons.info_outline_rounded,
            tabs: false,
            children: [
              RemyaSettingsPage(
                id: 'about',
                title: l10n.about,
                icon: Icons.info_outline_rounded,
                builder: (_) => _About(
                  version: _version,
                  onLicenses: () => _select('licenses'),
                ),
              ),
              RemyaSettingsPage(
                id: 'licenses',
                title: l10n.thirdPartyLicenses,
                icon: Icons.description_outlined,
                fill: true,
                builder: (_) => const RemyaLicensesView(),
              ),
            ],
          ),
        ],
      );
    },
  );
}

class _About extends StatelessWidget {
  const _About({required this.version, required this.onLicenses});

  final Future<String?> version;
  final VoidCallback onLicenses;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: .stretch,
    children: [
      FutureBuilder(
        future: version,
        builder: (context, snapshot) => RemyaAboutHeader(
          icon: Image.asset(
            'assets/icons/app_icon.png',
            semanticLabel: l10n.appIcon(app: _appName),
          ),
          name: _appName,
          version: snapshot.data,
        ),
      ),
      RemyaAboutLinks(repository: captureRepository, onLicenses: onLicenses),
    ],
  );
}
