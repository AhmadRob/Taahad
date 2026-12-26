import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import 'brand_paths.dart';
import 'mark.dart';

/// Turns an SVG path (M L H V Q C Z, absolute) into a Path.
Path _svg(String d) {
  final path = Path();
  final parts = RegExp(r'[MLHVQCZ]|-?\d+(?:\.\d+)?').allMatches(d);
  final it = [for (final m in parts) m[0]!];
  var i = 0, x = 0.0, y = 0.0, cmd = 'M';
  double n() => double.parse(it[i++]);
  while (i < it.length) {
    if (it[i].length == 1 && 'MLHVQCZ'.contains(it[i])) cmd = it[i++];
    switch (cmd) {
      case 'M':
        x = n();
        y = n();
        path.moveTo(x, y);
        cmd = 'L';
      case 'L':
        x = n();
        y = n();
        path.lineTo(x, y);
      case 'H':
        x = n();
        path.lineTo(x, y);
      case 'V':
        y = n();
        path.lineTo(x, y);
      case 'Q':
        final a = n(), b = n();
        x = n();
        y = n();
        path.quadraticBezierTo(a, b, x, y);
      case 'C':
        final a = n(), b = n(), c = n(), e = n();
        x = n();
        y = n();
        path.cubicTo(a, b, c, e, x, y);
      case 'Z':
        path.close();
    }
  }
  return path;
}

final Path _arabic = _svg(BrandPaths.arabic);
final Path _latin = _svg(BrandPaths.latin);

/// The name تعاهد, the two diamonds standing as the dots of ت.
/// At [closeness] below 1 the dots are still coming together.
class Wordmark extends StatelessWidget {
  const Wordmark(
      {super.key,
      this.width = 96,
      this.color,
      this.ink,
      this.closeness = 1,
      this.latin = false});
  final double width;
  final Color? color;
  final MarkInk? ink;
  final double closeness;

  /// Taahad in Latin letters, beside the symbol.
  final bool latin;

  @override
  Widget build(BuildContext context) => Semantics(
        label: latin ? 'Taahad' : 'تعاهَد',
        child: CustomPaint(
          size: Size(width, width * (latin ? 300 / 1720 : 402 / 1180)),
          painter: _WordPainter(color ?? Palette.of(context).headline,
              ink ?? MarkInk.of(context), closeness, latin),
        ),
      );
}

class _WordPainter extends CustomPainter {
  _WordPainter(this.color, this.ink, this.t, this.latin);
  final Color color;
  final MarkInk ink;
  final double t;
  final bool latin;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / (latin ? 1720 : 1180));
    final fill = Paint()..color = color;
    if (latin) {
      canvas.save();
      canvas.translate(413, 0);
      canvas.drawPath(_latin, fill);
      canvas.restore();
      canvas.translate(160, 160);
      canvas.scale(320 / 620);
    } else {
      canvas.drawPath(_arabic, fill);
      canvas.translate(1069, 92.3);
      canvas.scale(200 / 650);
    }
    paintMark(canvas, ink, spread: 1.75 - 0.75 * t);
  }

  @override
  bool shouldRepaint(_WordPainter o) =>
      o.color != color || o.ink != ink || o.t != t || o.latin != latin;
}

/// A chain of diamonds: the days of a week, or the questions of a session.
/// Each one done takes its colour, and two done side by side overlap in the
/// strong colour, like the symbol.
class Chain extends StatelessWidget {
  const Chain({
    super.key,
    required this.count,
    required this.done,
    this.current,
    this.wrong = const {},
    this.maxHeight = 64,
    this.reverse = false,
  });

  final int count;

  /// Which links are done.
  final Set<int> done;

  /// The link being worked on now, outlined.
  final int? current;

  /// Done, but missed.
  final Set<int> wrong;
  final double maxHeight;

  /// On dark green.
  final bool reverse;

  /// Middle to middle, over tip to tip of one diamond.
  static const step = 268 / 416.2;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return LayoutBuilder(builder: (context, c) {
      final units = (count - 1) * step + 1;
      final d = math.min(c.maxWidth / units, maxHeight);
      return ExcludeSemantics(
        child: CustomPaint(
          size: Size(units * d, d),
          painter: _ChainPainter(
            count: count,
            done: done,
            wrong: wrong,
            current: current,
            rtl: Directionality.of(context) == TextDirection.rtl,
            on: reverse ? MarkInk.reverse.a : p.linkA,
            overlap: reverse ? MarkInk.reverse.overlap : p.overlap,
            off: reverse ? const Color(0xFF1B4F47) : p.linkOff,
            overlapOff: reverse ? const Color(0xFF0B332C) : p.overlapOff,
            miss: p.weak,
            ring: reverse ? MarkInk.reverse.overlap : p.accent,
          ),
        ),
      );
    });
  }
}

class _ChainPainter extends CustomPainter {
  _ChainPainter({
    required this.count,
    required this.done,
    required this.wrong,
    required this.current,
    required this.rtl,
    required this.on,
    required this.overlap,
    required this.off,
    required this.overlapOff,
    required this.miss,
    required this.ring,
  });
  final int count;
  final Set<int> done, wrong;
  final int? current;
  final bool rtl;
  final Color on, overlap, off, overlapOff, miss, ring;

  @override
  void paint(Canvas canvas, Size size) {
    final d = size.height, r = d / 2;
    Offset at(int i) {
      final x = r + i * d * Chain.step;
      return Offset(rtl ? size.width - x : x, r);
    }

    final paths = [
      for (var i = 0; i < count; i++) Diamond.reaching(at(i), r)
    ];
    final paint = Paint();
    // The ones still to come first, so a done link never sits under one.
    for (final pass in [false, true]) {
      for (var i = 0; i < count; i++) {
        if (done.contains(i) != pass) continue;
        paint.color = !pass ? off : (wrong.contains(i) ? miss : on);
        canvas.drawPath(paths[i], paint);
      }
    }
    for (var i = 0; i + 1 < count; i++) {
      final both = done.contains(i) && done.contains(i + 1);
      canvas.save();
      canvas.clipPath(paths[i]);
      canvas.drawPath(paths[i + 1], paint..color = both ? overlap : overlapOff);
      canvas.restore();
    }
    final now = current;
    if (now != null && now < count && !done.contains(now)) {
      canvas.drawPath(
          Diamond.reaching(at(now), r - 1),
          Paint()
            ..color = ring
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.min(2, d * 0.08));
    }
  }

  @override
  bool shouldRepaint(_ChainPainter o) => true;
}

/// The brand's pattern: chains climbing side by side, quiet in the middle
/// so words can stand on it.
class BrandPattern extends StatelessWidget {
  const BrandPattern(
      {super.key,
      this.base = const Color(0xFF004D40),
      this.link = const Color(0xFF00574A),
      this.meet = const Color(0xFF0B7363),
      this.scale = 0.4,
      this.calm = 0.95,
      this.child});
  final Color base, link, meet;
  final double scale;

  /// How strongly the middle fades into [base].
  final double calm;
  final Widget? child;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: base,
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                    painter: _PatternPainter(base, link, meet, scale, calm)),
              ),
            ),
            if (child != null) child!,
          ],
        ),
      );
}

/// The pattern on a canvas of one's own (a picture, not a widget).
void paintPattern(Canvas canvas, Size size,
    {double scale = 0.4, double calm = 0.95}) {
  const base = Color(0xFF004D40);
  canvas.drawRect(Offset.zero & size, Paint()..color = base);
  _PatternPainter(base, const Color(0xFF00574A), const Color(0xFF0B7363),
          scale, calm)
      .paint(canvas, size);
}

class _PatternPainter extends CustomPainter {
  _PatternPainter(this.base, this.link, this.meet, this.scale, this.calm);
  final Color base, link, meet;
  final double scale, calm;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(scale);
    final w = size.width / scale, h = size.height / scale;
    final paint = Paint();
    final rows = ((h + w * 72 / 202) / 470).ceil() + 2;
    for (var row = -1; row < rows; row++) {
      final x0 = row.isEven ? 0.0 : -101.0;
      final n = (w / 202).ceil() + 3;
      Path? last;
      for (var i = -1; i < n; i++) {
        final c = Offset(x0 + i * 202, row * 470 - i * 72);
        if (c.dy < -260 || c.dy > h + 260) {
          last = null;
          continue;
        }
        final path = Diamond.at(c);
        canvas.drawPath(path, paint..color = link);
        if (last != null) {
          canvas.save();
          canvas.clipPath(last);
          canvas.drawPath(path, paint..color = meet);
          canvas.restore();
        }
        last = path;
      }
    }
    canvas.restore();
    // Fade the middle.
    final rect = Offset.zero & size;
    canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            radius: 1.05,
            colors: [
              base.withValues(alpha: calm),
              base.withValues(alpha: calm * 0.82),
              base.withValues(alpha: 0),
            ],
            stops: const [0, 0.6, 1],
          ).createShader(rect));
  }

  @override
  bool shouldRepaint(_PatternPainter o) =>
      o.base != base || o.link != link || o.scale != scale || o.calm != calm;
}

/// A full dark green screen with the pattern; the phone's status icons turn
/// light on it.
class BrandCover extends StatelessWidget {
  const BrandCover({super.key, required this.child}) : pattern = true;

  /// Without the pattern: the child draws its own ground.
  const BrandCover.plain({super.key, required this.child}) : pattern = false;
  final Widget child;
  final bool pattern;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: const Color(0xFF004D40)),
        child: pattern ? BrandPattern(child: child) : child,
      );
}

/// The button on dark green.
final coverButton = FilledButton.styleFrom(
  backgroundColor: const Color(0xFFEAF6F4),
  foregroundColor: const Color(0xFF004D40),
);

/// Small diamond for legends and lists.
class DiamondDot extends StatelessWidget {
  const DiamondDot(this.color, {super.key, this.size = 13});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: DiamondPainter(color));
}

/// One filled diamond that is only touched inside its own shape, so
/// diamonds can sit close in a grid.
class DiamondPainter extends CustomPainter {
  DiamondPainter(this.color, {this.extent});
  final Color color;

  /// The size it is laid out at, for touch.
  final double? extent;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
        Diamond.reaching(size.center(Offset.zero), size.shortestSide / 2),
        Paint()..color = color);
  }

  @override
  bool? hitTest(Offset position) {
    final e = extent;
    if (e == null) return null;
    return (position.dx - e / 2).abs() + (position.dy - e / 2).abs() <=
        e / 2 + 2;
  }

  @override
  bool shouldRepaint(DiamondPainter o) => o.color != color;
}

/// The tab icons, drawn in one line weight from the same diamond.
enum BrandIcon { today, mushaf, practice, hifz }

class BrandGlyph extends StatelessWidget {
  const BrandGlyph(this.icon, {super.key, required this.color, this.size = 24});
  final BrandIcon icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _GlyphPainter(icon, color));
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.icon, this.color);
  final BrandIcon icon;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    void d(double x, double y, double r) =>
        canvas.drawPath(Diamond.reaching(Offset(x, y), r), line);
    switch (icon) {
      case BrandIcon.today:
        d(12, 12, 8);
      case BrandIcon.practice:
        // Two links of the chain.
        d(8.4, 13.2, 6);
        d(15.6, 10.8, 6);
      case BrandIcon.hifz:
        d(7, 8.4, 4.4);
        d(17, 8.4, 4.4);
        d(12, 16, 4.4);
      case BrandIcon.mushaf:
        canvas.drawPath(
            Path()
              ..moveTo(12, 7)
              ..quadraticBezierTo(8.5, 4.8, 3.5, 5.4)
              ..lineTo(3.5, 17.6)
              ..quadraticBezierTo(8.5, 17, 12, 19.2)
              ..quadraticBezierTo(15.5, 17, 20.5, 17.6)
              ..lineTo(20.5, 5.4)
              ..quadraticBezierTo(15.5, 4.8, 12, 7)
              ..lineTo(12, 19.2),
            line);
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter o) => o.icon != icon || o.color != color;
}

/// Waiting: the two dots move together and apart.
class BrandLoader extends StatefulWidget {
  const BrandLoader({super.key, this.width = 56, this.ink});
  final double width;
  final MarkInk? ink;

  @override
  State<BrandLoader> createState() => _BrandLoaderState();
}

class _BrandLoaderState extends State<BrandLoader>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 850))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        // On its own layer: only the two dots are drawn again as they move.
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => TaahadMark(
            closeness: Curves.easeInOut.transform(_c.value),
            width: widget.width,
            ink: widget.ink,
            duration: Duration.zero,
          ),
        ),
      );
}

/// Shows [child], and the two dots in its place while [loading]. A wait too
/// short to notice shows nothing, so the button does not blink at each verse.
class LoadingMark extends StatefulWidget {
  const LoadingMark(
      {super.key,
      required this.loading,
      required this.child,
      this.size = 18,
      this.ink,
      this.after = const Duration(milliseconds: 300)});
  final bool loading;
  final Widget child;

  /// The room it takes in its row; the dots may reach a little past it.
  final double size;
  final MarkInk? ink;
  final Duration after;

  @override
  State<LoadingMark> createState() => _LoadingMarkState();
}

class _LoadingMarkState extends State<LoadingMark> {
  Timer? _timer;
  bool _show = false;

  @override
  void initState() {
    super.initState();
    _follow();
  }

  @override
  void didUpdateWidget(LoadingMark old) {
    super.didUpdateWidget(old);
    if (old.loading != widget.loading) _follow();
  }

  void _follow() {
    _timer?.cancel();
    _show = false;
    if (!widget.loading) return;
    _timer = Timer(widget.after, () {
      if (mounted) setState(() => _show = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_show) return widget.child;
    final wide = widget.size * 1.4;
    return SizedBox.square(
      dimension: widget.size,
      child: OverflowBox(
        maxWidth: wide,
        maxHeight: wide,
        child: Center(child: BrandLoader(width: wide, ink: widget.ink)),
      ),
    );
  }
}

/// A choice in a list: an empty diamond, filled when chosen.
class DiamondCheck extends StatelessWidget {
  const DiamondCheck({super.key, required this.on, this.partly = false});
  final bool on, partly;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: on ? 1 : (partly ? 0.5 : 0)),
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => CustomPaint(
          size: const Size.square(26),
          painter: _CheckPainter(v, p.linkOff, p.accent, p.onAccent)),
    );
  }
}

class _CheckPainter extends CustomPainter {
  _CheckPainter(this.v, this.off, this.on, this.tick);
  final double v;
  final Color off, on, tick;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2;
    canvas.drawPath(
        Diamond.reaching(c, r - 1),
        Paint()
          ..color = Color.lerp(off, on, v)!
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6);
    if (v > 0) {
      canvas.drawPath(
          Diamond.reaching(c, (v == 1 ? r : r * 0.9) * v), Paint()..color = on);
    }
    if (v > 0.8) {
      canvas.drawPath(
          Path()
            ..moveTo(c.dx - 4.2, c.dy + 0.2)
            ..lineTo(c.dx - 1.2, c.dy + 3.2)
            ..lineTo(c.dx + 4.4, c.dy - 2.8),
          Paint()
            ..color = tick
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round);
    }
  }

  @override
  bool shouldRepaint(_CheckPainter o) => o.v != v || o.on != on || o.off != off;
}
