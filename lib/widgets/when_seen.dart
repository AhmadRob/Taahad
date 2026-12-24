import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';

/// Lets a screen that is covered or on another tab rest: changes to the
/// app's state reach it only while it is [seen], all at once when it comes
/// back. Otherwise every answer and every page turn would redraw all four
/// tabs behind the screen in use.
class WhenSeen extends StatefulWidget {
  const WhenSeen({super.key, required this.seen, required this.child});
  final bool seen;
  final Widget child;

  @override
  State<WhenSeen> createState() => _WhenSeenState();
}

class _WhenSeenState extends State<WhenSeen> {
  bool _missed = false;
  VoidCallback? _tell;

  @override
  void didUpdateWidget(WhenSeen old) {
    super.didUpdateWidget(old);
    if (widget.seen && _missed) {
      _missed = false;
      _tell?.call();
    }
  }

  @override
  Widget build(BuildContext context) => InheritedProvider<AppState>.value(
        value: context.read<AppState>(),
        startListening: (element, state) {
          _tell = element.markNeedsNotifyDependents;
          void changed() {
            if (widget.seen) {
              element.markNeedsNotifyDependents();
            } else {
              _missed = true;
            }
          }

          state.addListener(changed);
          return () => state.removeListener(changed);
        },
        child: widget.child,
      );
}
