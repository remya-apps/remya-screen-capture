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

  test('settings pages are validated against registered pages', () {
    expect(parseEntrypoint(const ['settings']), CaptureEntrypoint.settings);
    expect(settingsPage(const ['settings']), isNull);
    expect(settingsPage(const ['settings', 'recording']), 'recording');
    expect(settingsPage(const ['settings', 'color-picker']), 'color-picker');
    expect(
      settingsPage(const ['settings', remyaMaterialThemePageId]),
      remyaMaterialThemePageId,
    );
    expect(
      () => settingsPage(const ['settings', '../invalid']),
      throwsArgumentError,
    );
  });

  test('every subcommand names its entrypoint', () {
    expect(parseEntrypoint(const []), CaptureEntrypoint.region);
    expect(parseEntrypoint(const ['--background']), CaptureEntrypoint.region);
    for (final entrypoint in CaptureEntrypoint.values) {
      expect(parseEntrypoint([entrypoint.name]), entrypoint);
    }
  });
}
