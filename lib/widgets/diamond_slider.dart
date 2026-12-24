import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The brand's diamond as the handle of every slider in the app: a rim in
/// the surface colour keeps it apart from the line it moves on.
void _diamond(Canvas canvas, Offset center, double pressed, Color color,
    Color rim) {
  final side = 15 + 3 * pressed;
  RRect box(double s) => RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: s, height: s),
      Radius.circular(s * 0.2));
  canvas
    ..save()
    ..translate(center.dx, center.dy)
    ..rotate(math.pi / 4)
    ..drawRRect(box(side + 6), Paint()..color = rim)
    ..drawRRect(box(side), Paint()..color = color)
    ..restore();
}

class DiamondThumb extends SliderComponentShape {
  const DiamondThumb(this.rim);
  final Color rim;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      const Size.square(26);

  @override
  void paint(PaintingContext context, Offset center,
          {required Animation<double> activationAnimation,
          required Animation<double> enableAnimation,
          required bool isDiscrete,
          required TextPainter labelPainter,
          required RenderBox parentBox,
          required SliderThemeData sliderTheme,
          required TextDirection textDirection,
          required double value,
          required double textScaleFactor,
          required Size sizeWithOverflow}) =>
      _diamond(context.canvas, center, activationAnimation.value,
          sliderTheme.thumbColor!, rim);
}

class DiamondRangeThumb extends RangeSliderThumbShape {
  const DiamondRangeThumb(this.rim);
  final Color rim;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      const Size.square(26);

  @override
  void paint(PaintingContext context, Offset center,
          {required Animation<double> activationAnimation,
          required Animation<double> enableAnimation,
          bool isDiscrete = false,
          bool isEnabled = false,
          bool? isOnTop,
          required SliderThemeData sliderTheme,
          TextDirection? textDirection,
          Thumb? thumb,
          bool? isPressed}) =>
      _diamond(context.canvas, center, (isPressed ?? false) ? 1 : 0,
          sliderTheme.thumbColor!, rim);
}
