import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_screen_capture/features/screenshot/capture_result.dart';

void main() {
  testWidgets('delivery copies before showing the result and never saves', (
    tester,
  ) async {
    final image = _image();
    addTearDown(image.dispose);
    var copies = 0;
    var saves = 0;
    var closes = 0;
    final result = await CaptureResult.copyScreenshot(
      image: image,
      onCopy: () async => copies++,
      onSave: () async => 'path${++saves}',
      onEdit: () {},
      onClose: () => closes++,
    );
    expect(copies, 1);
    expect(saves, 0);

    await _show(tester, result);
    expect(find.text('Copied to clipboard'), findsOneWidget);
    expect(find.text('PNG (20 × 16)'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 3999));
    expect(closes, 0);
    await tester.pump(const Duration(milliseconds: 1));
    expect(closes, 1);
    expect(copies, 1);
    expect(saves, 0);
  });

  testWidgets('Copy and Save retry independently and reject repeat clicks', (
    tester,
  ) async {
    final image = _image();
    addTearDown(image.dispose);
    final copy = Completer<void>();
    final save = Completer<String>();
    const path = '/tmp/Pictures/Screenshots/Screenshot.png';
    var copies = 0;
    var saves = 0;
    var closes = 0;
    final result = await CaptureResult.copyScreenshot(
      image: image,
      onCopy: () {
        if (++copies == 1) throw StateError('clipboard unavailable');
        return copy.future;
      },
      onSave: () {
        if (++saves == 1) throw StateError('disk full');
        return save.future;
      },
      onEdit: () {},
      onClose: () => closes++,
    );
    await _show(tester, result);
    expect(find.text('Copy failed'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(closes, 0);

    await tester.tap(find.byTooltip('Retry copy'));
    await tester.tap(find.byTooltip('Retry copy'));
    await tester.tap(find.text('Save'));
    expect(copies, 2);
    expect(saves, 0);
    copy.complete();
    await tester.pump();
    expect(find.text('Copied to clipboard'), findsOneWidget);

    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('Save failed'), findsOneWidget);
    expect(find.byTooltip('Save failed (disk full)'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(closes, 0);
    await tester.tap(find.text('Retry save'));
    await tester.tap(find.text('Retry save'));
    await tester.pump(const Duration(seconds: 5));
    expect(closes, 0);
    expect(saves, 2);
    save.complete(path);
    await tester.pump();
    expect(find.text('Copied and saved'), findsOneWidget);
    expect(find.text('PNG (20 × 16), $path'), findsOneWidget);
    expect(find.text('Save'), findsNothing);
    expect(copies, 2);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('hover and keyboard focus keep the result available to edit', (
    tester,
  ) async {
    final image = _image();
    addTearDown(image.dispose);
    var edits = 0;
    var closes = 0;
    final result = await CaptureResult.copyScreenshot(
      image: image,
      onCopy: () async {},
      onSave: () async => '/unused.png',
      onEdit: () => edits++,
      onClose: () => closes++,
    );
    await _show(tester, result);
    final mouse = await tester.createGesture(kind: .mouse);
    await mouse.addPointer(
      location: tester.getCenter(find.byType(CaptureResult)),
    );
    await tester.pump(const Duration(seconds: 5));
    expect(closes, 0);
    await mouse.removePointer();

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump(const Duration(seconds: 5));
    expect(closes, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(edits, 1);
    await tester.pump(const Duration(seconds: 5));
    expect(closes, 0);
  });
}

Future<void> _show(WidgetTester tester, CaptureResult result) =>
    tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(child: SizedBox(width: 590, height: 66, child: result)),
        ),
      ),
    );

ui.Image _image() {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(const Color(0xff000000), .src);
  final picture = recorder.endRecording();
  final image = picture.toImageSync(20, 16);
  picture.dispose();
  return image;
}
