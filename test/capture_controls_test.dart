import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_screen_capture/features/capture_controls/capture_buttons.dart';
import 'package:remya_screen_capture/features/capture_controls/capture_color_picker.dart';
import 'package:remya_screen_capture/features/capture_controls/capture_icon.dart';
import 'package:remya_screen_capture/features/capture_controls/capture_selection.dart';

void main() {
  testWidgets(
    'CaptureIconButton and CaptureToggleChip reflect selected state',
    (tester) async {
      var pen = false;
      var audio = true;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => CallbackShortcuts(
                bindings: {
                  const SingleActivator(
                    LogicalKeyboardKey.keyP,
                    includeRepeats: false,
                  ): () =>
                      setState(() => pen = !pen),
                },
                child: Focus(
                  autofocus: true,
                  child: Column(
                    children: [
                      CaptureIconButton(
                        icon: .pen,
                        label: 'Pen',
                        shortcut: 'P',
                        selected: pen,
                        onPressed: () => setState(() => pen = !pen),
                      ),
                      CaptureToggleChip(
                        label: 'System audio',
                        icon: const CaptureIcon(.volumeUp),
                        selected: audio,
                        onChanged: (value) => setState(() => audio = value),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      final penFinder = find.byType(CaptureIconButton);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
      await tester.pumpAndSettle();
      expect(tester.widget<CaptureIconButton>(penFinder).selected, isTrue);
      await tester.tap(penFinder);
      await tester.pumpAndSettle();
      expect(tester.widget<CaptureIconButton>(penFinder).selected, isFalse);

      final audioFinder = find.byType(CaptureToggleChip);
      await tester.tap(audioFinder);
      await tester.pumpAndSettle();
      expect(tester.widget<CaptureToggleChip>(audioFinder).selected, isFalse);
    },
  );

  testWidgets('CaptureSegmentedControl updates selection on tap', (
    tester,
  ) async {
    var mode = 'region';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => CaptureSegmentedControl<String>(
              segments: const [
                CaptureSegment(
                  'region',
                  'Region',
                  icon: CaptureIcon.segmentRegion(),
                ),
                CaptureSegment('window', 'Window', icon: CaptureIcon(.window)),
              ],
              value: mode,
              onChanged: (value) => setState(() => mode = value),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Window'));
    await tester.pumpAndSettle();
    expect(mode, 'window');
    final selected = find.ancestor(
      of: find.text('Window'),
      matching: find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.selected == true,
      ),
    );
    expect(selected, findsOneWidget);
  });

  testWidgets(
    'CaptureDropdown supports keyboard selection and places its arrow trailing',
    (tester) async {
      var font = 'Inter';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 260,
                child: StatefulBuilder(
                  builder: (context, setState) => CaptureDropdown<String>(
                    label: 'Font',
                    options: const {
                      'Inter': 'Inter',
                      'Roboto': 'Roboto',
                      'Monospace': 'Monospace',
                    },
                    value: font,
                    onChanged: (value) => setState(() => font = value),
                    fillWidth: true,
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      final button = tester.getRect(find.byType(FilledButton));
      final label = tester.getRect(find.text('Inter'));
      final arrow = tester.getRect(find.byType(CaptureIcon));
      expect(label.left, greaterThan(button.left));
      expect(arrow.left, greaterThan(label.right));
      expect(arrow.right, lessThan(button.right));

      await tester.tap(find.text('Inter'));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(font, 'Roboto');
      expect(find.text('Roboto'), findsOneWidget);
      expect(find.text('Inter'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Color picker validates hex and returns only confirmed colors', (
    tester,
  ) async {
    final result = <Color?>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => CaptureButton(
              label: 'Open picker',
              onPressed: () async => result.add(
                await showCaptureColorPicker(
                  context,
                  color: const Color(0xfff44336),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final open = find.text('Open picker');
    await tester.tap(open);
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    await tester.enterText(field, '123');
    await tester.pump();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(result, isEmpty);

    await tester.enterText(field, '1A2B3C');
    await tester.pump();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(result, [const Color(0xff1a2b3c)]);

    await tester.tap(open);
    await tester.pumpAndSettle();
    await tester.enterText(field, 'AABBCC');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(result, [const Color(0xff1a2b3c), null]);
  });

  testWidgets('Selection moves, nudges and locks its ratio at the bounds', (
    tester,
  ) async {
    var rect = const Rect.fromLTWH(40, 40, 120, 80);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: .topLeft,
            child: SizedBox(
              width: 320,
              height: 240,
              child: StatefulBuilder(
                builder: (context, setState) => CaptureSelection(
                  rect: rect,
                  onChanged: (value) => setState(() => rect = value),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.dragFrom(rect.center, const Offset(20, 10));
    await tester.pumpAndSettle();
    expect(rect, const Rect.fromLTWH(60, 50, 120, 80));

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(rect.topLeft, const Offset(61, 60));

    await tester.dragFrom(rect.centerRight, const Offset(500, 0));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(rect.right, closeTo(320, .0001));
    expect(rect.center.dy, closeTo(100, .0001));
    expect(rect.width / rect.height, closeTo(1.5, .0001));

    await tester.dragFrom(
      rect.centerRight - const Offset(1, 0),
      const Offset(-500, 0),
    );
    await tester.pumpAndSettle();
    expect(rect.width, CaptureSelection.minimumExtent);
    expect(rect.left, 61);

    await tester.dragFrom(
      rect.bottomCenter - const Offset(0, 1),
      const Offset(0, -500),
    );
    await tester.pumpAndSettle();
    expect(rect.height, CaptureSelection.minimumExtent);
    final small = rect;
    await tester.dragFrom(rect.center, const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(rect, small.shift(const Offset(20, 20)));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Capture buttons inherit the theme font family', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          textTheme: const TextTheme(
            labelLarge: TextStyle(
              fontFamily: 'Inter',
              fontFamilyFallback: ['Noto Sans CJK SC'],
            ),
          ),
        ),
        home: Scaffold(
          body: Row(
            children: [
              CaptureButton(label: 'Copy', onPressed: () {}),
              CaptureSegmentedControl<String>(
                segments: const [
                  CaptureSegment('a', 'Region'),
                  CaptureSegment('b', 'Window'),
                ],
                value: 'a',
                onChanged: (_) {},
              ),
            ],
          ),
        ),
      ),
    );

    for (final label in ['Copy', 'Region']) {
      final button = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text(label),
          matching: find.byType(FilledButton),
        ),
      );
      final style = button.style?.textStyle?.resolve({});
      expect(style?.fontFamily, 'Inter');
      expect(style?.fontFamilyFallback, ['Noto Sans CJK SC']);
    }
  });
}
