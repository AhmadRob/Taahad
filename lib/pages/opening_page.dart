import 'package:flutter/material.dart';

import '../widgets/brand.dart';
import '../widgets/mark.dart';

/// The app opens on its own green: the two dots of تعاهد come together,
/// then the cover lifts off the app, which is already there underneath.
class Opening extends StatefulWidget {
  const Opening({super.key, required this.child});
  final Widget child;

  @override
  State<Opening> createState() => _OpeningState();
}

class _OpeningState extends State<Opening>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1500));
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
    _c.forward().whenComplete(() {
      if (mounted) setState(() => _over = true);
    });
  }

  @override
  void dispose() {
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
              child: FadeTransition(
                opacity: Tween(begin: 1.0, end: 0.0).animate(CurvedAnimation(
                    parent: _c,
                    curve: const Interval(0.78, 1, curve: Curves.easeOut))),
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (_, __) => OpeningCover(
                      closeness: const Interval(0.08, 0.6,
                              curve: Curves.easeInOutCubic)
                          .transform(_c.value)),
                ),
              ),
            ),
        ],
      );
}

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
