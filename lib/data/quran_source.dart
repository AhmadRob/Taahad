import 'package:quran/quran.dart' as q;

/// The only place that talks to the `quran` package.
/// If the package API changes, fix it here and nowhere else.
class QuranSource {
  QuranSource._();

  static const int surahCount = 114;
  static const int juzCount = 30;

  static int verseCount(int surah) => q.getVerseCount(surah);

  static String verse(int surah, int ayah) => q.getVerse(surah, ayah);

  static String surahNameArabic(int surah) => q.getSurahNameArabic(surah);

  static String surahNameLatin(int surah) => q.getSurahName(surah);

  static String verseEndSymbol(int ayah) => q.getVerseEndSymbol(ayah);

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
