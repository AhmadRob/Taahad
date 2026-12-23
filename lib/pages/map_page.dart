import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/quran_source.dart';
import '../models/verse_ref.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'home_page.dart';
import 'portion_page.dart';
import 'progress_page.dart';

/// Four levels, one hue for good memory and red only when it needs work.
/// null = never practised.
Color strengthColor(double? r, Palette p) {
  if (r == null) return p.sunken;
  if (r >= 0.9) return p.accent;
  if (r >= 0.8) return Color.alphaBlend(p.accent.withAlpha(110), p.surface);
  return p.bad;
}

Color _onStrength(double? r, Palette p) {
  if (r == null) return p.muted;
  if (r >= 0.9) return p.onAccent;
  if (r >= 0.8) return p.ink;
  return Colors.white;
}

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
        if ((state.retentionOf(byPage[pg]!) ?? 1) < 0.8) pg
    ]..sort((a, b) => (state.retentionOf(byPage[a]!) ?? 1)
        .compareTo(state.retentionOf(byPage[b]!) ?? 1));

    return ListView(
      padding: const EdgeInsets.fromLTRB(
          Gap.page, 0, Gap.page, Gap.navClearance),
      children: [
        PageHeader(title: t.navHifz),
        StatStrip(items: [
          (retention == null ? '—' : t.percent(retention), t.retentionStat),
          (t.number(state.masteredCount), t.masteredStat),
          (t.number(state.streak), t.streakStat),
        ]),
        const SizedBox(height: Gap.xl),
        Text(t.scaleIntro,
            style: theme.textTheme.bodyMedium?.copyWith(color: p.muted)),
        const SizedBox(height: Gap.m),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 2.4,
          mainAxisSpacing: Gap.s,
          crossAxisSpacing: Gap.m,
          children: [
            _Legend(color: strengthColor(0.95, p), label: t.legendStrong, hint: t.legendStrongHint),
            _Legend(color: strengthColor(0.85, p), label: t.legendSteady, hint: t.legendSteadyHint),
            _Legend(color: strengthColor(0.5, p), label: t.legendWeak, hint: t.legendWeakHint),
            _Legend(color: strengthColor(null, p), label: t.legendNew, hint: t.legendNewHint),
          ],
        ),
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
          Padding(
            padding: const EdgeInsets.only(top: Gap.l, bottom: Gap.s),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                      '${t.juzName(juz)} · ${t.pagesCount(pages.length)}',
                      style: theme.textTheme.titleMedium),
                ),
                TextButton.icon(
                  onPressed: () => HomePage.startSession(context,
                      only: [for (final pg in pages) ...byPage[pg]!]),
                  icon: const Icon(Icons.play_arrow_rounded, size: 20),
                  label: Text(t.reviseJuz),
                  style: TextButton.styleFrom(foregroundColor: p.accent),
                ),
              ],
            ),
          ),
          LayoutBuilder(builder: (context, c) {
            const cols = 7, gap = Gap.s;
            final w = (c.maxWidth - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final page in pages)
                  _PageTile(page: page, verses: byPage[page]!, width: w),
              ],
            );
          }),
          SectionLabel(t.pagesToRevise),
          if (weakPages.isEmpty)
            Text(t.noWeakPages, style: theme.textTheme.bodySmall)
          else
            ListGroup(children: [
              for (final pg in weakPages.take(5))
                ListRow(
                  title: t.pageAndSurah(pg,
                      byPage[pg]!.map((v) => v.surah).toSet().map(t.surahName).join(' · ')),
                  subtitle:
                      '${t.retentionShort} ${t.percent(state.retentionOf(byPage[pg]!) ?? 0)}',
                  trailing: Text(t.reviseIt,
                      style: theme.textTheme.labelLarge?.copyWith(color: p.accent)),
                  onTap: () => HomePage.startSession(context, only: byPage[pg]!),
                ),
            ]),
        ],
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

class _PageTile extends StatelessWidget {
  const _PageTile(
      {required this.page, required this.verses, required this.width});
  final int page;
  final List<VerseRef> verses;
  final double width;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final p = Palette.of(context);
    final r = state.retentionOf(verses);
    return Material(
      color: strengthColor(r, p),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _showPage(context, page, verses),
        child: SizedBox(
          width: width,
          height: 56,
          child: Center(
            child: Text(state.t.number(page),
                style: Theme.of(context)
                    .textTheme
                    .labelMedium
                    ?.copyWith(color: _onStrength(r, p))),
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label, required this.hint});
  final Color color;
  final String label;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Container(
            width: 12,
            height: 12,
            decoration:
                BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
          ),
        ),
        const SizedBox(width: Gap.s),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: theme.textTheme.labelLarge,
                  maxLines: 1),
              Text(hint,
                  style: theme.textTheme.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ],
    );
  }
}

void _showPage(BuildContext context, int page, List<VerseRef> verses) {
  final state = context.read<AppState>();
  final t = state.t;
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      final p = Palette.of(ctx);
      final theme = Theme.of(ctx);
      final r = state.retentionOf(verses);
      final surahs = {for (final v in verses) v.surah}.toList();
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.62,
        maxChildSize: 0.92,
        builder: (ctx, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xxl),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.pageLabel(page), style: theme.textTheme.titleLarge),
                      Text(surahs.map(t.surahName).join(' · '),
                          style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                Text(r == null ? t.legendNew : t.percent(r),
                    style: theme.textTheme.titleLarge),
              ],
            ),
            const SizedBox(height: Gap.l),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                HomePage.startSession(context, only: verses);
              },
              child: Text(t.revisePage),
            ),
            const SizedBox(height: Gap.l),
            for (final v in verses)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Gap.xs),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: state.recallOf(v) == null
                              ? p.line
                              : strengthColor(state.recallOf(v), p),
                        ),
                      ),
                    ),
                    const SizedBox(width: Gap.m),
                    Expanded(
                      child: Text(
                        QuranSource.verse(v.surah, v.ayah) +
                            QuranSource.verseEndSymbol(v.ayah),
                        textDirection: TextDirection.rtl,
                        style: AppTheme.quran(ctx,
                            size: 20, scale: state.settings.quranFontScale),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
    },
  );
}
