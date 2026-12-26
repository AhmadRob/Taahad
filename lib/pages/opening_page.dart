import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../widgets/brand.dart';
import '../widgets/mark.dart';

/// The app opens on its own green. The two dots of تعاهد come together, and
/// where they meet, the brand's diamonds light up one after another. Then,
/// one after another, they open, and the app is already there behind them.
class Opening extends StatefulWidget {
  const Opening({super.key, required this.child});
  final Widget child;

  @override
  State<Opening> createState() => _OpeningState();
}

class _OpeningState extends State<Opening>
    with TickerProviderStateMixin {
  static const _length = Duration(milliseconds: 2000);
  late final _c = AnimationController(vsync: this);

  /// Moves the opening on by hand. The app is being built underneath in its
  /// first moments, and a phone can be busy for half a second: by the clock,
  /// the opening would be over before it was ever seen. So it starts once the
  /// first picture is on the screen, and no frame moves it more than 1/20 s.
  Ticker? _ticker;
  Duration _last = Duration.zero;

  void _tick(Duration now) {
    final step = now - _last;
    _last = now;
    final us = math.min(step.inMicroseconds, 50000);
    _c.value += us / _length.inMicroseconds;
    if (_c.value < 1) return;
    _ticker?.stop();
    setState(() => _over = true);
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _CurtainPainter.release());
  }

  Future<void> _start() async {
    await WidgetsBinding.instance.waitUntilFirstFrameRasterized
        .timeout(const Duration(seconds: 2), onTimeout: () {});
    if (mounted) _ticker = createTicker(_tick)..start();
  }
  late final _meet = CurvedAnimation(
      parent: _c, curve: const Interval(0.04, 0.42, curve: Curves.easeInOutCubic));
  late final _name =
      CurvedAnimation(parent: _c, curve: const Interval(0.6, 0.72));
  bool _started = false, _over = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _over = true;
      return;
    }
    _start();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _meet.dispose();
    _name.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          // Keyed, so the app underneath is never rebuilt from scratch
          // when the cover goes.
          KeyedSubtree(key: const ValueKey('app'), child: widget.child),
          if (!_over)
            AbsorbPointer(
              child: RepaintBoundary(
                child: BrandCover.plain(
                  child: DiamondCurtain(
                    progress: _c,
                    child: Center(
                      child: FadeTransition(
                        opacity: ReverseAnimation(_name),
                        child: AnimatedBuilder(
                          animation: _meet,
                          builder: (_, __) => Wordmark(
                              width: 230,
                              color: Colors.white,
                              ink: MarkInk.reverse,
                              closeness: _meet.value),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
}

/// The opening at rest, for the pictures of the app.
class OpeningCover extends StatelessWidget {
  const OpeningCover({super.key, this.closeness = 1});
  final double closeness;

  @override
  Widget build(BuildContext context) => BrandCover(
        child: Center(
          child: Wordmark(
              width: 230,
              color: Colors.white,
              ink: MarkInk.reverse,
              closeness: closeness),
        ),
      );
}

/// A green cover cut into diamonds. Twice a wave runs out from where the two
/// dots meet: first it uncovers the brand's pattern, then the app.
class DiamondCurtain extends StatelessWidget {
  const DiamondCurtain({super.key, required this.progress, this.child});
  final Animation<double> progress;
  final Widget? child;

  @override
  Widget build(BuildContext context) => CustomPaint(
      painter: _CurtainPainter(
          progress, MediaQuery.devicePixelRatioOf(context)),
      child: child);
}

/// The diamonds of the cover for one size of screen, and when each one's turn
/// comes. Never more than about 150, on a phone or on a wide window.
class CurtainTiles {
  CurtainTiles(Size size) {
    final area = size.width * size.height;
    reach = math.max(size.shortestSide / 10, math.sqrt(area / 230));
    // The dots of ت, up and to the right of the middle of the name.
    final from = size.center(const Offset(93, -21));
    var far = 1.0;
    final all = <(Offset, double)>[];
    for (var row = 0; row * reach <= size.height + reach; row++) {
      for (var x = row.isEven ? 0.0 : reach;
          x <= size.width + reach;
          x += reach * 2) {
        final c = Offset(x, row * reach);
        final d = (c - from).distance;
        far = math.max(far, d);
        all.add((c, d));
      }
    }
    tiles = [for (final (c, d) in all) (c, d / far)];
  }

  /// From the middle of a diamond to its tips.
  late final double reach;

  /// Middle, and turn from 0 (first) to 1 (last).
  late final List<(Offset, double)> tiles;

  /// How much of a diamond still stands at [t] of a wave, from 1 to 0.
  static double left(double t, double turn) {
    const each = 0.42; // of the wave, for one diamond
    final x = ((t - turn * (1 - each)) / each).clamp(0.0, 1.0).toDouble();
    return 1 - Curves.easeInOutCubic.transform(x);
  }

  /// All that still stands, as one shape.
  Path standing(double t) {
    final path = Path();
    for (final (c, turn) in tiles) {
      final k = left(t, turn);
      // At rest they reach past their rounded tips, so no gap shows.
      if (k > 0.01) {
        path.addPath(Diamond.reaching(c, reach * 1.22 * k), Offset.zero);
      }
    }
    return path;
  }
}

class _CurtainPainter extends CustomPainter {
  _CurtainPainter(this.progress, this.sharp) : super(repaint: progress);
  final Animation<double> progress;

  /// Pixels of the screen to one of the app's.
  final double sharp;

  static const _green = Color(0xFF004D40);

  // The pattern is drawn once, as a picture; each frame only cuts it.
  static Size? _size;
  static CurtainTiles? _tiles;
  static ui.Image? _pattern;

  /// The cover has gone for good.
  static void release() {
    _pattern?.dispose();
    _pattern = null;
    _tiles = null;
    _size = null;
  }

  void _prepare(Size size) {
    if (_size == size) return;
    _size = size;
    _tiles = CurtainTiles(size);
    final rec = ui.PictureRecorder();
    paintPattern(Canvas(rec)..scale(sharp), size);
    final picture = rec.endRecording();
    _pattern?.dispose();
    _pattern = picture.toImageSync(
        (size.width * sharp).ceil(), (size.height * sharp).ceil());
    picture.dispose();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    _prepare(size);
    final v = progress.value;
    final pattern = Paint()
      ..shader = ui.ImageShader(_pattern!, TileMode.clamp, TileMode.clamp,
          Matrix4.diagonal3Values(1 / sharp, 1 / sharp, 1).storage);
    // First wave: the pattern comes out from under the plain green.
    final a = ((v - 0.16) / 0.42).clamp(0.0, 1.0).toDouble();
    // Second wave: the app comes out from under the pattern.
    final b = ((v - 0.6) / 0.4).clamp(0.0, 1.0).toDouble();
    if (b == 0) {
      if (a > 0) canvas.drawRect(Offset.zero & size, pattern);
      if (a == 0) {
        canvas.drawRect(Offset.zero & size, Paint()..color = _green);
      } else if (a < 1) {
        canvas.drawPath(_tiles!.standing(a), Paint()..color = _green);
      }
    } else if (b < 1) {
      canvas.drawPath(_tiles!.standing(b), pattern);
    }
  }

  @override
  bool shouldRepaint(_CurtainPainter o) => o.progress != progress;
}
