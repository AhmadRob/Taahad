import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/mushaf_data.dart';
import '../data/quran_source.dart';
import '../models/verse_ref.dart';
import '../state/app_state.dart';
import 'mushaf_page.dart';
import '../widgets/aura.dart';
import '../widgets/brand.dart';

/// Search helpers: Arabic text is compared without harakat, with the
/// alef, ya and ta marbuta forms made the same.
class QuranSearch {
  QuranSearch._();

  static final _marks = RegExp('[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]');

  static final _alefs = RegExp('[أإآٱ]');
  static final _spaces = RegExp(r'\s+');

  static String normalize(String s) => s
      .replaceAll(_marks, '')
      .replaceAll(_alefs, 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي')
      .replaceAll(_spaces, ' ')
      .trim();

  static List<String>? _plainNorm;
  static bool get ready => _plainNorm != null;

  static List<String> _normalizeAll(List<String> l) =>
      [for (final s in l) normalize(s)];

  /// Prepares the text aside, so the first letter typed does not wait for it.
  static Future<void> warm() async =>
      _plainNorm ??= await compute(_normalizeAll, QuranSource.allPlain);

  /// Surah names in Arabic without marks, ready to compare.
  static final names = [
    for (var s = 1; s <= 114; s++) normalize(QuranSource.surahNameArabic(s))
  ];

  /// Verses whose text contains every word of [query], in Mushaf order.
  static List<VerseRef> verses(String query, {int limit = 100}) {
    final q = normalize(query);
    if (q.length < 2) return const [];
    _plainNorm ??= _normalizeAll(QuranSource.allPlain);
    final parts = q.split(' ');
    final out = <VerseRef>[];
    var i = 0;
    for (var s = 1; s <= 114; s++) {
      for (var a = 1; a <= QuranSource.verseCount(s); a++, i++) {
        final text = _plainNorm![i];
        if (parts.every(text.contains)) {
          out.add(VerseRef(s, a));
          if (out.length >= limit) return out;
        }
      }
    }
    return out;
  }

  static List<int> surahs(String query) {
    final q = normalize(query);
    if (q.isEmpty) return const [];
    return [
      for (var s = 1; s <= 114; s++)
        if (names[s - 1].contains(q) ||
            QuranSource.surahNameLatin(s).toLowerCase().contains(query.toLowerCase().trim()))
          s
    ];
  }
}

/// Full-screen search. With [pick], returns (page, verse) to the reader
/// instead of opening a new one.
class QuranSearchPage extends StatefulWidget {
  const QuranSearchPage({super.key, this.pick = false});
  final bool pick;

  @override
  State<QuranSearchPage> createState() => _QuranSearchPageState();
}

class _QuranSearchPageState extends State<QuranSearchPage> {
  String _q = '';

  @override
  void initState() {
    super.initState();
    QuranSearch.warm().then((_) {
      if (mounted) setState(() {});
    });
  }

  void _open(int page, VerseRef? v) {
    if (widget.pick) {
      Navigator.of(context).pop((page, v));
    } else {
      Navigator.of(context).pushReplacement(MaterialPageRoute(
          builder: (_) => MushafPage(startPage: page, highlight: v)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final pageNo = int.tryParse(_q.trim());
    final surahs = pageNo == null ? QuranSearch.surahs(_q) : const <int>[];
    // The text is being prepared aside: typing never waits for it.
    final verses = pageNo == null && QuranSearch.ready
        ? QuranSearch.verses(_q)
        : const <VerseRef>[];
    final query = QuranSearch.normalize(_q);

    return Aura(
      strength: 0.5,
      child: Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                  Gap.xs, Gap.s, Gap.page, Gap.s),
              child: Row(
                children: [
                  IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back_rounded)),
                  Expanded(
                    child: TextField(
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      onChanged: (v) => setState(() => _q = v),
                      decoration: InputDecoration(
                        hintText: t.searchQuran,
                        prefixIcon: const Icon(Icons.search_rounded),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _q.trim().isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(Gap.xl),
                      child: Text(t.searchHint,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(color: p.muted)),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(
                          Gap.page, Gap.s, Gap.page, Gap.xxl),
                      children: [
                        if (pageNo != null && pageNo >= 1 && pageNo <= 604)
                          _ResultTile(
                            icon: Icons.find_in_page_outlined,
                            title: t.goToPage(pageNo),
                            subtitle: t.surahName(
                                QuranSource.versesOnPage(pageNo).first[0]),
                            onTap: () => _open(pageNo, null),
                          ),
                        if (pageNo != null && pageNo >= 1 && pageNo <= 114)
                          _ResultTile(
                            icon: Icons.menu_book_outlined,
                            title: t.surahName(pageNo),
                            subtitle: t.pageShort(MushafData.surahStartPage(pageNo)),
                            onTap: () =>
                                _open(MushafData.surahStartPage(pageNo), null),
                          ),
                        if (surahs.isNotEmpty) ...[
                          SizedBox(
                            height: 44,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: surahs.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: Gap.s),
                              itemBuilder: (_, i) => ActionChip(
                                label: Text(t.surahName(surahs[i])),
                                avatar: Icon(Icons.menu_book_outlined,
                                    size: 18, color: p.accent),
                                onPressed: () => _open(
                                    MushafData.surahStartPage(surahs[i]), null),
                              ),
                            ),
                          ),
                          const SizedBox(height: Gap.m),
                        ],
                        if (pageNo == null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: Gap.s),
                            child: QuranSearch.ready
                                ? Text(t.resultsCount(verses.length),
                                    style: theme.textTheme.labelMedium)
                                : const Padding(
                                    padding: EdgeInsets.all(Gap.xl),
                                    child: Center(child: BrandLoader()),
                                  ),
                          ),
                        for (final v in verses)
                          _VerseResult(
                              verse: v,
                              query: query,
                              onTap: () =>
                                  _open(QuranSource.page(v.surah, v.ayah), v)),
                        if (verses.length >= 100)
                          Padding(
                            padding: const EdgeInsets.all(Gap.l),
                            child: Text(t.moreResults,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodySmall),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    ),
    );
  }
}

class _ResultTile extends StatelessWidget {
  const _ResultTile(
      {required this.icon,
      required this.title,
      required this.subtitle,
      required this.onTap});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: p.accent),
      title: Text(title),
      subtitle: Text(subtitle),
      onTap: onTap,
    );
  }
}

class _VerseResult extends StatelessWidget {
  const _VerseResult(
      {required this.verse, required this.query, required this.onTap});
  final VerseRef verse;
  final String query;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    final theme = Theme.of(context);
    final p = Palette.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Gap.radiusSmall),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: Gap.m, horizontal: 4),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: p.line)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              QuranSource.verse(verse.surah, verse.ayah) +
                  QuranSource.verseEndSymbol(verse.ayah),
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.start,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.quran(context, size: 20),
            ),
            const SizedBox(height: 2),
            Text(t.verseRef(verse), style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
