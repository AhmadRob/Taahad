import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../state/app_state.dart';

/// Soft coloured light behind the content: a few large, blurred colour
/// fields in the theme's own hues, rising in gently when a screen opens.
/// Content stays on clean panels above it.
class Aura extends StatefulWidget {
  const Aura({super.key, required this.child, this.strength = 1.0});
  final Widget child;

  /// 1 = full glow (tabs, intro); lower for busy screens.
  final double strength;

  @override
  State<Aura> createState() => _AuraState();
}

class _AuraState extends State<Aura> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1400))
    ..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final style = context.select<AppState, AppStyle>((s) => s.settings.style);
    final glows = auraColors(style, dark);
    return ColoredBox(
      color: p.bg,
      child: Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: CurvedAnimation(parent: _c, curve: Curves.easeOutCubic),
                builder: (context, _) => CustomPaint(
                  painter: _AuraPainter(glows, _c.value * widget.strength),
                ),
              ),
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}

/// Three hues per theme: the accent and two neighbours.
List<Color> auraColors(AppStyle style, bool dark) => switch ((style, dark)) {
      (AppStyle.teal, false) => const [
          Color(0xFF4FB8A6), // teal
          Color(0xFF7FB9E6), // sky
          Color(0xFFB9E4CF), // mint
        ],
      (AppStyle.teal, true) => const [
          Color(0xFF14806F),
          Color(0xFF1F4E86),
          Color(0xFF0E5F57),
        ],
      (AppStyle.mushaf, false) => const [
          Color(0xFFE9B85C), // amber
          Color(0xFFE2A88E), // sand rose
          Color(0xFFCBD39A), // olive
        ],
      (AppStyle.mushaf, true) => const [
          Color(0xFF8A5E1E),
          Color(0xFF6E3D2C),
          Color(0xFF4E5524),
        ],
      (AppStyle.minimal, false) => const [
          Color(0xFFA9C2E8), // blue grey
          Color(0xFFD2C6F0), // lilac
          Color(0xFFBFE0E6), // ice
        ],
      (AppStyle.minimal, true) => const [
          Color(0xFF2F4670),
          Color(0xFF45386E),
          Color(0xFF1E4B57),
        ],
    };

class _AuraPainter extends CustomPainter {
  _AuraPainter(this.colors, this.t);
  final List<Color> colors;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final w = size.width, h = size.height;
    // Rise: the light comes up from a little lower and grows.
    final lift = (1 - t) * h * 0.08;
    final blobs = [
      (Offset(w * 0.85, h * 0.02 + lift), w * 0.95, colors[0], 0.55),
      (Offset(w * 0.05, h * 0.18 + lift), w * 0.85, colors[1], 0.45),
      (Offset(w * 0.6, h * 0.42 + lift), w * 0.75, colors[2], 0.30),
    ];
    for (final (c, r, color, a) in blobs) {
      final radius = r * (0.85 + 0.15 * t);
      final paint = Paint()
        ..shader = ui.Gradient.radial(c, radius, [
          color.withValues(alpha: a * t),
          color.withValues(alpha: a * t * 0.45),
          color.withValues(alpha: 0),
        ], [0, 0.45, 1]);
      canvas.drawCircle(c, radius, paint);
    }
  }

  @override
  bool shouldRepaint(_AuraPainter old) => old.t != t || old.colors != colors;
}

/// Frosted glass: blur what is behind, then a light translucent fill.
class Glass extends StatelessWidget {
  const Glass(
      {super.key,
      required this.child,
      required this.radius,
      this.padding = EdgeInsets.zero});
  final Widget child;
  final BorderRadius radius;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: p.surface.withValues(alpha: dark ? 0.62 : 0.66),
            borderRadius: radius,
            border: Border.all(
                color: Colors.white.withValues(alpha: dark ? 0.08 : 0.7)),
          ),
          child: child,
        ),
      ),
    );
  }
}
