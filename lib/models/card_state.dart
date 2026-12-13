/// Revision state of one verse (Leitner box system).
class CardState {
  final int box; // 1 (weak) .. 5 (mastered)
  final int dueDay; // day number when it should be revised again
  final int correct;
  final int wrong;
  final int lastDay;

  const CardState({
    required this.box,
    required this.dueDay,
    required this.correct,
    required this.wrong,
    required this.lastDay,
  });

  int get attempts => correct + wrong;
  bool get isMastered => box >= 4;
  bool get isWeak => wrong > 0 && box <= 2;

  Map<String, dynamic> toJson() =>
      {'b': box, 'd': dueDay, 'c': correct, 'w': wrong, 'l': lastDay};

  factory CardState.fromJson(Map<String, dynamic> j) => CardState(
        box: j['b'] as int,
        dueDay: j['d'] as int,
        correct: j['c'] as int,
        wrong: j['w'] as int,
        lastDay: j['l'] as int,
      );
}
