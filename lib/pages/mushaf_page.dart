import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/quran_source.dart';
import '../models/verse_ref.dart';
import '../services/recitation.dart';
import '../state/app_state.dart';
import 'home_page.dart';
import 'map_page.dart';

/// The Mushaf, page by page. Verses you have practised carry the same soft
/// colours as the map, so reading shows what is solid and what needs work.
/// Tap a verse to listen or revise it.
class MushafPage extends StatefulWidget {
  const MushafPage({super.key, required this.startPage});
  final int startPage;

  static const pageCount = 604;

  @override
  State<MushafPage> createState() => _MushafPageState();
}

class _MushafPageState extends State<MushafPage> {
  late final _controller = PageController(initialPage: widget.startPage - 1);
  late int _page = widget.startPage;

  @override
  void dispose() {
    _controller.dispose();
    Recitation.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final first = QuranSource.versesOnPage(_page).first;
    final juz = QuranSource.juzOf(first[0], first[1]);
    final surahs = {for (final v in QuranSource.versesOnPage(_page)) v[0]};

    return Scaffold(
      backgroundColor: p.surface,
      body: SafeArea(
        child: Column(
          children: [
            // Top bar: back · surah and juz · colours on/off
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                  Gap.page - 8, Gap.s, Gap.page - 8, 0),
              child: Row(
                children: [
                  SizedBox(
                    width: 40,
                    height: 40,
                    child: InkResponse(
                      onTap: () => Navigator.of(context).pop(),
                      radius: 22,
                      child: Icon(Icons.arrow_back_rounded, color: p.ink),
                    ),
                  ),
                  const SizedBox(width: Gap.s),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(surahs.map(t.surahName).join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium),
                        Text(t.juzName(juz), style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: t.showColours,
                    onPressed: () => state.setMushafColours(!state.mushafColours),
                    icon: Icon(
                        state.mushafColours
                            ? Icons.palette_rounded
                            : Icons.palette_outlined,
                        color: state.mushafColours ? p.accent : p.muted),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: MushafPage.pageCount,
                onPageChanged: (i) {
                  setState(() => _page = i + 1);
                  state.setLastPage(i + 1);
                },
                itemBuilder: (context, i) => _PageText(page: i + 1),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.s, top: Gap.xs),
              child: Text(t.number(_page), style: theme.textTheme.labelMedium),
            ),
          ],
        ),
      ),
    );
  }
}

/// One Mushaf page as running text, with surah headers where a surah starts.
class _PageText extends StatefulWidget {
  const _PageText({required this.page});
  final int page;

  @override
  State<_PageText> createState() => _PageTextState();
}

class _PageTextState extends State<_PageText> {
  final _taps = <TapGestureRecognizer>[];

  @override
  void dispose() {
    for (final r in _taps) {
      r.dispose();
    }
    super.dispose();
  }

  /// Soft tint for a verse: same order as the map, lighter so the page
  /// still reads like a Mushaf.
  Color? _tint(MemoryLevel l, Palette p) => switch (l) {
        MemoryLevel.fresh => null,
        MemoryLevel.weak => p.bad.withAlpha(48),
        MemoryLevel.steady => p.accent.withAlpha(12),
        MemoryLevel.mastered => p.accent.withAlpha(22),
      };

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final p = Palette.of(context);
    final scale = state.settings.quranFontScale;
    final style = AppTheme.quran(context, size: 21, scale: scale)
        .copyWith(height: 2.1);
    for (final r in _taps) {
      r.dispose();
    }
    _taps.clear();

    final blocks = <Widget>[];
    var spans = <InlineSpan>[];
    void flush() {
      if (spans.isEmpty) return;
      blocks.add(SizedBox(
        width: double.infinity,
        child: Text.rich(
          TextSpan(children: spans),
          textAlign: TextAlign.justify,
          textDirection: TextDirection.rtl,
          style: style,
        ),
      ));
      spans = [];
    }

    for (final v in QuranSource.versesOnPage(widget.page)) {
      final s = v[0], a = v[1];
      if (a == 1) {
        flush();
        blocks.add(_SurahHeader(surah: s));
        if (s != 1 && s != 9) {
          blocks.add(Padding(
            padding: const EdgeInsets.only(bottom: Gap.xs),
            child: Text(QuranSource.verse(1, 1),
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: style),
          ));
        }
      }
      final ref = VerseRef(s, a);
      final tap = TapGestureRecognizer()
        ..onTap = () => _verseSheet(context, ref);
      _taps.add(tap);
      final tint = state.mushafColours ? _tint(state.levelOf(ref), p) : null;
      spans.add(TextSpan(
        text: '${QuranSource.verse(s, a)}${QuranSource.verseEndSymbol(a)} ',
        recognizer: tap,
        style: tint == null ? null : TextStyle(backgroundColor: tint),
      ));
    }
    flush();

    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.page, Gap.m, Gap.page, Gap.xl),
      children: blocks,
    );
  }
}

class _SurahHeader extends StatelessWidget {
  const _SurahHeader({required this.surah});
  final int surah;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final t = context.watch<AppState>().t;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: Gap.m),
      padding: const EdgeInsets.symmetric(vertical: Gap.s),
      decoration: BoxDecoration(
        color: p.accentSoft,
        borderRadius: BorderRadius.circular(Gap.radiusSmall),
      ),
      alignment: Alignment.center,
      child: Text(
        t.isAr
            ? 'سورة ${QuranSource.surahNameArabic(surah)}'
            : 'Surah ${QuranSource.surahNameLatin(surah)}',
        style: Theme.of(context).textTheme.titleMedium?.copyWith(color: p.accent),
      ),
    );
  }
}

/// A verse: its level, listen, and revise it now.
void _verseSheet(BuildContext context, VerseRef v) {
  final state = context.read<AppState>();
  final t = state.t;
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) {
      final p = Palette.of(ctx);
      final theme = Theme.of(ctx);
      final r = state.levelOf(v);
      final inPortion = state.portionVerses.contains(v);
      final level = switch (r) {
        MemoryLevel.fresh => t.legendNew,
        MemoryLevel.weak => t.legendWeak,
        MemoryLevel.steady => t.legendSteady,
        MemoryLevel.mastered => t.legendStrong,
      };
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.l),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                QuranSource.verse(v.surah, v.ayah) +
                    QuranSource.verseEndSymbol(v.ayah),
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.start,
                style: AppTheme.quran(ctx,
                    size: 21, scale: state.settings.quranFontScale),
              ),
              const SizedBox(height: Gap.s),
              Text(t.verseRef(v), style: theme.textTheme.bodySmall),
              const SizedBox(height: Gap.m),
              Row(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                        color: strengthColor(r, p),
                        borderRadius: BorderRadius.circular(3)),
                  ),
                  const SizedBox(width: Gap.s),
                  Expanded(
                    child: Text(
                        inPortion ? level : t.outsidePortion,
                        style: theme.textTheme.labelLarge),
                  ),
                  TextButton.icon(
                    onPressed: () => Recitation.play(v),
                    icon: const Icon(Icons.volume_up_rounded, size: 20),
                    label: Text(t.listen),
                  ),
                ],
              ),
              const SizedBox(height: Gap.m),
              FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  final page = QuranSource.page(v.surah, v.ayah);
                  final verses = [
                    for (final x in QuranSource.versesOnPage(page))
                      VerseRef(x[0], x[1])
                  ];
                  HomePage.startSession(context, only: verses);
                },
                child: Text(t.revisePage),
              ),
            ],
          ),
        ),
      );
    },
  );
}
