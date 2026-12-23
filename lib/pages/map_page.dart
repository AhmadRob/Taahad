import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/quran_source.dart';
import '../models/verse_ref.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'home_page.dart';

/// Colour for a recall chance (null = never practised).
Color strengthColor(double? r, ColorScheme scheme) {
  if (r == null) return scheme.outlineVariant;
  if (r >= 0.9) return scheme.primary;
  if (r >= 0.8) return scheme.primary.withAlpha(140);
  if (r >= 0.7) return AppColors.fading;
  return AppColors.wrong;
}

/// The whole portion as Mushaf pages, coloured by memory strength today.
class MapPage extends StatelessWidget {
  const MapPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final retention = state.retention;
    final byPage = state.portionByPage;

    // Group pages by juz (juz of the page's first verse in the portion).
    final byJuz = <int, List<int>>{};
    byPage.forEach((page, verses) {
      final j = QuranSource.juzOf(verses.first.surah, verses.first.ayah);
      byJuz.putIfAbsent(j, () => []).add(page);
    });

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        Text(t.memoryMap,
            style: theme.textTheme.headlineMedium
                ?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(t.memoryMapHint,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: scheme.onSurfaceVariant, height: 1.5)),
        const SizedBox(height: 16),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Text(t.retentionLabel,
                        style: theme.textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w600)),
                  ),
                  Text(retention == null ? '—' : t.percent(retention),
                      style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: strengthColor(retention, scheme))),
                ],
              ),
              const SizedBox(height: 10),
              SlimBar(
                  value: retention ?? 0,
                  color: strengthColor(retention, scheme)),
              const SizedBox(height: 10),
              Text(t.retentionHint,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: scheme.onSurfaceVariant)),
              const SizedBox(height: 14),
              Wrap(
                spacing: 14,
                runSpacing: 8,
                children: [
                  _Legend(color: strengthColor(0.95, scheme), label: t.legendStrong),
                  _Legend(color: strengthColor(0.75, scheme), label: t.legendFading),
                  _Legend(color: strengthColor(0.5, scheme), label: t.legendWeak),
                  _Legend(color: strengthColor(null, scheme), label: t.legendNew),
                ],
              ),
            ],
          ),
        ),
        for (final e in byJuz.entries) ...[
          _JuzHeader(juz: e.key, pages: e.value, byPage: byPage),
          Wrap(
            spacing: 8,
            runSpacing: 8,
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
    final theme = Theme.of(context);
    final verses = [for (final p in pages) ...byPage[p]!];
    final r = state.retentionOf(verses);
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 22, bottom: 10, start: 2),
      child: Row(
        children: [
          Expanded(
            child: Text('${t.juzName(juz)} · ${t.pagesCount(pages.length)}',
                style: theme.textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700)),
          ),
          if (r != null)
            Text(t.percent(r),
                style: theme.textTheme.labelLarge?.copyWith(
                    color: strengthColor(r, theme.colorScheme),
                    fontWeight: FontWeight.w700)),
          const SizedBox(width: 4),
          IconButton(
            tooltip: t.reviseJuz,
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.play_circle_outline_rounded,
                color: theme.colorScheme.primary),
            onPressed: () => HomePage.startSession(context, only: verses),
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
    final scheme = Theme.of(context).colorScheme;
    final r = state.retentionOf(verses);
    final color = strengthColor(r, scheme);
    final onColor = r == null ? scheme.onSurfaceVariant : Colors.white;
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _showPage(context, page, verses),
        child: SizedBox(
          width: 44,
          height: 54,
          child: Center(
            child: Text(state.t.number(page),
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: onColor, fontWeight: FontWeight.w600)),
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
      final theme = Theme.of(ctx);
      final scheme = theme.colorScheme;
      final r = state.retentionOf(verses);
      final surahs = {for (final v in verses) v.surah}.toList();
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.92,
        builder: (ctx, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.pageLabel(page),
                          style: theme.textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700)),
                      Text(surahs.map(t.surahName).join(' · '),
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(color: scheme.onSurfaceVariant)),
                    ],
                  ),
                ),
                Text(r == null ? t.legendNew : t.percent(r),
                    style: theme.textTheme.titleLarge?.copyWith(
                        color: strengthColor(r, scheme),
                        fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                HomePage.startSession(context, only: verses);
              },
              child: Text(t.revisePage),
            ),
            const SizedBox(height: 14),
            for (final v in verses)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: strengthColor(state.recallOf(v), scheme),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        QuranSource.verse(v.surah, v.ayah) +
                            QuranSource.verseEndSymbol(v.ayah),
                        textDirection: TextDirection.rtl,
                        style: AppTheme.quran(ctx,
                            size: 19, scale: state.settings.quranFontScale),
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
          width: 12,
          height: 12,
          decoration: BoxDecoration(
              color: color, borderRadius: BorderRadius.circular(4)),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
