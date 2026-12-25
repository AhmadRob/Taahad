import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/verse_ref.dart';

/// A word of an exact page: its verse and its glyph(s) in the page font.
class QpcWord {
  final VerseRef verse;
  final String glyphs;

  /// The verse-end mark after this word ('' in the middle of a verse).
  final String mark;
  const QpcWord(this.verse, this.glyphs, [this.mark = '']);
}

/// A line of an exact page: header (surah), basmala, or words.
class QpcLine {
  final int surah; // > 0 for a header
  final bool basmala;
  final List<QpcWord> words;
  const QpcLine({this.surah = 0, this.basmala = false, this.words = const []});
  bool get isText => words.isNotEmpty;
}

/// Exact Madinah pages (QPC V2) for the page fonts. Built by
/// tool/data/qpc_build.py.
class QpcData {
  QpcData._();
  static List<List<QpcLine>>? _pages;
  static Future<void>? _loading;
  static bool get isLoaded => _pages != null;

  static Future<void> load() => _loading ??= () async {
        final raw = await rootBundle.loadString('assets/quran/qpc2.json');
        _pages = await compute(_parse, raw);
      }();

  static List<List<QpcLine>> _parse(String raw) => parsePages(
      (jsonDecode(raw) as Map<String, dynamic>)['pages'] as List);

  /// The glyphs already carry the calligrapher's own spacing: set one after
  /// the other they fill the printed line. So no spaces are kept, and the
  /// last glyph of each verse is set apart as its end mark.
  static List<List<QpcLine>> parsePages(List pages) => [
        for (final pg in pages)
          () {
            final all = [
              for (final l in pg as List)
                if (l[0] == 't') ...(l[1] as List)
            ];
            final last = <Object?>{
              for (var i = 0; i < all.length; i++)
                if (i + 1 == all.length ||
                    all[i + 1][0] != all[i][0] ||
                    all[i + 1][1] != all[i][1])
                  all[i]
            };
            QpcWord word(List w) {
              var g = (w[2] as String).replaceAll(' ', '');
              // The one place in 604 pages where the font itself lets two
              // words touch: the small ya of بِهِۦ on the waw after it.
              if (w[0] == 13 && w[1] == 10 && g == '\ufc88') g += ' ';
              final v = VerseRef(w[0] as int, w[1] as int);
              return last.contains(w)
                  ? QpcWord(v, g.substring(0, g.length - 1),
                      g.substring(g.length - 1))
                  : QpcWord(v, g);
            }

            return [
              for (final l in pg)
                switch (l[0]) {
                  'h' => QpcLine(surah: l[1] as int),
                  'b' => const QpcLine(basmala: true),
                  _ => QpcLine(
                      words: [for (final w in l[1] as List) word(w as List)]),
                }
            ];
          }()
      ];

  static List<QpcLine> page(int p) => _pages![p - 1];

  /// Surah header calligraphy: one glyph per surah in QpcSurahNames.
  static String surahNameGlyph(int s) => String.fromCharCode(0xE000 + s);

  /// The printed basmala in QpcBasmala.
  static const basmala = 'ﭑﭒﭓ';
}
