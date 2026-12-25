import 'dart:math';

import '../models/card_state.dart';

/// FSRS (Free Spaced Repetition Scheduler), version 4.5 defaults.
///
/// Each verse has a *stability* S (days until recall chance drops to 90%)
/// and a *difficulty* D (1 easy .. 10 hard). From these the app estimates
/// the chance you still remember a verse today (retrievability R).
class Fsrs {
  Fsrs._();

  static const List<double> w = [
    0.4872, 1.4003, 3.7145, 13.8206, 5.1618, 1.2298, 0.8975, 0.031, 1.6474, //
    0.1367, 1.0461, 2.1072, 0.0793, 0.3246, 1.587, 0.2272, 2.8755,
  ];

  static const double _decay = -0.5;
  static const double _factor = 19 / 81; // makes R(S, S) = 0.9

  /// Target recall chance when a verse is due.
  static const double desiredRetention = 0.9;

  /// Grades: 1 again (wrong), 3 good (right).
  static const int again = 1;
  static const int good = 3;

  /// Chance of recall after [elapsedDays] for stability [s].
  static double retrievability(double elapsedDays, double s) =>
      pow(1 + _factor * max(0, elapsedDays) / s, _decay).toDouble();

  /// Days until recall chance falls to [desiredRetention].
  static int intervalDays(double s) {
    final days = s / _factor * (pow(desiredRetention, 1 / _decay) - 1);
    return days.round().clamp(1, 3650).toInt();
  }

  static double _d0(int g) => (w[4] - (g - 3) * w[5]).clamp(1.0, 10.0).toDouble();

  static double _nextD(double d, int g) {
    final dPrime = d - w[6] * (g - 3);
    return (w[7] * _d0(3) + (1 - w[7]) * dPrime).clamp(1.0, 10.0).toDouble();
  }

  static double _recallS(double d, double s, double r, int g) =>
      s *
      (exp(w[8]) *
              (11 - d) *
              pow(s, -w[9]) *
              (exp(w[10] * (1 - r)) - 1) *
              (g == 2 ? w[15] : 1) *
              (g == 4 ? w[16] : 1) +
          1);

  /// Never above [s]: on a very weak verse the plain formula could give more
  /// than there was, and a mistake must not make a verse stronger.
  static double _forgetS(double d, double s, double r) => min(
      s,
      w[11] * pow(d, -w[12]) * (pow(s + 1, w[13]) - 1) * exp(w[14] * (1 - r)));

  /// Updates a verse after one answer on [today] (a day number).
  static CardState review(CardState? card, bool correct, int today) {
    final g = correct ? good : again;
    double s, d;
    if (card == null) {
      s = w[g - 1];
      d = _d0(g);
    } else {
      final elapsed = (today - card.lastDay).toDouble();
      final r = retrievability(elapsed, card.stability);
      d = _nextD(card.difficulty, g);
      if (elapsed < 1) {
        // Again on the same day: a right answer adds nothing (cramming can't
        // build memory); a wrong one still counts.
        s = correct
            ? card.stability
            : _forgetS(d, card.stability, r);
      } else if (correct) {
        // Reviewed before it was due (a drill, a surah test): it counts only
        // for the part of the gap you actually waited. On or after the due
        // day it counts in full. So daily drilling can't fake "mastered";
        // mastered means you still knew it after a real gap.
        final full = _recallS(card.difficulty, card.stability, r, g);
        final scheduled = card.dueDay - card.lastDay;
        final part =
            scheduled <= 0 ? 1.0 : min(1.0, elapsed / scheduled);
        s = card.stability + (full - card.stability) * part;
      } else {
        s = _forgetS(d, card.stability, r);
      }
    }
    s = s.clamp(0.1, 36500.0).toDouble();
    return CardState(
      stability: s,
      difficulty: d,
      // A wrong answer comes back in the next session today. A right one
      // never pulls the next revision earlier than it already was.
      dueDay: correct
          ? max(today + intervalDays(s),
              card != null && card.lastCorrect ? card.dueDay : 0)
          : today,
      correct: (card?.correct ?? 0) + (correct ? 1 : 0),
      wrong: (card?.wrong ?? 0) + (correct ? 0 : 1),
      lastDay: today,
      lastCorrect: correct,
    );
  }

  static bool isDue(CardState card, int today) => card.dueDay <= today;
}
