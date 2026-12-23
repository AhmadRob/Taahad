import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/quran_source.dart';
import '../models/verse_ref.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'home_page.dart';

/// Colour for a recall chance (null = never practised). One hue for good
/// memory; amber and red only when it needs attention.
Color strengthColor(double? r, Palette p) {
  if (r == null) return p.sunken;
  if (r >= 0.9) return p.accent;
  if (r >= 0.8) return Color.alphaBlend(p.accent.withAlpha(130), p.surface);
  if (r >= 0.7) return p.warn;
  return p.bad;
}

Color _onStrength(double? r, Palette p) {
  if (r == null) return p.muted;
  if (r >= 0.9) return p.onAccent;
  if (r >= 0.8) return p.ink;
  return Colors.white;
}

/// The whole portion as Mushaf pages, coloured by memory strength today.
class MapPage extends StatelessWidget {
  const MapPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final retention = state.retention;
    final byPage = state.portionByPage;

    final byJuz = <int, List<int>>{};
    byPage.forEach((page, verses) {
      final j = QuranSource.juzOf(verses.first.surah, verses.first.ayah);
      byJuz.putIfAbsent(j, () => []).add(page);
    });

    return ListView(
      padding: const EdgeInsets.fromLTRB(
          Gap.page, 0, Gap.page, Gap.navClearance),
      children: [
        PageHeader(title: t.memoryMap, subtitle: t.memoryMapHint),
        Panel(
          padding: const EdgeInsets.all(Gap.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.retentionLabel, style: theme.textTheme.labelMedium),
              const SizedBox(height: Gap.xs),
              Text(retention == null ? '—' : t.percent(retention),
                  style: theme.textTheme.headlineMedium
                      ?.copyWith(fontSize: 40, height: 1.1)),
              const SizedBox(height: Gap.m),
              SlimBar(value: retention ?? 0),
              const SizedBox(height: Gap.m),
              Text(t.retentionHint, style: theme.textTheme.bodySmall),
              const SizedBox(height: Gap.l),
              Wrap(
                spacing: Gap.l,
                runSpacing: Gap.s,
                children: [
                  _Legend(color: strengthColor(0.95, p), label: t.legendStrong),
                  _Legend(color: strengthColor(0.75, p), label: t.legendFading),
                  _Legend(color: strengthColor(0.5, p), label: t.legendWeak),
                  _Legend(color: strengthColor(null, p), label: t.legendNew),
                ],
              ),
            ],
          ),
        ),
        for (final e in byJuz.entries) ...[
          _JuzHeader(juz: e.key, pages: e.value, byPage: byPage),
          Wrap(
            spacing: Gap.s,
            runSpacing: Gap.s,
            children: [
              for (final page in e.value)
                _PageTile(page: page, verses: byPage[page]!),
            ],
          ),
        ],
      ],
    );
  }
}

class _JuzHeader extends StatelessWidget {
  const _JuzHeader(
      {required this.juz, required this.pages, required this.byPage});
  final int juz;
  final List<int> pages;
  final Map<int, List<VerseRef>> byPage;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final verses = [for (final pg in pages) ...byPage[pg]!];
    final r = state.retentionOf(verses);
    return Padding(
      padding: const EdgeInsets.only(top: Gap.xxl, bottom: Gap.m),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.juzName(juz), style: theme.textTheme.titleMedium),
                Text(
                    '${t.pagesCount(pages.length)}${r == null ? '' : ' · ${t.percent(r)}'}',
                    style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: () => HomePage.startSession(context, only: verses),
            icon: const Icon(Icons.play_arrow_rounded, size: 20),
            label: Text(t.revise),
            style: TextButton.styleFrom(foregroundColor: p.accent),
          ),
        ],
      ),
    );
  }
}

class _PageTile extends StatelessWidget {
  const _PageTile({required this.page, required this.verses});
  final int page;
  final List<VerseRef> verses;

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
          width: 44,
          height: 52,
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

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration:
              BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
        ),
        const SizedBox(width: Gap.xs + 2),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
