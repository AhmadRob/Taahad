import 'verse_ref.dart';

enum QuestionType { nextVerse, previousVerse, whichSurah, completeVerse }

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

  const Question({
    required this.type,
    required this.anchor,
    required this.prompt,
    required this.options,
    required this.correctIndex,
    required this.answerRef,
  });

  bool get optionsAreSurahs => type == QuestionType.whichSurah;
  String get correctOption => options[correctIndex];
}

/// One answered question in a session.
class AnswerRecord {
  final Question question;
  final int selectedIndex;

  const AnswerRecord(this.question, this.selectedIndex);

  bool get isCorrect => selectedIndex == question.correctIndex;
}
