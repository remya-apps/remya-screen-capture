import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_screen_capture/features/capture_controls/capture_labels.dart';
import 'package:remya_screen_capture/features/capture_controls/capture_shortcuts.dart';

void main() {
  testWidgets('keys are keycaps and separators are plain text', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showCaptureShortcuts(context, [
              [
                (
                  'Style',
                  [
                    ('Preset color', ['1', '…', '8']),
                    ('Next frame', ['→', 'or', '.']),
                  ],
                ),
              ],
            ]),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    Finder keycap(String key) => find.descendant(
      of: find.byType(CaptureKeycap),
      matching: find.text(key),
    );
    for (final key in ['1', '8', '→', '.']) {
      expect(keycap(key), findsOneWidget, reason: key);
    }
    for (final separator in ['…', 'or']) {
      expect(find.text(separator), findsOneWidget, reason: separator);
      expect(keycap(separator), findsNothing, reason: separator);
    }
  });
}
