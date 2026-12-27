import 'package:material_ui/material_ui.dart';
import 'package:remya_client/settings_contract.dart';
import 'package:remya_ui/preview_ui.dart';
import 'package:remya_ui/remya_ui.dart';

import 'l10n/l10n.dart';

final coreClient = SettingsClient();

/// Shared Remya theme from Core; it keeps the last valid theme on errors.
final themeController = SettingsThemeController.service(client: coreClient);

/// Colors recognized code with the shared code theme.
final codeHighlighter = RemyaCodeHighlightController.service(coreClient);
RemyaTheme? _themeSource;
final _themes = <Brightness, ThemeData>{};

/// The shared theme for [brightness].
ThemeData remyaCaptureTheme(Brightness brightness) {
  final source = themeController.theme;
  if (_themeSource != source) {
    _themeSource = source;
    _themes.clear();
  }
  return _themes.putIfAbsent(brightness, () => source.theme(brightness));
}

class RemyaScreenCaptureApp extends StatelessWidget {
  const RemyaScreenCaptureApp({super.key, required this.home});

  final Widget home;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: themeController,
    builder: (context, _) => MaterialApp(
      title: l10n.remyaScreenCapture,
      debugShowCheckedModeBanner: false,
      locale: remyaLocale,
      supportedLocales: remyaSupportedLocales,
      localizationsDelegates: remyaLocalizationsDelegates,
      theme: remyaCaptureTheme(.light),
      darkTheme: remyaCaptureTheme(.dark),
      themeMode: themeController.theme.mode,
      builder: (context, child) =>
          RemyaCodeHighlighter(controller: codeHighlighter, child: child!),
      home: home,
    ),
  );
}
