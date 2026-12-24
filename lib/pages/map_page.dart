import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/quran_source.dart';
import '../models/verse_ref.dart';
import '../state/app_state.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import 'how_it_works_page.dart';
import 'hifz_wall_page.dart';
import 'home_page.dart';
import 'mushaf_page.dart';
import 'portion_page.dart';
import 'progress_page.dart';
import 'settings_page.dart';

/// Four levels, one hue for good memory and red only when it needs work.
Color strengthColor(MemoryLevel l, Palette p) => switch (l) {
      MemoryLevel.fresh => p.linkOff,
      MemoryLevel.weak => p.weak,
      MemoryLevel.steady => p.steady,
      MemoryLevel.mastered => p.strong,
    };

/// Text on [strengthColor].
Color onStrength(MemoryLevel l, Palette p) => switch (l) {
      MemoryLevel.fresh => p.muted,
      MemoryLevel.weak => p.onWeak,
      MemoryLevel.steady => p.onSteady,
      MemoryLevel.mastered => p.onStrong,
    };

/// My hifz: what you know, page by page, one juz at a time.
class HifzPage extends StatefulWidget {
  const HifzPage({super.key});

  @override
  State<HifzPage> createState() => _HifzPageState();
}

class _HifzPageState extends State<HifzPage> {
  int? _juz;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final byPage = state.portionByPage;
    final retention = state.retention;

    final byJuz = <int, List<int>>{};
    byPage.forEach((page, verses) {
      final j = QuranSource.juzOf(verses.first.surah, verses.first.ayah);
      byJuz.putIfAbsent(j, () => []).add(page);
    });
    final juzList = byJuz.keys.toList()..sort((a, b) => b - a);
    final juz = (_juz != null && byJuz.containsKey(_juz)) ? _juz! : (juzList.isEmpty ? null : juzList.first);
    final pages = juz == null ? <int>[] : byJuz[juz]!;
    final weakPages = [
      for (final pg in pages)
        if (state.levelOfVerses(byPage[pg]!) == MemoryLevel.weak) pg
    ]..sort((a, b) => (state.retentionOf(byPage[a]!) ?? 1)
        .compareTo(state.retentionOf(byPage[b]!) ?? 1));

    return ListView(
      padding: const EdgeInsets.fromLTRB(
          Gap.page, 0, Gap.page, Gap.navClearance),
      children: [
        PageHeader(
            title: t.navHifz,
            subtitle: t.gridHint,
            trailing: const SettingsButton()),
        StatStrip(items: [
          (retention == null ? '—' : t.percent(retention), t.retentionStat),
          (t.number(state.masteredCount), t.masteredStat),
          (t.number(state.streak), t.streakStat),
        ]),
        const SizedBox(height: Gap.l),
        if (juzList.length > 1)
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: juzList.length,
              separatorBuilder: (_, __) => const SizedBox(width: Gap.s),
              itemBuilder: (context, i) {
                final j = juzList[i];
                final r = state.retentionOf(
                    [for (final pg in byJuz[j]!) ...byPage[pg]!]);
                final selected = j == juz;
                return ChoiceChip(
                  selected: selected,
                  showCheckmark: false,
                  label: Text(r == null
                      ? t.juzName(j)
                      : '${t.juzName(j)}  ${t.percent(r)}'),
                  onSelected: (_) => setState(() => _juz = j),
                );
              },
            ),
          ),
        if (juz != null) ...[
          const SizedBox(height: Gap.m),
          Panel(
            padding: const EdgeInsets.all(Gap.xl),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                        child: Text(t.juzName(juz),
                            style: theme.textTheme.titleLarge)),
                    Text(t.pagesCount(pages.length),
                        style: theme.textTheme.bodySmall),
                  ],
                ),
                const SizedBox(height: Gap.xl),
                _PageGrid(pages: pages, byPage: byPage),
                const SizedBox(height: Gap.xl),
        Wrap(
          spacing: Gap.l,
          runSpacing: Gap.s,
          alignment: WrapAlignment.center,
          children: [
            for (final (lvl, label) in [
              (MemoryLevel.mastered, t.legendStrong),
              (MemoryLevel.steady, t.legendSteady),
              (MemoryLevel.weak, t.legendWeak),
              (MemoryLevel.fresh, t.legendNew),
            ])
              Row(mainAxisSize: MainAxisSize.min, children: [
                DiamondDot(strengthColor(lvl, p)),
                const SizedBox(width: 6),
                Text(label, style: theme.textTheme.bodySmall),
              ]),
          ],
        ),
                const SizedBox(height: Gap.s),
                TextButton(
                  onPressed: () => HomePage.startSession(context,
                      only: [for (final pg in pages) ...byPage[pg]!]),
                  child: Text(t.reviseJuz),
                ),
              ],
            ),
          ),
          if (weakPages.isNotEmpty) ...[
            const SizedBox(height: Gap.m),
            _WeakCard(pages: weakPages.length, verses: [
              for (final pg in weakPages)
                for (final v in byPage[pg]!)
                  if (state.levelOf(v) == MemoryLevel.weak) v
            ]),
          ],
        ],
        SectionLabel(t.readingTitle,
            trailing: Text(t.readingToday(state.readingToday.pages.length),
                style: theme.textTheme.bodySmall)),
        StatStrip(items: [
          (t.compact(state.pagesReadTotal), t.pagesReadStat),
          (t.compact(state.lettersReadTotal * 10), t.hasanatStat),
          (t.compact((state.readingSecondsTotal / 60).round()), t.minutesStat),
        ]),
        SectionLabel(t.yourPortion),
        ListGroup(children: [
          ListRow(
            icon: Icons.bookmark_outline_rounded,
            title: t.portionSummary(state.portion),
            subtitle: t.verseCountLabel(state.portion.expand().length),
            trailing: Text(t.edit,
                style: theme.textTheme.labelLarge?.copyWith(color: p.accent)),
            onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PortionPage())),
          ),
          ListRow(
            icon: Icons.edit_note_rounded,
            title: t.memorizingNow,
            subtitle: state.settings.memorizing == 0
                ? t.memorizingHint
                : t.surahName(state.settings.memorizing),
            trailing: Text(
                state.settings.memorizing == 0 ? t.memorizingNone : t.edit,
                style: theme.textTheme.labelLarge?.copyWith(color: p.accent)),
            onTap: () => _pickMemorizing(context),
          ),
          ListRow(
            icon: Icons.apps_rounded,
            title: t.wallTitle,
            subtitle: t.wallHint,
            onTap: () => openHifzWall(context),
          ),
          ListRow(
            icon: Icons.info_outline_rounded,
            title: t.howTitle,
            subtitle: t.howShort,
            onTap: () => HowItWorksPage.open(context),
          ),
          ListRow(
            icon: Icons.insights_rounded,
            title: t.moreStats,
            onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ProgressPage())),
          ),
        ]),
      ],
    );
  }
}

void _pickMemorizing(BuildContext context) {
  final state = context.read<AppState>();
  final t = state.t;
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.92,
      builder: (ctx, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xxl),
        children: [
          Text(t.memorizingNow, style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: Gap.xs),
          Text(t.memorizingHint, style: Theme.of(ctx).textTheme.bodySmall),
          const SizedBox(height: Gap.m),
          for (var s = 0; s <= 114; s++)
            RadioListTile<int>(
              value: s,
              groupValue: state.settings.memorizing,
              contentPadding: EdgeInsets.zero,
              title: Text(s == 0 ? t.memorizingNone : t.surahName(s)),
              onChanged: (v) {
                state.setMemorizing(v ?? 0);
                Navigator.pop(ctx);
              },
            ),
        ],
      ),
    ),
  );
}

/// The pages of a juz as diamonds, five and four to a row, so each row
/// settles into the one above.
class _PageGrid extends StatelessWidget {
  const _PageGrid({required this.pages, required this.byPage});
  final List<int> pages;
  final Map<int, List<VerseRef>> byPage;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final p = Palette.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return LayoutBuilder(builder: (context, c) {
      final width = c.maxWidth.clamp(0.0, 440.0).toDouble();
      final pitch = width / 5;
      final d = pitch * 0.88, rowH = pitch * 0.56;
      // Where each page goes: rows of 5, 4, 5, 4…
      final spots = <Offset>[];
      var row = 0, col = 0;
      for (var i = 0; i < pages.length; i++) {
        final short = row.isOdd;
        final x = pitch * (col + (short ? 1.0 : 0.5));
        spots.add(Offset(rtl ? width - x : x, d / 2 + row * rowH));
        if (++col == (short ? 4 : 5)) {
          col = 0;
          row++;
        }
      }
      final rows = col == 0 ? row : row + 1;
      return Center(
        child: SizedBox(
          width: width,
          height: d + (rows - 1) * rowH,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (var i = 0; i < pages.length; i++)
                Positioned(
                  left: spots[i].dx - d / 2,
                  top: spots[i].dy - d / 2,
                  width: d,
                  height: d,
                  child: _tile(context, state, p, pages[i], d),
                ),
            ],
          ),
        ),
      );
    });
  }

  Widget _tile(
      BuildContext context, AppState state, Palette p, int page, double d) {
    final level = state.levelOfVerses(byPage[page]!);
    return Semantics(
      button: true,
      label: state.t.pageLabel(page),
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => MushafPage(startPage: page))),
        child: CustomPaint(
          painter: DiamondPainter(strengthColor(level, p), extent: d),
          child: IgnorePointer(
            child: Center(
              child: Text(state.t.number(page),
                  textScaler: TextScaler.noScaling,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: onStrength(level, p))),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pages that need work, and one button to start with them.
class _WeakCard extends StatelessWidget {
  const _WeakCard({required this.pages, required this.verses});
  final int pages;
  final List<VerseRef> verses;

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final n = verses.length.clamp(1, 30).toInt();
    return Panel(
      color: p.deep,
      borderColor: p.deep,
      padding: const EdgeInsets.all(Gap.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.pagesWeakening(pages),
              style: theme.textTheme.titleLarge?.copyWith(color: p.onDeep)),
          const SizedBox(height: Gap.xs),
          Text(t.reviseThem((n / 2).ceil()),
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: p.onDeep.withAlpha(205))),
          const SizedBox(height: Gap.l),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: p.onDeep, foregroundColor: p.deep),
            onPressed: () => HomePage.startSession(context, only: verses),
            child: Text(t.startWithThem),
          ),
        ],
      ),
    );
  }
}
