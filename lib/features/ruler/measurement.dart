import 'dart:ui';

/// Logical pixels match CSS and Hyprland's layout; physical ones the screen.
enum RulerUnit { logical, physical }

/// A measured part of one output, in physical pixels.
class Measurement {
  const Measurement({
    required this.output,
    required this.scale,
    required this.rect,
    this.at,
  });

  final String output;
  final double scale;
  final Rect rect;

  /// The pixel where the two lines cross, or null for an area.
  final Offset? at;

  String label(RulerUnit unit, {String separator = ' × '}) {
    String length(double pixels) {
      final value = unit == .physical ? pixels : pixels / scale;
      final text = value.toStringAsFixed(1);
      return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
    }

    return '${length(rect.width)}$separator${length(rect.height)}';
  }
}
