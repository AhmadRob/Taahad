import '../services/fsrs.dart';

/// Memory state of one verse (FSRS).
class CardState {
  final double stability; // days until recall chance falls to 90%
  final double difficulty; // 1 easy .. 10 hard
  final int dueDay; // day number of the next revision
  final int correct;
  final int wrong;
  final int lastDay;
  final bool lastCorrect;

  const CardState({
    required this.stability,
    required this.difficulty,
    required this.dueDay,
    required this.correct,
    required this.wrong,
    required this.lastDay,
    this.lastCorrect = true,
  });

  int get attempts => correct + wrong;

  /// Estimated chance you remember this verse on [today].
  double retrievability(int today) =>
      Fsrs.retrievability((today - lastDay).toDouble(), stability);

  /// Well-anchored: holds for three weeks or more.
  bool get isMastered => stability >= 21;

  /// Missed recently and not yet recovered.
  bool get isWeak => wrong > 0 && (!lastCorrect || stability < 3);

  Map<String, dynamic> toJson() => {
        's': double.parse(stability.toStringAsFixed(3)),
        'df': double.parse(difficulty.toStringAsFixed(3)),
        'd': dueDay,
        'c': correct,
        'w': wrong,
        'l': lastDay,
        'lc': lastCorrect,
      };

  /// Reads both the FSRS format and the older box format (v1.0).
  factory CardState.fromJson(Map<String, dynamic> j) {
    final box = j['b'] as int?;
    const oldIntervals = {1: 1.0, 2: 3.0, 3: 7.0, 4: 14.0, 5: 30.0};
    return CardState(
      stability: (j['s'] as num?)?.toDouble() ?? oldIntervals[box ?? 1]!,
      difficulty: (j['df'] as num?)?.toDouble() ?? 5.0,
      dueDay: j['d'] as int,
      correct: j['c'] as int,
      wrong: j['w'] as int,
      lastDay: j['l'] as int,
      lastCorrect: j['lc'] as bool? ?? (box == null || box > 1),
    );
  }
}
