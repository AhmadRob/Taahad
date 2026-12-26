import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/tafsir_data.dart';
import '../models/verse_ref.dart';
import '../state/app_state.dart';
import 'brand.dart';
import 'common.dart';

/// Tafsir of one verse: one book at a time, the last one chosen first.
class TafsirSection extends StatefulWidget {
  const TafsirSection({super.key, required this.verse});
  final VerseRef verse;

  @override
  State<TafsirSection> createState() => _TafsirSectionState();
}

class _TafsirSectionState extends State<TafsirSection> {
  late String _id = context.read<AppState>().tafsirBook;
  late Future<TafsirText> _text = TafsirData.read(_id, widget.verse);
  bool _whole = false, _long = false, _intro = false;

  void _choose(String id) {
    if (id == _id) return;
    setState(() => _open(id));
    context.read<AppState>().setTafsirBook(id);
  }

  void _open(String id) {
    _id = id;
    _whole = _long = _intro = false;
    _text = TafsirData.read(id, widget.verse);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    // Chosen beside another verse, while this one stood ready.
    if (state.tafsirBook != _id) _open(state.tafsirBook);
    final p = Palette.of(context);
    final theme = Theme.of(context);
    // The app's own language first.
    final books = [
      ...TafsirData.books.where((b) => b.isAr == t.isAr),
      ...TafsirData.books.where((b) => b.isAr != t.isAr),
    ];
    final book = TafsirData.book(_id);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(t.tafsirTitle, style: theme.textTheme.titleMedium),
        const SizedBox(height: Gap.s),
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: books.length,
            separatorBuilder: (_, __) => const SizedBox(width: Gap.s),
            itemBuilder: (_, i) => ChoiceChip(
              showCheckmark: false,
              selected: books[i].id == _id,
              label: Text(t.isAr ? books[i].ar : books[i].en),
              onSelected: (_) => _choose(books[i].id),
            ),
          ),
        ),
        const SizedBox(height: Gap.m),
        FutureBuilder<TafsirText>(
          future: _text,
          builder: (context, snap) {
            final d = snap.data;
            if (snap.hasError) {
              return Text(t.tafsirNone, style: theme.textTheme.bodySmall);
            }
            if (d == null || snap.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.all(Gap.xl),
                child: Center(child: BrandLoader()),
              );
            }
            if (d.text.isEmpty) {
              return Text(t.tafsirNone, style: theme.textTheme.bodySmall);
            }
            final own = d.own;
            final full = own == null || _whole ? d.text : own;
            // Long passages open part by part, at the end of a paragraph.
            var cutAt = -1;
            if (!_long && full.length > 1800) cutAt = full.indexOf('\n', 1200);
            final shown = cutAt > 0 ? full.substring(0, cutAt) : full;
            final passage = d.from != d.to && (own == null || _whole);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (passage)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Gap.s),
                    child: Text(t.tafsirRange(d.from, d.to),
                        style: theme.textTheme.labelMedium
                            ?.copyWith(color: p.accent)),
                  ),
                TafsirBody(shown,
                    rtl: book.isAr, asPublished: book.version != null),
                if (cutAt > 0)
                  _More(t.readOn, () => setState(() => _long = true)),
                if (own != null && !_whole)
                  _More(t.wholePassage(d.from, d.to),
                      () => setState(() => _whole = true)),
                if (d.notes != null) TafsirNotes(d.notes!, rtl: book.isAr),
                Padding(
                  padding: const EdgeInsets.only(top: Gap.m),
                  child: Text(
                      t.textSource(
                          t.isAr ? book.ar : book.en,
                          t.isAr ? book.sourceAr : book.sourceEn,
                          book.version),
                      style: theme.textTheme.labelMedium
                          ?.copyWith(color: p.muted)),
                ),
                if (d.intro != null) ...[
                  const SizedBox(height: Gap.l),
                  Panel(
                    onTap: () => setState(() => _intro = !_intro),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            DiamondDot(p.linkA),
                            const SizedBox(width: Gap.s),
                            Expanded(
                                child: Text(t.aboutSurah,
                                    style: theme.textTheme.titleMedium)),
                            _intro
                                ? const EndIcon.less()
                                : const EndIcon.more(),
                          ],
                        ),
                        if (_intro) ...[
                          const SizedBox(height: Gap.s),
                          TafsirBody(d.intro!, rtl: true),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _More extends StatelessWidget {
  const _More(this.label, this.onTap);
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: onTap,
            child: Text(label)),
      );
}

/// The footnotes of a translation, small, under a hairline.
class TafsirNotes extends StatelessWidget {
  const TafsirNotes(this.notes, {super.key, required this.rtl});
  final String notes;
  final bool rtl;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: Gap.m),
          Divider(height: 1, color: Palette.of(context).line),
          const SizedBox(height: Gap.s),
          Text(notes,
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(height: 1.55)),
        ],
      );
}

/// Tafsir text, with the words of the Quran it quotes in the app's green.
class TafsirBody extends StatelessWidget {
  const TafsirBody(this.text,
      {super.key, required this.rtl, this.asPublished = false});
  final String text;
  final bool rtl;

  /// Not a sign changed: QuranEnc.com's condition. Elsewhere braces around
  /// the Quran's words become its own brackets.
  final bool asPublished;

  static final _quote = RegExp(r'\{[^{}]{1,400}\}|﴿[^﴾]{1,400}﴾');

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final spans = <TextSpan>[];
    var end = 0;
    for (final m in _quote.allMatches(text)) {
      spans.add(TextSpan(text: text.substring(end, m.start)));
      var q = m[0]!;
      if (!asPublished && q.startsWith('{')) q = '﴿${q.substring(1, q.length - 1).trim()}﴾';
      spans.add(TextSpan(
          text: q,
          style: TextStyle(color: p.accent, fontWeight: FontWeight.w500)));
      end = m.end;
    }
    spans.add(TextSpan(text: text.substring(end)));
    return Text.rich(
      TextSpan(children: spans),
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      style: Theme.of(context)
          .textTheme
          .bodyMedium
          ?.copyWith(height: rtl ? 1.9 : 1.65, fontSize: 15),
    );
  }
}
