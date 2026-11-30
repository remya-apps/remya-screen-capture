import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_screen_capture/app.dart';
import 'package:remya_screen_capture/features/screenshot/capture_geometry.dart';
import 'package:remya_screen_capture/features/screenshot/capture_overlay.dart';
import 'package:remya_screen_capture/features/screenshot/capture_session.dart';

const _viewport = Size(640, 400);
const _scale = 2.0;
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final backdrop = _sampleDesktop();
  final output = FrozenOutput(
    CaptureMonitor({
      'id': 1,
      'name': 'Showcase',
      'focused': true,
      'x': 0,
      'y': 0,
      'width': backdrop.width,
      'height': backdrop.height,
      'scale': _scale,
      'transform': 0,
      'activeWorkspace': {'id': 1},
      'specialWorkspace': <String, Object?>{},
    }),
    Uint8List(0),
    backdrop,
    (await backdrop.toByteData())!,
  );
  final session = CaptureSession([output], [], output);
  final boundary = GlobalKey();
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: remyaCaptureTheme(.dark),
      home: Center(
        child: SizedBox.fromSize(
          size: _viewport,
          child: RepaintBoundary(
            key: boundary,
            child: Material(
              type: .transparency,
              child: CaptureOverlay(
                session: session,
                output: output,
                onCapture: (_) {},
                onPickColor: (_, {required keepPicking}) {},
                onColorHistory: () {},
                onScroll: () {},
                onBack: session.clearSelection,
                onDone: () {},
              ),
            ),
          ),
        ),
      ),
    ),
  );
  try {
    await SchedulerBinding.instance.endOfFrame;
    for (final (name, tools, start, end) in [
      ('region-copy-edit', false, const Offset(70, 77), const Offset(427, 248)),
      ('region-scan-qr', true, const Offset(442, 91), const Offset(558, 207)),
    ]) {
      session.clearSelection();
      if (!session.startDrag(output, start, _viewport, tools)) {
        throw StateError('Cannot start the $name selection');
      }
      session.endDrag(output, end, _viewport);
      if (session.toolSelection != tools ||
          session.selection != Rect.fromPoints(start * _scale, end * _scale)) {
        throw StateError('Unexpected $name selection');
      }
      await SchedulerBinding.instance.endOfFrame;
      final surface =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await surface.toImage(pixelRatio: _scale);
      try {
        final png = (await image.toByteData(format: .png))!;
        await File('showcase/$name.png')
            .writeAsBytes(Uint8List.sublistView(png));
      } finally {
        image.dispose();
      }
    }
  } catch (error, stack) {
    stderr.writeln(error);
    stderr.writeln(stack);
    exit(1);
  }
  exit(0);
}

ui.Image _sampleDesktop() {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(_scale);
  canvas.drawColor(const Color(0xffe7eee8), .src);

  void block(Rect rect, Color color, [double radius = 0]) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius)),
      Paint()..color = color,
    );
  }

  void text(
    String label,
    Offset origin,
    double size, {
    FontWeight weight = .w500,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: size,
          fontWeight: weight,
          color: const Color(0xff263b31),
        ),
      ),
      textDirection: .ltr,
    )..layout();
    painter.paint(canvas, origin);
    painter.dispose();
  }

  block(const Rect.fromLTWH(54, 49, 532, 228), const Color(0xfff7faf2), 22);
  text('Coast Trail', const Offset(86, 91), 24, weight: .w700);
  text('Cedar Point  ·  4.2 km', const Offset(87, 125), 12);
  block(const Rect.fromLTWH(86, 154, 323, 76), const Color(0xffc9ded2), 12);

  canvas.save();
  canvas.clipRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(86, 154, 323, 76),
      const Radius.circular(12),
    ),
  );
  canvas.drawCircle(
    const Offset(337, 174),
    12,
    Paint()..color = const Color(0xfff4dda9),
  );
  canvas.drawPath(
    Path()
      ..moveTo(79, 222)
      ..quadraticBezierTo(153, 150, 221, 188)
      ..quadraticBezierTo(265, 212, 323, 185)
      ..quadraticBezierTo(374, 167, 416, 213)
      ..lineTo(416, 233)
      ..lineTo(79, 233)
      ..close(),
    Paint()..color = const Color(0xff68978c),
  );
  canvas.drawPath(
    Path()
      ..moveTo(76, 219)
      ..quadraticBezierTo(161, 187, 227, 211)
      ..quadraticBezierTo(313, 235, 416, 197)
      ..lineTo(416, 233)
      ..lineTo(76, 233)
      ..close(),
    Paint()..color = const Color(0xff356460),
  );
  canvas.restore();

  block(const Rect.fromLTWH(445, 94, 110, 110), Colors.white, 10);
  _drawQr(canvas, const Offset(462.5, 111.5));
  text('Open trail map', const Offset(455, 220), 12);

  final picture = recorder.endRecording();
  final image = picture.toImageSync(
    (_viewport.width * _scale).toInt(),
    (_viewport.height * _scale).toInt(),
  );
  picture.dispose();
  return image;
}

void _drawQr(Canvas canvas, Offset origin) {
  // QR modules for https://example.com, generated as a fixed sample.
  const rows = [
    0x1fd347f,
    0x104c141,
    0x1745d5d,
    0x174195d,
    0x174ad5d,
    0x1045541,
    0x1fd557f,
    0x16b00,
    0x1b4e941,
    0x1139fbe,
    0x12c6bb9,
    0xd0f8ef,
    0x1cfbb61,
    0x1400f12,
    0x1ac3b5f,
    0x17220ed,
    0x15645f6,
    0x17d16,
    0x1fc2151,
    0x104d712,
    0x1759ff1,
    0x17545c3,
    0x174969f,
    0x105c637,
    0x1fd4d49,
  ];
  const module = 3.0;
  final ink = Paint()..color = Colors.black;
  for (var y = 0; y < rows.length; y++) {
    for (var x = 0; x < rows.length; x++) {
      if (rows[y] & (1 << (rows.length - x - 1)) == 0) continue;
      canvas.drawRect(
        Rect.fromLTWH(
          origin.dx + x * module,
          origin.dy + y * module,
          module,
          module,
        ),
        ink,
      );
    }
  }
}
