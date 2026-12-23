import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/quran_source.dart';
import '../models/verse_ref.dart';
import '../services/similar_verses.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'quiz_page.dart';

/// Look-alike verses (mutashabihat) that touch the user's portion.
class SimilarPage extends StatefulWidget {
  const SimilarPage({super.key});

  @override
  State<SimilarPage> createState() => _SimilarPageState();
}

class _SimilarPageState extends State<SimilarPage> {
  late final Future<void> _load = SimilarVerses.load();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(t.similarTitle)),
      body: FutureBuilder<void>(
        future: _load,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(t.findingSimilar,
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(color: scheme.onSurfaceVariant)),
                ],
              ),
            );
          }
          final pairs = state.similarInPortion();
          final inPortion = state.portionVerses.toSet();
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            children: [
              Text(t.similarHint,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: scheme.onSurfaceVariant, height: 1.5)),
              const SizedBox(height: 6),
              Text(t.similarCount(pairs.length),
                  style: theme.textTheme.titleSmall?.copyWith(
                      color: scheme.primary, fontWeight: FontWeight.w700)),
              const SizedBox(height: 14),
              if (pairs.isNotEmpty)
                FilledButton.icon(
                  icon: const Icon(Icons.compare_arrows_rounded),
                  label: Text(t.drillSimilar),
                  onPressed: () {
                    final qs = state.buildSimilarSession(pairs);
                    if (qs.isEmpty) return;
                    Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => QuizPage(questions: qs)));
                  },
                ),
              const SizedBox(height: 8),
              for (final p in pairs.take(80))
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Panel(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _VerseDiff(
                            verse: p.a,
                            other: p.b,
                            inPortion: inPortion.contains(p.a)),
                        Divider(height: 22, color: scheme.outlineVariant),
                        _VerseDiff(
                            verse: p.b,
                            other: p.a,
                            inPortion: inPortion.contains(p.b)),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// One verse with the words that differ from [other] highlighted.
class _VerseDiff extends StatelessWidget {
  const _VerseDiff(
      {required this.verse, required this.other, required this.inPortion});
  final VerseRef verse;
  final VerseRef other;
  final bool inPortion;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (orig, norm) =
        SimilarVerses.words(QuranSource.verse(verse.surah, verse.ayah));
    final (_, otherNorm) =
        SimilarVerses.words(QuranSource.verse(other.surah, other.ayah));
    final diff = SimilarVerses.differences(norm, otherNorm);
    final base = AppTheme.quran(context, size: 19, scale: state.settings.quranFontScale);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(t.verseRef(verse),
                  style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: inPortion
                    ? scheme.primaryContainer
                    : scheme.outlineVariant.withAlpha(120),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(inPortion ? t.inYourPortion : t.outsidePortion,
                  style: theme.textTheme.labelSmall?.copyWith(
                      color: inPortion
                          ? scheme.onPrimaryContainer
                          : scheme.onSurfaceVariant)),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text.rich(
          TextSpan(children: [
            for (var i = 0; i < orig.length; i++)
              TextSpan(
                text: '${orig[i]} ',
                style: diff[i]
                    ? base.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w700,
                        backgroundColor: scheme.primaryContainer)
                    : base,
              ),
          ]),
          textDirection: TextDirection.rtl,
        ),
      ],
    );
  }
}
