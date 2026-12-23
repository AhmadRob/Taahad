import 'verse_ref.dart';

enum QuestionType {
  nextVerse,
  previousVerse,
  whichSurah,
  completeVerse,
  pageStart,
  pageEnd,
  // Similar-verses trainer only:
  similarComplete,
  similarSurah;

  /// Types the user can switch on in Settings for daily sessions.
  static const daily = [
    nextVerse,
    previousVerse,
    whichSurah,
    completeVerse,
    pageStart,
    pageEnd,
  ];
}

class Question {
  final QuestionType type;

  /// The verse this question tests. Its revision card is updated on answer.
  final VerseRef anchor;

  /// Text shown in the question card.
  final String prompt;

  /// Answer choices. For [QuestionType.whichSurah] each option is a surah
  /// number as a string; the UI shows the surah name.
  final List<String> options;
  final int correctIndex;

  /// Where the correct answer comes from (shown after answering).
  final VerseRef answerRef;

  /// Options are surah numbers; the UI shows names.
  final bool optionsAreSurahs;

  /// For page questions: the Mushaf page asked about.
  final int? page;

  /// For similar-verses questions: the look-alike verse.
  final VerseRef? lookAlike;

  const Question({
    required this.type,
    required this.anchor,
    required this.prompt,
    required this.options,
    required this.correctIndex,
    required this.answerRef,
    this.optionsAreSurahs = false,
    this.page,
    this.lookAlike,
  });

  String get correctOption => options[correctIndex];
}

/// One answered question in a session.
class AnswerRecord {
  final Question question;
  final int selectedIndex;

  const AnswerRecord(this.question, this.selectedIndex);

  bool get isCorrect => selectedIndex == question.correctIndex;
}
