import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../services/home_widget.dart';
import '../state/app_state.dart';
import '../widgets/ask.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';

/// Taahad's widgets as they look now. Hold one, and Android opens its own
/// window, from which it is dragged onto the home screen.
class WidgetsPage extends StatefulWidget {
  const WidgetsPage({super.key});
  @override
  State<WidgetsPage> createState() => _WidgetsPageState();
}

class _WidgetsPageState extends State<WidgetsPage> with WidgetsBindingObserver {
  final _pictures = <String, Uint8List>{};
  Set<String> _placed = {};
  bool _can = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _look();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Back from the home screen, perhaps with a new widget on it.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _look();
  }

  Future<void> _look() async {
    final can = await HomeWidget.canPin();
    final placed = await HomeWidget.placed();
    if (!mounted) return;
    setState(() {
      _can = can;
      _placed = placed;
    });
    for (final n in HomeWidget.names) {
      final p = await HomeWidget.picture(n);
      if (!mounted) return;
      if (p != null) setState(() => _pictures[n] = p);
    }
  }

  Future<void> _pin(String name) async {
    final messenger = ScaffoldMessenger.of(context);
    final t = context.read<AppState>().t;
    unawaited(HapticFeedback.mediumImpact());
    if (!await HomeWidget.pin(name)) notify(messenger, t.widgetsByHand);
  }

  Widget _card(String name, double shape) {
    final t = context.read<AppState>().t;
    final theme = Theme.of(context);
    final p = Palette.of(context);
    final picture = _pictures[name];
    return Semantics(
      button: true,
      label: t.widgetName(name),
      excludeSemantics: true,
      onTap: () => _pin(name),
      child: GestureDetector(
        key: ValueKey('widget-$name'),
        onTap: () => _pin(name),
        onLongPress: () => _pin(name),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: shape,
              child: picture == null
                  ? const Center(child: BrandLoader())
                  : Image.memory(picture,
                      gaplessPlayback: true,
                      filterQuality: FilterQuality.medium),
            ),
            const SizedBox(height: Gap.s),
            Text(t.widgetName(name),
                textAlign: TextAlign.center,
                style: theme.textTheme.labelLarge),
            Text(_placed.contains(name) ? t.widgetPlaced : '',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall?.copyWith(color: p.accent)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    const small = 1.0, wide = 320 / 152;
    return PushedPage(
      title: t.widgetsTitle,
      subtitle: _can ? t.widgetsHow : t.widgetsByHand,
      whole: true,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _card('today', small)),
            const SizedBox(width: Gap.l),
            Expanded(child: _card('ramadan', small)),
          ],
        ),
        const SizedBox(height: Gap.l),
        _card('chain', wide),
        const SizedBox(height: Gap.l),
        _card('hifz', wide),
        if (_can) ...[
          const SizedBox(height: Gap.xl),
          Text(t.widgetsByHand,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: Palette.of(context).muted)),
        ],
      ],
    );
  }
}
