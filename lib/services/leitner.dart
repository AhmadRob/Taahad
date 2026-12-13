import '../models/card_state.dart';

/// Simple spaced repetition: right answers move a verse up a box and
/// push its next revision further away; a wrong answer sends it back to box 1.
class Leitner {
  Leitner._();

  static const int maxBox = 5;

  /// Days until the next revision, by box.
  static const Map<int, int> intervalDays = {1: 1, 2: 3, 3: 7, 4: 14, 5: 30};

  static CardState review(CardState? card, bool correct, int today) {
    final box = card?.box ?? 1;
    if (correct) {
      final next = box >= maxBox ? maxBox : box + 1;
      return CardState(
        box: next,
        dueDay: today + intervalDays[next]!,
        correct: (card?.correct ?? 0) + 1,
        wrong: card?.wrong ?? 0,
        lastDay: today,
      );
    }
    // Wrong: back to box 1 and due again today, so it comes back soon.
    return CardState(
      box: 1,
      dueDay: today,
      correct: card?.correct ?? 0,
      wrong: (card?.wrong ?? 0) + 1,
      lastDay: today,
    );
  }

  static bool isDue(CardState card, int today) => card.dueDay <= today;
}
