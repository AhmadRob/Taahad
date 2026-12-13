import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/day.dart';
import '../core/strings.dart';
import '../models/card_state.dart';
import '../models/portion.dart';
import '../models/question.dart';
import '../models/settings.dart';
import '../models/verse_ref.dart';
import '../services/leitner.dart';
import '../services/question_generator.dart';
import '../services/reminder_service.dart';

/// Answers on one day.
class DayStat {
  final int answered;
  final int correct;
  const DayStat(this.answered, this.correct);
}

/// Accuracy for one surah inside the portion.
class SurahStat {
  final int surah;
  final int verses;
  final int seen;
  final int mastered;
  final int correct;
  final int wrong;
  const SurahStat(this.surah, this.verses, this.seen, this.mastered,
      this.correct, this.wrong);

  int get attempts => correct + wrong;
  double? get accuracy => attempts == 0 ? null : correct / attempts;
}

/// All app data. Saved on the device with shared_preferences.
class AppState extends ChangeNotifier {
  AppState._(this._prefs);

  final SharedPreferences _prefs;
  final _generator = QuestionGenerator();

  static const _kOnboarded = 'onboarded';
  static const _kSettings = 'settings';
  static const _kPortion = 'portion';
  static const _kCards = 'cards';
  static const _kHistory = 'history';

  bool onboarded = false;
  AppSettings settings = const AppSettings();
  Portion portion = const Portion();
  Map<String, CardState> cards = {};
  Map<int, DayStat> history = {};

  List<VerseRef> _portionVerses = const [];
  List<VerseRef> get portionVerses => _portionVerses;

  Strings get t => Strings(settings.lang);

  static Future<AppState> load() async {
    final prefs = await SharedPreferences.getInstance();
    final s = AppState._(prefs);
    try {
      s.onboarded = prefs.getBool(_kOnboarded) ?? false;
      final st = prefs.getString(_kSettings);
      if (st != null) s.settings = AppSettings.fromJson(jsonDecode(st));
      final p = prefs.getString(_kPortion);
      if (p != null) s.portion = Portion.fromJson(jsonDecode(p));
      final c = prefs.getString(_kCards);
      if (c != null) {
        s.cards = (jsonDecode(c) as Map<String, dynamic>).map(
            (k, v) => MapEntry(k, CardState.fromJson(v as Map<String, dynamic>)));
      }
      final h = prefs.getString(_kHistory);
      if (h != null) {
        s.history = (jsonDecode(h) as Map<String, dynamic>).map((k, v) =>
            MapEntry(int.parse(k), DayStat(v[0] as int, v[1] as int)));
      }
    } catch (e) {
      debugPrint('Could not read saved data: $e');
    }
    s._portionVerses = s.portion.expand();
    return s;
  }

  // ---- saving ------------------------------------------------------------

  Future<void> _saveCards() => _prefs.setString(_kCards,
      jsonEncode(cards.map((k, v) => MapEntry(k, v.toJson()))));

  Future<void> _saveHistory() => _prefs.setString(
      _kHistory,
      jsonEncode(history.map(
          (k, v) => MapEntry('$k', [v.answered, v.correct]))));

  Future<void> _saveSettings() =>
      _prefs.setString(_kSettings, jsonEncode(settings.toJson()));

  // ---- portion & onboarding -----------------------------------------------

  Future<void> setPortion(Portion p) async {
    portion = p;
    _portionVerses = p.expand();
    await _prefs.setString(_kPortion, jsonEncode(p.toJson()));
    notifyListeners();
  }

  Future<void> completeOnboarding() async {
    onboarded = true;
    await _prefs.setBool(_kOnboarded, true);
    notifyListeners();
  }

  /// Surahs that appear (fully or partly) in the portion.
  List<int> get portionSurahs =>
      ({for (final v in _portionVerses) v.surah}).toList()..sort();

  // ---- settings -------------------------------------------------------------

  Future<void> updateSettings(AppSettings s) async {
    final langChanged = s.lang != settings.lang;
    settings = s;
    await _saveSettings();
    notifyListeners();
    if (langChanged && settings.reminderOn) await _reschedule();
  }

  /// Turns the reminder on/off. Returns false if permission was refused.
  Future<bool> setReminder({required bool on, int? hour, int? minute}) async {
    if (on && !settings.reminderOn) {
      final ok = await ReminderService.requestPermission();
      if (!ok) return false;
    }
    settings = settings.copyWith(
        reminderOn: on, reminderHour: hour, reminderMinute: minute);
    await _saveSettings();
    notifyListeners();
    if (on) {
      await _reschedule();
    } else {
      await ReminderService.cancel();
    }
    return true;
  }

  Future<void> _reschedule() => ReminderService.scheduleDaily(
        hour: settings.reminderHour,
        minute: settings.reminderMinute,
        title: t.reminderTitle,
        body: t.reminderBody,
      );

  // ---- sessions --------------------------------------------------------------

  int get dueCount {
    final today = todayNumber();
    return _portionVerses.where((v) {
      final c = cards[v.key];
      return c != null && Leitner.isDue(c, today);
    }).length;
  }

  int get newCount =>
      _portionVerses.where((v) => !cards.containsKey(v.key)).length;

  /// Builds a session: due verses first, then new ones, then early review.
  /// Pass [only] to quiz a specific list (e.g. mistakes).
  List<Question> buildSession({List<VerseRef>? only}) {
    final verses = only ?? _portionVerses;
    if (verses.isEmpty || settings.questionTypes.isEmpty) return [];
    final today = todayNumber();

    final due = <VerseRef>[];
    final fresh = <VerseRef>[];
    final ahead = <VerseRef>[];
    for (final v in verses) {
      final c = cards[v.key];
      if (c == null) {
        fresh.add(v);
      } else if (Leitner.isDue(c, today)) {
        due.add(v);
      } else {
        ahead.add(v);
      }
    }
    due.sort((a, b) {
      final ca = cards[a.key]!, cb = cards[b.key]!;
      return ca.dueDay != cb.dueDay ? ca.dueDay - cb.dueDay : ca.box - cb.box;
    });
    fresh.shuffle();
    ahead.sort((a, b) => cards[a.key]!.dueDay - cards[b.key]!.dueDay);

    final length = only != null
        ? only.length.clamp(1, 30).toInt()
        : settings.sessionLength;
    final surahs = portionSurahs;
    final questions = <Question>[];
    for (final v in [...due, ...fresh, ...ahead]) {
      if (questions.length >= length) break;
      final q = _generator.build(v, settings.questionTypes,
          portionSurahs: surahs);
      if (q != null) questions.add(q);
    }
    questions.shuffle();
    return questions;
  }

  Future<void> recordAnswer(Question q, bool correct) async {
    final today = todayNumber();
    cards[q.anchor.key] = Leitner.review(cards[q.anchor.key], correct, today);
    final d = history[today] ?? const DayStat(0, 0);
    history[today] = DayStat(d.answered + 1, d.correct + (correct ? 1 : 0));
    notifyListeners();
    await Future.wait([_saveCards(), _saveHistory()]);
  }

  // ---- progress -------------------------------------------------------------

  int get streak {
    var day = todayNumber();
    if ((history[day]?.answered ?? 0) == 0) day--; // today not done yet
    var n = 0;
    while ((history[day]?.answered ?? 0) > 0) {
      n++;
      day--;
    }
    return n;
  }

  int get totalAnswered =>
      history.values.fold(0, (sum, d) => sum + d.answered);

  int get totalCorrect => history.values.fold(0, (sum, d) => sum + d.correct);

  double? get accuracy =>
      totalAnswered == 0 ? null : totalCorrect / totalAnswered;

  int get masteredCount => _portionVerses
      .where((v) => cards[v.key]?.isMastered ?? false)
      .length;

  /// Last [days] days, oldest first.
  List<DayStat> recentDays([int days = 7]) {
    final today = todayNumber();
    return [
      for (var d = today - days + 1; d <= today; d++)
        history[d] ?? const DayStat(0, 0)
    ];
  }

  List<SurahStat> surahStats() {
    final bySurah = <int, List<VerseRef>>{};
    for (final v in _portionVerses) {
      bySurah.putIfAbsent(v.surah, () => []).add(v);
    }
    return [
      for (final e in bySurah.entries)
        () {
          var seen = 0, mastered = 0, correct = 0, wrong = 0;
          for (final v in e.value) {
            final c = cards[v.key];
            if (c == null) continue;
            seen++;
            if (c.isMastered) mastered++;
            correct += c.correct;
            wrong += c.wrong;
          }
          return SurahStat(
              e.key, e.value.length, seen, mastered, correct, wrong);
        }()
    ]..sort((a, b) => a.surah - b.surah);
  }

  /// Verses answered wrong and not yet recovered, worst first.
  List<VerseRef> weakVerses([int limit = 30]) {
    final inPortion = _portionVerses.toSet();
    final weak = cards.entries
        .where((e) => e.value.isWeak)
        .map((e) => VerseRef.parse(e.key))
        .where(inPortion.contains)
        .toList()
      ..sort((a, b) {
        final ca = cards[a.key]!, cb = cards[b.key]!;
        return (cb.wrong - cb.correct) - (ca.wrong - ca.correct);
      });
    return weak.take(limit).toList();
  }

  /// Sample data for the web demo mode (screenshots). Not saved.
  Future<void> seedDemo({required String lang, required bool dark}) async {
    final rng = Random(42);
    final today = todayNumber();
    onboarded = true;
    settings = settings.copyWith(
        lang: lang, themeMode: dark ? ThemeMode.dark : ThemeMode.light);
    portion = const Portion(surahs: {67}, juz: {30});
    _portionVerses = portion.expand();
    cards = {};
    for (final v in _portionVerses) {
      final r = rng.nextDouble();
      if (r < 0.4) continue; // not practised yet
      final wrong = r < 0.47 ? 1 + rng.nextInt(2) : 0;
      cards[v.key] = CardState(
        box: wrong > 0 ? 1 : 1 + rng.nextInt(5),
        dueDay: r < 0.55 ? today : today + 1 + rng.nextInt(12),
        correct: 1 + rng.nextInt(4),
        wrong: wrong,
        lastDay: today - rng.nextInt(7),
      );
    }
    history = {
      for (var i = 0; i < 12; i++)
        today - i: () {
          final n = 8 + rng.nextInt(18);
          return DayStat(n, (n * (0.7 + rng.nextDouble() * 0.25)).round());
        }()
    };
    notifyListeners();
  }

  Future<void> resetProgress() async {
    cards = {};
    history = {};
    await Future.wait([_prefs.remove(_kCards), _prefs.remove(_kHistory)]);
    notifyListeners();
  }
}
