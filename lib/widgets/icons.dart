import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Taahad's own small icons: thin, rounded, drawn, so they match each
/// other instead of the stock set.

/// Recitation: three soft sound bars. Still when idle; they move while
/// a recitation plays.
class SoundIcon extends StatefulWidget {
  const SoundIcon(
      {super.key, required this.playing, this.color, this.size = 20});
  final bool playing;
  final Color? color; // defaults to the surrounding icon colour
  final double size;

  @override
  State<SoundIcon> createState() => _SoundIconState();
}

class _SoundIconState extends State<SoundIcon>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void initState() {
    super.initState();
    if (widget.playing) _c.repeat();
  }

  @override
  void didUpdateWidget(SoundIcon old) {
    super.didUpdateWidget(old);
    if (widget.playing && !_c.isAnimating) _c.repeat();
    if (!widget.playing && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: widget.size,
        child: AnimatedBuilder(
          animation: _c,
          builder: (ctx, __) => CustomPaint(
              painter: _BarsPainter(
                  widget.color ?? IconTheme.of(ctx).color ?? const Color(0xFF888888),
                  widget.playing ? _c.value : -1)),
        ),
      );
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.color, this.t);
  final Color color;
  final double t; // -1 = still

  @override
  void paint(Canvas canvas, Size s) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = s.width * 0.14
      ..strokeCap = StrokeCap.round;
    const still = [0.45, 0.85, 0.6];
    for (var i = 0; i < 3; i++) {
      final h = t < 0
          ? still[i]
          : 0.35 + 0.55 * (0.5 + 0.5 * math.sin(2 * math.pi * (t + i * 0.3)));
      final x = s.width * (0.22 + i * 0.28);
      final half = s.height * h / 2;
      canvas.drawLine(Offset(x, s.height / 2 - half),
          Offset(x, s.height / 2 + half), paint);
    }
  }

  @override
  bool shouldRepaint(_BarsPainter o) => o.t != t || o.color != color;
}

/// The memory lens: two dots, one for what is held and one for what needs
/// work; filled when the lens is on.
class LensDots extends StatelessWidget {
  const LensDots(
      {super.key,
      required this.on,
      required this.good,
      required this.bad,
      this.size = 8});
  final bool on;
  final Color good;
  final Color bad;
  final double size;

  @override
  Widget build(BuildContext context) {
    Widget dot(Color c) => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: on ? c : null,
            border: on ? null : Border.all(color: c, width: 1.4),
          ),
        );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      dot(good),
      SizedBox(width: size * 0.4),
      dot(bad),
    ]);
  }
}
