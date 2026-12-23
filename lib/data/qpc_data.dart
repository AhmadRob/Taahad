import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/verse_ref.dart';

/// A word of an exact page: its verse and its glyph(s) in the page font.
class QpcWord {
  final VerseRef verse;
  final String glyphs;
  const QpcWord(this.verse, this.glyphs);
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

  static List<List<QpcLine>> _parse(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return [
      for (final pg in j['pages'] as List)
        [
          for (final l in pg as List)
            switch (l[0]) {
              'h' => QpcLine(surah: l[1] as int),
              'b' => const QpcLine(basmala: true),
              _ => QpcLine(words: [
                  for (final w in l[1] as List)
                    QpcWord(VerseRef(w[0] as int, w[1] as int), w[2] as String)
                ]),
            }
        ]
    ];
  }

  static List<QpcLine> page(int p) => _pages![p - 1];

  /// Surah header calligraphy: one glyph per surah in QpcSurahNames.
  static String surahNameGlyph(int s) => String.fromCharCode(0xE000 + s);

  /// The printed basmala in QpcBasmala.
  static const basmala = 'ﭑﭒﭓ';
}
