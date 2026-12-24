import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/verse_ref.dart';
import 'quran_source.dart';

/// A tafsir or translation the reader can choose. All are on the phone.
class TafsirBook {
  final String id;
  final String ar, en;

  /// The language it is written in.
  final bool isAr;
  const TafsirBook(this.id, this.ar, this.en, {required this.isAr});
}

/// What a book says about one verse.
class TafsirText {
  /// The passage, which may cover several verses.
  final String text;
  final int from, to;

  /// The lines on this verse alone, when the passage marks its verses.
  final String? own;

  /// The surah's name and themes (first verse of a surah only).
  final String? intro;
  const TafsirText(this.text, this.from, this.to, {this.own, this.intro});
}

class TafsirData {
  TafsirData._();

  static const saheeh = 'saheeh';

  static const books = [
    TafsirBook('muyassar', 'الميسر', 'Al-Muyassar', isAr: true),
    TafsirBook('saadi', 'السعدي', "As-Sa'di", isAr: true),
    TafsirBook('kathir', 'ابن كثير', 'Ibn Kathir (Arabic)', isAr: true),
    TafsirBook('jalalayn', 'الجلالين', 'Al-Jalalayn', isAr: true),
    TafsirBook(saheeh, 'Saheeh International', 'Saheeh International',
        isAr: false),
    TafsirBook('enmukhtasar', 'Al-Mukhtasar', 'Al-Mukhtasar', isAr: false),
    TafsirBook('enkathir', 'Ibn Kathir', 'Ibn Kathir', isAr: false),
  ];

  static TafsirBook book(String id) =>
      books.firstWhere((b) => b.id == id, orElse: () => books.first);

  static final _files = <String, Map<String, dynamic>>{};

  static Future<TafsirText> read(String id, VerseRef v) async {
    if (id == saheeh) {
      return TafsirText(QuranSource.translation(v), v.ayah, v.ayah);
    }
    final key = '${id}_${v.surah}';
    final d = _files[key] ??= jsonDecode(await rootBundle
        .loadString('assets/tafsir/$key.json', cache: false)) as Map<String, dynamic>;
    if (_files.length > 6) _files.remove(_files.keys.first);
    return pick(d, v.ayah);
  }

  /// The passage for [ayah] in a surah's file.
  static TafsirText pick(Map<String, dynamic> d, int ayah) {
    final at = (d['at'] as List).cast<int>();
    final n = at[ayah - 1];
    if (n < 0) return TafsirText('', ayah, ayah);
    var from = ayah, to = ayah;
    while (from > 1 && at[from - 2] == n) {
      from--;
    }
    while (to < at.length && at[to] == n) {
      to++;
    }
    final text = (d['t'] as List)[n] as String;
    return TafsirText(text, from, to,
        own: from == to ? null : ownPart(text, ayah),
        intro: ayah == 1 ? d['intro'] as String? : null);
  }

  /// As-Sa'di opens the lines on each verse with its number: {5} or {5 - 7}.
  static String? ownPart(String text, int ayah) {
    final marks = RegExp(r'^\s*\{(\d+)(?:\s*[-ـ–،,]\s*(\d+))?\}', multiLine: true)
        .allMatches(text)
        .toList();
    for (var i = 0; i < marks.length; i++) {
      final a = int.parse(marks[i][1]!);
      final b = int.parse(marks[i][2] ?? marks[i][1]!);
      if (ayah < a || ayah > b) continue;
      final end = i + 1 < marks.length ? marks[i + 1].start : text.length;
      return text.substring(marks[i].end, end).trim();
    }
    return null;
  }
}
