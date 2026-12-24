import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Taahad's symbol, drawn live: the two dots of ت as two diamonds. Apart,
/// they are only dots; brought close they overlap, and the overlap is the
/// strong part, like hifz that is kept close (تعاهد).

/// The three colours of the symbol.
@immutable
class MarkInk {
  const MarkInk(this.a, this.b, this.overlap);
  final Color a, b, overlap;

  /// On the theme's own surfaces.
  static MarkInk of(BuildContext context) {
    final p = Palette.of(context);
    return MarkInk(p.linkA, p.linkB, p.overlap);
  }

  /// On dark green.
  static const reverse =
      MarkInk(Color(0xFF3C9A8E), Color(0xFF2C8A7E), Color(0xFFEAF6F4));

  /// A finished juz or khatma only.
  static const gold =
      MarkInk(Color(0xFF62BBB0), Color(0xFF3FA195), Palette.gold);

  /// One colour, for small places on a coloured button.
  static MarkInk single(Color c) =>
      MarkInk(c.withValues(alpha: c.a * 0.45), c.withValues(alpha: c.a * 0.45), c);

  @override
  bool operator ==(Object other) =>
      other is MarkInk && other.a == a && other.b == b && other.overlap == overlap;
  @override
  int get hashCode => Object.hash(a, b, overlap);
}

/// Measures from the logo file: rounded squares turned 45 degrees.
class Diamond {
  Diamond._();
  static const side = 311.1, corner = 28.6;

  /// From the middle to where the tips really end (they are rounded).
  static const reach = 208.1;

  /// Middle of the symbol to the middle of its right diamond.
  static const half = Offset(101, -36);

  /// A diamond in the logo's own units.
  static Path at(Offset c, [double scale = 1]) => (Path()
        ..addRRect(RRect.fromRectAndRadius(
            Rect.fromCenter(
                center: Offset.zero, width: side * scale, height: side * scale),
            Radius.circular(corner * scale))))
      .transform((Matrix4.translationValues(c.dx, c.dy, 0)
            ..rotateZ(0.7853981633974483))
          .storage);

  /// A diamond that reaches [r] from its middle.
  static Path reaching(Offset c, double r) => at(c, r / reach);
}

/// Draws the symbol centred on the canvas origin, in the logo's units.
void paintMark(Canvas canvas, MarkInk ink, {double spread = 1}) {
  final a = Diamond.at(-Diamond.half * spread);
  final b = Diamond.at(Diamond.half * spread);
  canvas.drawPath(a, Paint()..color = ink.a);
  canvas.drawPath(b, Paint()..color = ink.b);
  final both = Path.combine(PathOperation.intersect, a, b);
  // One-colour version: clear the two soft layers under the overlap first.
  canvas.drawPath(both, Paint()..color = ink.overlap);
}

/// [closeness] 0 is apart, 1 is the logo. Changes glide, so the app can
/// show something coming together: today's revision, the memory lens.
class TaahadMark extends StatelessWidget {
  const TaahadMark({
    super.key,
    this.closeness = 1,
    this.from,
    this.width = 40,
    this.apart = 1.75,
    this.ink,
    this.duration = const Duration(milliseconds: 260),
  });

  final double closeness;

  /// Where to start from when it first appears (default: no entrance).
  final double? from;
  final double width;

  /// How far apart the diamonds stand at 0, as a multiple of the logo.
  final double apart;
  final MarkInk? ink;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final end = closeness.clamp(0.0, 1.0).toDouble();
    // The box fits the symbol at its widest, so nothing jumps as it moves.
    final w = 2 * (Diamond.half.dx * apart + Diamond.reach);
    final h = 2 * (-Diamond.half.dy * apart + Diamond.reach);
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: still ? end : (from ?? end), end: end),
        duration: still ? Duration.zero : duration,
        curve: Curves.easeInOutCubic,
        builder: (_, v, __) => CustomPaint(
          size: Size(width, width * h / w),
          painter: _MarkPainter(
              apart - (apart - 1) * v, w, ink ?? MarkInk.of(context)),
        ),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.spread, this.units, this.ink);
  final double spread, units;
  final MarkInk ink;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.width / units);
    paintMark(canvas, ink, spread: spread);
  }

  @override
  bool shouldRepaint(_MarkPainter o) =>
      o.spread != spread || o.ink != ink || o.units != units;
}
