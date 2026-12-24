import 'dart:math';

import '../data/quran_source.dart';
import '../models/parcel.dart';
import '../models/question.dart';
import '../models/verse_ref.dart';
import 'question_generator.dart';

/// Makes the questions of a shared test, and opens them again.
class ParcelBuilder {
  ParcelBuilder([Random? rng]) : _rng = rng ?? Random();
  final Random _rng;

  int _seed() => _rng.nextInt(0x7fffffff);

  /// The question itself, the same on every phone.
  static Question? open(ParcelQuestion q, Set<int> surahs) =>
      QuestionGenerator(Random(q.seed)).build(q.verse, {q.type},
          portionSurahs: surahs.toList()..sort());

  static List<Question> openAll(List<ParcelQuestion> qs) {
    final surahs = {for (final q in qs) q.verse.surah};
    return [
      for (final q in qs)
        if (open(q, surahs) case final x?) x
    ];
  }

  /// One question on [v], of a kind that fits it.
  ParcelQuestion? one(VerseRef v, Set<QuestionType> types,
      {QuestionType? notThis}) {
    final order = types.toList()..shuffle(_rng);
    for (final t in order) {
      if (t == notThis && order.length > 1) continue;
      final q = ParcelQuestion(t, v, _seed());
      if (open(q, {v.surah}) != null) return q;
    }
    return null;
  }

  /// [count] questions spread over [verses].
  List<ParcelQuestion> make(
      Iterable<VerseRef> verses, int count, Set<QuestionType> types) {
    final pool = verses.toList()..shuffle(_rng);
    final fit =
        QuestionGenerator.fitting(types, {for (final v in pool) v.surah});
    const edges = {QuestionType.pageStart, QuestionType.pageEnd};
    final noEdges = fit.difference(edges);
    final out = <ParcelQuestion>[];
    final asked = <(QuestionType, int)>{};
    for (final v in pool) {
      if (out.length >= count) break;
      var q = one(v, fit);
      // Two verses of one page would ask how that page begins twice.
      if (q != null &&
          edges.contains(q.type) &&
          !asked.add((q.type, QuranSource.page(v.surah, v.ayah)))) {
        q = one(v, noEdges);
      }
      if (q != null) out.add(q);
    }
    return out;
  }

  /// Before sending: "which surah?" may have lost its sense if questions
  /// were removed until only one or two surahs were left.
  List<ParcelQuestion> settle(List<ParcelQuestion> qs) {
    final surahs = {for (final q in qs) q.verse.surah};
    final fit = QuestionGenerator.fitting(QuestionType.daily.toSet(), surahs);
    return [
      for (final q in qs)
        if (fit.contains(q.type))
          q
        else if (one(q.verse, fit) case final x?)
          x
    ];
  }
}
