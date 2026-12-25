import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/mushaf_data.dart';
import '../data/quran_source.dart';
import '../models/verse_ref.dart';
import '../state/app_state.dart';
import 'quran_search_page.dart';
import 'settings_page.dart';

/// "Go to", opened by tapping the surah name on a Mushaf page: surahs on
/// one side, that surah's verses on the other, and search at the top.
/// Pops with (page, verse).
class ReaderGoToPage extends StatefulWidget {
  const ReaderGoToPage(
      {super.key, required this.surah, this.exact = false});

  /// Returns the verse even when it is the first of its surah.
  final bool exact;
  final int surah;

  @override
  State<ReaderGoToPage> createState() => _ReaderGoToPageState();
}

class _ReaderGoToPageState extends State<ReaderGoToPage> {
  late int _surah = widget.surah;
  String _filter = '';
  late final _surahScroll =
      ScrollController(initialScrollOffset: (widget.surah - 1) * 56.0);

  @override
  void dispose() {
    _surahScroll.dispose();
    super.dispose();
  }

  void _go(VerseRef v) =>
      Navigator.pop(context, (QuranSource.page(v.surah, v.ayah), v.ayah == 1 && !widget.exact ? null : v));

  Future<void> _searchText() async {
    final r = await Navigator.of(context).push<(int, VerseRef?)>(
        MaterialPageRoute(builder: (_) => const QuranSearchPage(pick: true)));
    if (r != null && mounted) Navigator.pop(context, r);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final norm = QuranSearch.normalize(_filter);
    final surahs = [
      for (var s = 1; s <= 114; s++)
        if (norm.isEmpty ||
            QuranSearch.normalize(QuranSource.surahNameArabic(s)).contains(norm) ||
            QuranSource.surahNameLatin(s).toLowerCase().contains(_filter.toLowerCase()) ||
            '$s' == _filter)
          s
    ];
    final count = QuranSource.verseCount(_surah);

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        title: Text(t.goToTitle),
        actions: [
          Padding(padding: const EdgeInsetsDirectional.only(end: 5), child: IconButton(
            tooltip: t.settingsTitle,
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SettingsPage())),
          )),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.s),
            child: TextField(
              onChanged: (v) => setState(() => _filter = v.trim()),
              decoration: InputDecoration(
                hintText: t.searchSurah,
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: TextButton(
                  onPressed: _searchText,
                  child: Text(t.searchVerses),
                ),
              ),
            ),
          ),
          Expanded(
            child: Row(
              children: [
                // Surahs
                Expanded(
                  flex: 3,
                  child: ListView.builder(
                    controller: _filter.isEmpty ? _surahScroll : null,
                    itemExtent: 56,
                    itemCount: surahs.length,
                    itemBuilder: (ctx, i) {
                      final s = surahs[i];
                      final on = s == _surah;
                      return InkWell(
                        onTap: () => setState(() => _surah = s),
                        onDoubleTap: () => _go(VerseRef(s, 1)),
                        child: Container(
                          margin: const EdgeInsetsDirectional.only(start: Gap.m),
                          padding: const EdgeInsets.symmetric(horizontal: Gap.m),
                          decoration: BoxDecoration(
                            color: on ? p.accentSoft : null,
                            borderRadius: BorderRadius.circular(Gap.radiusSmall),
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 30,
                                child: Text(t.number(s),
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(color: on ? p.accent : p.muted)),
                              ),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(t.surahName(s),
                                        style: theme.textTheme.titleSmall?.copyWith(
                                            color: on ? p.accent : p.ink)),
                                    Text(
                                        '${MushafData.isMakki(s) ? t.makki : t.madani} · ${t.pageShort(MushafData.surahStartPage(s))}',
                                        style: theme.textTheme.bodySmall),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                VerticalDivider(width: 1, color: p.line),
                // Verses of the chosen surah
                Expanded(
                  flex: 2,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: Gap.s),
                        child: Text(t.versesOf(_surah),
                            style: theme.textTheme.labelMedium
                                ?.copyWith(color: p.muted)),
                      ),
                      Expanded(
                        child: GridView.builder(
                          key: ValueKey(_surah),
                          padding: const EdgeInsets.fromLTRB(
                              Gap.m, 0, Gap.m, Gap.xl),
                          gridDelegate:
                              const SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: 52,
                                  mainAxisSpacing: 6,
                                  crossAxisSpacing: 6),
                          itemCount: count,
                          itemBuilder: (ctx, i) => Material(
                            color: p.surface,
                            shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(Gap.radiusSmall),
                              side: BorderSide(color: p.line),
                            ),
                            child: InkWell(
                              borderRadius:
                                  BorderRadius.circular(Gap.radiusSmall),
                              onTap: () => _go(VerseRef(_surah, i + 1)),
                              child: Center(
                                child: Text(t.number(i + 1),
                                    style: theme.textTheme.labelLarge),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
