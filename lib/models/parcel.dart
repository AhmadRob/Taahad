import 'dart:math';

import '../data/quran_source.dart';
import 'question.dart';
import 'verse_ref.dart';

/// One question of a shared test. Only its place in the Quran is sent,
/// never the text: every phone builds the question from its own copy of the
/// Mushaf, so a changed file can never show a changed verse. The same
/// [seed] gives both sides the same choices.
class ParcelQuestion {
  final QuestionType type;
  final VerseRef verse;
  final int seed;
  const ParcelQuestion(this.type, this.verse, this.seed);

  List<Object> toJson() => [type.name, verse.surah, verse.ayah, seed];

  static ParcelQuestion? fromJson(Object? j) {
    if (j is! List || j.length < 4) return null;
    final type =
        QuestionType.daily.where((t) => t.name == j[0]).firstOrNull;
    final s = j[1], a = j[2], seed = j[3];
    if (type == null || s is! int || a is! int || seed is! int) return null;
    if (s < 1 || s > QuranSource.surahCount) return null;
    if (a < 1 || a > QuranSource.verseCount(s)) return null;
    return ParcelQuestion(type, VerseRef(s, a), seed.abs() % 0x7fffffff);
  }
}

/// How someone did in a test: one mark per question.
class ParcelResult {
  final String testId;

  /// Who solved it.
  final String by;
  final List<(VerseRef, bool)> marks;
  const ParcelResult(
      {required this.testId, required this.by, required this.marks});

  /// The same result, signed with the name it is sent under.
  ParcelResult named(String name) =>
      ParcelResult(testId: testId, by: name, marks: marks);

  int get right => marks.where((m) => m.$2).length;
  int get total => marks.length;
  double get share => total == 0 ? 0 : right / total;

  /// Most of them right.
  bool get most => right * 2 > total;

  Map<String, dynamic> toJson() => {
        'test': testId,
        'by': by,
        'marks': [
          for (final (v, ok) in marks) [v.surah, v.ayah, ok ? 1 : 0]
        ],
      };

  static ParcelResult? fromJson(Object? j) {
    if (j is! Map || j['marks'] is! List) return null;
    final marks = <(VerseRef, bool)>[];
    for (final m in (j['marks'] as List).take(Parcel.maxQuestions)) {
      if (m is! List || m.length < 3 || m[0] is! int || m[1] is! int) continue;
      final s = m[0] as int, a = m[1] as int;
      if (s < 1 || s > QuranSource.surahCount) continue;
      if (a < 1 || a > QuranSource.verseCount(s)) continue;
      marks.add((VerseRef(s, a), m[2] == 1));
    }
    if (marks.isEmpty) return null;
    return ParcelResult(
        testId: Parcel.clean(j['test'], 40),
        by: Parcel.clean(j['by'], Parcel.nameMax),
        marks: marks);
  }
}

/// What one person sends another as a file: a test with its messages, the
/// result of a test they were sent, or both (a test in return).
class Parcel {
  static const maxQuestions = 40, nameMax = 30, messageMax = 220;

  final String id;
  final String from;
  final DateTime at;
  final List<ParcelQuestion> questions;

  /// Shown before the test (or with the result, when there is no test).
  final String intro;

  /// Shown after it: most right, or most still to be strengthened.
  final String good, more;

  /// How the sender did in the test you sent them.
  final ParcelResult? reply;

  const Parcel({
    required this.id,
    required this.from,
    required this.at,
    this.questions = const [],
    this.intro = '',
    this.good = '',
    this.more = '',
    this.reply,
  });

  static String newId([Random? r]) {
    final rng = r ?? Random();
    return [for (var i = 0; i < 10; i++) rng.nextInt(36).toRadixString(36)]
        .join();
  }

  /// Text from someone else's file: plain, one paragraph, never too long.
  static String clean(Object? v, int max) {
    if (v is! String) return '';
    final s = v
        .replaceAll(RegExp(r'[\u0000-\u001f\u007f\u202a-\u202e\u2066-\u2069]'), ' ')
        .replaceAll(RegExp(r' {2,}'), ' ')
        .trim();
    return s.runes.length <= max ? s : String.fromCharCodes(s.runes.take(max));
  }

  Map<String, dynamic> toJson() => {
        'app': 'taahad',
        'kind': 'test',
        'version': 1,
        'id': id,
        'from': from,
        'at': at.toIso8601String(),
        'intro': intro,
        if (questions.isNotEmpty) ...{
          'good': good,
          'more': more,
          'questions': [for (final q in questions) q.toJson()],
        },
        if (reply != null) 'reply': reply!.toJson(),
      };

  /// Null when the file holds neither a test nor a result.
  static Parcel? fromJson(Map<String, dynamic> j) {
    if (j['kind'] != 'test') return null;
    final qs = [
      for (final q in (j['questions'] is List ? j['questions'] as List : const []).take(maxQuestions))
        if (ParcelQuestion.fromJson(q) case final x?) x
    ];
    final reply = ParcelResult.fromJson(j['reply']);
    if (qs.isEmpty && reply == null) return null;
    final id = clean(j['id'], 40);
    return Parcel(
      id: id.isEmpty ? newId() : id,
      from: clean(j['from'], nameMax),
      at: DateTime.tryParse('${j['at']}') ?? DateTime.now(),
      questions: qs,
      intro: clean(j['intro'], messageMax),
      good: clean(j['good'], messageMax),
      more: clean(j['more'], messageMax),
      reply: reply,
    );
  }
}
