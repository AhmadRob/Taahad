import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/quran_source.dart';
import '../models/verse_ref.dart';
import '../services/similar_verses.dart';
import '../state/app_state.dart';
import '../widgets/brand.dart';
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
    final p = Palette.of(context);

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
                  const BrandLoader(),
                  const SizedBox(height: Gap.l),
                  Text(t.findingSimilar, style: theme.textTheme.bodySmall),
                ],
              ),
            );
          }
          final pairs = state.similarInPortion();
          final inPortion = state.portionVerses.toSet();
          return ListView(
            padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xxl),
            children: [
              Text(t.similarHint,
                  style: theme.textTheme.bodyMedium?.copyWith(color: p.muted)),
              const SizedBox(height: Gap.l),
              Panel(
                child: Row(
                  children: [
                    Expanded(
                      child: Text(t.similarCount(pairs.length),
                          style: theme.textTheme.titleMedium),
                    ),
                    if (pairs.isNotEmpty)
                      FilledButton(
                        style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 44),
                            padding:
                                const EdgeInsets.symmetric(horizontal: Gap.l)),
                        onPressed: () {
                          final qs = state.buildSimilarSession(pairs);
                          if (qs.isEmpty) return;
                          Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => QuizPage(questions: qs)));
                        },
                        child: Text(t.drillSimilar),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: Gap.m),
              for (final pair in pairs.take(80))
                Padding(
                  padding: const EdgeInsets.only(bottom: Gap.s),
                  child: Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _VerseDiff(
                            verse: pair.a,
                            other: pair.b,
                            inPortion: inPortion.contains(pair.a)),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: Gap.m),
                          child: Divider(height: 1, color: p.line),
                        ),
                        _VerseDiff(
                            verse: pair.b,
                            other: pair.a,
                            inPortion: inPortion.contains(pair.b)),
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
    final p = Palette.of(context);
    final (orig, norm) =
        SimilarVerses.words(QuranSource.verse(verse.surah, verse.ayah));
    final (_, otherNorm) =
        SimilarVerses.words(QuranSource.verse(other.surah, other.ayah));
    final diff = SimilarVerses.differences(norm, otherNorm);
    final base =
        AppTheme.quran(context, size: 20, scale: state.settings.quranFontScale);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
                child: Text(t.verseRef(verse), style: theme.textTheme.labelMedium)),
            Tag(inPortion ? t.inYourPortion : t.outsidePortion, strong: inPortion),
          ],
        ),
        const SizedBox(height: Gap.xs),
        Text.rich(
          TextSpan(children: [
            for (var i = 0; i < orig.length; i++)
              TextSpan(
                text: '${orig[i]} ',
                style: diff[i] ? base.copyWith(color: p.accent) : base,
              ),
          ]),
          textDirection: TextDirection.rtl,
        ),
      ],
    );
  }
}
