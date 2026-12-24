import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../state/app_state.dart';
import 'brand.dart';
import 'common.dart';

/// This week as seven linked diamonds, Sunday first.
class WeekChain extends StatelessWidget {
  const WeekChain({super.key, this.reverse = false, this.names = true});

  /// On dark green.
  final bool reverse;
  final bool names;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final done = state.weekDone;
    final today = DateTime.now().weekday % 7;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Semantics(
          label: state.t.activeDays(done.length),
          child: LayoutBuilder(builder: (context, c) {
            return Column(
              children: [
                Chain(
                    count: 7,
                    done: done,
                    current: today,
                    reverse: reverse,
                    maxHeight: 90),
                if (names) ...[
                  const SizedBox(height: Gap.s),
                  // Each name sits under the middle of its diamond.
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: c.maxWidth * 0.0366),
                    child: Row(
                      children: [
                        for (var i = 0; i < 7; i++)
                          Expanded(
                            child: Text(state.t.weekDays[i],
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.visible,
                                textScaler: TextScaler.noScaling,
                                style: theme.textTheme.labelSmall?.copyWith(
                                    fontWeight: i == today
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                    color: reverse
                                        ? p.onDeep.withAlpha(200)
                                        : i == today
                                            ? p.headline
                                            : p.muted)),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            );
          }),
        ),
      ),
    );
  }
}

/// The week on Today, with how long the chain is.
class WeekCard extends StatelessWidget {
  const WeekCard({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final theme = Theme.of(context);
    return Panel(
      padding: const EdgeInsets.all(Gap.xl),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                  child: Text(t.weekChain, style: theme.textTheme.titleMedium)),
              Text(t.daysLinked(state.streak), style: theme.textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: Gap.l),
          const WeekChain(),
        ],
      ),
    );
  }
}
