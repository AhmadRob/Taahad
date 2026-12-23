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
  bool _byJuz = false;
  String _query = '';
  late int _verseCount = widget.initial.expand().length;

  void _changed() {
    final p = Portion(surahs: _surahs, juz: _juz);
    setState(() => _verseCount = p.expand().length);
    widget.onChanged(p);
  }

  void _toggleSurah(int s) {
    if (!_surahs.remove(s)) _surahs.add(s);
    _changed();
  }

  void _toggleJuz(int j) {
    if (!_juz.remove(j)) _juz.add(j);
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
                  selected: _juz.contains(30),
                  onTap: () => _toggleJuz(30)),
              _Preset(
                  label: t.juzTabarak,
                  selected: _juz.contains(29),
                  onTap: () => _toggleJuz(29)),
              _Preset(
                  label: t.wholeQuran,
                  selected: _juz.length == QuranSource.juzCount,
                  onTap: () {
                    _juz = _juz.length == QuranSource.juzCount
                        ? {}
                        : {for (var j = 1; j <= QuranSource.juzCount; j++) j};
                    _changed();
                  }),
              if (_surahs.isNotEmpty || _juz.isNotEmpty)
                _Preset(
                    label: t.clear,
                    selected: false,
                    onTap: () {
                      _surahs = {};
                      _juz = {};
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
                  selected: _juz.contains(j),
                  onTap: () => _toggleJuz(j),
                );
              }
              final s = surahs[i];
              return _Row(
                number: s,
                title: t.surahName(s),
                subtitle: t.verseCountLabel(QuranSource.verseCount(s)),
                selected: _surahs.contains(s),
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
    required this.onTap,
  });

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
                color: selected ? p.accent : Colors.transparent,
                border: Border.all(
                    color: selected ? p.accent : p.line, width: 1.5),
              ),
              child: selected
                  ? Icon(Icons.check_rounded, size: 14, color: p.onAccent)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
