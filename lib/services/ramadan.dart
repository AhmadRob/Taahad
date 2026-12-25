import 'package:hijri/hijri_calendar.dart';

import '../core/day.dart';
import 'prayer.dart';

/// Ramadan by the Umm al-Qura calendar: its first day and how many days.
class Ramadan {
  const Ramadan(this.start, this.days);
  final DateTime start;
  final int days;
  int get firstDay => dayNumber(start);

  /// The one going on, or the next, and the one after it.
  static List<Ramadan> from(DateTime now) {
    final h = HijriCalendar.fromDate(now);
    final first = h.hMonth > 9 ? h.hYear + 1 : h.hYear;
    return [
      for (final y in [first, first + 1])
        Ramadan(h.hijriToGregorian(y, 9, 1), h.getDaysInMonth(y, 9))
    ];
  }

  /// Fajr and Maghrib of the day before and of every day of it, as
  /// "fajr,maghrib" clock times joined by ';', for the timer widget.
  String timesIn(PrayerCity city) => [
        for (var i = -1; i < days; i++)
          () {
            final t = prayerTimesFor(
                city, DateTime(start.year, start.month, start.day + i));
            return '${t[Prayer.fajr]!.millisecondsSinceEpoch},'
                '${t[Prayer.maghrib]!.millisecondsSinceEpoch}';
          }()
      ].join(';');
}

/// The night whose Taraweeh comes next (1..30), or null outside Ramadan. A
/// night comes before its day, so from the morning on it is tomorrow's: the
/// first Taraweeh is prayed the evening before the first fast.
int? ramadanNight([DateTime? at]) {
  final now = (at ?? DateTime.now()).subtract(const Duration(hours: 4));
  final h = HijriCalendar.fromDate(DateTime(now.year, now.month, now.day + 1));
  return h.hMonth == 9 ? h.hDay : null;
}
