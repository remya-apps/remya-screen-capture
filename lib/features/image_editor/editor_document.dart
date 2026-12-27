part of 'image_editor.dart';

enum _Tool {
  move('V', .move),
  pen('P', .pen),
  highlighter('H', .highlighter),
  mosaic('M', .mosaic),
  spotlight('S', .spotlight),
  rectangle('R', .rectangle),
  ellipse('O', .ellipse),
  line('L', .line),
  arrow('A', .arrow),
  counter('N', .counter),
  text('T', .text),
  crop('C', .crop);

  const _Tool(this.shortcut, this.icon);

  final String shortcut;
  final CaptureSymbol icon;

  String get label => switch (this) {
    .move => l10n.moveSelect,
    .pen => l10n.pen,
    .highlighter => l10n.highlighter,
    .mosaic => l10n.mosaic,
    .spotlight => l10n.spotlight,
    .rectangle => l10n.rectangle,
    .ellipse => l10n.ellipse,
    .line => l10n.line,
    .arrow => l10n.arrow,
    .counter => l10n.counter,
    .text => l10n.text,
    .crop => l10n.crop,
  };

  String get hint => switch (this) {
    .move => l10n.dragToPanScrollToZoomOr,
    .pen => l10n.dragToDrawAStroke,
    .highlighter => l10n.dragToHighlight,
    .mosaic => l10n.dragToObscurePartOfTheImage,
    .spotlight => l10n.dragToDimEverythingElse,
    .rectangle => l10n.dragToDrawARectangle,
    .ellipse => l10n.dragToDrawAnEllipse,
    .line => l10n.dragToDrawALine,
    .arrow => l10n.dragToDrawAnArrow,
    .counter => l10n.clickToPlaceTheNextMarker,
    .text => l10n.clickToPlaceDoubleClickToEdit,
    .crop => l10n.dragTheSelectionHandlesThenApplyThe,
  };

  bool get isLine => this == .line || this == .arrow;
  bool get isShape => this == .rectangle || this == .ellipse;
  bool get freehand => this == .pen || this == .highlighter;

  /// Slider bounds, widened to keep a typed size that lies outside them.
  (double, double) sizeRange(double current) =>
      (math.min(sizes!.$1, current), math.max(sizes!.$2, current));

  /// Drawing tools share the current colour; the highlighter keeps its own.
  bool get sharesColor => palette.isNotEmpty && this != .highlighter;

  bool get hasPreviewCursor => freehand || this == .mosaic || this == .counter;

  (double, double)? get sizes => switch (this) {
    .pen || .rectangle || .ellipse || .line || .arrow => (1, 12),
    .highlighter => (6, 40),
    .mosaic => (4, 32),
    .counter => (16, 56),
    .text => (10, 72),
    _ => null,
  };

  Map<String, Color> get palette => switch (this) {
    .move || .crop || .mosaic || .spotlight => const {},
    .highlighter => {
      l10n.yellow: const Color(0xffffeb3b),
      l10n.green: const Color(0xff4caf50),
      l10n.blue: const Color(0xff2196f3),
      l10n.orange: const Color(0xffff9800),
      l10n.purple: const Color(0xff9c27b0),
    },
    _ => {
      l10n.red: const Color(0xfff44336),
      l10n.orange: const Color(0xffff9800),
      l10n.yellow: const Color(0xffffeb3b),
      l10n.green: const Color(0xff4caf50),
      l10n.blue: const Color(0xff2196f3),
      l10n.purple: const Color(0xff9c27b0),
      l10n.black: const Color(0xff121212),
      l10n.white: Colors.white,
    },
  };
}

enum _Mosaic { pixelate, blur }

enum _LineEnds { line, arrow, double }

const _highlighterOpacity = .38;
const _spotlightDim = .6;

enum _CropRatio {
  free(null, null),
  square('1:1', 1),
  standard('4:3', 4 / 3),
  wide('16:9', 16 / 9);

  const _CropRatio(this._ratio, this.value);
  final String? _ratio;
  final double? value;

  String get label => _ratio ?? l10n.free;
}

class _Style {
  const _Style({
    required this.color,
    required this.size,
    this.number = 1,
    this.fill = false,
    this.rounded = false,
    this.brush = false,
    this.mosaic = .pixelate,
    this.ends = .line,
    required this.font,
    this.bold = true,
    this.italic = false,
    this.underline = false,
  });

  factory _Style.forTool(_Tool tool) => _Style(
    font: themeController.theme.typography.display.first,
    color: tool.palette.values.firstOrNull ?? Colors.black,
    size: switch (tool) {
      .highlighter => 18,
      .mosaic => 12,
      .rectangle || .ellipse => 3,
      .counter => 28,
      .text => 22,
      _ => 4,
    },
    brush: tool == .mosaic,
    ends: tool == .arrow ? .arrow : .line,
  );

  final Color color;
  final double size;
  final int number;
  final bool fill;
  final bool rounded;
  final bool brush;
  final _Mosaic mosaic;
  final _LineEnds ends;
  final String font;
  final bool bold;
  final bool italic;
  final bool underline;

  TextStyle get textStyle => TextStyle(
    inherit: false,
    color: color,
    fontFamily: font,
    fontSize: size,
    textBaseline: .alphabetic,
    fontWeight: bold ? .w700 : .w400,
    fontStyle: italic ? .italic : .normal,
    decoration: underline ? .underline : .none,
  );

  _Style copyWith({
    Color? color,
    double? size,
    int? number,
    bool? fill,
    bool? rounded,
    bool? brush,
    _Mosaic? mosaic,
    _LineEnds? ends,
    String? font,
    bool? bold,
    bool? italic,
    bool? underline,
  }) => _Style(
    color: color ?? this.color,
    size: size ?? this.size,
    number: number ?? this.number,
    fill: fill ?? this.fill,
    rounded: rounded ?? this.rounded,
    brush: brush ?? this.brush,
    mosaic: mosaic ?? this.mosaic,
    ends: ends ?? this.ends,
    font: font ?? this.font,
    bold: bold ?? this.bold,
    italic: italic ?? this.italic,
    underline: underline ?? this.underline,
  );
}

class _Annotation {
  _Annotation(
    this.tool,
    List<Offset> points,
    this.style, {
    this.text = '',
    this.textWidth = double.infinity,
  }) : points = List.unmodifiable(points);

  final _Tool tool;
  final List<Offset> points;
  final _Style style;
  final String text;
  final double textWidth;

  _Annotation copyWith({_Style? style, List<Offset>? points}) => _Annotation(
    tool,
    points ?? this.points,
    style ?? this.style,
    text: text,
    textWidth: textWidth,
  );

  TextPainter _layoutText() =>
      _textPainter(text, style.textStyle, maxWidth: textWidth);

  RRect get frame {
    final rect = Rect.fromPoints(points.first, points.last);
    if (!style.rounded) return RRect.fromRectAndRadius(rect, .zero);
    final radius = math.min(rect.shortestSide / 2, 12 + style.size * 2);
    return RRect.fromRectAndRadius(rect, .circular(radius));
  }

  _Annotation transform(Offset Function(Offset) apply) =>
      copyWith(points: points.map(apply).toList());

  _Annotation resize(Alignment handle, Offset delta, bool constrain) {
    final frame = bounds;
    final opposite = Alignment(-handle.x, -handle.y);
    final sx = frame.width > 0
        ? (1 + delta.dx * handle.x / frame.width).clamp(.05, 50.0)
        : 1.0;
    final sy = frame.height > 0
        ? (1 + delta.dy * handle.y / frame.height).clamp(.05, 50.0)
        : 1.0;
    final scale = switch ((handle.x, handle.y)) {
      (0, _) => sy,
      (_, 0) => sx,
      _ => math.min(sx, sy),
    };
    if (tool == .text || tool == .counter) {
      final (min, max) = tool.sizeRange(style.size);
      final factor = (sx - 1).abs() >= (sy - 1).abs() ? sx : sy;
      final adjusted = copyWith(
        style: style.copyWith(size: (style.size * factor).clamp(min, max)),
      );
      final shift =
          opposite.withinRect(frame) - opposite.withinRect(adjusted.bounds);
      return adjusted.transform((point) => point + shift);
    }
    final anchor = opposite.withinRect(frame);
    return transform(
      (point) => Offset(
        anchor.dx + (point.dx - anchor.dx) * (constrain ? scale : sx),
        anchor.dy + (point.dy - anchor.dy) * (constrain ? scale : sy),
      ),
    );
  }

  Rect get bounds {
    final first = points.first;
    if (tool == .text) {
      final painter = _layoutText();
      final rect = first & painter.size;
      painter.dispose();
      return rect;
    }
    if (tool == .counter) {
      return Rect.fromCenter(
        center: first,
        width: style.size,
        height: style.size,
      );
    }
    var left = first.dx;
    var top = first.dy;
    var right = first.dx;
    var bottom = first.dy;
    for (final point in points.skip(1)) {
      left = math.min(left, point.dx);
      top = math.min(top, point.dy);
      right = math.max(right, point.dx);
      bottom = math.max(bottom, point.dy);
    }
    final padding =
        tool.freehand || tool.isLine || (tool == .mosaic && style.brush)
        ? style.size / 2
        : 0.0;
    return Rect.fromLTRB(left, top, right, bottom).inflate(padding);
  }

  bool get isDrawable => switch (tool) {
    .rectangle || .ellipse || .spotlight || .mosaic
        when tool != .mosaic || !style.brush =>
      (points.first.dx - points.last.dx).abs() >= 1 &&
          (points.first.dy - points.last.dy).abs() >= 1,
    .line || .arrow => (points.first - points.last).distance >= 1,
    _ => true,
  };

  bool hits(Offset point, double tolerance) {
    if (!bounds.inflate(tolerance).contains(point)) return false;
    // Only the edge grabs a spotlight, so objects inside stay selectable.
    if (tool == .spotlight) return !bounds.deflate(tolerance).contains(point);
    if (tool.freehand || tool.isLine || (tool == .mosaic && style.brush)) {
      for (var i = 1; i < points.length; i++) {
        final start = points[i - 1];
        final segment = points[i] - start;
        final distance = segment.distanceSquared;
        final difference = point - start;
        final t = distance == 0
            ? 0.0
            : ((difference.dx * segment.dx + difference.dy * segment.dy) /
                      distance)
                  .clamp(0.0, 1.0);
        if ((difference - segment * t).distance <= tolerance + style.size / 2) {
          return true;
        }
      }
      return false;
    }
    return true;
  }
}

TextPainter _textPainter(
  String text,
  TextStyle style, {
  double maxWidth = double.infinity,
}) => TextPainter(
  text: TextSpan(text: text, style: style),
  textDirection: .ltr,
)..layout(maxWidth: maxWidth);

class _Document {
  const _Document(this.crop, [this.objects = const []]);

  final Rect crop;
  final List<_Annotation> objects;
}

class _View {
  _View(
    this.crop,
    this.workspace,
    double? zoom,
    this.requestedPan,
    this.devicePixelRatio,
  ) : scale =
          zoom ??
          math
              .min(
                math.max(1, workspace.width - 156) / crop.width,
                math.max(1, workspace.height - 144) / crop.height,
              )
              .clamp(.001, 1 / devicePixelRatio) {
    final image = crop.size * scale;
    final needsHorizontal = image.width > workspace.width;
    final needsVertical = image.height > workspace.height;
    final horizontal =
        needsHorizontal ||
        (needsVertical && image.width > workspace.width - _scrollbarExtent);
    final vertical =
        needsVertical ||
        (needsHorizontal && image.height > workspace.height - _scrollbarExtent);
    size = Size(
      math.max(1, workspace.width - (vertical ? _scrollbarExtent : 0)),
      math.max(1, workspace.height - (horizontal ? _scrollbarExtent : 0)),
    );
  }

  final Rect crop;
  late final Size size;
  final double scale;
  final Size workspace;
  final Offset requestedPan;
  final double devicePixelRatio;
  Offset get overflow => Offset(
    crop.width * scale - size.width,
    crop.height * scale - size.height,
  );

  Offset limitPan(Offset requested) {
    final limit = Offset(overflow.dx.abs(), overflow.dy.abs()) / 2;
    return _clampPoint(requested, Rect.fromPoints(-limit, limit));
  }

  Offset get pan => limitPan(requestedPan);
  Offset get origin => size.center(Offset.zero) + pan - crop.center * scale;
  Rect get visibleImage => (toScreen(crop.topLeft) & (crop.size * scale))
      .intersect(Offset.zero & size);
  Offset toImage(Offset point) => (point - origin) / scale;
  Offset toScreen(Offset point) => point * scale + origin;
}

class _Drag {
  const _Drag(
    this.pointer,
    this.origin, {
    this.pan,
    this.rect,
    this.handle,
    this.createCrop = false,
    this.object,
    this.points,
    this.size,
  });

  final int pointer;
  final Offset origin;
  final Offset? pan;
  final Rect? rect;
  final Alignment? handle;
  final bool createCrop;
  final _Annotation? object;
  final List<Offset>? points;

  /// Style size when an Alt + right-button drag started resizing the brush.
  final double? size;
}

final _cropNudges = {
  LogicalKeyboardKey.arrowLeft: Offset(-1, 0),
  LogicalKeyboardKey.arrowRight: Offset(1, 0),
  LogicalKeyboardKey.arrowUp: Offset(0, -1),
  LogicalKeyboardKey.arrowDown: Offset(0, 1),
};

const _handles = [
  Alignment.topLeft,
  Alignment.topRight,
  Alignment.bottomLeft,
  Alignment.bottomRight,
  Alignment.topCenter,
  Alignment.centerLeft,
  Alignment.centerRight,
  Alignment.bottomCenter,
];

Alignment? _nearestHandle(Rect rect, Offset point, double tolerance) {
  Alignment? result;
  var nearest = tolerance;
  for (final handle in _handles) {
    final distance = (handle.withinRect(rect) - point).distance;
    if (distance < nearest) {
      nearest = distance;
      result = handle;
    }
  }
  return result;
}

Offset _clampPoint(Offset point, Rect bounds) => Offset(
  point.dx.clamp(bounds.left, bounds.right),
  point.dy.clamp(bounds.top, bounds.bottom),
);

Rect _moveRect(Rect rect, Rect bounds, Offset delta) => rect.shift(
  Offset(
    delta.dx.clamp(bounds.left - rect.left, bounds.right - rect.right),
    delta.dy.clamp(bounds.top - rect.top, bounds.bottom - rect.bottom),
  ),
);

Offset _constrainEnd(Offset origin, Offset point, {required bool line}) {
  final delta = point - origin;
  if (line) {
    const step = math.pi / 4;
    final direction = (delta.direction / step).round() * step;
    return origin + Offset.fromDirection(direction, delta.distance);
  }
  final side = math.min(delta.dx.abs(), delta.dy.abs());
  return origin + Offset(side * delta.dx.sign, side * delta.dy.sign);
}

Rect _resizeFrom(Offset anchor, Offset point, Rect bounds, {double? ratio}) {
  final end = _clampPoint(point, bounds);
  final delta = end - anchor;
  if (ratio == null || delta.dx == 0 || delta.dy == 0) {
    return Rect.fromPoints(anchor, end);
  }
  final width = math.min(delta.dx.abs(), delta.dy.abs() * ratio);
  return Rect.fromPoints(
    anchor,
    anchor + Offset(width * delta.dx.sign, width / ratio * delta.dy.sign),
  );
}

Rect _resizeCrop(
  Rect crop,
  Rect bounds,
  Offset delta,
  Alignment handle, {
  double? ratio,
}) {
  if (ratio != null && handle.x != 0 && handle.y != 0) {
    final anchor = Alignment(-handle.x, -handle.y).withinRect(crop);
    final target = handle.withinRect(crop) + delta;
    final constrained = Offset(
      handle.x < 0
          ? math.min(target.dx, anchor.dx - 1)
          : math.max(target.dx, anchor.dx + 1),
      handle.y < 0
          ? math.min(target.dy, anchor.dy - 1)
          : math.max(target.dy, anchor.dy + 1),
    );
    return _resizeFrom(anchor, constrained, bounds, ratio: ratio);
  }
  final rect = Rect.fromLTRB(
    handle.x < 0
        ? (crop.left + delta.dx).clamp(bounds.left, crop.right - 1)
        : crop.left,
    handle.y < 0
        ? (crop.top + delta.dy).clamp(bounds.top, crop.bottom - 1)
        : crop.top,
    handle.x > 0
        ? (crop.right + delta.dx).clamp(crop.left + 1, bounds.right)
        : crop.right,
    handle.y > 0
        ? (crop.bottom + delta.dy).clamp(crop.top + 1, bounds.bottom)
        : crop.bottom,
  );
  if (ratio == null) return rect;
  if (handle.x != 0) {
    final heightLimit =
        2 *
        math.min(crop.center.dy - bounds.top, bounds.bottom - crop.center.dy);
    final width = math.min(rect.width, heightLimit * ratio);
    final center = Offset(
      handle.x < 0 ? crop.right - width / 2 : crop.left + width / 2,
      crop.center.dy,
    );
    return Rect.fromCenter(center: center, width: width, height: width / ratio);
  }
  final widthLimit =
      2 * math.min(crop.center.dx - bounds.left, bounds.right - crop.center.dx);
  final height = math.min(rect.height, widthLimit / ratio);
  final center = Offset(
    crop.center.dx,
    handle.y < 0 ? crop.bottom - height / 2 : crop.top + height / 2,
  );
  return Rect.fromCenter(center: center, width: height * ratio, height: height);
}
