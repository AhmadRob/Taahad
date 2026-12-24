import 'package:flutter/material.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/mushaf_data.dart';
import '../data/qpc_data.dart';
import '../data/quran_source.dart';
import '../models/verse_ref.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'home_page.dart';
import 'mushaf_page.dart';

/// Ramadan night today (1..30), or null outside Ramadan.
int? ramadanNight() {
  final h = HijriCalendar.now();
  return h.hMonth == 9 ? h.hDay : null;
}

List<VerseRef> juzVerses(int j) => [
      for (final e in QuranSource.juzRanges(j).entries)
        for (var a = e.value[0]; a <= e.value[1]; a++) VerseRef(e.key, a)
    ];

/// Taraweeh: a juz a night. See tonight's portion, revise it, read it.
class TaraweehPage extends StatefulWidget {
  const TaraweehPage({super.key});
  @override
  State<TaraweehPage> createState() => _TaraweehPageState();
}

class _TaraweehPageState extends State<TaraweehPage> {
  late int _night = ramadanNight() ?? 1;

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    final theme = Theme.of(context);
    final inRamadan = ramadanNight() != null;
    return PushedPage(
      title: t.taraweeh,
      subtitle: inRamadan ? t.taraweehTonight(_night) : t.taraweehOutside,
      children: [
        if (!inRamadan) ...[
          Text(t.taraweehPick, style: theme.textTheme.bodySmall),
          Slider(
            min: 1,
            max: 30,
            divisions: 29,
            value: _night.toDouble(),
            label: t.number(_night),
            onChanged: (v) => setState(() => _night = v.round()),
          ),
        ],
        TaraweehCard(night: _night),
      ],
    );
  }
}

/// Tonight's juz with the three actions. Shown on Today in Ramadan.
class TaraweehCard extends StatelessWidget {
  const TaraweehCard({super.key, required this.night});
  final int night;

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final juz = night.clamp(1, 30).toInt();
    final start = MushafData.juzStartPage(juz);
    final first = QuranSource.versesOnPage(start).first;
    return Panel(
      padding: const EdgeInsets.all(Gap.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.nights_stay_rounded, color: p.accent),
              const SizedBox(width: Gap.s),
              Expanded(
                child: Text(t.taraweehNight(night, juz),
                    style: theme.textTheme.titleMedium),
              ),
            ],
          ),
          const SizedBox(height: Gap.s),
          Center(
            child: Text(QpcData.surahNameGlyph(first[0]),
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                    fontFamily: 'QpcSurahNames',
                    fontSize: 40,
                    height: 1.3,
                    color: p.accent)),
          ),
          Text(t.taraweehHint, style: theme.textTheme.bodySmall),
          const SizedBox(height: Gap.m),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: () => HomePage.startSession(context,
                      only: juzVerses(juz), length: 15),
                  child: Text(t.reviseJuzShort),
                ),
              ),
              const SizedBox(width: Gap.s),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => MushafPage.open(context, start),
                  child: Text(t.readJuzShort),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
