import 'dart:math';

import '../data/quran_source.dart';
import '../models/question.dart';
import '../models/verse_ref.dart';
import 'similar_verses.dart';

/// Builds quiz questions for a verse.
class QuestionGenerator {
  final Random _rng;

  QuestionGenerator([Random? rng]) : _rng = rng ?? Random();

  static const int optionCount = 4;
  static const int _minWordsForSurahQuestion = 5;

  /// "Which surah?" only makes sense when it could be one of several: asked
  /// inside one surah the answer is always the same.
  static const int minSurahsToAsk = 3;

  /// The kinds of question worth asking when the verses come from [surahs].
  static Set<QuestionType> fitting(Set<QuestionType> types, Set<int> surahs) {
    if (surahs.length >= minSurahsToAsk) return types;
    final left = types.difference(
        const {QuestionType.whichSurah, QuestionType.similarSurah});
    if (left.isNotEmpty) return left;
    return types.contains(QuestionType.similarSurah)
        ? const {QuestionType.similarComplete}
        : const {QuestionType.nextVerse, QuestionType.completeVerse};
  }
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
        QuestionType.pageStart => _pageEdge(verse, start: true),
        QuestionType.pageEnd => _pageEdge(verse, start: false),
        QuestionType.similarComplete => _similarComplete(verse),
        QuestionType.similarSurah => _similarSurah(verse, portionSurahs),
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
      fallback: () => _nearbyVerseText(v),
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
      optionsAreSurahs: true,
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
    // Two verses can open with the same words (56:90 and 56:92): then the
    // other one's ending would be right too, so it is never a choice.
    final opening = SimilarVerses.words(head).$2;
    String? tailOf(String text) {
      final (_, w) = SimilarVerses.words(text);
      var same = w.length > opening.length;
      for (var i = 0; same && i < opening.length; i++) {
        same = w[i] == opening[i];
      }
      return same ? null : _tailOf(text);
    }

    // One at a time: usually the first three or four are enough.
    Iterable<String> near() sync* {
      for (var i = 2; i < 22; i++) {
        final o = i.isEven ? i ~/ 2 : -(i ~/ 2);
        final a = v.ayah + o;
        if (a < 1 || a > count) continue;
        final tail = tailOf(QuranSource.verse(v.surah, a));
        if (tail != null) yield tail;
      }
    }

    final distractors = _pickDistinct(
      near(),
      exclude: {correct},
      fallback: () => tailOf(_nearbyVerseText(v)),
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

  // ---- page start / page end -------------------------------------------

  static const int _snippetWords = 9;

  Question? _pageEdge(VerseRef v, {required bool start}) {
    final page = QuranSource.page(v.surah, v.ayah);
    final verses = QuranSource.versesOnPage(page);
    if (verses.isEmpty) return null;
    final edge = start ? verses.first : verses.last;
    if (edge[0] != v.surah || edge[1] != v.ayah) return null;

    String snippetOf(int p) {
      final vs = QuranSource.versesOnPage(p);
      final e = start ? vs.first : vs.last;
      final w = _words(QuranSource.verse(e[0], e[1]));
      if (w.length <= _snippetWords) return w.join(' ');
      return start
          ? '${w.take(_snippetWords).join(' ')} …'
          : '… ${w.skip(w.length - _snippetWords).join(' ')}';
    }

    final correct = snippetOf(page);
    final candidates = [
      for (final d in [1, -1, 2, -2, 3])
        if (page + d >= 1 && page + d <= QuranSource.pageCount)
          snippetOf(page + d)
    ];
    final distractors = _pickDistinct(candidates,
        exclude: {correct},
        fallback: () =>
            snippetOf(_rng.nextInt(QuranSource.pageCount) + 1));

    return _assemble(
      type: start ? QuestionType.pageStart : QuestionType.pageEnd,
      anchor: v,
      prompt: '',
      correct: correct,
      distractors: distractors,
      answerRef: v,
      page: page,
    );
  }

  // ---- similar verses (mutashabihat) -------------------------------------

  /// Shows the shared opening of two look-alike verses; you pick the
  /// ending that belongs to this one. The other verse's ending is a choice.
  Question? _similarComplete(VerseRef v) {
    final partners = SimilarVerses.partnersOf(v);
    if (partners.isEmpty) return null;
    final (orig, norm) = SimilarVerses.words(QuranSource.verse(v.surah, v.ayah));

    for (final pair in partners) {
      final o = pair.other(v);
      final (oOrig, oNorm) =
          SimilarVerses.words(QuranSource.verse(o.surah, o.ayah));
      var k = 0;
      while (k < norm.length && k < oNorm.length && norm[k] == oNorm[k]) {
        k++;
      }
      if (k < 2 || k >= norm.length || k >= oNorm.length) continue;
      final correct = orig.sublist(k).join(' ');
      final lookAlikeTail = oOrig.sublist(k).join(' ');
      if (correct == lookAlikeTail) continue;

      final others = <String>[lookAlikeTail];
      for (final p2 in partners) {
        final o2 = p2.other(v);
        if (o2 == o) continue;
        final (w2, _) = SimilarVerses.words(QuranSource.verse(o2.surah, o2.ayah));
        if (w2.length > k) others.add(w2.sublist(k).join(' '));
      }
      final distractors = _pickDistinct(others,
          exclude: {correct}, fallback: () => _tailOf(_randomVerseText()));
      return _assemble(
        type: QuestionType.similarComplete,
        anchor: v,
        prompt: '${orig.take(k).join(' ')} …',
        correct: correct,
        distractors: distractors,
        answerRef: v,
        lookAlike: o,
      );
    }
    return null;
  }

  /// Shows a verse that has a look-alike in another surah; pick its surah.
  Question? _similarSurah(VerseRef v, Iterable<int> portionSurahs) {
    final partners = SimilarVerses.partnersOf(v)
        .where((p) => p.other(v).surah != v.surah)
        .toList();
    if (partners.isEmpty) return null;
    final text = QuranSource.verse(v.surah, v.ayah);
    final blocked = {...QuranSource.surahsContaining(text), v.surah};
    final picked = <int>[];
    for (final p in partners) {
      final s = p.other(v).surah;
      if (!blocked.contains(s) && !picked.contains(s)) picked.add(s);
    }
    for (final s in [...portionSurahs.toList()..shuffle(_rng)]) {
      if (picked.length >= optionCount - 1) break;
      if (!blocked.contains(s) && !picked.contains(s)) picked.add(s);
    }
    while (picked.length < optionCount - 1) {
      final s = _rng.nextInt(QuranSource.surahCount) + 1;
      if (!blocked.contains(s) && !picked.contains(s)) picked.add(s);
    }
    return _assemble(
      type: QuestionType.similarSurah,
      anchor: v,
      prompt: text + QuranSource.verseEndSymbol(v.ayah),
      correct: '${v.surah}',
      distractors: picked.take(optionCount - 1).map((s) => '$s').toList(),
      answerRef: v,
      optionsAreSurahs: true,
      lookAlike: partners.first.other(v),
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

  /// A verse from the surahs around [v], so a wrong answer still sounds
  /// like it belongs (short surahs run out of verses of their own).
  String _nearbyVerseText(VerseRef v) {
    // At either end of the Quran the 161 verses shift, and stay as many.
    final from = (QuranSource.indexOf(v.surah, v.ayah) - 80)
        .clamp(0, QuranSource.verseTotal - 161)
        .toInt();
    return QuranSource.verseAt(from + _rng.nextInt(161));
  }

  String _randomVerseText() {
    final s = _rng.nextInt(QuranSource.surahCount) + 1;
    final a = _rng.nextInt(QuranSource.verseCount(s)) + 1;
    return QuranSource.verse(s, a);
  }

  /// Up to [optionCount] - 1 distinct wrong answers, topped up from [fallback].
  List<String> _pickDistinct(
    Iterable<String> candidates, {
    required Set<String> exclude,
    required String? Function() fallback,
  }) {
    // By their words: two texts that differ only in a pause mark are the
    // same choice.
    String key(String s) => SimilarVerses.words(s).$2.join(' ');
    final seen = {for (final e in exclude) key(e)};
    final picked = <String>[];
    for (final c in candidates) {
      if (picked.length == optionCount - 1) break;
      if (seen.add(key(c))) picked.add(c);
    }
    var guard = 0;
    while (picked.length < optionCount - 1 && guard++ < 300) {
      final c = fallback();
      if (c != null && seen.add(key(c))) picked.add(c);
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
    bool optionsAreSurahs = false,
    int? page,
    VerseRef? lookAlike,
  }) {
    final options = [correct, ...distractors]..shuffle(_rng);
    return Question(
      type: type,
      anchor: anchor,
      prompt: prompt,
      options: options,
      correctIndex: options.indexOf(correct),
      answerRef: answerRef,
      optionsAreSurahs: optionsAreSurahs,
      page: page,
      lookAlike: lookAlike,
    );
  }
}
