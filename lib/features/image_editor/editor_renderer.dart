part of 'image_editor.dart';

class _EditorRenderer {
  _EditorRenderer(this.image);

  final ui.Image image;
  final _pixelated = <int, ui.Image>{};
  Rect get _bounds =>
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());

  void dispose() {
    for (final image in _pixelated.values) {
      image.dispose();
    }
  }

  Future<Uint8List> export(_Document document) async {
    final crop = document.crop;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..translate(-crop.left, -crop.top);
    paint(canvas, document);
    final picture = recorder.endRecording();
    try {
      final exported = await picture.toImage(
        crop.width.round(),
        crop.height.round(),
      );
      try {
        final bytes = await exported.toByteData(format: .png);
        if (bytes == null) throw StateError('Could not encode PNG');
        return bytes.buffer.asUint8List(
          bytes.offsetInBytes,
          bytes.lengthInBytes,
        );
      } finally {
        exported.dispose();
      }
    } finally {
      picture.dispose();
    }
  }

  void paint(
    Canvas canvas,
    _Document document, {
    _Annotation? draft,
    int? replacing,
  }) {
    canvas.save();
    canvas.clipRect(document.crop, doAntiAlias: false);
    canvas.drawImage(image, Offset.zero, Paint());
    final objects = [
      for (final (index, object) in document.objects.indexed)
        index == replacing ? draft : object,
      if (replacing == null) draft,
    ].nonNulls;
    final spots = Path();
    var spotlit = false;
    for (final object in objects) {
      _paintObject(canvas, object);
      if (object.tool == .spotlight && object.isDrawable) {
        spots.addRRect(object.frame);
        spotlit = true;
      }
    }
    // One dim layer over everything, so overlapping spotlights do not stack.
    if (spotlit) {
      canvas.drawPath(
        Path.combine(.difference, Path()..addRect(document.crop), spots),
        Paint()..color = Colors.black.withValues(alpha: _spotlightDim),
      );
    }
    canvas.restore();
  }

  void _paintObject(Canvas canvas, _Annotation object) {
    if (!object.isDrawable) return;
    final style = object.style;
    final paint = Paint()
      ..color = style.color
      ..strokeWidth = style.size
      ..style = style.fill ? .fill : .stroke
      ..strokeCap = .round
      ..strokeJoin = .round;
    final start = object.points.first;
    final end = object.points.last;
    switch (object.tool) {
      case .pen || .highlighter:
        if (object.tool == .highlighter) {
          paint.color = style.color.withValues(alpha: _highlighterOpacity);
        }
        _stroke(canvas, object.points, paint);
      case .rectangle:
        canvas.drawRRect(object.frame, paint);
      case .ellipse:
        canvas.drawOval(Rect.fromPoints(start, end), paint);
      case .line || .arrow:
        canvas.drawLine(start, end, paint);
        if (style.ends != .line) _arrowhead(canvas, start, end, paint);
        if (style.ends == .double) _arrowhead(canvas, end, start, paint);
      case .counter:
        final radius = style.size / 2;
        canvas.drawCircle(start, radius, Paint()..color = style.color);
        canvas.drawCircle(
          start,
          radius - 1,
          Paint()
            ..color = Colors.white
            ..style = .stroke
            ..strokeWidth = 2,
        );
        final text = _textPainter(
          '${style.number}',
          TextStyle(
            fontFamily: style.font,
            color: style.color.computeLuminance() < .25
                ? Colors.white
                : Colors.black,
            fontSize: style.size * (style.number >= 100 ? .37 : .5),
            fontWeight: .w700,
          ),
          maxWidth: style.size - 3,
        );
        text.paint(canvas, start - text.size.center(Offset.zero));
        text.dispose();
      case .text:
        final text = object._layoutText();
        text.paint(canvas, start);
        text.dispose();
      case .mosaic:
        _mosaic(canvas, object);
      case .move || .crop || .spotlight:
        break;
    }
  }

  void _mosaic(Canvas canvas, _Annotation object) {
    final style = object.style;
    final brush = style.brush;
    final mask = brush
        ? object.bounds
        : Rect.fromPoints(object.points.first, object.points.last);
    canvas.save();
    canvas.clipRect(mask, doAntiAlias: false);
    if (brush) canvas.clipPath(_brushMask(object.points, style.size));
    switch (style.mosaic) {
      case .pixelate:
        final block = style.size.round();
        final reduced = _pixelated.putIfAbsent(block, () {
          final width = (image.width / block).ceil();
          final height = (image.height / block).ceil();
          final recorder = ui.PictureRecorder();
          Canvas(recorder)
            ..clipRect(Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()))
            ..drawImageRect(
              image,
              _bounds,
              Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
              Paint()..filterQuality = .none,
            );
          final picture = recorder.endRecording();
          try {
            return picture.toImageSync(width, height);
          } finally {
            picture.dispose();
          }
        });
        canvas.drawImageRect(
          reduced,
          Rect.fromLTWH(
            0,
            0,
            reduced.width.toDouble(),
            reduced.height.toDouble(),
          ),
          _bounds,
          Paint()..filterQuality = .none,
        );
      case .blur:
        canvas.drawImage(
          image,
          Offset.zero,
          Paint()
            ..imageFilter = ui.ImageFilter.blur(
              sigmaX: style.size / 2,
              sigmaY: style.size / 2,
              tileMode: .clamp,
            ),
        );
    }
    canvas.restore();
  }

  Path _brushMask(List<Offset> points, double width) {
    final radius = width / 2;
    final path = Path()
      ..addOval(Rect.fromCircle(center: points.first, radius: radius));
    for (var i = 1; i < points.length; i++) {
      final from = points[i - 1];
      final to = points[i];
      final delta = to - from;
      if (delta == Offset.zero) continue;
      final normal = Offset(-delta.dy, delta.dx) * (radius / delta.distance);
      path
        ..addPolygon([
          from - normal,
          to - normal,
          to + normal,
          from + normal,
        ], true)
        ..addOval(Rect.fromCircle(center: to, radius: radius));
    }
    return path;
  }

  void _stroke(Canvas canvas, List<Offset> points, Paint paint) {
    if (points.length <= 2 && points.first == points.last) {
      paint.style = .fill;
      canvas.drawCircle(points.first, paint.strokeWidth / 2, paint);
      return;
    }
    canvas.drawPath(Path()..addPolygon(points, false), paint);
  }

  void _arrowhead(Canvas canvas, Offset from, Offset to, Paint paint) {
    final angle = (to - from).direction;
    final length = math.min(
      (to - from).distance * .45,
      math.max(10, paint.strokeWidth * 3),
    );
    final path = Path()
      ..moveTo(
        to.dx + math.cos(angle + math.pi * .8) * length,
        to.dy + math.sin(angle + math.pi * .8) * length,
      )
      ..lineTo(to.dx, to.dy)
      ..lineTo(
        to.dx + math.cos(angle - math.pi * .8) * length,
        to.dy + math.sin(angle - math.pi * .8) * length,
      );
    canvas.drawPath(path, paint);
  }
}

class _EditorPainter extends CustomPainter {
  const _EditorPainter({
    required this.renderer,
    required this.view,
    required this.document,
    required this.colors,
    this.draft,
    this.replacing,
    this.selection,
    this.crop,
  });

  final _EditorRenderer renderer;
  final _View view;
  final _Document document;
  final ColorScheme colors;
  final _Annotation? draft;
  final int? replacing;
  final _Annotation? selection;
  final Rect? crop;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(view.origin.dx, view.origin.dy);
    canvas.scale(view.scale);
    canvas.drawRect(
      document.crop.shift(Offset(0, 6 / view.scale)),
      Paint()
        ..color = Colors.black54
        ..maskFilter = MaskFilter.blur(.normal, 16 / view.scale),
    );
    renderer.paint(canvas, document, draft: draft, replacing: replacing);
    if (crop case final Rect region) {
      canvas.drawPath(
        Path()
          ..fillType = .evenOdd
          ..addRect(document.crop)
          ..addRect(region),
        Paint()..color = Colors.black54,
      );
      _outline(canvas, region);
    } else if (selection case final _Annotation object) {
      _outline(canvas, object.bounds);
    }
    canvas.restore();
  }

  void _outline(Canvas canvas, Rect rect) {
    final px = 1 / view.scale;
    canvas.drawRect(
      rect,
      Paint()
        ..color = colors.primary
        ..strokeWidth = 2 * px
        ..style = .stroke,
    );
    for (final handle in _handles) {
      final at = handle.withinRect(rect);
      final size = switch ((handle.x, handle.y)) {
        (0, _) => Size(22 * px, 6 * px),
        (_, 0) => Size(6 * px, 22 * px),
        _ => Size.square(11 * px),
      };
      final mark = RRect.fromRectAndRadius(
        Rect.fromCenter(center: at, width: size.width, height: size.height),
        Radius.circular(size.shortestSide / 2),
      );
      canvas.drawRRect(mark, Paint()..color = colors.primary);
      canvas.drawRRect(
        mark,
        Paint()
          ..color = colors.surfaceContainerLowest
          ..style = .stroke
          ..strokeWidth = 1.5 * px,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _EditorPainter oldDelegate) =>
      document != oldDelegate.document ||
      view.origin != oldDelegate.view.origin ||
      view.scale != oldDelegate.view.scale ||
      draft != oldDelegate.draft ||
      replacing != oldDelegate.replacing ||
      selection != oldDelegate.selection ||
      crop != oldDelegate.crop ||
      colors != oldDelegate.colors;
}
