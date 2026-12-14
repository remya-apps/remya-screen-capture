import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_screen_capture/features/settings/config_errors.dart';
import 'package:remya_screen_capture/features/settings/config_gate.dart';

import 'fake_app_preferences.dart';

const _missing =
    'top.remya.Core1.OperationFailed: Invalid stored value for '
    'remya-screen-capture.recording: '
    'InvalidArgument:"microphone" is a required property';
const _syntax =
    'top.remya.Core1.OperationFailed: /c/settings.toml: TOML parse error at '
    'line 9, column 10\n  |\n9 | broken = = 1\nextra `=`, expected nothing\n';

class _Rejecting extends FakeAppPreferences {
  _Rejecting(this.errors);

  final Map<String, String> errors;

  @override
  Future<Map<String, dynamic>> get(String key) =>
      switch (errors[key] ?? errors['*']) {
        final error? => Future.error(error),
        null => super.get(key),
      };
}

void main() {
  test('every registered setting is checked', () {
    expect(
      capturePreferenceKeys.toSet(),
      FakeAppPreferences().values.keys.toSet(),
    );
  });

  test('only settings that Core rejects are configuration errors', () async {
    expect(await readConfigErrors(FakeAppPreferences()), isEmpty);
    expect(
      await readConfigErrors(FakeAppPreferences()..unavailable = true),
      isEmpty,
    );
    expect(
      configError('org.freedesktop.DBus.Error.ServiceUnknown: top.remya.Core1'),
      isNull,
    );
    expect(await readConfigErrors(_Rejecting({'recording': _missing})), [
      '[recording] "microphone" is a required property',
    ]);
    expect(await readConfigErrors(_Rejecting({'*': _syntax})), [
      startsWith('/c/settings.toml: TOML parse error at line 9'),
    ]);
  });

  test('the settings file follows the XDG configuration directory', () {
    const tail = 'remya/screen-capture/settings.toml';
    expect(captureConfigPath({'HOME': '/h'}), '~/.config/$tail');
    expect(
      captureConfigPath({'HOME': '/h', 'XDG_CONFIG_HOME': 'relative'}),
      '~/.config/$tail',
    );
    expect(
      captureConfigPath({'HOME': '/h', 'XDG_CONFIG_HOME': '/x'}),
      '/x/$tail',
    );
  });

  testWidgets('the error window names the problem and works by keyboard', (
    tester,
  ) async {
    final actions = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: ConfigErrorView(
          errors: const ['[recording] "microphone" is a required property'],
          path: '~/.config/remya/screen-capture/settings.toml',
          onContinue: () => actions.add('continue'),
          onReleaseNotes: () => actions.add('notes'),
          onClose: () => actions.add('close'),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Configuration error'), findsOneWidget);
    expect(find.textContaining('"microphone" is a required'), findsOneWidget);
    expect(find.textContaining('breaking changes'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.tap(find.text('Release notes'));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(actions, ['continue', 'notes', 'close']);
  });
}
