import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/mushaf_data.dart';
import '../data/hizb.dart';
import '../data/qpc_data.dart';
import '../widgets/aura.dart';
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
              color: p.surface.withValues(alpha: 0.7),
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
            const SizedBox(height: Gap.m),
            const _KhatmaCard(),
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

/// "Continue reading": the surah's name in Mushaf calligraphy on a soft
/// glow of the theme's colours, with where you are and how far.
class _ContinueCard extends StatelessWidget {
  const _ContinueCard({required this.page});
  final int page;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final first = QuranSource.versesOnPage(page).first;
    final surah = first[0];
    final juz = QuranSource.juzOf(first[0], first[1]);
    final glow = auraColors(state.settings.style, dark);
    final radius = BorderRadius.circular(28);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: radius,
        onTap: () => MushafPage.open(context, page),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: radius,
            color: p.accent,
            gradient: RadialGradient(
              center: const Alignment(0.9, -1.0),
              radius: 1.4,
              colors: [
                Color.alphaBlend(glow[0].withValues(alpha: 0.75), p.accent),
                p.accent,
                Color.alphaBlend(Colors.black.withValues(alpha: 0.18), p.accent),
              ],
              stops: const [0, 0.55, 1],
            ),
            boxShadow: [
              BoxShadow(
                color: p.accent.withValues(alpha: dark ? 0.25 : 0.35),
                blurRadius: 32,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.l, Gap.xl, Gap.l),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                          state.lastPage == 0 ? t.readFromStart : t.continueReading,
                          style: theme.textTheme.labelLarge
                              ?.copyWith(color: p.onAccent.withValues(alpha: 0.85))),
                    ),
                    Icon(Icons.arrow_back_rounded,
                        textDirection: TextDirection.ltr,
                        color: p.onAccent.withValues(alpha: 0.85)),
                  ],
                ),
                const SizedBox(height: Gap.s),
                Center(
                  child: Text(
                    QpcData.surahNameGlyph(surah),
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                        fontFamily: 'QpcSurahNames',
                        fontSize: 64,
                        height: 1.15,
                        color: p.onAccent),
                  ),
                ),
                const SizedBox(height: Gap.s),
                Row(
                  children: [
                    Text(t.juzAndPage(juz, page),
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: p.onAccent.withValues(alpha: 0.85))),
                    const Spacer(),
                    Text(t.percent(page / 604),
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: p.onAccent.withValues(alpha: 0.85))),
                  ],
                ),
                const SizedBox(height: Gap.s),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: page / 604,
                    minHeight: 3,
                    backgroundColor: p.onAccent.withValues(alpha: 0.18),
                    color: p.onAccent,
                  ),
                ),
              ],
            ),
          ),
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
      TabController(length: 4, vsync: this, initialIndex: widget.initialTab);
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
              Tab(text: t.hizbTab),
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
              // Hizb: 60 hizbs, each with its four quarters.
              list([
                for (var h = 1; h <= 60; h++)
                  _HizbRow(hizb: h, onOpen: widget.onOpen),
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


/// Khatma plan: finish the Mushaf in N days, with today's portion.
class _KhatmaCard extends StatelessWidget {
  const _KhatmaCard();

  Future<void> _start(BuildContext context) async {
    final state = context.read<AppState>();
    final t = state.t;
    final days = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.l),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(t.khatmaTitle, style: Theme.of(ctx).textTheme.titleMedium),
              Text(t.khatmaHint, style: Theme.of(ctx).textTheme.bodySmall),
              const SizedBox(height: Gap.m),
              for (final d in const [7, 15, 30, 60])
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(t.khatmaIn(d)),
                  subtitle: Text(t.pagesADay((604 / d).ceil())),
                  onTap: () => Navigator.pop(ctx, d),
                ),
            ],
          ),
        ),
      ),
    );
    if (days != null) await state.startKhatma(days);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    if (!state.khatmaActive) {
      return Panel(
        onTap: () => _start(context),
        padding: const EdgeInsets.all(Gap.l),
        child: Row(
          children: [
            Icon(Icons.flag_outlined, color: p.accent),
            const SizedBox(width: Gap.l),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.khatmaStart, style: theme.textTheme.titleMedium),
                  Text(t.khatmaHint, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: p.muted),
          ],
        ),
      );
    }
    final read = state.khatmaRead.length;
    final target = state.khatmaTargetToday;
    final ahead = read - target;
    final done = read >= 604;
    return Panel(
      onTap: () => MushafPage.open(context, state.khatmaNextPage),
      padding: const EdgeInsets.all(Gap.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                    done ? t.khatmaDone : t.khatmaDayOf(state.khatmaDay, state.khatmaDays),
                    style: theme.textTheme.titleMedium),
              ),
              PopupMenuButton<int>(
                icon: Icon(Icons.more_horiz_rounded, color: p.muted),
                onSelected: (_) => state.stopKhatma(),
                itemBuilder: (_) => [
                  PopupMenuItem(value: 0, child: Text(t.khatmaStop)),
                ],
              ),
            ],
          ),
          Text(
              done
                  ? t.khatmaDoneHint
                  : ahead >= 0
                      ? t.khatmaOnTrack(read)
                      : t.khatmaBehind(read, -ahead),
              style: theme.textTheme.bodySmall),
          const SizedBox(height: Gap.m),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: Stack(
              children: [
                LinearProgressIndicator(
                  value: target / 604,
                  minHeight: 6,
                  backgroundColor: p.line,
                  color: p.accent.withValues(alpha: 0.25),
                ),
                LinearProgressIndicator(
                  value: read / 604,
                  minHeight: 6,
                  backgroundColor: Colors.transparent,
                  color: p.accent,
                ),
              ],
            ),
          ),
          const SizedBox(height: Gap.s),
          if (!done)
            Text(t.khatmaContinue(state.khatmaNextPage),
                style: theme.textTheme.labelLarge?.copyWith(color: p.accent)),
        ],
      ),
    );
  }
}


/// A hizb: tap to open it, or open its quarters (ربع، نصف، ثلاثة أرباع),
/// each shown with the words it starts with.
class _HizbRow extends StatefulWidget {
  const _HizbRow({required this.hizb, required this.onOpen});
  final int hizb;
  final void Function(int page, VerseRef? verse) onOpen;
  @override
  State<_HizbRow> createState() => _HizbRowState();
}

class _HizbRowState extends State<_HizbRow> {
  bool _open = false;

  static String _opening(VerseRef v) {
    final w = QuranSource.verse(v.surah, v.ayah).split(' ');
    return w.take(4).join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final h = widget.hizb;
    final start = hizbStart(h);
    final page = QuranSource.page(start.surah, start.ayah);

    Widget quarter(int k) {
      final v = quarterStart((h - 1) * 4 + k);
      final pg = QuranSource.page(v.surah, v.ayah);
      return InkWell(
        borderRadius: BorderRadius.circular(Gap.radiusSmall),
        onTap: () => widget.onOpen(pg, v),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(46, Gap.s, 4, Gap.s),
          child: Row(
            children: [
              _QuarterMark(k: k, color: p.accent),
              const SizedBox(width: Gap.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(_opening(v),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.start,
                        style: AppTheme.quran(context, size: 18)),
                    Text('${t.quarterName(k)} · ${t.verseRef(v)}',
                        style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              Text(t.pageShort(pg), style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(Gap.radiusSmall),
          onTap: () => widget.onOpen(page, start),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Gap.m, horizontal: 4),
            child: Row(
              children: [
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
                        child: Text(t.number(h),
                            style: theme.textTheme.labelMedium
                                ?.copyWith(color: p.accent)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: Gap.l),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(t.hizbName(h), style: theme.textTheme.titleMedium),
                      Text(_opening(start),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textDirection: TextDirection.rtl,
                          textAlign: TextAlign.start,
                          style: AppTheme.quran(context, size: 17, color: p.muted)),
                    ],
                  ),
                ),
                Text(t.pageShort(page), style: theme.textTheme.bodySmall),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: t.quartersTitle,
                  onPressed: () => setState(() => _open = !_open),
                  icon: AnimatedRotation(
                    turns: _open ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(Icons.expand_more_rounded, color: p.muted),
                  ),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          child: _open
              ? Column(children: [for (var k = 2; k <= 4; k++) quarter(k)])
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

/// A small circle filled by quarters: ¼, ½, ¾.
class _QuarterMark extends StatelessWidget {
  const _QuarterMark({required this.k, required this.color});
  final int k; // 2 = quarter, 3 = half, 4 = three quarters
  final Color color;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(
          value: (k - 1) / 4,
          strokeWidth: 3,
          color: color,
          backgroundColor: color.withValues(alpha: 0.18),
        ),
      );
}
