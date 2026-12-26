import 'dart:convert';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart';

import '../models/verse_ref.dart';

/// A tafsir or translation the reader can choose. All are on the phone.
class TafsirBook {
  final String id;
  final String ar, en;

  /// The language it is written in.
  final bool isAr;

  /// Who published this text, and its edition when they number it. Shown under
  /// every passage: a text is credited where it is read, and never changed.
  final String sourceAr, sourceEn;
  final String? version;
  const TafsirBook(this.id, this.ar, this.en,
      {required this.isAr,
      this.sourceAr = 'المكتبة القرآنية العالمية (QUL)',
      this.sourceEn = 'Quranic Universal Library (QUL)',
      this.version});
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

  /// The edition's own footnotes, numbered as in the text.
  final String? notes;
  const TafsirText(this.text, this.from, this.to,
      {this.own, this.intro, this.notes});
}

class TafsirData {
  TafsirData._();

  static const saheeh = 'saheeh';

  static const books = [
    TafsirBook('muyassar', 'الميسر', 'Al-Muyassar', isAr: true),
    TafsirBook('saadi', 'السعدي', "As-Sa'di", isAr: true),
    TafsirBook('mukhtasar', 'المختصر', 'Al-Mukhtasar (Arabic)',
        isAr: true,
        sourceAr: 'مركز تفسير للدراسات القرآنية، موقع QuranEnc.com',
        sourceEn: 'Tafsir Center for Quranic Studies, QuranEnc.com',
        version: '1.0.0'),
    TafsirBook('kathir', 'ابن كثير', 'Ibn Kathir (Arabic)', isAr: true),
    TafsirBook(saheeh, 'Saheeh International', 'Saheeh International',
        isAr: false,
        sourceAr: 'مركز نور إنترناشيونال، موقع QuranEnc.com',
        sourceEn: 'Noor International Center, QuranEnc.com',
        version: '1.1.2'),
    TafsirBook('enmukhtasar', 'Al-Mukhtasar', 'Al-Mukhtasar', isAr: false),
    TafsirBook('enkathir', 'Ibn Kathir', 'Ibn Kathir', isAr: false),
  ];

  static TafsirBook book(String id) =>
      books.firstWhere((b) => b.id == id, orElse: () => books.first);

  static final _files = <String, Future<Map<String, dynamic>>>{};

  static Map<String, dynamic> _parse(String raw) =>
      jsonDecode(raw) as Map<String, dynamic>;

  static Future<TafsirText> read(String id, VerseRef v) async {
    final key = '${id}_${v.surah}';
    // Read aside: a long surah's tafsir is up to 3.4 MB, and the panel is
    // sliding up at that moment.
    final file = _files[key] ??= rootBundle
        .loadString('assets/tafsir/$key.json', cache: false)
        .then((raw) => compute(_parse, raw));
    if (_files.length > 6) _files.remove(_files.keys.first);
    try {
      return pick(await file, v.ayah);
    } catch (_) {
      _files.remove(key); // so that it can be tried again
      rethrow;
    }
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
        intro: ayah == 1 ? d['intro'] as String? : null,
        notes: switch ((d['n'] as List?)?[n]) {
          final String s when s.isNotEmpty => s,
          _ => null,
        });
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
