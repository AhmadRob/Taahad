import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/mushaf_data.dart';
import '../data/quran_source.dart';
import '../models/verse_ref.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'mushaf_page.dart';
import 'quran_search_page.dart';
import 'settings_page.dart';

/// The Mushaf tab: continue reading, search, and the index.
class MushafHomePage extends StatefulWidget {
  const MushafHomePage({super.key});

  @override
  State<MushafHomePage> createState() => _MushafHomePageState();
}

class _MushafHomePageState extends State<MushafHomePage> {
  @override
  void initState() {
    super.initState();
    MushafData.load(); // warm up so the reader opens at once
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);

    return NestedScrollView(
      headerSliverBuilder: (context, _) => [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, 0),
          sliver: SliverList.list(children: [
            PageHeader(title: t.mushafTitle, trailing: const SettingsButton()),
            // Search field (opens the search screen)
            Material(
              color: p.surface,
              borderRadius: BorderRadius.circular(Gap.radius),
              child: InkWell(
                borderRadius: BorderRadius.circular(Gap.radius),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const QuranSearchPage())),
                child: Container(
                  height: 52,
                  padding: const EdgeInsets.symmetric(horizontal: Gap.l),
                  decoration: BoxDecoration(
                    border: Border.all(color: p.line),
                    borderRadius: BorderRadius.circular(Gap.radius),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.search_rounded, color: p.muted),
                      const SizedBox(width: Gap.m),
                      Expanded(
                        child: Text(t.searchQuran,
                            style: theme.textTheme.bodyMedium
                                ?.copyWith(color: p.muted)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: Gap.m),
            _ContinueCard(page: state.readerPage),
            const SizedBox(height: Gap.l),
          ]),
        ),
      ],
      body: MushafIndex(
        bottomPadding: Gap.navClearance,
        onOpen: (page, v) => MushafPage.open(context, page, highlight: v),
      ),
    );
  }
}

/// "Continue reading", drawn with the page's own opening words.
class _ContinueCard extends StatelessWidget {
  const _ContinueCard({required this.page});
  final int page;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final first = QuranSource.versesOnPage(page).first;
    final v = VerseRef(first[0], first[1]);
    final juz = QuranSource.juzOf(v.surah, v.ayah);
    return Material(
      color: p.accent,
      borderRadius: BorderRadius.circular(Gap.radius + 4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => MushafPage.open(context, page),
        child: Stack(
          children: [
            // The verse itself, large and faint, as the card's texture.
            Positioned(
              left: -20,
              right: -20,
              top: 6,
              child: Text(
                '${QuranSource.verse(v.surah, v.ayah)} ${QuranSource.verse(v.surah, (v.ayah % QuranSource.verseCount(v.surah)) + 1)}',
                textDirection: TextDirection.rtl,
                maxLines: 3,
                overflow: TextOverflow.clip,
                style: AppTheme.quran(context,
                        size: 30, color: p.onAccent.withAlpha(38))
                    .copyWith(height: 1.7),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.xl, Gap.xl, Gap.l),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(state.lastPage == 0 ? t.readFromStart : t.continueReading,
                      style: theme.textTheme.labelMedium
                          ?.copyWith(color: p.onAccent.withAlpha(210))),
                  const SizedBox(height: Gap.xs),
                  Text('سُورَةُ ${MushafData.isLoaded ? MushafData.surahName(v.surah) : QuranSource.surahNameArabic(v.surah)}',
                      textDirection: TextDirection.rtl,
                      style: AppTheme.quran(context, size: 26, color: p.onAccent)
                          .copyWith(height: 1.5)),
                  const SizedBox(height: Gap.m),
                  Row(
                    children: [
                      Expanded(
                        child: Text(t.juzAndPage(juz, page),
                            style: theme.textTheme.bodySmall
                                ?.copyWith(color: p.onAccent.withAlpha(210))),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: Gap.l, vertical: Gap.s),
                        decoration: BoxDecoration(
                          color: p.onAccent,
                          borderRadius: BorderRadius.circular(40),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.menu_book_rounded,
                                size: 18, color: p.accent),
                            const SizedBox(width: Gap.xs),
                            Text(t.continueReading,
                                style: theme.textTheme.labelLarge
                                    ?.copyWith(color: p.accent)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Gap.s),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: page / 604,
                      minHeight: 4,
                      backgroundColor: p.onAccent.withAlpha(45),
                      color: p.onAccent,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Surahs, juz and bookmarks, as swipeable tabs. Used in the Mushaf tab
/// and as a sheet inside the reader.
class MushafIndex extends StatefulWidget {
  const MushafIndex({
    super.key,
    required this.onOpen,
    this.scrollController,
    this.initialTab = 0,
    this.bottomPadding = Gap.xl,
  });

  final void Function(int page, VerseRef? verse) onOpen;
  final ScrollController? scrollController;
  final int initialTab;
  final double bottomPadding;

  @override
  State<MushafIndex> createState() => _MushafIndexState();
}

class _MushafIndexState extends State<MushafIndex>
    with SingleTickerProviderStateMixin {
  late final _tabs =
      TabController(length: 3, vsync: this, initialIndex: widget.initialTab);
  String _filter = '';

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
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
    final inSheet = widget.scrollController != null;

    Widget list(List<Widget> rows) => ListView(
          controller: widget.scrollController,
          padding: EdgeInsets.fromLTRB(
              Gap.page, Gap.s, Gap.page, widget.bottomPadding),
          children: rows,
        );

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.page),
          child: TabBar(
            controller: _tabs,
            labelStyle: theme.textTheme.labelLarge,
            labelPadding: const EdgeInsets.symmetric(horizontal: 4),
            indicatorSize: TabBarIndicatorSize.label,
            dividerColor: p.line,
            tabs: [
              Tab(text: t.surahsTab),
              Tab(text: t.juzTab),
              Tab(text: t.bookmarksTab),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: [
              // Surahs
              list([
                if (inSheet)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Gap.s),
                    child: TextField(
                      onChanged: (v) => setState(() => _filter = v.trim()),
                      decoration: InputDecoration(
                        hintText: t.searchSurah,
                        prefixIcon: const Icon(Icons.search_rounded),
                      ),
                    ),
                  ),
                for (final s in surahs)
                  _IndexRow(
                    number: s,
                    title: t.surahName(s),
                    subtitle:
                        '${MushafData.isMakki(s) ? t.makki : t.madani} · ${t.verseCount(QuranSource.verseCount(s))}',
                    trailing: t.pageShort(MushafData.surahStartPage(s)),
                    onTap: () =>
                        widget.onOpen(MushafData.surahStartPage(s), null),
                  ),
              ]),
              // Juz
              list([
                for (var j = 1; j <= 30; j++)
                  _IndexRow(
                    number: j,
                    title: t.juzName(j),
                    subtitle: t.juzStart(j),
                    trailing: t.pageShort(MushafData.juzStartPage(j)),
                    onTap: () => widget.onOpen(MushafData.juzStartPage(j), null),
                  ),
              ]),
              // Bookmarks
              list([
                if (state.bookmarks.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(Gap.xl),
                    child: Text(t.noBookmarks,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(color: p.muted)),
                  ),
                for (final b in state.bookmarks)
                  Dismissible(
                    key: ValueKey('bm-${b.key}'),
                    direction: DismissDirection.horizontal,
                    onDismissed: (_) => state.toggleBookmark(b),
                    background: Container(
                      alignment: AlignmentDirectional.centerStart,
                      padding: const EdgeInsets.symmetric(horizontal: Gap.l),
                      color: p.bad.withAlpha(30),
                      child: Icon(Icons.delete_outline_rounded, color: p.bad),
                    ),
                    child: _BookmarkRow(
                      verse: b,
                      onTap: () => widget.onOpen(
                          QuranSource.page(b.surah, b.ayah), b),
                    ),
                  ),
              ]),
            ],
          ),
        ),
      ],
    );
  }
}

class _IndexRow extends StatelessWidget {
  const _IndexRow({
    required this.number,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
  });
  final int number;
  final String title;
  final String subtitle;
  final String trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(Gap.radiusSmall),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Gap.m, horizontal: 4),
        child: Row(
          children: [
            // Number in a small octagon-like tile, as in printed indexes.
            Transform.rotate(
              angle: 0.785,
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: p.accentSoft,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Transform.rotate(
                  angle: -0.785,
                  child: Center(
                    child: Text(t.number(number),
                        style: theme.textTheme.labelMedium
                            ?.copyWith(color: p.accent)),
                  ),
                ),
              ),
            ),
            const SizedBox(width: Gap.l),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleMedium),
                  Text(subtitle, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            Text(trailing, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _BookmarkRow extends StatelessWidget {
  const _BookmarkRow({required this.verse, required this.onTap});
  final VerseRef verse;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Gap.radiusSmall),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Gap.m, horizontal: 4),
        child: Row(
          children: [
            Icon(Icons.bookmark_rounded, color: p.accent),
            const SizedBox(width: Gap.l),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(QuranSource.verse(verse.surah, verse.ayah),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.start,
                      style: AppTheme.quran(context, size: 19)),
                  Text(t.verseRef(verse), style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
