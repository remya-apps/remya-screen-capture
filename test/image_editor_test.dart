import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show OffsetLayer, RendererBinding;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_screen_capture/features/capture_controls/capture_swatch.dart';
import 'package:remya_screen_capture/features/color_picker/color_loupe.dart';
import 'package:remya_screen_capture/features/image_editor/image_editor.dart';

Offset _sourceOrigin(WidgetTester tester) {
  final canvas = tester
      .renderObjectList<RenderBox>(
        find.descendant(
          of: find.byType(ImageEditor),
          matching: find.byWidgetPredicate(
            (widget) => widget is CustomPaint && widget.painter != null,
          ),
        ),
      )
      .reduce((a, b) => a.size.longestSide >= b.size.longestSide ? a : b);
  final bounds = canvas.localToGlobal(Offset.zero) & canvas.size;
  return bounds.center - const Offset(80, 60);
}

ui.Image _testImage({bool checkerboard = false}) {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  if (checkerboard) {
    canvas.drawColor(Colors.white, .src);
    final paint = Paint()..color = Colors.black;
    for (var y = 0; y < 120; y++) {
      for (var x = y % 2; x < 160; x += 2) {
        canvas.drawRect(Rect.fromLTWH(x.toDouble(), y.toDouble(), 1, 1), paint);
      }
    }
  } else {
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 80, 120),
      Paint()..color = Colors.blue,
    );
    canvas.drawRect(
      const Rect.fromLTWH(80, 0, 80, 120),
      Paint()..color = Colors.green,
    );
  }
  final picture = recorder.endRecording();
  try {
    return picture.toImageSync(160, 120);
  } finally {
    picture.dispose();
  }
}

Future<void> _open(
  WidgetTester tester, {
  required ui.Image image,
  required Future<void> Function(Uint8List) onCopy,
  Future<String?> Function(Uint8List, {required bool saveAs})? onSave,
  VoidCallback? onClose,
  Listenable? closeRequests,
  Future<void> Function(String)? onCopyText,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1280, 800);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(image.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData.dark(),
      home: ImageEditor(
        image: image,
        initialName: 'Example.png',
        onCopy: onCopy,
        onSave: onSave ?? (png, {required saveAs}) async => null,
        onClose: onClose ?? () {},
        closeRequests: closeRequests,
        onCopyText: onCopyText,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _press(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool ctrl = false,
}) async {
  if (ctrl) await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(key);
  if (ctrl) await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

Finder get _loupe => find.byType(ColorLoupe);

/// Starts picking with the pointer on [position]; pixels load on the real clock.
Future<void> _pick(
  WidgetTester tester,
  TestGesture mouse,
  Offset position, {
  required Future<void> Function() start,
}) async {
  await start();
  await tester.pumpAndSettle();
  await mouse.moveTo(position);
  await tester.runAsync(() async {
    for (var i = 0; i < 100; i++) {
      await tester.pump();
      if (_loupe.evaluate().isNotEmpty) return;
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  });
  expect(_loupe, findsOneWidget);
}

Future<TestGesture> _mouse(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: .mouse);
  await mouse.addPointer(location: Offset.zero);
  addTearDown(mouse.removePointer);
  return mouse;
}

class _Copy {
  late Completer<Uint8List> _result;

  Future<void> receive(Uint8List bytes) async => _result.complete(bytes);

  Future<ui.Image> read(WidgetTester tester) async {
    final image = await tester.runAsync(() async {
      _result = Completer<Uint8List>();
      await tester.tap(find.text('Copy'));
      final png = await _result.future.timeout(const Duration(seconds: 5));
      final codec = await ui.instantiateImageCodec(png);
      try {
        return (await codec.getNextFrame()).image;
      } finally {
        codec.dispose();
      }
    });
    expect(image, isNotNull);
    return image!;
  }
}

Future<ByteData> _pixels(WidgetTester tester, ui.Image image) async {
  final bytes = await tester.runAsync(() => image.toByteData());
  expect(bytes, isNotNull);
  return bytes!;
}

int _rgba(ByteData pixels, ui.Image image, int x, int y) =>
    pixels.getUint32((y * image.width + x) * 4);

Future<Set<(int, int)>> _annotationInk(WidgetTester tester) async {
  final view = RendererBinding.instance.renderViews.single;
  final snapshot = (view.debugLayer! as OffsetLayer).toImageSync(
    _sourceOrigin(tester) & const Size(160, 120),
  );
  try {
    final bytes = await _pixels(tester, snapshot);
    return {
      for (var y = 0; y < snapshot.height; y++)
        for (var x = 0; x < snapshot.width; x++)
          if (_rgba(bytes, snapshot, x, y) >> 24 > 180) (x, y),
    };
  } finally {
    snapshot.dispose();
  }
}

void main() {
  testWidgets('Crop and PNG export use original pixels independently of zoom', (
    tester,
  ) async {
    final copied = _Copy();
    await _open(tester, image: _testImage(), onCopy: copied.receive);
    await _press(tester, LogicalKeyboardKey.keyC);
    await tester.dragFrom(
      _sourceOrigin(tester) + const Offset(18, 18),
      const Offset(120, 84),
    );
    await tester.pump();
    expect(find.text('120 × 84'), findsOneWidget);
    await tester.tap(find.text('Apply'));
    await tester.pump();
    expect(find.text('120 × 84 · Edited'), findsOneWidget);

    await _press(tester, LogicalKeyboardKey.keyZ, ctrl: true);
    expect(find.text('160 × 120'), findsOneWidget);
    await _press(tester, LogicalKeyboardKey.keyY, ctrl: true);
    await _press(tester, LogicalKeyboardKey.equal, ctrl: true);
    expect(find.text('125%'), findsOneWidget);

    final image = await copied.read(tester);
    addTearDown(image.dispose);
    expect((image.width, image.height), (120, 84));
    final pixels = await _pixels(tester, image);
    expect(_rgba(pixels, image, 61, 0), 0x2196f3ff);
    expect(_rgba(pixels, image, 62, 0), 0x4caf50ff);
  });

  testWidgets('Pixelation flattens source pixels and clips to its annotation', (
    tester,
  ) async {
    final copied = _Copy();
    await _open(
      tester,
      image: _testImage(checkerboard: true),
      onCopy: copied.receive,
    );
    await _press(tester, LogicalKeyboardKey.keyM);
    await tester.tap(find.text('Area'));
    await tester.dragFrom(
      _sourceOrigin(tester) + const Offset(20, 20),
      const Offset(80, 70),
    );
    await tester.pump();
    expect(find.text('1 object'), findsOneWidget);

    final image = await copied.read(tester);
    addTearDown(image.dispose);
    final pixels = await _pixels(tester, image);
    expect(_rgba(pixels, image, 5, 5), 0x000000ff);
    expect(_rgba(pixels, image, 6, 5), 0xffffffff);
    expect(_rgba(pixels, image, 28, 28), _rgba(pixels, image, 29, 28));
  });

  testWidgets('Spotlight dims only the image outside its area', (tester) async {
    final copied = _Copy();
    await _open(tester, image: _testImage(), onCopy: copied.receive);
    await _press(tester, LogicalKeyboardKey.keyS);
    await tester.dragFrom(
      _sourceOrigin(tester) + const Offset(20, 20),
      const Offset(40, 40),
    );
    await tester.pump();
    expect(find.text('1 object'), findsOneWidget);

    final image = await copied.read(tester);
    addTearDown(image.dispose);
    final pixels = await _pixels(tester, image);
    expect(_rgba(pixels, image, 40, 40), 0x2196f3ff);
    final outside = _rgba(pixels, image, 5, 5);
    expect(outside & 0xff, 0xff);
    expect(outside >> 8 & 0xff, lessThan(0x80));
  });

  testWidgets('Alt and right drag resizes only brushes without drawing', (
    tester,
  ) async {
    await _open(tester, image: _testImage(), onCopy: (_) async {});
    await _press(tester, LogicalKeyboardKey.keyP);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    final drag = await tester.startGesture(
      _sourceOrigin(tester) + const Offset(50, 50),
      kind: .mouse,
      buttons: kSecondaryMouseButton,
    );
    await drag.moveBy(const Offset(3, 0));
    await drag.up();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pump();
    expect(find.widgetWithText(TextField, '10'), findsOneWidget);
    expect(find.text('0 objects'), findsOneWidget);

    // Shape border widths keep their size.
    await _press(tester, LogicalKeyboardKey.keyR);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    final shape = await tester.startGesture(
      _sourceOrigin(tester) + const Offset(50, 50),
      kind: .mouse,
      buttons: kSecondaryMouseButton,
    );
    await shape.moveBy(const Offset(3, 0));
    await shape.up();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pump();
    expect(find.widgetWithText(TextField, '3'), findsOneWidget);
  });

  testWidgets('Size value applies typed sizes and restores invalid ones', (
    tester,
  ) async {
    await _open(tester, image: _testImage(), onCopy: (_) async {});
    await _press(tester, LogicalKeyboardKey.keyP);
    final field = find.widgetWithText(TextField, '4');
    await tester.tap(field);
    await tester.pump();
    await tester.enterText(field, '9');
    await tester.testTextInput.receiveAction(.done);
    await tester.pump();
    expect(find.widgetWithText(TextField, '9'), findsOneWidget);

    // Typed sizes may exceed the slider (pen 1–12); zero is not a size.
    await tester.tap(find.widgetWithText(TextField, '9'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).last, '40');
    await tester.testTextInput.receiveAction(.done);
    await tester.pump();
    expect(find.widgetWithText(TextField, '40'), findsOneWidget);
    // Brackets step within the typed size instead of snapping to 12.
    await _press(tester, LogicalKeyboardKey.bracketLeft);
    expect(find.widgetWithText(TextField, '39'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextField, '39'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).last, '0');
    await tester.testTextInput.receiveAction(.done);
    await tester.pump();
    expect(find.widgetWithText(TextField, '39'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '9');
    await tester.testTextInput.receiveAction(.done);
    await tester.pump();

    // Arrows step by 1 and Shift+arrows by 10, applying at once.
    await tester.tap(find.widgetWithText(TextField, '9'));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(find.widgetWithText(TextField, '10'), findsOneWidget);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();
    expect(find.widgetWithText(TextField, '20'), findsOneWidget);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(find.widgetWithText(TextField, '1'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '9');
    await tester.testTextInput.receiveAction(.done);
    await tester.pump();

    // Digits typed into the field are not tool shortcuts or colour presets.
    await tester.tap(find.widgetWithText(TextField, '9'));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.text('Pen — Drag to draw a stroke'), findsOneWidget);
    expect(find.widgetWithText(TextField, '9'), findsOneWidget);
  });

  testWidgets(
    'Drawing tools share a colour and the highlighter keeps its own',
    (tester) async {
      await _open(tester, image: _testImage(), onCopy: (_) async {});
      await _press(tester, LogicalKeyboardKey.keyP);
      await _press(tester, LogicalKeyboardKey.digit5);
      bool selected(String label) => tester
          .widget<CaptureSwatch>(
            find.byWidgetPredicate(
              (widget) => widget is CaptureSwatch && widget.label == label,
            ),
          )
          .selected;
      await _press(tester, LogicalKeyboardKey.keyA);
      expect(selected('Blue'), isTrue);
      await _press(tester, LogicalKeyboardKey.keyH);
      expect(selected('Yellow'), isTrue);
      await _press(tester, LogicalKeyboardKey.keyT);
      expect(selected('Blue'), isTrue);
    },
  );

  testWidgets('Move, resize and preset shortcuts edit a selected shape', (
    tester,
  ) async {
    final copied = _Copy();
    await _open(tester, image: _testImage(), onCopy: copied.receive);
    await _press(tester, LogicalKeyboardKey.keyR);
    await tester.tap(find.text('Fill'));
    final origin = _sourceOrigin(tester);
    await tester.dragFrom(origin + const Offset(12, 12), const Offset(44, 42));
    await tester.pump();
    await _press(tester, LogicalKeyboardKey.keyV);
    await tester.dragFrom(origin + const Offset(35, 35), const Offset(48, 26));
    await tester.pump();
    await tester.dragFrom(origin + const Offset(104, 59), const Offset(20, 0));
    await tester.pump();
    await _press(tester, LogicalKeyboardKey.digit8);
    expect(find.text('1 object'), findsOneWidget);

    final image = await copied.read(tester);
    addTearDown(image.dispose);
    final pixels = await _pixels(tester, image);
    expect(_rgba(pixels, image, 35, 35), 0x2196f3ff);
    expect(_rgba(pixels, image, 87, 60), 0xffffffff);
    expect(_rgba(pixels, image, 117, 60), 0xffffffff);
  });

  testWidgets('Mosaic brush does not affect pixels off the stroke', (
    tester,
  ) async {
    final copied = _Copy();
    await _open(
      tester,
      image: _testImage(checkerboard: true),
      onCopy: copied.receive,
    );
    await _press(tester, LogicalKeyboardKey.keyM);
    await tester.dragFrom(
      _sourceOrigin(tester) + const Offset(20, 40),
      const Offset(80, 40),
    );
    await tester.pump();

    final image = await copied.read(tester);
    addTearDown(image.dispose);
    final pixels = await _pixels(tester, image);
    expect(_rgba(pixels, image, 29, 70), 0xffffffff);
    expect(_rgba(pixels, image, 30, 70), 0x000000ff);
    expect(_rgba(pixels, image, 29, 40), _rgba(pixels, image, 30, 40));
  });

  testWidgets('Blur samples across a source edge inside its area', (
    tester,
  ) async {
    final copied = _Copy();
    await _open(tester, image: _testImage(), onCopy: copied.receive);
    await _press(tester, LogicalKeyboardKey.keyM);
    await tester.tap(find.text('Blur'));
    await tester.pump();
    await tester.tap(find.text('Area'));
    await tester.pump();
    await tester.dragFrom(
      _sourceOrigin(tester) + const Offset(40, 20),
      const Offset(80, 70),
    );
    await tester.pump();

    final image = await copied.read(tester);
    addTearDown(image.dispose);
    final pixels = await _pixels(tester, image);
    expect(_rgba(pixels, image, 79, 8), 0x2196f3ff);
    final mixed = _rgba(pixels, image, 79, 50);
    expect(mixed >> 24, inExclusiveRange(0x21, 0x4c));
    expect(mixed & 0xff, 0xff);
  });

  testWidgets('Move mode wheel, image drag and scrollbars share a viewport', (
    tester,
  ) async {
    await _open(tester, image: _testImage(), onCopy: (_) async {});
    const center = Offset(640, 414);
    final mouse = await tester.createGesture(kind: .mouse);
    await mouse.addPointer(location: center);
    await tester.sendEventToBinding(
      PointerScrollEvent(position: center, scrollDelta: const Offset(0, -120)),
    );
    await tester.pump();
    expect(find.text('133%'), findsOneWidget);
    expect(find.bySemanticsLabel('Horizontal image scroll'), findsNothing);

    final drag = await tester.startGesture(center, kind: .mouse);
    await drag.moveBy(const Offset(20, 30));
    await tester.pump();
    await drag.up();
    await mouse.moveTo(center);
    await tester.pump();
    expect(find.text('64, 37'), findsOneWidget);
    expect(find.text('0 objects'), findsOneWidget);

    await tester.sendEventToBinding(
      PointerScrollEvent(position: center, scrollDelta: const Offset(0, -1000)),
    );
    await tester.pump();
    final horizontal = find.bySemanticsLabel('Horizontal image scroll');
    final vertical = find.bySemanticsLabel('Vertical image scroll');
    expect(horizontal, findsOneWidget);
    expect(vertical, findsOneWidget);
    (int, int) coordinates() {
      final text = tester.widget<Text>(
        find.textContaining(RegExp(r'^\d+, \d+$')),
      );
      final parts = text.data!.split(', ').map(int.parse).toList();
      return (parts.first, parts.last);
    }

    final (x, y) = coordinates();
    await tester.dragFrom(tester.getCenter(horizontal), const Offset(220, 0));
    await mouse.moveTo(center);
    await tester.pump();
    final (nextX, nextY) = coordinates();
    expect(nextX, greaterThan(x));
    expect(nextY, y);
    await tester.dragFrom(tester.getCenter(vertical), const Offset(0, 140));
    await mouse.moveTo(center);
    await tester.pump();
    final (finalX, finalY) = coordinates();
    expect(finalX, nextX);
    expect(finalY, greaterThan(y));
    await _press(tester, LogicalKeyboardKey.digit0, ctrl: true);
    expect(horizontal, findsNothing);
    expect(vertical, findsNothing);
    await mouse.removePointer();
  });

  testWidgets(
    'Pen, highlighter, mosaic and counter replace the pointer over the image',
    (tester) async {
      await _open(tester, image: _testImage(), onCopy: (_) async {});
      const device = 42;
      final mouse = TestGesture(
        dispatcher: tester.sendEventToBinding,
        kind: .mouse,
        device: device,
      );
      final onImage = _sourceOrigin(tester) + const Offset(50, 40);
      await mouse.addPointer(location: onImage);
      for (final key in [
        LogicalKeyboardKey.keyP,
        LogicalKeyboardKey.keyH,
        LogicalKeyboardKey.keyM,
        LogicalKeyboardKey.keyN,
      ]) {
        await _press(tester, key);
        expect(
          RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(device),
          SystemMouseCursors.none,
        );
        await mouse.moveTo(const Offset(1000, 500));
        await tester.pump();
        expect(
          RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(device),
          SystemMouseCursors.basic,
        );
        await mouse.moveTo(onImage);
        await tester.pump();
      }
      await mouse.removePointer();
    },
  );

  testWidgets('Counter preview matches the marker and follows undo and redo', (
    tester,
  ) async {
    await _open(tester, image: _testImage(), onCopy: (_) async {});
    await _press(tester, LogicalKeyboardKey.keyN);
    final origin = _sourceOrigin(tester);
    final marker = origin + const Offset(40, 40);
    final mouse = await tester.createGesture(kind: .mouse);
    await mouse.addPointer(location: marker);
    await tester.pump();
    final preview = await _annotationInk(tester);
    expect(preview, isNotEmpty);

    await mouse.down(marker);
    await mouse.up();
    await mouse.moveTo(const Offset(1000, 500));
    await tester.pump();
    expect(await _annotationInk(tester), preview);
    expect(find.text('Next  2'), findsOneWidget);

    await tester.tapAt(origin + const Offset(95, 75));
    await tester.pump();
    expect(find.text('Next  3'), findsOneWidget);
    await _press(tester, LogicalKeyboardKey.keyZ, ctrl: true);
    expect(find.text('1 object'), findsOneWidget);
    expect(find.text('Next  2'), findsOneWidget);
    await _press(tester, LogicalKeyboardKey.keyZ, ctrl: true);
    expect(find.text('0 objects'), findsOneWidget);
    expect(find.text('Next  1'), findsOneWidget);
    await _press(tester, LogicalKeyboardKey.keyY, ctrl: true);
    expect(find.text('1 object'), findsOneWidget);
    expect(find.text('Next  2'), findsOneWidget);
    await _press(tester, LogicalKeyboardKey.keyY, ctrl: true);
    expect(find.text('2 objects'), findsOneWidget);
    expect(find.text('Next  3'), findsOneWidget);
    await mouse.removePointer();
  });

  testWidgets('Move and crop cursors follow the available drag action', (
    tester,
  ) async {
    await _open(tester, image: _testImage(), onCopy: (_) async {});
    const device = 42;
    final mouse = TestGesture(
      dispatcher: tester.sendEventToBinding,
      kind: .mouse,
      device: device,
    );
    MouseCursor? activeCursor() =>
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(device);

    final origin = _sourceOrigin(tester);
    final corner = origin + const Offset(18, 18);
    final center = origin + const Offset(72, 50);
    await mouse.addPointer(location: center);
    await tester.pump();
    expect(activeCursor(), SystemMouseCursors.grab);
    await mouse.down(center);
    await tester.pump();
    expect(activeCursor(), SystemMouseCursors.grabbing);
    await mouse.up();

    await _press(tester, LogicalKeyboardKey.keyC);
    expect(activeCursor(), SystemMouseCursors.precise);
    await tester.dragFrom(corner, const Offset(110, 80));
    await tester.pump();
    expect(activeCursor(), SystemMouseCursors.grab);
    await mouse.moveTo(corner);
    await tester.pump();
    expect(activeCursor(), SystemMouseCursors.resizeUpLeftDownRight);
    await mouse.down(corner);
    await tester.pump();
    expect(activeCursor(), SystemMouseCursors.resizeUpLeftDownRight);
    await mouse.up();
    await tester.pump();
    await mouse.moveTo(origin + const Offset(145, 60));
    await tester.pump();
    expect(activeCursor(), SystemMouseCursors.precise);

    // Area mosaic draws a rectangle, so it shows a crosshair, not the brush.
    await _press(tester, LogicalKeyboardKey.keyM);
    expect(activeCursor(), SystemMouseCursors.none);
    await tester.tap(find.text('Area'));
    await mouse.moveTo(center);
    await tester.pump();
    expect(activeCursor(), SystemMouseCursors.precise);
    await mouse.removePointer();
  });

  testWidgets('Holding space shows the pan cursor before dragging', (
    tester,
  ) async {
    await _open(tester, image: _testImage(), onCopy: (_) async {});
    const device = 43;
    final mouse = TestGesture(
      dispatcher: tester.sendEventToBinding,
      kind: .mouse,
      device: device,
    );
    MouseCursor? activeCursor() =>
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(device);

    final center = _sourceOrigin(tester) + const Offset(72, 50);
    await mouse.addPointer(location: center);
    await tester.pump();
    await _press(tester, LogicalKeyboardKey.keyR);
    expect(activeCursor(), SystemMouseCursors.precise);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(activeCursor(), SystemMouseCursors.grab);
    await mouse.down(center);
    await tester.pump();
    expect(activeCursor(), SystemMouseCursors.grabbing);
    await mouse.up();
    await tester.pump();
    expect(activeCursor(), SystemMouseCursors.grab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(activeCursor(), SystemMouseCursors.precise);

    await _press(tester, LogicalKeyboardKey.keyP);
    expect(activeCursor(), SystemMouseCursors.none);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(activeCursor(), SystemMouseCursors.grab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(activeCursor(), SystemMouseCursors.none);
    await mouse.removePointer();
  });

  testWidgets('Font picker previews load one typeface per frame', (
    tester,
  ) async {
    await _open(tester, image: _testImage(), onCopy: (_) async {});
    await _press(tester, .keyT);
    final loading = find.byType(LoadingIndicator);
    // fc-list needs the real clock; a missing command also finishes loading.
    await tester.runAsync(() async {
      await tester.tap(find.text('Inter'));
      await tester.pump();
      for (var i = 0; i < 100 && loading.evaluate().isNotEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
      }
    });
    expect(find.byType(ListTile), findsAtLeast(3));

    Set<String> previews() => {
      for (final text in tester.widgetList<Text>(
        find.descendant(of: find.byType(ListTile), matching: find.byType(Text)),
      ))
        ?text.style?.fontFamily,
    };
    var count = previews().length;
    expect(count, lessThanOrEqualTo(1));
    for (var i = 0; i < 40; i++) {
      await tester.pump();
      expect(previews().length, lessThanOrEqualTo(count + 1));
      count = previews().length;
    }
    expect(count, greaterThan(1));
  });

  testWidgets('Editor controls fit narrow windows', (tester) async {
    await _open(tester, image: _testImage(), onCopy: (_) async {});
    final shortcuts = find.text('Shortcuts');
    for (final width in [1024.0, 960.0, 800.0, 540.0, 480.0, 400.0]) {
      tester.view.physicalSize = Size(width, 500);
      await _press(tester, LogicalKeyboardKey.keyT);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: "Window width $width");
      expect(shortcuts, findsOneWidget);
    }
  });

  testWidgets('Transparent text input and PNG use the same wrapped layout', (
    tester,
  ) async {
    final copied = _Copy();
    await _open(tester, image: _testImage(), onCopy: copied.receive);
    await _press(tester, LogicalKeyboardKey.keyT);
    final point = _sourceOrigin(tester) + const Offset(78, 24);
    await tester.tapAt(point);
    await tester.pump();

    final field = find.byType(TextField);
    final editable = find.byType(EditableText);
    expect(tester.widget<TextField>(field).decoration, isNull);
    expect(tester.getTopLeft(editable), point);
    await tester.enterText(field, 'ABC DE FG');
    await tester.pump(const Duration(milliseconds: 600));
    final inkBefore = await _annotationInk(tester);
    expect(inkBefore.length, greaterThan(200));
    expect(inkBefore.any((pixel) => pixel.$2 > 68), isTrue);

    await _press(tester, LogicalKeyboardKey.enter, ctrl: true);
    final exported = await copied.read(tester);
    addTearDown(exported.dispose);
    final bytes = await _pixels(tester, exported);
    final inkAfter = {
      for (var y = 0; y < exported.height; y++)
        for (var x = 0; x < exported.width; x++)
          if (_rgba(bytes, exported, x, y) >> 24 > 180) (x, y),
    };
    expect(inkAfter, inkBefore);
  });

  testWidgets(
    'Text supports finish, undo and dirty close through the native callback',
    (tester) async {
      final requests = ChangeNotifier();
      addTearDown(requests.dispose);
      var closed = false;
      await _open(
        tester,
        image: _testImage(),
        onCopy: (_) async {},
        onClose: () => closed = true,
        closeRequests: requests,
      );
      await _press(tester, LogicalKeyboardKey.keyT);
      await tester.tapAt(_sourceOrigin(tester) + const Offset(20, 36));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'Example annotation');
      await _press(tester, LogicalKeyboardKey.enter, ctrl: true);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('1 object'), findsOneWidget);

      requests.notifyListeners();
      await tester.pumpAndSettle();
      expect(find.text('Discard unsaved edits?'), findsOneWidget);
      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(closed, isFalse);
      await _press(tester, LogicalKeyboardKey.keyZ, ctrl: true);
      expect(find.text('0 objects'), findsOneWidget);
      requests.notifyListeners();
      expect(closed, isTrue);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Ctrl+C clears unsaved edits only after a successful copy', (
    tester,
  ) async {
    final requests = ChangeNotifier();
    addTearDown(requests.dispose);
    var closed = false;
    var failCopy = true;
    late Completer<void> copyAttempted;
    await _open(
      tester,
      image: _testImage(),
      onCopy: (_) async {
        copyAttempted.complete();
        if (failCopy) throw StateError('Clipboard unavailable');
      },
      onClose: () => closed = true,
      closeRequests: requests,
    );
    Future<void> copy() async {
      await tester.runAsync(() async {
        copyAttempted = Completer<void>();
        await _press(tester, LogicalKeyboardKey.keyC, ctrl: true);
        await copyAttempted.future.timeout(const Duration(seconds: 5));
      });
      await tester.pumpAndSettle();
    }

    await _press(tester, LogicalKeyboardKey.keyN);
    final origin = _sourceOrigin(tester);
    await tester.tapAt(origin + const Offset(30, 30));
    await tester.pump();
    final edited = find.text('160 × 120 · Edited');
    expect(edited, findsOneWidget);

    await copy();
    expect(edited, findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    failCopy = false;
    await copy();
    expect(edited, findsNothing);

    await tester.tapAt(origin + const Offset(80, 70));
    await tester.pump();
    expect(edited, findsOneWidget);
    requests.notifyListeners();
    await tester.pumpAndSettle();
    expect(find.text('Discard unsaved edits?'), findsOneWidget);
    expect(closed, isFalse);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();

    await _press(tester, LogicalKeyboardKey.keyZ, ctrl: true);
    requests.notifyListeners();
    expect(closed, isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Eyedropper applies the source pixel under an annotation', (
    tester,
  ) async {
    final copied = _Copy();
    await _open(tester, image: _testImage(), onCopy: copied.receive);
    final mouse = await _mouse(tester);
    final origin = _sourceOrigin(tester);
    await _press(tester, .keyR);
    await tester.tap(find.text('Fill'));
    await tester.dragFrom(origin + const Offset(10, 10), const Offset(100, 60));
    await tester.pump();
    await _press(tester, .keyV);
    await tester.tapAt(origin + const Offset(40, 40));
    await tester.pump();

    await _pick(
      tester,
      mouse,
      origin + const Offset(40.5, 40.5),
      start: () => _press(tester, .keyI),
    );
    expect(
      find.text(
        'Eyedropper — Click to apply the color, then return to Move / select',
      ),
      findsOneWidget,
    );
    expect(find.text('#2196F3   40, 40'), findsOneWidget);
    await _press(tester, .delete);
    await _press(tester, .keyZ, ctrl: true);
    expect(find.text('1 object'), findsOneWidget);
    await mouse.moveTo(origin + const Offset(-30, 40));
    await tester.pump();
    expect(_loupe, findsNothing);
    await mouse.down(origin + const Offset(-30, 40));
    await mouse.up();
    await mouse.moveTo(origin + const Offset(40.5, 40.5));
    await tester.pump();
    expect(_loupe, findsOneWidget);
    await mouse.down(origin + const Offset(40.5, 40.5));
    await mouse.up();
    await tester.pump();
    expect(_loupe, findsNothing);

    var image = await copied.read(tester);
    addTearDown(image.dispose);
    expect(_rgba(await _pixels(tester, image), image, 100, 40), 0x2196f3ff);
    await _press(tester, .keyZ, ctrl: true);
    image = await copied.read(tester);
    addTearDown(image.dispose);
    expect(_rgba(await _pixels(tester, image), image, 100, 40), 0xf44336ff);
  });

  testWidgets('Eyedropper keys adjust, copy and cancel without closing', (
    tester,
  ) async {
    var closed = false;
    final values = <String>[];
    await _open(
      tester,
      image: _testImage(),
      onCopy: (_) async {},
      onCopyText: (text) async => values.add(text),
      onClose: () => closed = true,
    );
    final mouse = await _mouse(tester);
    final origin = _sourceOrigin(tester);
    await _press(tester, .keyP);
    await _pick(
      tester,
      mouse,
      origin + const Offset(79.5, .5),
      start: () => _press(tester, .keyI),
    );
    await _press(tester, .keyC, ctrl: true);
    await _press(tester, .arrowUp);
    await _press(tester, .arrowRight);
    await _press(tester, .keyC, ctrl: true);
    await _press(tester, .keyF);
    await _press(tester, .keyC, ctrl: true);
    expect(values, ['#2196F3', '#4CAF50', 'rgb(76, 175, 80)']);
    await tester.sendKeyDownEvent(.shiftLeft);
    await _press(tester, .arrowRight);
    await tester.sendKeyUpEvent(.shiftLeft);
    expect(find.text('rgb(76, 175, 80)   90, 0'), findsOneWidget);

    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: origin + const Offset(90, 10),
        scrollDelta: const Offset(0, -120),
      ),
    );
    await tester.pump();
    expect(find.text('16×'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    for (final width in [1024.0, 800.0, 540.0, 400.0]) {
      tester.view.physicalSize = Size(width, 500);
      await tester.pumpAndSettle();
      expect(find.text('Nudge 1 px'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'Window width $width');
    }
    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();

    await tester.sendKeyDownEvent(.escape);
    await tester.sendKeyRepeatEvent(.escape);
    await tester.sendKeyUpEvent(.escape);
    await tester.pumpAndSettle();
    expect(_loupe, findsNothing);
    expect(closed, isFalse);
    expect(find.text('160 × 120'), findsOneWidget);
    final red = tester.widget<CaptureSwatch>(find.byType(CaptureSwatch).first);
    expect(red.selected, isTrue);
    await _press(tester, .keyI);
    await _press(tester, .keyI);
    expect(find.text('Nudge 1 px'), findsNothing);
    await _press(tester, .escape);
    expect(closed, isTrue);
  });

  testWidgets('Color dialog picks from the image and keeps the text session', (
    tester,
  ) async {
    await _open(tester, image: _testImage(), onCopy: (_) async {});
    final mouse = await _mouse(tester);
    final origin = _sourceOrigin(tester);
    await _press(tester, .keyT);
    await tester.tapAt(origin + const Offset(20, 30));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'Note');
    final swatch = find.byWidgetPredicate(
      (widget) => widget is CaptureSwatch && widget.label == 'Custom color',
    );
    final dialog = find.byType(Dialog);
    final hex = find.descendant(of: dialog, matching: find.byType(TextField));
    String hexText() => tester.widget<TextField>(hex).controller!.text;
    Future<void> pickFromDialog() => _pick(
      tester,
      mouse,
      origin + const Offset(25, 35),
      start: () => tester.sendKeyEvent(.keyI),
    );

    await tester.tap(swatch);
    await tester.pumpAndSettle();
    await tester.enterText(hex, 'AABBCC');
    await pickFromDialog();
    expect(dialog, findsNothing);
    await _press(tester, .escape);
    await tester.pumpAndSettle();
    expect(hexText(), 'AABBCC');

    await tester.tap(hex);
    await pickFromDialog();
    await mouse.down(origin + const Offset(25, 35));
    await mouse.up();
    await tester.pumpAndSettle();
    expect(hexText(), '2196F3');
    await tester.enterText(hex, '2196F4');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<CaptureSwatch>(swatch).color,
      isSameColorAs(const Color(0xff2196f4)),
    );

    final text = tester.widget<TextField>(find.byType(TextField));
    expect(text.controller!.text, 'Note');
    expect(text.focusNode!.hasFocus, isTrue);
    await _press(tester, .enter, ctrl: true);
    expect(find.text('1 object'), findsOneWidget);
  });

  testWidgets('Keyboard shortcuts fit a tiled window without scrolling', (
    tester,
  ) async {
    final copied = _Copy();
    await _open(tester, image: _testImage(), onCopy: copied.receive);
    // Shorter than the 710 px the old two-column list needed.
    tester.view.physicalSize = const Size(1440, 640);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shortcuts'));
    await tester.pumpAndSettle();
    final list = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(Scrollable),
    );
    expect(tester.state<ScrollableState>(list).position.maxScrollExtent, 0);
    expect(find.text('Preset color'), findsOneWidget);
    expect(tester.getRect(find.text('Close').last).bottom, lessThan(640));
  });
}
