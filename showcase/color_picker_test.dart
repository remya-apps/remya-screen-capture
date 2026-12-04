import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_screen_capture/features/color_picker/color_data.dart';
import 'package:remya_screen_capture/features/color_picker/color_result_panel.dart';

import 'samples.dart';
import 'support.dart';

void main() {
  testWidgets('color picker result panel', (tester) async {
    await loadCaptureShowcaseFonts(tester);

    final preferences = ColorPickerPreferences(
      defaultFormat: .hex,
      formats: const [.hex, .rgb, .hsl, .oklch],
      uppercase: true,
      historySize: 24,
    );

    final now = DateTime(2026, 12, 4, 14, 30);
    final picked = PickedColor(
      color: const Color(0xff3b7a6c),
      output: 'DP-1',
      position: const Offset(1240, 620),
      time: now,
    );
    final history = [
      picked,
      PickedColor(
        color: const Color(0xff4c7cf0),
        output: 'DP-1',
        position: const Offset(980, 410),
        time: now.subtract(const Duration(minutes: 4)),
      ),
      PickedColor(
        color: const Color(0xffe06b50),
        output: 'DP-1',
        position: const Offset(640, 512),
        time: now.subtract(const Duration(minutes: 11)),
      ),
      PickedColor(
        color: const Color(0xffe8c982),
        output: 'DP-1',
        position: const Offset(412, 280),
        time: now.subtract(const Duration(minutes: 18)),
      ),
      PickedColor(
        color: const Color(0xff8e63e6),
        output: 'DP-1',
        position: const Offset(1420, 360),
        time: now.subtract(const Duration(minutes: 25)),
      ),
      PickedColor(
        color: const Color(0xff20342b),
        output: 'DP-1',
        position: const Offset(310, 190),
        time: now.subtract(const Duration(minutes: 34)),
      ),
    ];

    final size = Size(640, ColorResultPanel.preferredHeight(preferences));

    await captureAdaptive(
      tester,
      'color-picker',
      size,
      (brightness) => captureShowcaseApp(
        brightness: brightness,
        child: ColorResultPanel(
          picked: picked,
          history: history,
          preferences: preferences,
          copied: null,
          onCopy: (_) async {},
          onRemember: (_) async => history,
          onDelete: (_) async => history,
          onOpenSettings: () async {},
          onPickAgain: () {},
          onClose: () {},
          onMoveWindow: () {},
        ),
      ),
      verify: (tester, _) async {
        expect(find.text('#3B7A6C'), findsWidgets);
        expect(find.text('HEX'), findsOneWidget);
        expect(find.text('OKLCH'), findsOneWidget);
      },
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
