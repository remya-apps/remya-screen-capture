import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_screen_capture/features/color_picker/color_data.dart';
import 'package:remya_screen_capture/features/settings/settings_window.dart';
import 'package:remya_ui/settings_ui.dart';

import 'samples.dart';
import 'support.dart';

const _size = Size(1280, 720);

void main() {
  testWidgets('settings window', (tester) async {
    await loadCaptureShowcaseFonts(tester);

    final state = Directory.systemTemp.createTempSync('capture-showcase-');
    addTearDown(() => state.deleteSync(recursive: true));

    final preferences = ShowcaseAppPreferences();
    addTearDown(preferences.close);
    final models = ShowcaseTextModels(Directory('${state.path}/ocr'), const [
      .tiny,
      .small,
    ]);
    final colorStore = ColorPickerStore(
      stateDirectory: state,
      preferences: preferences,
    );

    await captureAdaptive(
      tester,
      'settings',
      _size,
      (brightness) => captureShowcaseApp(
        brightness: brightness,
        child: Column(
          children: [
            RemyaTitleBar(
              icon: Image.asset('assets/icons/app_icon.png'),
              title: "Remy'a Screen Capture Settings",
              onClose: () {},
            ),
            Expanded(
              child: SettingsWindow(
                initialPage: 'text-recognition',
                preferences: preferences,
                colorStore: colorStore,
                textModels: models,
              ),
            ),
          ],
        ),
      ),
      verify: (tester, _) async {
        expect(find.text('Text recognition'), findsWidgets);
        expect(find.text('Recording'), findsOneWidget);
        expect(find.text('Language'), findsOneWidget);
        expect(find.text('Color picker'), findsOneWidget);
        expect(find.text('Balanced'), findsWidgets);
      },
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
