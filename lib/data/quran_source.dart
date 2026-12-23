import 'package:quran/quran.dart' as q;

/// The only place that talks to the `quran` package.
/// If the package API changes, fix it here and nowhere else.
class QuranSource {
  QuranSource._();

  static const int surahCount = 114;
  static const int juzCount = 30;

  static int verseCount(int surah) => q.getVerseCount(surah);

  /// Verse text. The package prefixes the basmala to the first verse of
  /// most surahs; it is not part of the verse, so it is removed here.
  static String verse(int surah, int ayah) {
    final text = q.getVerse(surah, ayah);
    if (ayah != 1 || surah == 1) return text;
    return _stripBasmala(text);
  }

  static final _marks = RegExp('[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]');
  static String _plain(String w) =>
      w.replaceAll(_marks, '').replaceAll(RegExp('[ٱأإآ]'), 'ا');

  static String _stripBasmala(String text) {
    final words = text.split(' ');
    if (words.length > 4 &&
        _plain(words[0]) == 'بسم' &&
        _plain(words[1]) == 'الله' &&
        _plain(words[2]) == 'الرحمن' &&
        _plain(words[3]) == 'الرحيم') {
      return words.sublist(4).join(' ').trim();
    }
    return text;
  }

  static String surahNameArabic(int surah) => q.getSurahNameArabic(surah);

  static String surahNameLatin(int surah) => q.getSurahName(surah);

  static String verseEndSymbol(int ayah) => q.getVerseEndSymbol(ayah);

  static const int pageCount = 604;

  static int juzOf(int surah, int ayah) => q.getJuzNumber(surah, ayah);

  /// Madinah Mushaf page of a verse.
  static int page(int surah, int ayah) => q.getPageNumber(surah, ayah);

  /// Streamed recitation of one verse (Mishary Alafasy).
  static String audioUrl(int surah, int ayah) =>
      q.getAudioURLByVerse(surah, ayah);

  static List<List<List<int>>>? _pages;

  /// Verses on each page, in order: index 0 = page 1. Each entry is [surah, ayah].
  static List<List<int>> versesOnPage(int page) {
    _pages ??= _buildPages();
    return _pages![page - 1];
  }

  static List<List<List<int>>> _buildPages() {
    final pages = List.generate(pageCount, (_) => <List<int>>[]);
    for (var s = 1; s <= surahCount; s++) {
      final count = verseCount(s);
      for (var a = 1; a <= count; a++) {
        final p = page(s, a).clamp(1, pageCount).toInt();
        pages[p - 1].add([s, a]);
      }
    }
    return pages;
  }

  /// surah -> [firstAyah, lastAyah] for one juz.
  static Map<int, List<int>> juzRanges(int juz) =>
      q.getSurahAndVersesFromJuz(juz);

  /// verse text -> surah of every place it appears (repeats included).
  static Map<String, List<int>>? _textIndex;

  static Map<String, List<int>> get _index => _textIndex ??= _buildTextIndex();

  /// Surahs that contain a verse with exactly this text.
  /// Used so "which surah?" never offers a second correct answer.
  static Set<int> surahsContaining(String text) =>
      (_index[text] ?? const <int>[]).toSet();

  /// How many times this exact verse text appears in the Quran.
  /// Repeated verses (e.g. the refrain of Ar-Rahman) can't have one
  /// "next verse", so the quiz skips that question type for them.
  static int occurrences(String text) => _index[text]?.length ?? 0;

  static Map<String, List<int>> _buildTextIndex() {
    final index = <String, List<int>>{};
    for (var s = 1; s <= surahCount; s++) {
      final count = verseCount(s);
      for (var a = 1; a <= count; a++) {
        index.putIfAbsent(verse(s, a), () => <int>[]).add(s);
      }
    }
    return index;
  }
}
