import '../data/quran_source.dart';
import 'verse_ref.dart';

/// The part of the Quran the user has memorized: whole surahs and/or juz.
class Portion {
  final Set<int> surahs;
  final Set<int> juz;

  /// Surahs taken out of a chosen juz (e.g. "whole Quran except Al-Baqarah").
  final Set<int> exclude;

  const Portion(
      {this.surahs = const {}, this.juz = const {}, this.exclude = const {}});

  bool get isEmpty =>
      (surahs.isEmpty && juz.isEmpty) || expand().isEmpty;

  /// All verses in the portion, in Mushaf order, without duplicates.
  List<VerseRef> expand() {
    final seen = <VerseRef>{};
    for (final s in surahs) {
      final count = QuranSource.verseCount(s);
      for (var a = 1; a <= count; a++) {
        seen.add(VerseRef(s, a));
      }
    }
    for (final j in juz) {
      QuranSource.juzRanges(j).forEach((s, range) {
        for (var a = range[0]; a <= range[1]; a++) {
          seen.add(VerseRef(s, a));
        }
      });
    }
    seen.removeWhere((v) => exclude.contains(v.surah) && !surahs.contains(v.surah));
    final list = seen.toList()
      ..sort((x, y) =>
          x.surah != y.surah ? x.surah - y.surah : x.ayah - y.ayah);
    return list;
  }

  Map<String, dynamic> toJson() =>
      {'surahs': surahs.toList(), 'juz': juz.toList(), 'ex': exclude.toList()};

  factory Portion.fromJson(Map<String, dynamic> j) => Portion(
        surahs: {...(j['surahs'] as List).cast<int>()},
        juz: {...(j['juz'] as List).cast<int>()},
        exclude: {...((j['ex'] as List?) ?? const []).cast<int>()},
      );
}
