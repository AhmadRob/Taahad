import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';

import '../core/day.dart';
import '../core/theme.dart';
import '../services/sharing.dart';
import '../state/app_state.dart';
import '../widgets/aura.dart';
import '../widgets/common.dart';
import 'map_page.dart';

/// Your week as a card you can share (as an image).
class WeeklyReportPage extends StatefulWidget {
  const WeeklyReportPage({super.key});
  @override
  State<WeeklyReportPage> createState() => _WeeklyReportPageState();
}

class _WeeklyReportPageState extends State<WeeklyReportPage> {
  final _card = GlobalKey();
  bool _sharing = false;

  Future<void> _share() async {
    setState(() => _sharing = true);
    try {
      final boundary =
          _card.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data != null) {
        await Sharing.shareBytes(
            data.buffer.asUint8List(), 'taahad-week.png', 'image/png');
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final today = todayNumber();
    final days = [for (var d = today - 6; d <= today; d++) state.history[d]];
    final answered = days.fold<int>(0, (a, d) => a + (d?.answered ?? 0));
    final correct = days.fold<int>(0, (a, d) => a + (d?.correct ?? 0));
    final active = days.where((d) => (d?.answered ?? 0) > 0).length;
    final dark = theme.brightness == Brightness.dark;
    final glow = auraColors(state.settings.style, dark);

    return PushedPage(
      title: t.weekReport,
      subtitle: t.weekReportHint,
      children: [
        RepaintBoundary(
          key: _card,
          child: Container(
            padding: const EdgeInsets.all(Gap.xl),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: RadialGradient(
                center: const Alignment(0.9, -1),
                radius: 1.5,
                colors: [
                  Color.alphaBlend(glow[0].withValues(alpha: 0.8), p.accent),
                  p.accent,
                  Color.alphaBlend(Colors.black.withValues(alpha: 0.2), p.accent),
                ],
                stops: const [0, 0.5, 1],
              ),
            ),
            child: DefaultTextStyle(
              style: TextStyle(color: p.onAccent, fontFamily: theme.textTheme.bodyMedium?.fontFamily),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.appName,
                      style: theme.textTheme.titleMedium?.copyWith(color: p.onAccent)),
                  Text(t.weekReport,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: p.onAccent.withValues(alpha: 0.8))),
                  const SizedBox(height: Gap.xl),
                  Text(t.number(answered),
                      style: theme.textTheme.displaySmall?.copyWith(
                          color: p.onAccent, fontWeight: FontWeight.w700)),
                  Text(t.answersThisWeek,
                      style: theme.textTheme.bodyMedium?.copyWith(color: p.onAccent)),
                  const SizedBox(height: Gap.l),
                  Row(
                    children: [
                      for (final d in days)
                        Expanded(
                          child: Container(
                            height: 8,
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            decoration: BoxDecoration(
                              color: (d?.answered ?? 0) > 0
                                  ? p.onAccent
                                  : p.onAccent.withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: Gap.xs),
                  Text(t.activeDays(active),
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: p.onAccent.withValues(alpha: 0.85))),
                  const SizedBox(height: Gap.xl),
                  Row(
                    children: [
                      _Big(t.percent(answered == 0 ? 0 : correct / answered), t.accuracy, p),
                      _Big(t.number(state.masteredCount), t.masteredStat, p),
                      _Big(t.number(state.streak), t.streakStat, p),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: Gap.l),
        FilledButton.icon(
          onPressed: _sharing ? null : _share,
          icon: const Icon(Icons.ios_share_rounded),
          label: Text(t.shareImage),
        ),
      ],
    );
  }
}

class _Big extends StatelessWidget {
  const _Big(this.value, this.label, this.p);
  final String value, label;
  final Palette p;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value,
              style: theme.textTheme.titleLarge
                  ?.copyWith(color: p.onAccent, fontWeight: FontWeight.w700)),
          Text(label,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: p.onAccent.withValues(alpha: 0.85))),
        ],
      ),
    );
  }
}

/// A teacher opens a student's file: their portion and every page's level.
class StudentReportPage extends StatelessWidget {
  const StudentReportPage({super.key, required this.data});
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final pages = <int, MemoryLevel>{
      for (final e in ((data['pages'] as Map?) ?? const {}).entries)
        int.parse(e.key as String): MemoryLevel.values[(e.value as int).clamp(0, 3)]
    };
    final sorted = pages.keys.toList()..sort();
    final week = ((data['week'] as List?) ?? const []).cast<int>();
    final retention = (data['retention'] as num?)?.toDouble();
    final date = DateTime.tryParse(data['date'] as String? ?? '');
    final weak = sorted.where((pg) => pages[pg] == MemoryLevel.weak).toList();

    return PushedPage(
      title: (data['name'] as String?)?.isNotEmpty == true
          ? data['name'] as String
          : t.studentFile,
      subtitle: date == null ? null : t.reportDate(date),
      children: [
        Text(data['portion'] as String? ?? '', style: theme.textTheme.titleMedium),
        const SizedBox(height: Gap.m),
        StatStrip(items: [
          (retention == null ? '—' : t.percent(retention), t.retentionStat),
          (t.number((data['mastered'] as int?) ?? 0), t.masteredStat),
          (t.number((data['streak'] as int?) ?? 0), t.streakStat),
        ]),
        const SizedBox(height: Gap.l),
        Text(t.activeDays(week.where((n) => n > 0).length),
            style: theme.textTheme.bodySmall),
        SectionLabel(t.pagesTitle),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            for (final pg in sorted)
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: strengthColor(pages[pg]!, p),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(t.number(pg),
                    style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 9,
                        color: pages[pg] == MemoryLevel.steady ||
                                pages[pg] == MemoryLevel.fresh
                            ? p.ink
                            : Colors.white)),
              ),
          ],
        ),
        if (weak.isNotEmpty) ...[
          SectionLabel(t.pagesToReviseAll),
          Text(weak.map(t.number).join('، '), style: theme.textTheme.bodyMedium),
        ],
      ],
    );
  }
}
