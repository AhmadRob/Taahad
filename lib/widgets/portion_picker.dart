import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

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
    final scheme = theme.colorScheme;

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
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: SizedBox(
            width: double.infinity,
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
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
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
                    if (_juz.length == QuranSource.juzCount) {
                      _juz = {};
                    } else {
                      _juz = {
                        for (var j = 1; j <= QuranSource.juzCount; j++) j
                      };
                    }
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
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: TextField(
              onChanged: (v) => setState(() => _query = v.trim()),
              decoration: InputDecoration(
                hintText: t.searchSurah,
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: scheme.surface,
                isDense: true,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: scheme.outlineVariant)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: scheme.outlineVariant)),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 6),
          child: Row(
            children: [
              Text(t.versesSelected(_verseCount),
                  style: theme.textTheme.labelLarge
                      ?.copyWith(color: scheme.primary)),
            ],
          ),
        ),
        Expanded(
          child: _byJuz
              ? ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                  itemCount: QuranSource.juzCount,
                  itemBuilder: (_, i) {
                    final j = i + 1;
                    return _Row(
                      number: j,
                      title: t.juzName(j),
                      subtitle: t.juzStart(j),
                      selected: _juz.contains(j),
                      onTap: () => _toggleJuz(j),
                    );
                  },
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                  itemCount: surahs.length,
                  itemBuilder: (_, i) {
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
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: FilterChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        onSelected: (_) => onTap(),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
    final scheme = theme.colorScheme;
    final t = context.watch<AppState>().t;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(t.number(number),
                  style: theme.textTheme.labelMedium
                      ?.copyWith(color: scheme.onPrimaryContainer)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: theme.textTheme.bodyLarge
                          ?.copyWith(fontWeight: FontWeight.w600)),
                  Text(subtitle,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? scheme.primary : Colors.transparent,
                border: Border.all(
                    color: selected ? scheme.primary : scheme.outlineVariant,
                    width: 2),
              ),
              child: selected
                  ? Icon(Icons.check_rounded, size: 16, color: scheme.onPrimary)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
