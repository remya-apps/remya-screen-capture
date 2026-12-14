import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../capture_controls/capture_icon.dart';
import '../capture_controls/capture_labels.dart';
import 'measurement.dart';

/// Draws the measurements of one output above its frozen picture.
class RulerOverlay extends StatelessWidget {
  const RulerOverlay({
    super.key,
    required this.kept,
    required this.current,
    required this.copied,
    required this.unit,
    required this.pixels,
    required this.viewport,
  });

  final List<Measurement> kept;
  final Measurement? current;
  final bool copied;
  final RulerUnit unit;

  /// Size of the output in physical pixels.
  final Size pixels;
  final Size viewport;

  @override
  Widget build(BuildContext context) {
    final scale = Offset(
      viewport.width / pixels.width,
      viewport.height / pixels.height,
    );
    return IgnorePointer(
      child: Stack(
        fit: .expand,
        children: [
          for (final measurement in kept) ...[
            _marks(context, measurement, scale, .7),
            _badge(measurement, scale, outlined: true),
          ],
          if (current case final measurement?) ...[
            _marks(context, measurement, scale, 1),
            _badge(measurement, scale, checked: copied),
          ],
        ],
      ),
    );
  }

  Widget _marks(
    BuildContext context,
    Measurement measurement,
    Offset scale,
    double opacity,
  ) => CustomPaint(
    painter: _MeasurementPaint(
      measurement,
      scale,
      Theme.of(context).colorScheme.primary.withValues(alpha: opacity),
      pointer: opacity == 1,
    ),
  );

  Widget _badge(
    Measurement measurement,
    Offset scale, {
    bool outlined = false,
    bool checked = false,
  }) => CustomSingleChildLayout(
    delegate: _BadgeLayout(measurement, scale),
    child: CaptureBadge(
      measurement.label(unit),
      outlined: outlined,
      icon: checked ? const CaptureIcon.badge(.check) : null,
    ),
  );
}

Rect _viewRect(Rect rect, Offset scale) => .fromLTRB(
  rect.left * scale.dx,
  rect.top * scale.dy,
  rect.right * scale.dx,
  rect.bottom * scale.dy,
);

/// The center of [pixel].
Offset _viewPoint(Offset pixel, Offset scale) =>
    (pixel + const Offset(.5, .5)).scale(scale.dx, scale.dy);

/// Lines: below right of the pointer, flipped near an edge.
/// Areas: above, because the loupe hangs below the pointer.
class _BadgeLayout extends SingleChildLayoutDelegate {
  const _BadgeLayout(this.measurement, this.scale);

  final Measurement measurement;
  final Offset scale;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    const margin = 8.0;
    final Offset position;
    if (measurement.at case final pixel?) {
      const gap = 16.0;
      double beside(double point, double extent, double limit) =>
          point + gap + extent + margin <= limit
          ? point + gap
          : point - gap - extent;
      final at = _viewPoint(pixel, scale);
      position = Offset(
        beside(at.dx, childSize.width, size.width),
        beside(at.dy, childSize.height, size.height),
      );
    } else {
      final rect = _viewRect(measurement.rect, scale);
      final above = rect.top - margin - childSize.height;
      final below = rect.bottom + margin;
      position = Offset(
        rect.center.dx - childSize.width / 2,
        above >= margin
            ? above
            : below + childSize.height + margin <= size.height
            ? below
            : rect.top + margin,
      );
    }
    double inside(double value, double extent, double limit) =>
        value.clamp(margin, math.max(margin, limit - extent - margin));
    return Offset(
      inside(position.dx, childSize.width, size.width),
      inside(position.dy, childSize.height, size.height),
    );
  }

  @override
  bool shouldRelayout(_BadgeLayout old) =>
      old.measurement != measurement || old.scale != scale;
}

class _MeasurementPaint extends CustomPainter {
  const _MeasurementPaint(
    this.measurement,
    this.scale,
    this.color, {
    required this.pointer,
  });

  final Measurement measurement;
  final Offset scale;
  final Color color;
  final bool pointer;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = _viewRect(measurement.rect, scale);
    final shadow = Paint()
      ..color = Colors.black54
      ..style = .stroke
      ..strokeWidth = 4;
    final line = Paint()
      ..color = color
      ..style = .stroke
      ..strokeWidth = 2;
    final pixel = measurement.at;
    if (pixel == null) {
      // Outside the area, so its own edge stays visible.
      final frame = rect.inflate(1);
      canvas
        ..drawRect(rect, Paint()..color = color.withValues(alpha: .12))
        ..drawRect(frame, shadow)
        ..drawRect(frame, line);
      return;
    }
    final at = _viewPoint(pixel, scale);
    final segments = [
      (Offset(rect.left, at.dy), Offset(rect.right, at.dy)),
      (Offset(at.dx, rect.top), Offset(at.dx, rect.bottom)),
      for (final x in [rect.left + 1, rect.right - 1])
        (Offset(x, at.dy - 5), Offset(x, at.dy + 5)),
      for (final y in [rect.top + 1, rect.bottom - 1])
        (Offset(at.dx - 5, y), Offset(at.dx + 5, y)),
    ];
    for (final paint in [shadow, line]) {
      for (final (start, end) in segments) {
        canvas.drawLine(start, end, paint);
      }
    }
    if (pointer) {
      canvas
        ..drawCircle(at, 5, Paint()..color = Colors.black54)
        ..drawCircle(at, 4, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_MeasurementPaint old) =>
      old.measurement != measurement ||
      old.scale != scale ||
      old.color != color;
}
