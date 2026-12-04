import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_screen_capture/features/image_editor/image_editor.dart';

import 'samples.dart';
import 'support.dart';

const _size = Size(1280, 800);

void main() {
  testWidgets('screenshot annotation editor', (tester) async {
    await loadCaptureShowcaseFonts(tester);

    final screenshots = <Brightness, ui.Image>{
      for (final b in Brightness.values) b: sampleEditorScreenshot(b),
    };
    addTearDown(() {
      for (final image in screenshots.values) {
        image.dispose();
      }
    });

    await captureAdaptive(
      tester,
      'image-editor',
      _size,
      (brightness) => captureShowcaseApp(
        brightness: brightness,
        child: ImageEditor(
          image: screenshots[brightness]!,
          initialName: 'shape-morphing-pills.png',
          onCopy: (_) async {},
          onSave: (_, {required saveAs}) async => null,
          onClose: () {},
        ),
      ),
      verify: (tester, _) async {
        // The 784x340 image is centered at 100% zoom in the viewport.
        // Map image-local (x, y) directly into the centered canvas rect.
        final rect = tester.getRect(find.byType(ImageEditor));
        final imageOrigin = Offset(
          rect.left + (rect.width - 784) / 2,
          rect.top + 64 + (rect.height - 64 - 36 - 340) / 2,
        );
        Offset img(double x, double y) => imageOrigin + Offset(x, y);

        // 1. Yellow Highlighter across "Shape morphing pills".
        await tester.sendKeyEvent(.keyH);
        await tester.pump(const Duration(milliseconds: 100));
        await _drag(tester, img(56, 78), img(314, 78));

        // 2. Mosaic area blurring the subtitle strip below the title.
        await tester.sendKeyEvent(.keyM);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.text('Area'));
        await tester.pump(const Duration(milliseconds: 80));
        await _drag(tester, img(54, 100), img(326, 134));

        // 3. Green freehand Pen loop around the MD3E scalloped flower.
        await tester.sendKeyEvent(.keyP);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.byTooltip('Green'));
        await tester.pump(const Duration(milliseconds: 80));
        const steps = 40;
        final circle = <Offset>[];
        for (var i = 0; i <= steps; i++) {
          final t = -math.pi * 0.45 + (i / steps) * 2.04 * math.pi;
          final rx = 132 + 3 * math.sin(3 * t);
          final ry = 128 + 3 * math.cos(2 * t);
          circle.add(img(586 + rx * math.cos(t), 168 + ry * math.sin(t)));
        }
        await _stroke(tester, circle);

        // 4. Red Rectangle framing the three lavender pills.
        await tester.sendKeyEvent(.keyR);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.byTooltip('Red'));
        await tester.pump(const Duration(milliseconds: 80));
        await _drag(tester, img(48, 238), img(442, 292));

        // 5. Red Step counters 1, 2, 3 on the three pills.
        await tester.sendKeyEvent(.keyN);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.byTooltip('Red'));
        await tester.pump(const Duration(milliseconds: 80));
        for (final x in [58.0, 186.0, 288.0]) {
          await tester.tapAt(img(x, 238));
          await tester.pump(const Duration(milliseconds: 80));
        }

        // 6. Red Arrow pointing from the text callout down to the pill group.
        await tester.sendKeyEvent(.keyA);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.byTooltip('Red'));
        await tester.pump(const Duration(milliseconds: 80));
        await _drag(tester, img(424, 188), img(366, 238));

        // 7. Red Text "Equal gaps?" (kept selected so its handles and the
        // Text toolbar with Font / Size / B / I / U / Eyedropper are shown).
        await tester.sendKeyEvent(.keyT);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.byTooltip('Red'));
        await tester.pump(const Duration(milliseconds: 80));
        await tester.tapAt(img(320, 154));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.enterText(find.byType(TextField), 'Equal gaps?');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.sendKeyDownEvent(.controlLeft);
        await tester.sendKeyEvent(.enter);
        await tester.sendKeyUpEvent(.controlLeft);
        await settle(tester, rounds: 3);

        expect(find.text('Copy'), findsOneWidget);
        expect(find.text('Save'), findsOneWidget);
        expect(find.textContaining('objects'), findsOneWidget);
      },
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });
}

Future<void> _drag(WidgetTester tester, Offset start, Offset end) async {
  final gesture = await tester.startGesture(
    start,
    kind: PointerDeviceKind.mouse,
  );
  await tester.pump(const Duration(milliseconds: 30));
  await gesture.moveTo(end);
  await tester.pump(const Duration(milliseconds: 30));
  await gesture.up();
  await tester.pump(const Duration(milliseconds: 80));
}

Future<void> _stroke(WidgetTester tester, List<Offset> points) async {
  final gesture = await tester.startGesture(
    points.first,
    kind: PointerDeviceKind.mouse,
  );
  await tester.pump(const Duration(milliseconds: 15));
  for (final point in points.skip(1)) {
    await gesture.moveTo(point);
    await tester.pump(const Duration(milliseconds: 8));
  }
  await gesture.up();
  await tester.pump(const Duration(milliseconds: 80));
}
