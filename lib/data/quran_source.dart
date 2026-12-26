import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:quran/quran.dart' as q;


/// All Quran data used by the app.
///
/// Verse text and page numbers come from the King Fahd Glorious Quran
/// Printing Complex (Hafs Uthmanic data v18), bundled in assets/quran, so
/// they match the bundled UthmanicHafs font exactly. Names, juz ranges and
/// audio links come from the `quran` package.
class QuranSource {
  QuranSource._();

  static const int surahCount = 114;
  static const int juzCount = 30;
  static const int pageCount = 604;
  static const int verseTotal = 6236;

  static List<String>? _text;
  static List<String>? _plain;
  static List<int>? _pageOf;
  static final List<int> _offset = _buildOffsets();

  static bool get isLoaded => _text != null;

  /// Loads the bundled text. Call once before runApp.
  static Future<void> init() async {
    if (isLoaded) return;
    final raw = await rootBundle.loadString('assets/quran/hafs.json');
    loadFromJson(raw);
  }

  static void loadFromJson(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    _text = (j['text'] as List).cast<String>();
    _plain = (j['plain'] as List).cast<String>();
    _pageOf = (j['page'] as List).cast<int>();
  }

  static List<int> _buildOffsets() {
    final o = List<int>.filled(surahCount + 2, 0);
    for (var s = 1; s <= surahCount; s++) {
      o[s + 1] = o[s] + q.getVerseCount(s);
    }
    return o;
  }

  /// Index of a verse in Mushaf order (0 .. 6235).
  static int indexOf(int surah, int ayah) => _offset[surah] + ayah - 1;

  static int verseCount(int surah) => q.getVerseCount(surah);

  /// Uthmani text, without the ayah number.
  static String verse(int surah, int ayah) => _text![indexOf(surah, ayah)];

  /// Text by place in Mushaf order (0 .. 6235).
  static String verseAt(int index) => _text![index];

  /// Plain spelling (no diacritics), used for matching.
  static String plain(int surah, int ayah) => _plain![indexOf(surah, ayah)];

  /// All plain texts in Mushaf order (for background work).
  static List<String> get allPlain => _plain!;

  /// Ayah-end mark: the UthmanicHafs font draws Arabic digits that follow a
  /// no-break space as the ornate verse marker.
  static String verseEndSymbol(int ayah) => '\u00a0${_arabicDigits(ayah)}';

  static String _arabicDigits(int n) => '$n'
      .split('')
      .map((c) => String.fromCharCode(0x0660 + int.parse(c)))
      .join();

  static String surahNameArabic(int surah) => q.getSurahNameArabic(surah);

  static String surahNameLatin(int surah) => q.getSurahName(surah);

  /// Madinah Mushaf page of a verse.
  static int page(int surah, int ayah) => _pageOf![indexOf(surah, ayah)];

  static final List<int> _juzAt = () {
    final at = List<int>.filled(verseTotal, 0);
    for (var j = 1; j <= juzCount; j++) {
      for (final e in juzRanges(j).entries) {
        for (var a = e.value[0]; a <= e.value[1]; a++) {
          final i = indexOf(e.key, a);
          if (at[i] == 0) at[i] = j;
        }
      }
    }
    return at;
  }();

  static int juzOf(int surah, int ayah) => _juzAt[indexOf(surah, ayah)];

  /// surah -> [firstAyah, lastAyah] for one juz.
  static Map<int, List<int>> juzRanges(int juz) {
    final r = q.getSurahAndVersesFromJuz(juz);
    // The package gives 9:92 to two juz; the eleventh opens with 9:93.
    if (juz != 11) return r;
    return {...r, 9: [93, verseCount(9)]};
  }

  /// Streamed recitation of one verse (Mishary Alafasy).
  static String audioUrl(int surah, int ayah) =>
      q.getAudioURLByVerse(surah, ayah);

  /// Streamed recitation of a whole surah (Mishary Alafasy).
  static String surahAudioUrl(int surah) => q.getAudioURLBySurah(surah);

  static List<List<List<int>>>? _pages;

  /// Verses on a page, in order. Each entry is [surah, ayah].
  static final Map<int, int> _pageLetters = {};

  /// Arabic letters on a Mushaf page (harakat and marks not counted).
  static int lettersOnPage(int page) => _pageLetters[page] ??= () {
        var n = 0;
        for (final v in versesOnPage(page)) {
          n += countLetters(verse(v[0], v[1]));
        }
        return n;
      }();

  /// Letters of [text]: ء to ي, and alef wasla.
  static int countLetters(String text) {
    var n = 0;
    for (final c in text.runes) {
      if ((c >= 0x0621 && c <= 0x064A) || c == 0x0671) n++;
    }
    return n;
  }

  /// Seconds a page needs to count as read (not just seen): about 15
  /// letters a second, which is a quick reader; never under 20 seconds.
  static int readSecondsFor(int page) {
    final s = (lettersOnPage(page) / 15).round();
    return s < 20 ? 20 : s;
  }

  static List<List<int>> versesOnPage(int page) {
    _pages ??= _buildPages();
    return _pages![page - 1];
  }

  static List<List<List<int>>> _buildPages() {
    final pages = List.generate(pageCount, (_) => <List<int>>[]);
    for (var s = 1; s <= surahCount; s++) {
      final count = verseCount(s);
      for (var a = 1; a <= count; a++) {
        pages[page(s, a) - 1].add([s, a]);
      }
    }
    return pages;
  }

  static Map<String, List<int>>? _textIndex;

  static Map<String, List<int>> get _index => _textIndex ??= () {
        final index = <String, List<int>>{};
        for (var s = 1; s <= surahCount; s++) {
          final count = verseCount(s);
          for (var a = 1; a <= count; a++) {
            index.putIfAbsent(plain(s, a), () => <int>[]).add(s);
          }
        }
        return index;
      }();

  /// Surahs that contain a verse with exactly this text.
  static Set<int> surahsContaining(String text) {
    final key = _plainOfText(text);
    return (_index[key] ?? const <int>[]).toSet();
  }

  /// How many times this exact verse text appears in the Quran.
  static int occurrences(String text) =>
      _index[_plainOfText(text)]?.length ?? 0;

  static final Map<String, String> _textToPlain = {};

  static String _plainOfText(String text) {
    if (_textToPlain.isEmpty) {
      for (var i = 0; i < _text!.length; i++) {
        _textToPlain[_text![i]] = _plain![i];
      }
    }
    return _textToPlain[text] ?? text;
  }
}
