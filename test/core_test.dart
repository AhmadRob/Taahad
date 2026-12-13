import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:taahad/core/strings.dart';
import 'package:taahad/data/quran_source.dart';
import 'package:taahad/models/portion.dart';
import 'package:taahad/models/question.dart';
import 'package:taahad/models/verse_ref.dart';
import 'package:taahad/services/leitner.dart';
import 'package:taahad/services/question_generator.dart';

void main() {
  group('Leitner schedule', () {
    test('a new verse answered right moves to box 2', () {
      final c = Leitner.review(null, true, 100);
      expect(c.box, 2);
      expect(c.dueDay, 100 + Leitner.intervalDays[2]!);
      expect(c.correct, 1);
    });

    test('a wrong answer sends the verse back to box 1, due today', () {
      final up = Leitner.review(Leitner.review(null, true, 100), true, 103);
      final down = Leitner.review(up, false, 110);
      expect(down.box, 1);
      expect(down.dueDay, 110);
      expect(down.wrong, 1);
      expect(down.correct, 2);
    });

    test('box never goes above the maximum', () {
      var c = Leitner.review(null, true, 0);
      for (var i = 0; i < 10; i++) {
        c = Leitner.review(c, true, i);
      }
      expect(c.box, Leitner.maxBox);
    });
  });

  group('Portion', () {
    test('juz 30 has 564 verses', () {
      expect(const Portion(juz: {30}).expand().length, 564);
    });

    test('overlapping surah and juz are not counted twice', () {
      expect(const Portion(surahs: {78}, juz: {30}).expand().length, 564);
    });

    test('Al-Fatiha has 7 verses', () {
      expect(const Portion(surahs: {1}).expand().length, 7);
    });
  });

  group('Question generator', () {
    final gen = QuestionGenerator(Random(1));

    test('next verse: right answer is the following verse', () {
      final q = gen.build(const VerseRef(2, 255), {QuestionType.nextVerse})!;
      expect(q.correctOption, QuranSource.verse(2, 256));
      expect(q.options.toSet().length, q.options.length);
      expect(q.options.length, QuestionGenerator.optionCount);
    });

    test('no "next verse" question on the last verse of a surah', () {
      expect(gen.build(const VerseRef(1, 7), {QuestionType.nextVerse}),
          isNull);
    });

    test('no "previous verse" question on the first verse', () {
      expect(gen.build(const VerseRef(2, 1), {QuestionType.previousVerse}),
          isNull);
    });

    test('which surah: one right answer, no other surah with the same verse',
        () {
      final q = gen.build(const VerseRef(2, 255), {QuestionType.whichSurah})!;
      expect(q.correctOption, '2');
      expect(q.options.toSet().length, 4);
    });

    test('a repeated verse gets no next-verse question', () {
      // 55:13 is the first «فبأي آلاء ربكما تكذبان»
      expect(gen.build(const VerseRef(55, 13), {QuestionType.nextVerse}),
          isNull);
    });

    test('Ar-Rahman never gets a duplicate correct option', () {
      for (var a = 13; a <= 77; a += 3) {
        final q = gen.build(VerseRef(55, a), {QuestionType.nextVerse});
        if (q == null) continue;
        final matches =
            q.options.where((o) => o == q.correctOption).length;
        expect(matches, 1, reason: '55:$a');
      }
    });

    test('complete the verse: prompt + answer rebuild the verse', () {
      final q =
          gen.build(const VerseRef(2, 255), {QuestionType.completeVerse})!;
      final head = q.prompt.replaceAll(' …', '');
      final full = QuranSource.verse(2, 255)
          .split(RegExp(r'\s+'))
          .where((w) => w.isNotEmpty)
          .join(' ');
      expect('$head ${q.correctOption}', full);
    });
  });

  group('Strings', () {
    test('Arabic digits', () {
      expect(Strings('ar').number(2026), '٢٠٢٦');
      expect(Strings('en').number(2026), '2026');
    });

    test('Arabic verse counting', () {
      final t = Strings('ar');
      expect(t.verseCountLabel(1), 'آية واحدة');
      expect(t.verseCountLabel(2), 'آيتان');
      expect(t.verseCountLabel(5), '٥ آيات');
      expect(t.verseCountLabel(20), '٢٠ آية');
    });
  });
}
