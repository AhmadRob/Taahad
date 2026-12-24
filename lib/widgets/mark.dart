import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Taahad's mark, drawn live: the two dots of ت as two diamonds. Apart,
/// they are only dots; brought close they overlap, and the overlap is the
/// strong part, like hifz that is kept close (تعاهد).
///
/// [closeness] 0 is apart, 1 is the logo. Changes glide, so the app can
/// show something coming together: today's revision, the memory lens.
class TaahadMark extends StatelessWidget {
  const TaahadMark({
    super.key,
    this.closeness = 1,
    this.from,
    this.width = 40,
    this.color,
    this.duration = const Duration(milliseconds: 260),
  });

  final double closeness;

  /// Where to start from when it first appears (default: no entrance).
  final double? from;
  final double width;
  final Color? color;
  final Duration duration;

  /// Height for a given width; the box fits the mark at any closeness.
  static const aspect = 800 / 580;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final end = closeness.clamp(0.0, 1.0).toDouble();
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: still ? end : (from ?? end), end: end),
        duration: still ? Duration.zero : duration,
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => CustomPaint(
          size: Size(width, width / aspect),
          painter: _MarkPainter(v, color ?? Palette.of(context).accent),
        ),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.t, this.color);
  final double t;
  final Color color;

  // From the logo file: two rounded squares turned 45 degrees.
  static const _side = 311.1, _corner = 28.6;
  static const _half = Offset(101, -36); // from the middle to the right one

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 800);
    canvas.translate(400, 290);
    // At 0 they stand just clear of each other; at 1 they are the logo.
    final spread = 1.75 - 0.75 * t;
    Path diamond(Offset c) => (Path()
          ..addRRect(RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset.zero, width: _side, height: _side),
              const Radius.circular(_corner))))
        .transform((Matrix4.translationValues(c.dx, c.dy, 0)
              ..rotateZ(0.7853981633974483))
            .storage);
    final a = diamond(-_half * spread), b = diamond(_half * spread);
    final soft = Paint()
      ..color = color.withValues(alpha: color.a * 0.5)
      ..isAntiAlias = true;
    canvas.drawPath(a, soft);
    canvas.drawPath(b, soft);
    canvas.drawPath(Path.combine(PathOperation.intersect, a, b),
        Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MarkPainter o) => o.t != t || o.color != color;
}
