import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/quran_source.dart';
import '../models/portion.dart';
import '../state/app_state.dart';

/// Pick memorized surahs and/or juz.
class PortionPicker extends StatefulWidget {
  const PortionPicker(
      {super.key, required this.initial, required this.onChanged});

  final Portion initial;
  final ValueChanged<Portion> onChanged;

  @override
  State<PortionPicker> createState() => _PortionPickerState();
}

class _PortionPickerState extends State<PortionPicker> {
  late Set<int> _surahs = {...widget.initial.surahs};
  late Set<int> _juz = {...widget.initial.juz};
  late Set<int> _exclude = {...widget.initial.exclude};
  late Map<int, int> _covered = _countBySurah(widget.initial);

  /// How many verses of each surah the portion includes.
  static Map<int, int> _countBySurah(Portion p) {
    final m = <int, int>{};
    for (final v in p.expand()) {
      m[v.surah] = (m[v.surah] ?? 0) + 1;
    }
    return m;
  }

  /// 2 = whole surah included, 1 = part of it (a juz starts inside it), 0 = none.
  int _coverage(int s) {
    final n = _covered[s] ?? 0;
    if (n == 0) return 0;
    return n >= QuranSource.verseCount(s) ? 2 : 1;
  }
  bool _byJuz = false;
  String _query = '';
  late int _verseCount = widget.initial.expand().length;

  void _changed() {
    final p = Portion(surahs: _surahs, juz: _juz, exclude: _exclude);
    setState(() {
      _verseCount = p.expand().length;
      _covered = _countBySurah(p);
    });
    widget.onChanged(p);
  }

  /// 2 = every verse of the juz included (by juz or by its surahs),
  /// 1 = some of it, 0 = none.
  int _juzCoverage(int j) {
    var have = 0, all = 0;
    QuranSource.juzRanges(j).forEach((s, r) {
      final n = r[1] - r[0] + 1;
      all += n;
      // A surah fully covered covers its part of this juz too.
      if (_coverage(s) == 2) {
        have += n;
      } else if (_juz.contains(j) && !_exclude.contains(s)) {
        have += n;
      } else if (_coverage(s) == 1) {
        have += n ~/ 2; // some of it, enough to show "partly"
      }
    });
    if (have == 0) return 0;
    return have >= all ? 2 : 1;
  }

  /// A whole surah is taken out (even if a chosen juz holds it); a missing
  /// or partly included surah is added whole.
  void _toggleSurah(int s) {
    if (_coverage(s) == 2) {
      _surahs.remove(s);
      _exclude.add(s);
    } else {
      _surahs.add(s);
      _exclude.remove(s);
    }
    _changed();
  }

  void _toggleJuz(int j) {
    final ranges = QuranSource.juzRanges(j);
    if (_juzCoverage(j) == 2) {
      // Take the whole juz out, even if it was chosen surah by surah.
      _juz.remove(j);
      for (final e in ranges.entries) {
        final whole = e.value[0] == 1 &&
            e.value[1] == QuranSource.verseCount(e.key);
        if (whole) {
          _surahs.remove(e.key);
          if (_juz.any((other) =>
              QuranSource.juzRanges(other).containsKey(e.key))) {
            _exclude.add(e.key);
          }
        }
      }
    } else {
      _juz.add(j);
      // Choosing a juz brings back any surah taken out of it.
      _exclude.removeAll(ranges.keys);
    }
    _changed();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    final theme = Theme.of(context);
    final p = Palette.of(context);

    final surahs = [
      for (var s = 1; s <= QuranSource.surahCount; s++)
        if (_query.isEmpty ||
            QuranSource.surahNameArabic(s).contains(_query) ||
            QuranSource.surahNameLatin(s)
                .toLowerCase()
                .contains(_query.toLowerCase()) ||
            '$s' == _query)
          s
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.page),
          child: SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: false, label: Text(t.bySurah)),
              ButtonSegment(value: true, label: Text(t.byJuz)),
            ],
            selected: {_byJuz},
            onSelectionChanged: (v) => setState(() => _byJuz = v.first),
          ),
        ),
        const SizedBox(height: Gap.m),
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: Gap.page),
            children: [
              _Preset(
                  label: t.juzAmma,
                  selected: _juzCoverage(30) == 2,
                  onTap: () => _toggleJuz(30)),
              _Preset(
                  label: t.juzTabarak,
                  selected: _juzCoverage(29) == 2,
                  onTap: () => _toggleJuz(29)),
              _Preset(
                  label: t.wholeQuran,
                  selected: _verseCount == QuranSource.verseTotal,
                  onTap: () {
                    final all = _verseCount == QuranSource.verseTotal;
                    _juz = all
                        ? {}
                        : {for (var j = 1; j <= QuranSource.juzCount; j++) j};
                    _exclude = {};
                    if (all) _surahs = {};
                    _changed();
                  }),
              if (_surahs.isNotEmpty || _juz.isNotEmpty || _exclude.isNotEmpty)
                _Preset(
                    label: t.clear,
                    selected: false,
                    onTap: () {
                      _surahs = {};
                      _juz = {};
                      _exclude = {};
                      _changed();
                    }),
            ],
          ),
        ),
        if (!_byJuz)
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.page, Gap.m, Gap.page, 0),
            child: TextField(
              onChanged: (v) => setState(() => _query = v.trim()),
              decoration: InputDecoration(
                hintText: t.searchSurah,
                prefixIcon: const Icon(Icons.search_rounded),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.page, Gap.l, Gap.page, Gap.xs),
          child: Text(t.versesSelected(_verseCount),
              style: theme.textTheme.labelMedium?.copyWith(color: p.accent)),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(
                Gap.page - Gap.s, 0, Gap.page - Gap.s, Gap.l),
            itemCount: _byJuz ? QuranSource.juzCount : surahs.length,
            itemBuilder: (_, i) {
              if (_byJuz) {
                final j = i + 1;
                return _Row(
                  number: j,
                  title: t.juzName(j),
                  subtitle: t.juzStart(j),
                  selected: _juzCoverage(j) == 2,
                  partial: _juzCoverage(j) == 1,
                  onTap: () => _toggleJuz(j),
                );
              }
              final s = surahs[i];
              final cov = _coverage(s);
              return _Row(
                number: s,
                title: t.surahName(s),
                subtitle: cov == 1
                    ? t.partOfSurah(_covered[s]!, QuranSource.verseCount(s))
                    : t.verseCountLabel(QuranSource.verseCount(s)),
                selected: cov == 2,
                partial: cov == 1,
                onTap: () => _toggleSurah(s),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Preset extends StatelessWidget {
  const _Preset(
      {required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: Gap.s),
      child: Material(
        color: selected ? p.accentSoft : p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Gap.radiusSmall),
          side: BorderSide(color: selected ? Colors.transparent : p.line),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(Gap.radiusSmall),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.m),
            child: Center(
              child: Text(label,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: selected ? p.accent : p.ink)),
            ),
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.number,
    required this.title,
    required this.subtitle,
    required this.selected,
    this.partial = false,
    required this.onTap,
  });

  final bool partial;
  final int number;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = Palette.of(context);
    final t = context.watch<AppState>().t;
    return InkWell(
      borderRadius: BorderRadius.circular(Gap.radiusSmall),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.s, vertical: Gap.s + 2),
        child: Row(
          children: [
            SizedBox(
              width: 32,
              child: Text(t.number(number),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelMedium),
            ),
            const SizedBox(width: Gap.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleMedium),
                  Text(subtitle, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected
                    ? p.accent
                    : partial
                        ? p.accentSoft
                        : Colors.transparent,
                border: Border.all(
                    color: selected || partial ? p.accent : p.line, width: 1.5),
              ),
              child: selected
                  ? Icon(Icons.check_rounded, size: 14, color: p.onAccent)
                  : partial
                      ? Icon(Icons.remove_rounded, size: 14, color: p.accent)
                      : null,
            ),
          ],
        ),
      ),
    );
  }
}
