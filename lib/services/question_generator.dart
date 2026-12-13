import 'dart:math';

import '../data/quran_source.dart';
import '../models/question.dart';
import '../models/verse_ref.dart';

/// Builds quiz questions for a verse.
class QuestionGenerator {
  final Random _rng;

  QuestionGenerator([Random? rng]) : _rng = rng ?? Random();

  static const int optionCount = 4;
  static const int _minWordsForSurahQuestion = 5;
  static const int _minWordsForCompletion = 6;

  /// Tries the allowed types in random order and returns the first that fits
  /// this verse, or null if none fits (e.g. "next verse" on a surah's last verse).
  Question? build(
    VerseRef verse,
    Set<QuestionType> types, {
    Iterable<int> portionSurahs = const [],
  }) {
    final order = types.toList()..shuffle(_rng);
    for (final type in order) {
      final q = switch (type) {
        QuestionType.nextVerse => _neighbour(verse, 1),
        QuestionType.previousVerse => _neighbour(verse, -1),
        QuestionType.whichSurah => _whichSurah(verse, portionSurahs),
        QuestionType.completeVerse => _complete(verse),
      };
      if (q != null) return q;
    }
    return null;
  }

  // ---- next / previous verse -------------------------------------------

  Question? _neighbour(VerseRef v, int step) {
    final count = QuranSource.verseCount(v.surah);
    final target = v.ayah + step;
    if (target < 1 || target > count) return null;

    final promptText = QuranSource.verse(v.surah, v.ayah);
    // A repeated verse has more than one "next" — the question would be unfair.
    if (QuranSource.occurrences(promptText) > 1) return null;
    final correct = QuranSource.verse(v.surah, target);

    // Nearby verses are the hardest (and most useful) wrong answers.
    final offsets = step > 0 ? [-1, 2, -2, 3, 4, -3] : [1, -2, 2, -3, -4, 3];
    final candidates = <String>[];
    for (final o in offsets) {
      final a = v.ayah + o;
      if (a >= 1 && a <= count && a != v.ayah && a != target) {
        candidates.add(QuranSource.verse(v.surah, a));
      }
    }
    final distractors = _pickDistinct(
      candidates,
      exclude: {correct, promptText},
      fallback: () => _randomVerseText(),
    );

    return _assemble(
      type: step > 0 ? QuestionType.nextVerse : QuestionType.previousVerse,
      anchor: v,
      prompt: promptText + QuranSource.verseEndSymbol(v.ayah),
      correct: correct,
      distractors: distractors,
      answerRef: VerseRef(v.surah, target),
    );
  }

  // ---- which surah -----------------------------------------------------

  Question? _whichSurah(VerseRef v, Iterable<int> portionSurahs) {
    final text = QuranSource.verse(v.surah, v.ayah);
    if (_words(text).length < _minWordsForSurahQuestion) return null;

    // Never offer another surah that has this exact verse too.
    final blocked = {...QuranSource.surahsContaining(text), v.surah};

    final candidates = <int>[
      ...(portionSurahs.toList()..shuffle(_rng)),
      for (final d in [1, -1, 2, -2]) v.surah + d,
    ].where((s) => s >= 1 && s <= QuranSource.surahCount);

    final picked = <int>[];
    for (final s in candidates) {
      if (picked.length == optionCount - 1) break;
      if (!blocked.contains(s) && !picked.contains(s)) picked.add(s);
    }
    while (picked.length < optionCount - 1) {
      final s = _rng.nextInt(QuranSource.surahCount) + 1;
      if (!blocked.contains(s) && !picked.contains(s)) picked.add(s);
    }

    return _assemble(
      type: QuestionType.whichSurah,
      anchor: v,
      prompt: text + QuranSource.verseEndSymbol(v.ayah),
      correct: '${v.surah}',
      distractors: picked.map((s) => '$s').toList(),
      answerRef: v,
    );
  }

  // ---- complete the verse ----------------------------------------------

  Question? _complete(VerseRef v) {
    final words = _words(QuranSource.verse(v.surah, v.ayah));
    if (words.length < _minWordsForCompletion) return null;

    final cut = _cutPoint(words.length);
    final head = words.sublist(0, cut).join(' ');
    final correct = words.sublist(cut).join(' ');

    final count = QuranSource.verseCount(v.surah);
    final candidates = <String>[];
    for (final o in [1, -1, 2, -2, 3, -3, 4, -4]) {
      final a = v.ayah + o;
      if (a < 1 || a > count) continue;
      final tail = _tailOf(QuranSource.verse(v.surah, a));
      if (tail != null) candidates.add(tail);
    }
    final distractors = _pickDistinct(
      candidates,
      exclude: {correct},
      fallback: () => _tailOf(_randomVerseText()),
    );

    return _assemble(
      type: QuestionType.completeVerse,
      anchor: v,
      prompt: '$head …',
      correct: correct,
      distractors: distractors,
      answerRef: v,
    );
  }

  // ---- helpers ---------------------------------------------------------

  List<String> _words(String text) =>
      text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();

  int _cutPoint(int wordCount) =>
      (wordCount * 0.45).round().clamp(2, wordCount - 2).toInt();

  String? _tailOf(String text) {
    final w = _words(text);
    if (w.length < _minWordsForCompletion) return null;
    return w.sublist(_cutPoint(w.length)).join(' ');
  }

  String _randomVerseText() {
    final s = _rng.nextInt(QuranSource.surahCount) + 1;
    final a = _rng.nextInt(QuranSource.verseCount(s)) + 1;
    return QuranSource.verse(s, a);
  }

  /// Up to [optionCount] - 1 distinct wrong answers, topped up from [fallback].
  List<String> _pickDistinct(
    List<String> candidates, {
    required Set<String> exclude,
    required String? Function() fallback,
  }) {
    final picked = <String>[];
    for (final c in candidates) {
      if (picked.length == optionCount - 1) break;
      if (!exclude.contains(c) && !picked.contains(c)) picked.add(c);
    }
    var guard = 0;
    while (picked.length < optionCount - 1 && guard++ < 50) {
      final c = fallback();
      if (c != null && !exclude.contains(c) && !picked.contains(c)) {
        picked.add(c);
      }
    }
    return picked;
  }

  Question _assemble({
    required QuestionType type,
    required VerseRef anchor,
    required String prompt,
    required String correct,
    required List<String> distractors,
    required VerseRef answerRef,
  }) {
    final options = [correct, ...distractors]..shuffle(_rng);
    return Question(
      type: type,
      anchor: anchor,
      prompt: prompt,
      options: options,
      correctIndex: options.indexOf(correct),
      answerRef: answerRef,
    );
  }
}
