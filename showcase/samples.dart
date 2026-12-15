// Sample data, synthetic artwork, and fake backends shared across showcase
// scenes. No scene touches D-Bus, the network, or host services.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_client/remya_client.dart';
import 'package:remya_screen_capture/features/screenshot/capture_geometry.dart';
import 'package:remya_screen_capture/features/screenshot/capture_session.dart';
import 'package:remya_screen_capture/features/text_recognition/text_models.dart';
import 'package:remya_screen_capture/src/rust_bridge/api.dart'
    show TextLine, TextRegion;

import 'support.dart';

/// Loads Inter, Material Icons, Material Symbols Rounded, and a monospace font
/// so every capture control and code panel renders with real glyphs.
Future<void> loadCaptureShowcaseFonts(WidgetTester tester) async {
  await loadShowcaseFonts(tester);
  await tester.runAsync(() async {
    await (FontLoader('packages/material_symbols_icons/MaterialSymbolsRounded')
          ..addFont(
            rootBundle.load(
              'packages/material_symbols_icons/lib/fonts/'
              'MaterialSymbolsRounded.ttf',
            ),
          ))
        .load();
    final mono = await Process.run('env', [
      '-u',
      'FONTCONFIG_FILE',
      'fc-match',
      '--format=%{file}',
      'monospace',
    ]);
    final monoPath = (mono.stdout as String).trim();
    if (monoPath.isNotEmpty && File(monoPath).existsSync()) {
      final bytes = ByteData.sublistView(await File(monoPath).readAsBytes());
      for (final family in [
        'JetBrains Mono',
        'JetBrainsMono Nerd Font Mono',
        'monospace',
      ]) {
        await (FontLoader(family)..addFont(Future.value(bytes))).load();
      }
    }
  });
}

/// App wrapper using the shared Remya theme; keeps the canvas transparent when
/// [transparent] is true (for floating overlays and toolbars).
Widget captureShowcaseApp({
  required Brightness brightness,
  required Widget child,
  bool transparent = false,
}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: showcaseTheme(brightness).theme(brightness),
  home: transparent ? Material(type: .transparency, child: child) : child,
);

/// Synthetic desktop backdrop with a trail card, landscape art, and a real
/// https://example.com QR code for capture overlay scenes.
Future<FrozenOutput> sampleFrozenOutput(
  Brightness brightness, {
  Size viewport = const Size(820, 480),
  double scale = 2.0,
  double cardTop = 60,
}) async {
  final image = _paintDesktopBackdrop(brightness, viewport, scale, cardTop);
  final pixels = (await image.toByteData())!;
  return FrozenOutput(
    CaptureMonitor({
      'id': 1,
      'name': 'DP-1',
      'focused': true,
      'x': 0,
      'y': 0,
      'width': image.width,
      'height': image.height,
      'scale': scale,
      'transform': 0,
      'activeWorkspace': {'id': 1},
      'specialWorkspace': <String, Object?>{},
    }),
    Uint8List(0),
    image,
    pixels,
  );
}

ui.Image _paintDesktopBackdrop(
  Brightness brightness,
  Size viewport,
  double scale,
  double cardTop,
) {
  final dark = brightness == .dark;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(scale);

  // Wallpaper gradient.
  final full = Offset.zero & viewport;
  canvas.drawRect(
    full,
    Paint()
      ..shader = ui.Gradient.linear(
        full.topLeft,
        full.bottomRight,
        dark
            ? const [Color(0xff141c24), Color(0xff1c292b)]
            : const [Color(0xffdfe8e4), Color(0xffd0e0dc)],
      ),
  );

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
    Color? color,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: size,
          fontWeight: weight,
          color:
              color ??
              (dark ? const Color(0xffe6eee9) : const Color(0xff20342b)),
        ),
      ),
      textDirection: .ltr,
    )..layout();
    painter.paint(canvas, origin);
    painter.dispose();
  }

  // Center card (620 x 256, leaving room below for selection actions & hints).
  final card = Rect.fromLTWH((viewport.width - 620) / 2, cardTop, 620, 256);
  block(card, dark ? const Color(0xff1e272a) : const Color(0xfff7faf6), 24);

  text('Coast Trail', Offset(card.left + 36, card.top + 34), 26, weight: .w700);
  text(
    'Cedar Point (4.2 km)',
    Offset(card.left + 37, card.top + 70),
    13,
    color: dark ? const Color(0xffa7bab1) : const Color(0xff526b60),
  );

  // Landscape illustration.
  final art = Rect.fromLTWH(card.left + 36, card.top + 104, 372, 118);
  block(art, dark ? const Color(0xff273f3c) : const Color(0xffc9ded2), 16);
  canvas.save();
  canvas.clipRRect(RRect.fromRectAndRadius(art, const Radius.circular(16)));
  canvas.drawCircle(
    Offset(art.right - 72, art.top + 32),
    16,
    Paint()..color = dark ? const Color(0xffe8c982) : const Color(0xfff4dda9),
  );
  canvas.drawPath(
    Path()
      ..moveTo(art.left - 8, art.bottom - 14)
      ..quadraticBezierTo(
        art.left + 84,
        art.top + 18,
        art.left + 168,
        art.top + 60,
      )
      ..quadraticBezierTo(
        art.left + 224,
        art.top + 88,
        art.left + 288,
        art.top + 52,
      )
      ..quadraticBezierTo(
        art.left + 340,
        art.top + 30,
        art.right + 8,
        art.bottom - 18,
      )
      ..lineTo(art.right + 8, art.bottom + 4)
      ..lineTo(art.left - 8, art.bottom + 4)
      ..close(),
    Paint()..color = dark ? const Color(0xff4a7b73) : const Color(0xff68978c),
  );
  canvas.drawPath(
    Path()
      ..moveTo(art.left - 10, art.bottom - 18)
      ..quadraticBezierTo(
        art.left + 94,
        art.top + 58,
        art.left + 182,
        art.top + 84,
      )
      ..quadraticBezierTo(
        art.left + 278,
        art.bottom - 4,
        art.right + 8,
        art.top + 68,
      )
      ..lineTo(art.right + 8, art.bottom + 4)
      ..lineTo(art.left - 10, art.bottom + 4)
      ..close(),
    Paint()..color = dark ? const Color(0xff264e4b) : const Color(0xff356460),
  );
  canvas.restore();

  // QR code tile on the right side of the card.
  final qrTile = Rect.fromLTWH(card.right - 168, card.top + 48, 128, 128);
  block(qrTile, Colors.white, 14);
  _drawQr(canvas, Offset(qrTile.left + 20, qrTile.top + 20), module: 3.5);
  text(
    'Open trail map',
    Offset(qrTile.left + 14, qrTile.bottom + 14),
    13,
    color: dark ? const Color(0xffa7bab1) : const Color(0xff526b60),
  );

  final picture = recorder.endRecording();
  final image = picture.toImageSync(
    (viewport.width * scale).round(),
    (viewport.height * scale).round(),
  );
  picture.dispose();
  return image;
}

void _drawQr(Canvas canvas, Offset origin, {double module = 3.0}) {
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

/// Synthetic MD3E "Shape morphing pills" card (784 x 340) for the annotation
/// editor showcase, matching the Figma design composition.
ui.Image sampleEditorScreenshot(Brightness brightness) {
  final dark = brightness == .dark;
  const size = Size(784, 340);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);

  // Subtle outer frame matching the dark/light desktop surface.
  canvas.drawRect(
    Offset.zero & size,
    Paint()..color = dark ? const Color(0xff1e1c24) : const Color(0xffeae6f2),
  );

  // Main rounded MD3E expressive purple card.
  const card = Rect.fromLTWH(16, 16, 752, 308);
  final cardRRect = RRect.fromRectAndRadius(card, const Radius.circular(28));
  canvas.drawRRect(
    cardRRect,
    Paint()..color = dark ? const Color(0xff523b96) : const Color(0xff5b42a3),
  );

  canvas.save();
  canvas.clipRRect(cardRRect);

  // Decorative 8-petal MD3E scalloped flower on the right.
  const flowerCenter = Offset(586, 168);
  final flower = Path();
  const petals = 8;
  const steps = 160;
  for (var i = 0; i <= steps; i++) {
    final theta = (i / steps) * 2 * math.pi;
    final radius = 92 + 22 * math.cos(petals * theta);
    final pt = Offset(
      flowerCenter.dx + radius * math.cos(theta),
      flowerCenter.dy + radius * math.sin(theta),
    );
    if (i == 0) {
      flower.moveTo(pt.dx, pt.dy);
    } else {
      flower.lineTo(pt.dx, pt.dy);
    }
  }
  flower.close();
  canvas.drawPath(flower, Paint()..color = const Color(0xffd5c5ff));

  // Soft pink organic 4-lobe accent in bottom-right corner.
  const blobCenter = Offset(706, 294);
  final blob = Path();
  for (var i = 0; i <= 120; i++) {
    final theta = (i / 120) * 2 * math.pi;
    final radius = 58 + 7 * math.cos(4 * theta);
    final pt = Offset(
      blobCenter.dx + radius * math.cos(theta),
      blobCenter.dy + radius * math.sin(theta),
    );
    if (i == 0) {
      blob.moveTo(pt.dx, pt.dy);
    } else {
      blob.lineTo(pt.dx, pt.dy);
    }
  }
  blob.close();
  canvas.drawPath(blob, Paint()..color = const Color(0xfff0b7c7));

  void label(
    String text,
    Offset at,
    double fontSize, {
    FontWeight weight = .w600,
    Color color = Colors.white,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: fontSize,
          fontWeight: weight,
          color: color,
        ),
      ),
      textDirection: .ltr,
    )..layout();
    painter.paint(canvas, at);
    painter.dispose();
  }

  // Title + high-contrast subtitle strip (blurred by Mosaic in the editor).
  label('Shape morphing pills', const Offset(56, 62), 26, weight: .w700);
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(56, 102, 268, 30),
      const Radius.circular(8),
    ),
    Paint()..color = const Color(0xff1e1633),
  );
  label(
    'Adaptive corners · spring motion',
    const Offset(66, 108),
    14,
    weight: .w600,
    color: const Color(0xfff0b7c7),
  );

  // Three lavender pill shapes at the bottom-left.
  final pillPaint = Paint()..color = const Color(0xffd5c5ff);
  for (final rect in const [
    Rect.fromLTWH(56, 246, 118, 38),
    Rect.fromLTWH(184, 246, 92, 38),
    Rect.fromLTWH(286, 246, 148, 38),
  ]) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(19)),
      pillPaint,
    );
  }

  canvas.restore();

  final picture = recorder.endRecording();
  final image = picture.toImageSync(size.width.round(), size.height.round());
  picture.dispose();
  return image;
}

/// Sample code image + matching OCR [TextLine]s for [TextReviewPanel].
Future<({Uint8List png, Size size, List<TextLine> lines})> sampleOcrSnippet(
  Brightness brightness,
) async {
  final dark = brightness == .dark;
  const size = Size(540, 340);
  const codeLines = [
    'fn clamp_region(rect: Rect, bounds: Size) -> Rect {',
    '    let x = rect.x.clamp(0, bounds.width);',
    '    let y = rect.y.clamp(0, bounds.height);',
    '    let w = rect.width.min(bounds.width - x);',
    '    let h = rect.height.min(bounds.height - y);',
    '    Rect::new(x, y, w, h)',
    '}',
  ];

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRRect(
    RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14)),
    Paint()..color = dark ? const Color(0xff1a1f29) : const Color(0xfff7f9fc),
  );

  // Window dots and filename.
  const dots = [Color(0xffe06c75), Color(0xffe5c07b), Color(0xff98c379)];
  for (var i = 0; i < dots.length; i++) {
    canvas.drawCircle(Offset(28 + i * 18.0, 26), 5.5, Paint()..color = dots[i]);
  }
  final header = TextPainter(
    text: TextSpan(
      text: 'geometry.rs',
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: 12,
        fontWeight: .w500,
        color: dark ? const Color(0xff8e99ad) : const Color(0xff626e82),
      ),
    ),
    textDirection: .ltr,
  )..layout();
  header.paint(canvas, const Offset(96, 18));
  header.dispose();

  final lines = <TextLine>[];
  const baseX = 28.0;
  const baseY = 64.0;
  const lineStep = 34.0;
  const charWidth = 9.0;

  for (var i = 0; i < codeLines.length; i++) {
    final raw = codeLines[i];
    final trimmed = raw.trimLeft();
    final indent = raw.length - trimmed.length;
    final y = baseY + i * lineStep;
    final x = baseX + indent * charWidth;

    final painter = TextPainter(
      text: TextSpan(
        text: raw,
        style: TextStyle(
          fontFamily: 'JetBrains Mono',
          fontFamilyFallback: const ['monospace'],
          fontSize: 14,
          color: dark ? const Color(0xffdbe3f2) : const Color(0xff1e2736),
        ),
      ),
      textDirection: .ltr,
    )..layout();
    painter.paint(canvas, Offset(baseX, y));
    painter.dispose();

    final glyphs = [
      for (final rune in trimmed.runes) String.fromCharCode(rune),
    ];
    final centers = Float32List(glyphs.length);
    final scores = Float32List(glyphs.length);
    for (var j = 0; j < glyphs.length; j++) {
      centers[j] = x + (j + 0.5) * charWidth;
      scores[j] = 0.98;
    }
    lines.add(
      TextLine(
        region: TextRegion(
          x: x.round(),
          y: y.round(),
          width: (glyphs.length * charWidth).round(),
          height: 22,
        ),
        glyphs: glyphs,
        centers: centers,
        scores: scores,
      ),
    );
  }

  final picture = recorder.endRecording();
  final image = picture.toImageSync(size.width.round(), size.height.round());
  picture.dispose();
  final png = (await image.toByteData(format: .png))!;
  image.dispose();
  return (png: Uint8List.sublistView(png), size: size, lines: lines);
}

/// Sample 16:9 video preview widget and 8 filmstrip thumbnail PNGs for
/// [VideoEditor].
Future<({Widget frame, List<Uint8List?> thumbnails})> sampleVideoContent(
  Brightness brightness,
) async {
  final dark = brightness == .dark;
  final thumbnails = <Uint8List?>[];
  for (var i = 0; i < 8; i++) {
    final t = i / 7;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const s = Size(160, 90);
    canvas.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          const Offset(160, 90),
          dark
              ? [
                  Color.lerp(
                    const Color(0xff16202e),
                    const Color(0xff1e2d3b),
                    t,
                  )!,
                  Color.lerp(
                    const Color(0xff233347),
                    const Color(0xff29424a),
                    t,
                  )!,
                ]
              : [
                  Color.lerp(
                    const Color(0xffdce7f5),
                    const Color(0xffd2ebe4),
                    t,
                  )!,
                  Color.lerp(
                    const Color(0xffc9daf0),
                    const Color(0xffbfd8d4),
                    t,
                  )!,
                ],
        ),
    );
    // Moving card silhouette to make each filmstrip thumbnail distinct.
    final card = Rect.fromLTWH(20 + t * 24, 16, 100, 58);
    canvas.drawRRect(
      RRect.fromRectAndRadius(card, const Radius.circular(8)),
      Paint()..color = dark ? const Color(0xff2b384a) : Colors.white,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(card.left + 10, card.top + 12, 48, 8),
        const Radius.circular(4),
      ),
      Paint()..color = const Color(0xff4c7cf0),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(card.left + 10, card.top + 28, 72, 20),
        const Radius.circular(5),
      ),
      Paint()..color = dark ? const Color(0xff3b4d63) : const Color(0xffe6eef8),
    );
    final pic = recorder.endRecording();
    final img = pic.toImageSync(160, 90);
    pic.dispose();
    final data = (await img.toByteData(format: .png))!;
    img.dispose();
    thumbnails.add(Uint8List.sublistView(data));
  }

  final frame = DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: .topLeft,
        end: .bottomRight,
        colors: dark
            ? const [Color(0xff151e2b), Color(0xff21363d)]
            : const [Color(0xffdde9f6), Color(0xffcde3de)],
      ),
    ),
    child: Center(
      child: Container(
        width: 440,
        padding: const .all(24),
        decoration: BoxDecoration(
          color: dark ? const Color(0xff1e2736) : Colors.white,
          borderRadius: .circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? 0.35 : 0.10),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: .min,
          crossAxisAlignment: .start,
          children: [
            Row(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: const BoxDecoration(
                    color: Color(0xff4c7cf0),
                    shape: .circle,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'Hyprland Workspace Demo',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 16,
                    fontWeight: .w700,
                    color: dark
                        ? const Color(0xffe7edf7)
                        : const Color(0xff1c2430),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              height: 112,
              decoration: BoxDecoration(
                color: dark ? const Color(0xff283447) : const Color(0xfff2f6fb),
                borderRadius: .circular(12),
              ),
              padding: const .all(14),
              child: Row(
                crossAxisAlignment: .end,
                mainAxisAlignment: .spaceEvenly,
                children: [
                  for (final height in [42.0, 68.0, 52.0, 82.0, 60.0, 74.0])
                    Container(
                      width: 32,
                      height: height,
                      decoration: BoxDecoration(
                        color: const Color(0xff4c7cf0).withValues(alpha: 0.85),
                        borderRadius: .circular(8),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  return (frame: frame, thumbnails: thumbnails);
}

/// Fake preferences backed by the shipped registration defaults (no D-Bus).
class ShowcaseAppPreferences implements AppPreferences {
  ShowcaseAppPreferences() {
    final registration = jsonDecode(
      File('linux/packaging/remya-screen-capture.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    values = {
      for (final entry in (registration['settings'] as Map).entries)
        entry.key as String: entry.value['default'],
    };
  }

  late final Map<String, dynamic> values;
  final _changes = StreamController<String>.broadcast();

  @override
  String get id => 'remya-screen-capture';

  @override
  Future<Map<String, dynamic>> get(String key) async => {
    'id': '$id.$key',
    'value': values[key],
    'revision': 'showcase',
  };

  @override
  Future<Map<String, dynamic>> set(String key, Object? value) async {
    values[key] = value;
    _changes.add(key);
    return get(key);
  }

  @override
  Stream<Map<String, dynamic>> watch(String key) async* {
    final pending = _changes.stream.where((changed) => changed == key);
    yield await get(key);
    await for (final _ in pending) {
      yield await get(key);
    }
  }

  @override
  Future<void> close() => _changes.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Fake OCR model store with pre-populated sparse files in a temp directory
/// so the Settings page shows installed models without downloading anything.
class ShowcaseTextModels extends TextModelStore {
  ShowcaseTextModels(Directory directory, List<TextModel> installed)
    : super(directory: directory) {
    for (final model in installed) {
      for (final path in [detector(model), recognizer(model)]) {
        final part = path.endsWith('det.onnx') ? 'det' : 'rec';
        final bytes = model.files.firstWhere((file) => file.part == part).bytes;
        final file = File(path)..parent.createSync(recursive: true);
        final output = file.openSync(mode: FileMode.write);
        output.truncateSync(bytes);
        output.closeSync();
      }
    }
  }
}
