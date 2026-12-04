import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_screen_capture/app.dart';
import 'package:remya_screen_capture/main.dart';
import 'package:remya_ui/settings_ui.dart';

void main() {
  test('capture themes share work across views and follow Core updates', () {
    final previous = themeController.theme;
    addTearDown(() => themeController.theme = previous);
    final dark = remyaCaptureTheme(.dark);
    expect(identical(remyaCaptureTheme(.dark), dark), isTrue);
    expect(remyaCaptureTheme(.light).brightness, Brightness.light);
    themeController.theme = .new(seedColor: const Color(0xff008800));
    final updated = remyaCaptureTheme(.dark);
    expect(updated.colorScheme.primary, isNot(dark.colorScheme.primary));
    expect(updated.textTheme.bodyMedium?.fontFamily, 'Inter');
  });

  testWidgets('capture surfaces use the shared theme on their first frame', (
    tester,
  ) async {
    final previous = themeController.theme;
    addTearDown(() => themeController.theme = previous);
    final palette = GlobalKey();
    final app = RemyaScreenCaptureApp(home: SizedBox(key: palette));
    for (final (mode, brightness) in [
      (ThemeMode.light, Brightness.light),
      (ThemeMode.dark, Brightness.dark),
    ]) {
      themeController.theme = .new(
        mode: mode,
        seedColor: const Color(0xff008800),
      );
      await tester.pumpWidget(app);
      final theme = Theme.of(palette.currentContext!);
      expect(theme.brightness, brightness);
      expect(
        theme.colorScheme.primary,
        remyaCaptureTheme(brightness).colorScheme.primary,
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  test('settings routing takes priority and validates registered pages', () {
    expect(
      parseEntrypoint(['--record', '--settings']),
      CaptureEntrypoint.settings,
    );
    expect(settingsPage(['--settings']), isNull);
    expect(settingsPage(['--settings', 'recording']), 'recording');
    expect(settingsPage(['--settings', 'color-picker']), 'color-picker');
    expect(
      settingsPage(['--settings', remyaMaterialThemePageId]),
      remyaMaterialThemePageId,
    );
    expect(
      () => settingsPage(['--settings', '../invalid']),
      throwsArgumentError,
    );
  });

  test(
    'parseEntrypoint recognizes screenshot, record and color picker flags',
    () {
      expect(parseEntrypoint(const []), CaptureEntrypoint.screenshot);
      expect(parseEntrypoint(const ['--record']), CaptureEntrypoint.recording);
      expect(parseEntrypoint(const ['--mode']), CaptureEntrypoint.screenshot);
      expect(
        parseEntrypoint(const ['--mode', 'screen']),
        CaptureEntrypoint.currentScreen,
      );
      expect(
        parseEntrypoint(const ['--mode', 'color']),
        CaptureEntrypoint.colorPicker,
      );
      expect(
        parseEntrypoint(const ['--color-picker']),
        CaptureEntrypoint.colorPicker,
      );
    },
  );
}
