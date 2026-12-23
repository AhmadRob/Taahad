import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:quran/quran.dart' as q;

import '../models/verse_ref.dart';
import 'quran_source.dart';

/// One run of words from one verse on a Mushaf line.
class LineRun {
  final int surah, ayah, from, to; // word indexes, inclusive
  const LineRun(this.surah, this.ayah, this.from, this.to);
  VerseRef get verse => VerseRef(surah, ayah);
}

enum LineKind { text, header, basmala, empty }

class MushafLine {
  final LineKind kind;
  final int surah; // for headers
  final List<LineRun> runs;
  const MushafLine(this.kind, {this.surah = 0, this.runs = const []});
}

/// Madinah Mushaf pages for the King Fahd Hafs font: 15 lines a page
/// (8 on the first two), with the line breaks of the printed copy.
/// Built by tool/data/mushaf_layout.py.
class MushafData {
  MushafData._();

  static List<List<String>>? _tokens;
  static List<List<MushafLine>>? _pages;
  static List<String>? _names;
  static double _maxUnits = 1;
  static int _upem = 1000;
  static List<String>? _tafsir;
  static Future<void>? _loading;

  static bool get isLoaded => _pages != null;

  static Future<void> load() => _loading ??= _load();

  static Future<void> _load() async {
    final raw = await rootBundle.loadString('assets/quran/mushaf.json');
    final j = await compute(_parse, raw);
    _tokens = j.$1;
    _pages = j.$2;
    _names = j.$3;
    _maxUnits = j.$4;
    _upem = j.$5;
  }

  static (List<List<String>>, List<List<MushafLine>>, List<String>, double, int)
      _parse(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final tokens = [
      for (final t in j['tokens'] as List) (t as List).cast<String>()
    ];
    final pages = <List<MushafLine>>[];
    final widths = <double>[];
    var n = 0;
    for (final pg in j['pages'] as List) {
      n++;
      final m = pg as Map<String, dynamic>;
      if (n > 2) widths.add((m['m'] as num).toDouble());
      pages.add([
        for (final l in m['l'] as List)
          switch ((l as Map<String, dynamic>)['k']) {
            't' => MushafLine(LineKind.text, runs: [
                for (final r in l['r'] as List)
                  LineRun(r[0] as int, r[1] as int, r[2] as int, r[3] as int)
              ]),
            'h' => MushafLine(LineKind.header, surah: l['s'] as int),
            'b' => const MushafLine(LineKind.basmala),
            _ => const MushafLine(LineKind.empty),
          }
      ]);
    }
    // One font size for every page: fit the widest typical line.
    widths.sort();
    final maxUnits = widths[(widths.length * 0.98).floor()];
    return (tokens, pages, (j['names'] as List).cast<String>(), maxUnits,
        j['upem'] as int);
  }

  static List<MushafLine> page(int p) => _pages![p - 1];

  /// Words of a verse as printed (the last carries the verse number mark).
  static List<String> words(VerseRef v) =>
      _tokens![QuranSource.indexOf(v.surah, v.ayah)];

  /// Surah name with harakat, e.g. البَقَرَة.
  static String surahName(int s) => _names![s - 1];

  /// Font size (in units of the line width) that fits the widest line.
  static double fontSizeFor(double lineWidth) =>
      lineWidth * _upem / _maxUnits;

  static bool isMakki(int s) => q.getPlaceOfRevelation(s) == 'Makkah';

  static int surahStartPage(int s) => QuranSource.page(s, 1);

  static int juzStartPage(int j) {
    final r = QuranSource.juzRanges(j);
    final s = r.keys.reduce((a, b) => a < b ? a : b);
    return QuranSource.page(s, r[s]![0]);
  }

  // ---- tafsir --------------------------------------------------------------

  static Future<List<String>>? _tafsirLoading;

  static Future<String> tafsir(VerseRef v) async {
    _tafsir ??= await (_tafsirLoading ??= () async {
      final raw = await rootBundle.loadString('assets/quran/tafsir.json');
      return compute((String r) {
        return ((jsonDecode(r) as Map<String, dynamic>)['text'] as List)
            .cast<String>();
      }, raw);
    }());
    return _tafsir![QuranSource.indexOf(v.surah, v.ayah)];
  }
}
