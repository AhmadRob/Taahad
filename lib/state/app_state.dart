import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/day.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/hadiths.dart';
import '../data/quran_source.dart';
import '../data/tafsir_data.dart';
import '../models/card_state.dart';
import '../models/parcel.dart';
import '../models/portion.dart';
import '../models/question.dart';
import '../models/settings.dart';
import '../models/verse_ref.dart';
import '../services/fsrs.dart';
import '../services/home_widget.dart';
import '../services/prayer.dart';
import '../services/question_generator.dart';
import '../services/ramadan.dart';
import '../services/recitation.dart';
import '../services/reminder_service.dart';
import '../services/similar_verses.dart';

/// Memory level of a verse or a page, strongest last.
enum MemoryLevel { fresh, weak, steady, mastered }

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
  static const _kFresh = 'cards_fresh';
  static const _kHistory = 'history';
  static const _kKahf = 'kahfDay';
  static const _kGuide = 'guide';
  static const _kLastPage = 'lastPage';
  static const _kMushafColours = 'mushafColours';
  static const _kReading = 'reading';
  static const _kReadingNow = 'reading_now';
  static const _kAskedOffline = 'askedOffline';
  static const _kBookmarks = 'bookmarks';
  static const _kReaderScale = 'readerScale';
  static const _kWordMisses = 'wordMisses';
  static const _kCycle = 'cycleDays';
  static const _kReciter = 'reciter';
  static const _kTafsir = 'tafsir_';
  static const _kName = 'userName';
  static const _kParcels = 'parcels';
  static const _kKhatma = 'khatma';
  static const _kNewHifz = 'newHifz';
  static const _kPrayer = 'prayer';

  bool onboarded = false;
  AppSettings settings = const AppSettings();
  Portion portion = const Portion();
  Map<String, CardState> cards = {};
  Map<int, DayStat> history = {};

  /// Day number of the last Friday the user marked Al-Kahf as read.
  int kahfDoneDay = -1;

  /// First-time guide: 0..2 = the step showing now, 3 = finished or skipped.
  int guideStep = 3;

  /// Mushaf reader: last page read (0 = not opened yet) and memory colours.
  int lastPage = 0;
  /// The memory lens. Its own notifier, so turning it on redraws the page
  /// and nothing else.
  final lens = ValueNotifier<bool>(true);
  bool get mushafColours => lens.value;

  /// Goes up whenever a verse's memory may have changed.
  int levelStamp = 0;

  /// Saved verses, newest first.
  List<VerseRef> bookmarks = [];

  /// Reader text size. 1.0 = the exact printed page.
  double readerScale = 1.0;

  /// Words revealed while testing yourself in the Mushaf ("s:a:i" -> times).
  Map<String, int> wordMisses = {};

  /// Revise the whole portion every N days (0 = off).
  int cycleDays = 0;

  /// EveryAyah folder of the chosen reciter.
  String reciter = 'Alafasy_128kbps';

  /// Khatma: days (0 = none), the day it started, pages read so far.
  int khatmaDays = 0;
  int khatmaStartDay = 0;
  Set<int> khatmaRead = {};

  /// Reading in the Mushaf, per day: pages read (stayed long enough to
  /// read them), letters of those pages, and seconds spent reading.
  Map<int, ReadingDay> reading = {};

  /// New memorization: next verse to learn in each surah.
  Map<int, int> newHifzNext = {};

  /// Prayer times: city index (-1 = not set), reminder before each prayer.
  int prayerCity = -1;
  bool prayerReminder = false;
  int prayerLead = 10; // minutes before

  List<VerseRef> _portionVerses = const [];
  List<VerseRef> get portionVerses => _portionVerses;

  Strings get t => Strings(settings.lang);

  static Future<AppState> load() async {
    final prefs = await SharedPreferences.getInstance();
    final s = AppState._(prefs);
    try {
      s.onboarded = prefs.getBool(_kOnboarded) ?? false;
      s.kahfDoneDay = prefs.getInt(_kKahf) ?? -1;
      // People who used the app before the guide existed don't need it.
      s.guideStep = prefs.getInt(_kGuide) ?? (s.onboarded ? 3 : 0);
      s.lastPage = prefs.getInt(_kLastPage) ?? 0;
      s.lens.value = prefs.getBool(_kMushafColours) ?? true;
      s.readerScale = prefs.getDouble(_kReaderScale) ?? 1.0;
      s.cycleDays = prefs.getInt(_kCycle) ?? 0;
      s.reciter = prefs.getString(_kReciter) ?? 'Alafasy_128kbps';
      Recitation.reciter = s.reciter;
      try {
        s.wordMisses = Map<String, int>.from(
            jsonDecode(prefs.getString(_kWordMisses) ?? '{}') as Map);
        final rd = jsonDecode(prefs.getString(_kReading) ?? '{}') as Map;
        s.reading = {
          for (final e in rd.entries)
            int.parse(e.key as String):
                ReadingDay.fromJson(e.value as Map<String, dynamic>)
        };
        final rn = jsonDecode(prefs.getString(_kReadingNow) ?? '{}') as Map;
        for (final e in rn.entries) {
          s.reading[int.parse(e.key as String)] =
              ReadingDay.fromJson(e.value as Map<String, dynamic>);
        }
        final k = jsonDecode(prefs.getString(_kKhatma) ?? '{}') as Map;
        s.khatmaDays = (k['d'] as int?) ?? 0;
        s.khatmaStartDay = (k['s'] as int?) ?? 0;
        s.khatmaRead = {...((k['r'] as List?) ?? const []).cast<int>()};
        final pr = jsonDecode(prefs.getString(_kPrayer) ?? '{}') as Map;
        s.prayerCity = (pr['c'] as int?) ?? -1;
        s.prayerReminder = (pr['on'] as bool?) ?? false;
        s.prayerLead = (pr['m'] as int?) ?? 10;
        s.newHifzNext = {
          for (final e in (jsonDecode(prefs.getString(_kNewHifz) ?? '{}') as Map).entries)
            int.parse(e.key as String): e.value as int
        };
      } catch (_) {}
      s.bookmarks = [
        for (final k in prefs.getStringList(_kBookmarks) ?? const <String>[])
          VerseRef.parse(k)
      ];
      final st = prefs.getString(_kSettings);
      if (st != null) s.settings = AppSettings.fromJson(jsonDecode(st));
      final p = prefs.getString(_kPortion);
      if (p != null) s.portion = Portion.fromJson(jsonDecode(p));
      final c = prefs.getString(_kCards);
      if (c != null) {
        s.cards = (jsonDecode(c) as Map<String, dynamic>).map(
            (k, v) => MapEntry(k, CardState.fromJson(v as Map<String, dynamic>)));
      }
      final f = prefs.getString(_kFresh);
      if (f != null) {
        for (final e in (jsonDecode(f) as Map<String, dynamic>).entries) {
          final card = CardState.fromJson(e.value as Map<String, dynamic>);
          s.cards[e.key] = card;
          s._fresh[e.key] = card;
        }
      }
      final h = prefs.getString(_kHistory);
      if (h != null) {
        s.history = (jsonDecode(h) as Map<String, dynamic>).map((k, v) =>
            MapEntry(int.parse(k), DayStat(v[0] as int, v[1] as int)));
      }
    } catch (e) {
      debugPrint('Could not read saved data: $e');
    }
    s._portionVerses = s._expand();
    return s;
  }

  // ---- saving ------------------------------------------------------------

  /// Up to 6236 cards: written out a few hundred at a time, so that a finger
  /// already scrolling the next screen is never held up.
  Future<void> _saveCards() async {
    final mine = ++_saving;
    final out = StringBuffer('{');
    var n = 0;
    for (final k in cards.keys.toList()) {
      final c = cards[k];
      if (c == null) continue;
      if (n > 0) out.write(',');
      out.write('"$k":${jsonEncode(c.toJson())}');
      if (++n % 300 == 0) {
        await Future<void>.delayed(Duration.zero);
        if (mine != _saving) return; // a newer save, or a reset
      }
    }
    out.write('}');
    await _prefs.setString(_kCards, out.toString());
  }

  int _saving = 0;

  Future<void> _saveHistory() => _prefs.setString(
      _kHistory,
      jsonEncode(history.map(
          (k, v) => MapEntry('$k', [v.answered, v.correct]))));

  Future<void> _saveSettings() =>
      _prefs.setString(_kSettings, jsonEncode(settings.toJson()));

  // ---- portion & onboarding -----------------------------------------------

  Future<void> setPortion(Portion p) async {
    portion = p;
    _portionVerses = _expand();
    await _prefs.setString(_kPortion, jsonEncode(p.toJson()));
    notifyListeners();
  }

  Future<void> completeOnboarding() async {
    onboarded = true;
    await _prefs.setBool(_kOnboarded, true);
    notifyListeners();
  }

  /// The portion, plus the surah being memorized now (if any).
  List<VerseRef> _expand() {
    final list = portion.expand();
    final m = settings.memorizing;
    if (m < 1 || m > 114) return list;
    final have = list.toSet();
    return [
      ...list,
      for (var a = 1; a <= QuranSource.verseCount(m); a++)
        if (!have.contains(VerseRef(m, a))) VerseRef(m, a)
    ];
  }

  Future<void> setMemorizing(int surah) async {
    settings = settings.copyWith(memorizing: surah);
    _portionVerses = _expand();
    await _saveSettings();
    notifyListeners();
    await refreshToday();
  }

  /// Verses of the surah being memorized now.
  List<VerseRef> get memorizingVerses => settings.memorizing == 0
      ? const []
      : [
          for (var a = 1; a <= QuranSource.verseCount(settings.memorizing); a++)
            VerseRef(settings.memorizing, a)
        ];

  // ---- Mushaf reader ----------------------------------------------------------

  /// Where the reader opens: the last page read, else the portion's start.
  int get readerPage {
    if (lastPage >= 1 && lastPage <= 604) return lastPage;
    if (_portionVerses.isEmpty) return 1;
    final v = _portionVerses.first;
    return QuranSource.page(v.surah, v.ayah);
  }

  Future<void> setLastPage(int page) async {
    lastPage = page;
    await _prefs.setInt(_kLastPage, page);
    // No notify: the reader keeps its own page; avoids rebuilding the tabs.
  }

  Future<void> setReaderScale(double v) async {
    readerScale = (v * 10).round() / 10;
    await _prefs.setDouble(_kReaderScale, readerScale);
    notifyListeners();
  }

  // ---- word mistakes (test yourself in the Mushaf) ------------------------

  int wordMissCount(VerseRef v, int i) => wordMisses['${v.key}:$i'] ?? 0;

  Future<void> addWordMiss(VerseRef v, int i) async {
    final k = '${v.key}:$i';
    wordMisses[k] = (wordMisses[k] ?? 0) + 1;
    await _prefs.setString(_kWordMisses, jsonEncode(wordMisses));
    notifyListeners();
  }

  // ---- revision cycle -----------------------------------------------------

  Future<void> setCycleDays(int d) async {
    cycleDays = d;
    await _prefs.setInt(_kCycle, d);
    notifyListeners();
    await refreshToday();
  }

  /// Questions a day: the daily goal, or more if the cycle needs it.
  int get dailyTarget {
    if (cycleDays <= 0 || _portionVerses.isEmpty) return settings.sessionLength;
    final need = (_portionVerses.length / cycleDays).ceil();
    return need.clamp(settings.sessionLength, 80).toInt();
  }

  // ---- reciter --------------------------------------------------------------

  Future<void> setReciter(String folder) async {
    reciter = folder;
    Recitation.reciter = folder;
    await _prefs.setString(_kReciter, folder);
    notifyListeners();
  }

  // ---- name, and tests from friends ------------------------------------------

  /// How the user is named in what they send. Empty until they say.
  String get userName => _prefs.getString(_kName) ?? '';

  Future<void> setUserName(String name) async {
    await _prefs.setString(_kName, Parcel.clean(name, Parcel.nameMax));
    notifyListeners();
  }

  /// What friends sent, newest first, with the user's own marks once solved.
  List<(Parcel, ParcelResult?)> get parcels {
    final out = <(Parcel, ParcelResult?)>[];
    for (final e in _prefs.getStringList(_kParcels) ?? const <String>[]) {
      try {
        final j = jsonDecode(e) as Map<String, dynamic>;
        final p = Parcel.fromJson(j['p'] as Map<String, dynamic>);
        if (p != null) out.add((p, ParcelResult.fromJson(j['r'])));
      } catch (_) {}
    }
    return out;
  }

  Future<void> _saveParcels(List<(Parcel, ParcelResult?)> list) async {
    await _prefs.setStringList(_kParcels, [
      for (final (p, r) in list.take(30))
        jsonEncode({'p': p.toJson(), if (r != null) 'r': r.toJson()})
    ]);
    notifyListeners();
  }

  /// Keeps [p]; opening the same file again keeps the first result.
  Future<void> keepParcel(Parcel p, {ParcelResult? result}) {
    final list = parcels;
    final i = list.indexWhere((e) => e.$1.id == p.id);
    final old = i < 0 ? null : list.removeAt(i).$2;
    return _saveParcels([(p, result ?? old), ...list]);
  }

  Future<void> removeParcel(String id) =>
      _saveParcels(parcels.where((e) => e.$1.id != id).toList());

  bool inPortion(VerseRef v) =>
      _kept('set', () => _portionVerses.toSet()).contains(v);

  // ---- tafsir ---------------------------------------------------------------

  /// The book last chosen, kept apart for Arabic and English.
  String get tafsirBook {
    final last = _prefs.getString('$_kTafsir${settings.lang}');
    // A book the app no longer has gives way to the first one.
    return TafsirData.books.any((b) => b.id == last)
        ? last!
        : settings.lang == 'ar'
            ? 'muyassar'
            : 'enmukhtasar';
  }

  Future<void> setTafsirBook(String id) {
    final saved = _prefs.setString('$_kTafsir${settings.lang}', id);
    notifyListeners(); // the verses beside this one stand ready too
    return saved;
  }

  // ---- khatma ---------------------------------------------------------------

  // ---- prayer times ---------------------------------------------------------

  PrayerCity? get city =>
      prayerCity >= 0 && prayerCity < prayerCities.length ? prayerCities[prayerCity] : null;

  /// Returns false if notifications are not allowed.
  Future<bool> setPrayer({int? city, bool? reminder, int? lead}) async {
    if (reminder == true && !await ReminderService.requestPermission()) {
      return false;
    }
    if (city != null) prayerCity = city;
    if (reminder != null) prayerReminder = reminder;
    if (lead != null) prayerLead = lead;
    await _prefs.setString(_kPrayer,
        jsonEncode({'c': prayerCity, 'on': prayerReminder, 'm': prayerLead}));
    notifyListeners();
    await _schedulePrayer();
    if (city != null) await HomeWidget.update(_prefs, _ramadanWidget());
    return true;
  }

  /// The Ramadan timer counts by itself: it gets the dates of two years and
  /// the times of a whole Ramadan, so the app need not be opened for it.
  Map<String, String> _ramadanWidget() {
    final next = Ramadan.from(DateTime.now());
    final c = city;
    return {
      'widget_lang': settings.lang,
      'widget_ramadan':
          next.map((r) => '${r.firstDay},${r.days}').join(';'),
      'widget_ramadan_times': c == null ? '' : next.first.timesIn(c),
      'widget_ramadan_city': c == null ? '' : (t.isAr ? c.ar : c.en),
    };
  }

  /// Short "before prayer" revision reminders for the next three days.
  Future<void> _schedulePrayer() async {
    final ids = [for (var i = 0; i < 15; i++) 300 + i];
    final c = city;
    if (!prayerReminder || c == null) {
      return ReminderService.replaceOnce(ids, const []);
    }
    final now = DateTime.now();
    final list = <DatedReminder>[];
    for (var d = 0; d < 3; d++) {
      final times = prayerTimesFor(c, DateTime(now.year, now.month, now.day + d));
      var i = 0;
      for (final e in times.entries) {
        list.add(DatedReminder(
          300 + d * 5 + i,
          e.value.subtract(Duration(minutes: prayerLead)),
          t.beforePrayerTitle(e.key),
          t.beforePrayerBody,
        ));
        i++;
      }
    }
    await ReminderService.replaceOnce(ids, list);
  }

  /// A summary of progress for a teacher: no answers, just levels.
  Map<String, dynamic> studentReport(String name) {
    final byPage = portionByPage;
    final today = todayNumber();
    return {
      'app': 'taahad',
      'kind': 'student',
      'version': 1,
      'name': name,
      'date': DateTime.now().toIso8601String(),
      'portion': t.portionSummary(portion),
      'verses': _portionVerses.length,
      'retention': retention,
      'mastered': masteredCount,
      'streak': streak,
      'week': [
        for (var d = today - 6; d <= today; d++) history[d]?.answered ?? 0
      ],
      'pages': {
        for (final e in byPage.entries) '${e.key}': levelOfVerses(e.value).index
      },
    };
  }

  int newHifzStart(int surah) => newHifzNext[surah] ?? 1;

  /// A chunk was learned: move on, and keep the surah in daily revision.
  Future<void> learnedChunk(int surah, int nextAyah) async {
    newHifzNext[surah] = nextAyah;
    await _prefs.setString(_kNewHifz,
        jsonEncode({for (final e in newHifzNext.entries) '${e.key}': e.value}));
    if (settings.memorizing != surah) await setMemorizing(surah);
    notifyListeners();
  }

  bool get khatmaActive => khatmaDays > 0;

  /// Juz whose pages have all been read in this khatma, counted from 0.
  Set<int> get khatmaJuz => {
        for (var j = 0; j < 30; j++)
          if (_juzPages(j + 1).every(khatmaRead.contains)) j
      };

  static final _juzPageCache = <int, Set<int>>{};
  static Set<int> _juzPages(int j) => _juzPageCache[j] ??= {
        for (final e in QuranSource.juzRanges(j).entries)
          for (var a = e.value[0]; a <= e.value[1]; a++)
            QuranSource.page(e.key, a)
      };

  Future<void> _saveKhatma() => _prefs.setString(_kKhatma,
      jsonEncode({'d': khatmaDays, 's': khatmaStartDay, 'r': khatmaRead.toList()}));

  Future<void> startKhatma(int days) async {
    khatmaDays = days;
    khatmaStartDay = todayNumber();
    khatmaRead = {};
    await _saveKhatma();
    notifyListeners();
  }

  Future<void> stopKhatma() async {
    khatmaDays = 0;
    khatmaRead = {};
    await _saveKhatma();
    notifyListeners();
  }

  /// Time spent on a Mushaf page. Counts as reading only if it was long
  /// enough to read the page; a quick swipe past is only "seen".
  Future<void> addReading(int page, int seconds) async {
    if (seconds < 3) return;
    final today = todayNumber();
    final d = reading[today] ?? ReadingDay();
    d.seconds += seconds.clamp(0, 600).toInt();
    final read = seconds >= QuranSource.readSecondsFor(page);
    if (read && d.pages.add(page)) {
      d.letters += QuranSource.lettersOnPage(page);
    }
    final firstToday = !reading.containsKey(today);
    reading[today] = d;
    if (read && khatmaActive && khatmaRead.add(page)) await _saveKhatma();
    // The days before are written once, on the first page of a new day.
    if (firstToday) {
      await _prefs.setString(_kReading,
          jsonEncode({for (final e in reading.entries) '${e.key}': e.value.toJson()}));
    }
    await _prefs.setString(
        _kReadingNow, jsonEncode({'$today': d.toJson()}));
    notifyListeners();
  }

  int get pagesReadTotal =>
      reading.values.fold(0, (a, d) => a + d.pages.length);
  int get lettersReadTotal => reading.values.fold(0, (a, d) => a + d.letters);
  int get readingSecondsTotal =>
      reading.values.fold(0, (a, d) => a + d.seconds);
  ReadingDay get readingToday => reading[todayNumber()] ?? ReadingDay();

  /// Whether the reader has offered to save the whole Mushaf once.
  bool get askedOffline => _prefs.getBool(_kAskedOffline) ?? false;
  Future<void> setAskedOffline() => _prefs.setBool(_kAskedOffline, true);

  Future<void> markPageRead(int page) async {
    if (!khatmaActive || !khatmaRead.add(page)) return;
    await _saveKhatma();
    notifyListeners();
  }

  int get khatmaPagesPerDay => (604 / khatmaDays).ceil();

  /// Day of the khatma, from 1.
  int get khatmaDay => (todayNumber() - khatmaStartDay + 1).clamp(1, 9999).toInt();

  /// Pages the plan expects read by the end of today.
  int get khatmaTargetToday =>
      (khatmaPagesPerDay * khatmaDay).clamp(0, 604).toInt();

  /// First page not read yet.
  int get khatmaNextPage {
    for (var p = 1; p <= 604; p++) {
      if (!khatmaRead.contains(p)) return p;
    }
    return 604;
  }

  bool isBookmarked(VerseRef v) => bookmarks.contains(v);

  Future<void> toggleBookmark(VerseRef v) async {
    if (!bookmarks.remove(v)) bookmarks.insert(0, v);
    await _prefs.setStringList(_kBookmarks, [for (final b in bookmarks) b.key]);
    notifyListeners();
  }

  Future<void> setMushafColours(bool on) async {
    lens.value = on;
    await _prefs.setBool(_kMushafColours, on);
  }

  // ---- first-time guide ---------------------------------------------------

  bool get guideActive => guideStep < 3;

  Future<void> advanceGuide() async {
    if (!guideActive) return;
    guideStep++;
    await _prefs.setInt(_kGuide, guideStep);
    notifyListeners();
  }

  Future<void> skipGuide() async {
    guideStep = 3;
    await _prefs.setInt(_kGuide, guideStep);
    notifyListeners();
  }

  /// Surahs that appear (fully or partly) in the portion.
  List<int> get portionSurahs =>
      ({for (final v in _portionVerses) v.surah}).toList()..sort();

  // ---- settings -------------------------------------------------------------

  /// While a slider moves, [save] is false: shown at once, written at the end.
  Future<void> updateSettings(AppSettings s, {bool save = true}) async {
    final langChanged = s.lang != settings.lang;
    settings = s;
    if (save) {
      await _saveSettings();
    }
    notifyListeners();
    if (langChanged) await _rescheduleAll();
  }

  /// Daily revision reminder. Returns false if permission was refused.
  Future<bool> setReminder({required bool on, int? hour, int? minute}) async {
    // Always asked: permission may have been taken back since.
    if (on) {
      final ok = await ReminderService.requestPermission();
      if (!ok) return false;
    }
    settings = settings.copyWith(
        reminderOn: on, reminderHour: hour, reminderMinute: minute);
    await _saveSettings();
    notifyListeners();
    await _scheduleDaily();
    return true;
  }

  /// Friday Al-Kahf reminder. Returns false if permission was refused.
  Future<bool> setFridayReminder(bool on) async {
    // Always asked: permission may have been taken back since.
    if (on) {
      final ok = await ReminderService.requestPermission();
      if (!ok) return false;
    }
    settings = settings.copyWith(fridayReminder: on);
    await _saveSettings();
    notifyListeners();
    await _scheduleFriday();
    return true;
  }

  Future<void> _rescheduleAll() async {
    await _scheduleDaily();
    await _scheduleFriday();
  }

  /// One reminder for each of the next 14 days, each with a hadith.
  /// Today is skipped once today's revision is done, so nobody is reminded
  /// of something they already did.
  Future<void> _scheduleDaily() {
    final now = DateTime.now();
    final today = todayNumber();
    final list = <DatedReminder>[];
    if (settings.reminderOn) {
      for (var i = 0; i < ReminderService.dailyDays; i++) {
        if (i == 0 && doneToday) continue;
        final day = DateTime(now.year, now.month, now.day + i,
            settings.reminderHour, settings.reminderMinute);
        list.add(DatedReminder(
          ReminderService.dailyBase + i + 1,
          day,
          t.reminderTitle,
          t.hadithLine(Hadiths.forDay(today + i)),
        ));
      }
    }
    return ReminderService.replaceOnce(ReminderService.dailyIds, list);
  }

  /// When the next daily reminder is due, or null.
  DateTime? get nextDailyReminder {
    if (!settings.reminderOn) return null;
    final now = DateTime.now();
    for (var i = 0; i < ReminderService.dailyDays; i++) {
      if (i == 0 && doneToday) continue;
      final at = DateTime(now.year, now.month, now.day + i,
          settings.reminderHour, settings.reminderMinute);
      if (at.isAfter(now)) return at;
    }
    return null;
  }

  /// Sets every reminder again (after a permission changed).
  Future<void> rescheduleReminders() async {
    await _rescheduleAll();
    await _schedulePrayer();
  }

  /// Called when the app opens and after every session: reminders and the
  /// home-screen widget follow today's state.
  Future<void> refreshToday() async {
    await settle();
    try {
      await _rescheduleAll();
      await _schedulePrayer();
    } catch (e) {
      debugPrint('Reminders not updated: $e');
    }
    // Up to 23 pages for the widget's grid, spread over the portion.
    final byPage = portionByPage;
    var pages = byPage.keys.toList();
    if (pages.length > 23) {
      final step = pages.length / 23;
      pages = [for (var i = 0; i < 23; i++) pages[(i * step).floor()]];
    }
    final strip = onboarded
        ? pages
            .map((pg) => switch (levelOfPage(pg)) {
                  MemoryLevel.mastered => 'm',
                  MemoryLevel.steady => 's',
                  MemoryLevel.weak => 'w',
                  MemoryLevel.fresh => 'f',
                })
            .join()
        : '';
    final r = retention;
    // Surahs with verses that need work, most first.
    final weakBySurah = <int, int>{};
    if (onboarded) {
      for (final v in portionVerses) {
        if (levelOf(v) == MemoryLevel.weak) {
          weakBySurah.update(v.surah, (n) => n + 1, ifAbsent: () => 1);
        }
      }
    }
    final weakList = weakBySurah.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final now = todayNumber();
    await HomeWidget.update(_prefs, {
      ..._ramadanWidget(),
      'widget_day': '$now',
      'widget_share': todayShare.toStringAsFixed(3),
      'widget_count': t.widgetOf(versesToday, todayTotal),
      'widget_count_zero': t.widgetOf(0, dailyTarget),
      'widget_count_label': t.widgetVersesToday,
      'widget_days': history.entries
          .where((e) => e.value.answered > 0 && e.key > now - 14)
          .map((e) => e.key)
          .join(','),
      'widget_chain_title': t.weekChain,
      'widget_streak': t.daysLinked(streak),
      'widget_met': t.dotsMet,
      'widget_day_names': t.weekDays.join(','),
      'widget_title': t.todaysRevision,
      'widget_line': !onboarded
          ? t.tagline
          : doneToday
              ? t.doneTodayTitle
              : todaySize == 0
                  ? t.allCaughtUp
                  : t.todayDueLine(todaySize),
      'widget_ret': r == null ? '—' : t.percent(r),
      'widget_ret_label': t.widgetRetention,
      'widget_strip': strip,
      'widget_weak_title': t.weakSurahs(weakList.length),
      'widget_weak_empty': t.widgetWeakEmpty,
      'widget_weak': weakList
          .take(5)
          .map((e) => '${t.surahName(e.key)}|${t.verseCount(e.value)}')
          .join('\n'),
    });
  }

  /// Friday 10:00: read Al-Kahf.
  Future<void> _scheduleFriday() => ReminderService.replace(
        [ReminderService.fridayId],
        !settings.fridayReminder
            ? const []
            : [
                WeeklyReminder(ReminderService.fridayId, DateTime.friday, 10, 0,
                    t.fridayTitle, t.hadithLine(Hadiths.kahf)),
              ],
      );

  // ---- Friday ------------------------------------------------------------------

  /// Demo mode can force Friday for screenshots.
  bool forceFriday = false;

  bool get isFriday =>
      forceFriday || DateTime.now().weekday == DateTime.friday;

  bool get kahfDoneToday => kahfDoneDay == todayNumber();

  Future<void> markKahfRead() async {
    kahfDoneDay = todayNumber();
    await _prefs.setInt(_kKahf, kahfDoneDay);
    notifyListeners();
  }

  // ---- sessions --------------------------------------------------------------

  int get dueCount => _kept('due', () {
        final today = todayNumber();
        return _portionVerses.where((v) {
          final c = cards[v.key];
          return c != null && Fsrs.isDue(c, today);
        }).length;
      });

  int get newCount => _kept('new',
      () => _portionVerses.where((v) => !cards.containsKey(v.key)).length);

  /// What is counted over the whole portion (up to 6236 verses) is counted
  /// once, and kept until an answer, another portion or another day.
  final _keep = <String, Object?>{};
  Object? _keepOf;
  T _kept<T>(String name, T Function() count) {
    final now = (levelStamp, todayNumber(), identityHashCode(_portionVerses));
    if (now != _keepOf) {
      _keep.clear();
      _keepOf = now;
    }
    if (!_keep.containsKey(name)) _keep[name] = count();
    return _keep[name] as T;
  }

  /// Builds a session: due verses first, then new ones, then early review.
  /// Pass [only] to quiz a specific list (e.g. mistakes).
  List<Question> buildSession(
      {List<VerseRef>? only, int? length, Set<QuestionType>? types}) {
    final asked = types ?? settings.questionTypes;
    final verses = only ?? _portionVerses;
    if (verses.isEmpty || asked.isEmpty) return [];
    // The surahs this session is about, not the whole portion.
    final surahs = {for (final v in verses) v.surah};
    final useTypes = QuestionGenerator.fitting(asked, surahs);
    final today = todayNumber();

    final due = <VerseRef>[];
    final fresh = <VerseRef>[];
    final ahead = <VerseRef>[];
    for (final v in verses) {
      final c = cards[v.key];
      if (c == null) {
        fresh.add(v);
      } else if (Fsrs.isDue(c, today)) {
        due.add(v);
      } else {
        ahead.add(v);
      }
    }
    // Weakest memory first.
    // Each verse is weighed once, not at every comparison.
    final weight = {
      for (final v in due) v: cards[v.key]!.retrievability(today),
      for (final v in ahead)
        v: (cycleDays > 0 ? cards[v.key]!.lastDay : cards[v.key]!.dueDay)
            .toDouble(),
    };
    int lighter(VerseRef a, VerseRef b) => weight[a]!.compareTo(weight[b]!);
    due.sort(lighter);
    fresh.shuffle();
    ahead.sort(lighter);

    final size = length ??
        (only != null
            ? only.length.clamp(1, 30).toInt()
            : dailyTarget);
    // New memorization: a few of its verses in every daily revision.
    final first = <VerseRef>[];
    if (only == null && length == null) {
      final mem = memorizingVerses.toSet();
      final memAll = [...due, ...fresh, ...ahead].where(mem.contains).toList()
        ..shuffle();
      first.addAll(memAll.take(4));
    }
    final questions = <Question>[];
    final used = <VerseRef>{};
    for (final v in [...first, ...due, ...fresh, ...ahead]) {
      if (questions.length >= size) break;
      if (!used.add(v)) continue;
      final q = _generator.build(v, useTypes,
          portionSurahs: surahs);
      if (q != null) questions.add(q);
    }
    questions.shuffle();
    return questions;
  }

  /// A session from look-alike pairs: one question per pair, on the verse
  /// that is in the portion.
  List<Question> buildSimilarSession(List<SimilarPair> pairs) {
    final inPortion = _portionVerses.toSet();
    final surahs = portionSurahs;
    final used = <VerseRef>{};
    final questions = <Question>[];
    for (final p in pairs) {
      if (questions.length >= dailyTarget) break;
      for (final v in [p.a, p.b]) {
        if (!inPortion.contains(v) || used.contains(v)) continue;
        final q = _generator.build(
            v,
            QuestionGenerator.fitting(
                const {QuestionType.similarComplete, QuestionType.similarSurah},
                surahs.toSet()),
            portionSurahs: surahs);
        if (q != null) {
          questions.add(q);
          used.add(v);
          break;
        }
      }
    }
    return questions..shuffle();
  }

  /// Look-alike pairs touching the portion, both-in-portion first.
  List<SimilarPair> similarInPortion() {
    final inPortion = _portionVerses.toSet();
    final list = SimilarVerses.pairs
        .where((p) => inPortion.contains(p.a) || inPortion.contains(p.b))
        .toList();
    int rank(SimilarPair p) =>
        (inPortion.contains(p.a) ? 1 : 0) + (inPortion.contains(p.b) ? 1 : 0);
    list.sort((x, y) {
      final r = rank(y) - rank(x);
      return r != 0 ? r : y.score.compareTo(x.score);
    });
    return list;
  }

  Future<void> recordAnswer(Question q, bool correct) =>
      recordVerse(q.anchor, correct);

  /// Keeps an answer, without a word to the other screens: they lie unseen
  /// under the exercise, and redrawing all of them (and writing every card)
  /// at the tap made each answer stutter. [settle] tells them afterwards.
  Future<void> recordVerse(VerseRef v, bool correct) {
    levelStamp++;
    final today = todayNumber();
    final card = Fsrs.review(cards[v.key], correct, today);
    cards[v.key] = card;
    _fresh[v.key] = card;
    final d = history[today] ?? const DayStat(0, 0);
    history[today] = DayStat(d.answered + 1, d.correct + (correct ? 1 : 0));
    return Future.wait([_saveFresh(), _saveHistory()]);
  }

  /// Answers since the last [settle]. Saved at once, on their own, so nothing
  /// is lost if the app is closed in the middle of an exercise.
  final _fresh = <String, CardState>{};

  Future<void> _saveFresh() => _prefs.setString(_kFresh,
      jsonEncode(_fresh.map((k, v) => MapEntry(k, v.toJson()))));

  /// The exercise is over: every screen follows, and the answers join the rest.
  Future<void> settle() async {
    if (_fresh.isEmpty) return;
    _fresh.clear();
    notifyListeners();
    // The whole first, then the few: closed in between, both are read.
    final mine = _saving + 1;
    await _saveCards();
    if (_fresh.isEmpty && mine == _saving) await _prefs.remove(_kFresh);
  }

  // ---- today ------------------------------------------------------------------

  DayStat get todayStat => history[todayNumber()] ?? const DayStat(0, 0);

  /// Questions in today's revision.
  int get todaySize {
    final n = dueCount + newCount;
    return n == 0 ? 0 : n.clamp(1, dailyTarget).toInt();
  }

  /// Today's revision is done once the daily amount is answered, or nothing
  /// is left due after some practice.
  /// Different portion verses answered today. Answering the same verses
  /// again (a drill) doesn't add to it.
  int get versesToday => _kept('today', () {
        final today = todayNumber();
        return _portionVerses
            .where((v) => cards[v.key]?.lastDay == today)
            .length;
      });

  /// Today's revision is done when nothing is due any more, or enough
  /// different verses were revised. Repeating one surah can't fake it.
  bool get doneToday {
    if (todayStat.answered == 0) return false;
    return dueCount == 0 || versesToday >= dailyTarget;
  }

  /// How many verses today asks for in all, done ones included.
  int get todayTotal {
    if (doneToday) return max(versesToday, 1);
    final n = versesToday + dueCount + newCount;
    return max(1, min(n, dailyTarget));
  }

  /// How far today's two dots have come together, 0 to 1.
  double get todayShare =>
      doneToday ? 1 : (versesToday / todayTotal).clamp(0.0, 0.96).toDouble();

  /// The days of this week (Sunday first) with revision in them.
  Set<int> get weekDone {
    final now = DateTime.now();
    final sunday = todayNumber() - now.weekday % 7;
    return {
      for (var i = 0; i < 7; i++)
        if ((history[sunday + i]?.answered ?? 0) > 0) i
    };
  }

  /// Juz you know from first verse to last, every page mastered.
  Set<int> get heldJuz => _kept('held', _heldJuz);

  Set<int> _heldJuz() {
    final byPage = portionByPage;
    final mine = _portionVerses.toSet();
    final out = <int>{};
    for (final j in portionJuz) {
      final all = <VerseRef>[
        for (final e in QuranSource.juzRanges(j).entries)
          for (var a = e.value[0]; a <= e.value[1]; a++) VerseRef(e.key, a)
      ];
      if (!all.every(mine.contains)) continue;
      final pages = {for (final v in all) QuranSource.page(v.surah, v.ayah)};
      if (pages.every((pg) =>
          levelOfVerses(byPage[pg]!) == MemoryLevel.mastered)) {
        out.add(j);
      }
    }
    return out;
  }

  /// Verses due tomorrow (as of now), capped at the daily amount.
  int get tomorrowCount {
    final tomorrow = todayNumber() + 1;
    final n = _portionVerses.where((v) {
      final c = cards[v.key];
      return c != null && c.dueDay <= tomorrow;
    }).length;
    return n.clamp(0, dailyTarget).toInt();
  }

  /// The verse that today's revision is most likely to open with.
  VerseRef? get firstDueVerse => _kept('first', _firstDueVerse);

  VerseRef? _firstDueVerse() {
    final today = todayNumber();
    VerseRef? best;
    double worst = 2;
    for (final v in _portionVerses) {
      final c = cards[v.key];
      if (c == null || !Fsrs.isDue(c, today)) continue;
      final r = c.retrievability(today);
      if (r < worst) {
        worst = r;
        best = v;
      }
    }
    return best ?? (_portionVerses.isEmpty ? null : _portionVerses.first);
  }

  /// Juz that the portion touches, in order.
  List<int> get portionJuz => _kept(
      'juz',
      () => ({
            for (final v in _portionVerses) QuranSource.juzOf(v.surah, v.ayah)
          }).toList()
            ..sort());

  List<VerseRef> versesOfJuz(int juz) => _kept('juz verses', () {
        final by = <int, List<VerseRef>>{};
        for (final v in _portionVerses) {
          by.putIfAbsent(QuranSource.juzOf(v.surah, v.ayah), () => []).add(v);
        }
        return by;
      })[juz] ??
      const [];

  /// The portion's pages by the juz their first verse is in.
  Map<int, List<int>> get pagesByJuz => _kept('juz pages', () {
        final by = <int, List<int>>{};
        portionByPage.forEach((page, verses) {
          final j = QuranSource.juzOf(verses.first.surah, verses.first.ayah);
          by.putIfAbsent(j, () => []).add(page);
        });
        return by;
      });

  double? retentionOfJuz(int juz) =>
      _kept('juz retention', () => <int, double?>{}).putIfAbsent(
          juz,
          () => retentionOf([
                for (final pg in pagesByJuz[juz] ?? const <int>[])
                  ...portionByPage[pg]!
              ]));

  /// Level of a page of the portion.
  MemoryLevel levelOfPage(int page) =>
      _kept('page levels', () => <int, MemoryLevel>{}).putIfAbsent(
          page, () => levelOfVerses(portionByPage[page] ?? const []));

  // ---- progress -------------------------------------------------------------

  /// Days of revision. Gentle: one missed day between two days of revision
  /// does not break it; two missed days in a row do.
  int get streak => gentleStreak(
      {for (final e in history.entries) if (e.value.answered > 0) e.key},
      todayNumber());

  static int gentleStreak(Set<int> active, int today) {
    var day = today;
    if (!active.contains(day)) day--; // today not done yet
    var n = 0;
    while (true) {
      if (active.contains(day)) {
        n++;
        day--;
      } else if (n > 0 && active.contains(day - 1)) {
        day--; // one missed day is forgiven
      } else {
        break;
      }
    }
    return n;
  }

  int get totalAnswered =>
      history.values.fold(0, (sum, d) => sum + d.answered);

  int get totalCorrect => history.values.fold(0, (sum, d) => sum + d.correct);

  double? get accuracy =>
      totalAnswered == 0 ? null : totalCorrect / totalAnswered;

  int get masteredCount => _kept(
      'mastered',
      () => _portionVerses
          .where((v) => cards[v.key]?.isMastered ?? false)
          .length);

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
  List<VerseRef> weakVerses([int limit = 30]) =>
      _kept('weak', _weakVerses).take(limit).toList();

  List<VerseRef> _weakVerses() {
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
    return weak;
  }

  // ---- memory (FSRS) ---------------------------------------------------------

  /// Recall chance today for a verse, or null if never practised.
  /// A verse you just missed counts as half remembered, not as fresh:
  /// the model's recall chance is 100% on the day of any answer.
  double? recallOf(VerseRef v) => recallFor(cards[v.key], todayNumber());

  static double? recallFor(CardState? c, int today) {
    if (c == null) return null;
    final r = c.retrievability(today);
    return c.lastCorrect ? r : (r < 0.5 ? r : 0.5);
  }

  /// One rule for the four levels, used by the map, the strip and the
  /// Mushaf, so they always agree.
  MemoryLevel levelOf(VerseRef v) => levelFor(cards[v.key], todayNumber());

  static MemoryLevel levelFor(CardState? c, int today) {
    if (c == null) return MemoryLevel.fresh;
    final r = recallFor(c, today)!;
    if (c.isWeak || r < 0.8) return MemoryLevel.weak;
    if (c.isMastered && r >= 0.9) return MemoryLevel.mastered;
    return MemoryLevel.steady;
  }

  /// A page is as weak as its weakest practised verse: one missed verse
  /// makes the page red. Mastered only when every verse on it is.
  MemoryLevel levelOfVerses(Iterable<VerseRef> verses) {
    final today = todayNumber();
    return combineLevels(verses.map((v) => levelFor(cards[v.key], today)));
  }

  static MemoryLevel combineLevels(Iterable<MemoryLevel> levels) {
    var any = false, allMastered = true;
    for (final l in levels) {
      if (l == MemoryLevel.weak) return MemoryLevel.weak;
      if (l != MemoryLevel.fresh) any = true;
      if (l != MemoryLevel.mastered) allMastered = false;
    }
    if (!any) return MemoryLevel.fresh;
    return allMastered ? MemoryLevel.mastered : MemoryLevel.steady;
  }

  /// Average recall chance today over the practised verses in [verses].
  double? retentionOf(Iterable<VerseRef> verses) {
    var sum = 0.0, n = 0;
    final today = todayNumber();
    for (final v in verses) {
      final r = recallFor(cards[v.key], today);
      if (r == null) continue;
      sum += r;
      n++;
    }
    return n == 0 ? null : sum / n;
  }

  double? get retention =>
      _kept('retention', () => retentionOf(_portionVerses));

  /// Portion verses grouped by Mushaf page, in page order.
  Map<int, List<VerseRef>> get portionByPage => _kept('pages', _portionByPage);

  Map<int, List<VerseRef>> _portionByPage() {
    final map = <int, List<VerseRef>>{};
    for (final v in _portionVerses) {
      map.putIfAbsent(QuranSource.page(v.surah, v.ayah), () => []).add(v);
    }
    return Map.fromEntries(
        map.entries.toList()..sort((a, b) => a.key - b.key));
  }

  /// Sample data for the web demo mode (screenshots). Not saved.
  Future<void> seedDemo(
      {required String lang,
      required bool dark,
      AppStyle style = AppStyle.teal,
      bool doneToday = false,
      bool firstDay = false,
      int guide = 3,
      int part = 0}) async {
    levelStamp++;
    final rng = Random(42);
    final today = todayNumber();
    onboarded = true;
    settings = settings.copyWith(
        lang: lang,
        style: style,
        themeMode: dark ? ThemeMode.dark : ThemeMode.light);
    portion = const Portion(surahs: {67}, juz: {30});
    _portionVerses = _expand();
    cards = {};
    for (final v in _portionVerses) {
      final r = rng.nextDouble();
      if (r < 0.4) continue; // not practised yet
      final hardPage = QuranSource.page(v.surah, v.ayah) % 7 == 3;
      final wrong = (hardPage ? r < 0.5 : r < 0.025) ? 1 + rng.nextInt(2) : 0;
      // Each surah gets its own strength so the memory map shows a range.
      final strength = ((v.surah * 37) % 100) / 100;
      final age = hardPage
          ? (strength * 6).round() + rng.nextInt(12)
          : (rng.nextDouble() * 0.9 * Fsrs.intervalDays(
                  1.5 + strength * strength * 60))
              .floor();
      // The sample was last revised yesterday at the latest.
      final past = max(1, age);
      final stability = wrong > 0
          ? 0.6 + rng.nextDouble() * 2
          : 1.5 + strength * strength * 60 + rng.nextDouble() * 4;
      cards[v.key] = CardState(
        stability: stability,
        difficulty: 3 + rng.nextDouble() * 5,
        dueDay: today - past + Fsrs.intervalDays(stability),
        correct: 1 + rng.nextInt(4),
        wrong: wrong,
        lastDay: today - past,
        lastCorrect: wrong == 0,
      );
    }
    guideStep = guide;
    if (firstDay) {
      cards = {};
      history = {};
      levelStamp++;
      notifyListeners();
      return;
    }
    history = {
      for (var i = 1; i < 13; i++)
        today - i: () {
          final n = 8 + rng.nextInt(18);
          return DayStat(n, (n * (0.7 + rng.nextDouble() * 0.25)).round());
        }()
    };
    if (part > 0) {
      history[today] = DayStat(part, part);
      for (final v in _portionVerses
          .where((v) => cards[v.key] != null)
          .take(part)
          .toList()) {
        final c = cards[v.key]!;
        cards[v.key] = CardState(
          stability: c.stability + 2,
          difficulty: c.difficulty,
          dueDay: today + 3,
          correct: c.correct + 1,
          wrong: c.wrong,
          lastDay: today,
          lastCorrect: true,
        );
      }
    }
    if (doneToday) {
      history[today] = const DayStat(20, 17);
      // The verses of today's revision were all answered today.
      for (final v in _portionVerses.take(dailyTarget * 2 + 10)) {
        final c = cards[v.key];
        if (c == null) continue;
        cards[v.key] = CardState(
          stability: c.stability,
          difficulty: c.difficulty,
          dueDay: today + Fsrs.intervalDays(c.stability),
          correct: c.correct + 1,
          wrong: c.wrong,
          lastDay: today,
          lastCorrect: true,
        );
      }
      for (final v in _portionVerses) {
        final c = cards[v.key];
        if (c != null && c.dueDay <= today && c.lastCorrect) {
          cards[v.key] = CardState(
            stability: c.stability,
            difficulty: c.difficulty,
            dueDay: today + 1,
            correct: c.correct,
            wrong: c.wrong,
            lastDay: c.lastDay,
          );
        }
      }
    }
    levelStamp++;
    notifyListeners();
  }

  Future<void> resetProgress() async {
    levelStamp++;
    cards = {};
    history = {};
    _saving++; // a save under way must not bring them back
    _fresh.clear();
    await Future.wait([
      _prefs.remove(_kCards),
      _prefs.remove(_kFresh),
      _prefs.remove(_kHistory)
    ]);
    notifyListeners();
    await refreshToday(); // widgets and reminders start over too
  }
}

/// One day of Mushaf reading.
class ReadingDay {
  ReadingDay({Set<int>? pages, this.letters = 0, this.seconds = 0})
      : pages = pages ?? {};
  final Set<int> pages;
  int letters;
  int seconds;

  Map<String, dynamic> toJson() =>
      {'p': pages.toList(), 'l': letters, 's': seconds};

  factory ReadingDay.fromJson(Map<String, dynamic> j) => ReadingDay(
        pages: {...((j['p'] as List?) ?? const []).cast<int>()},
        letters: (j['l'] as int?) ?? 0,
        seconds: (j['s'] as int?) ?? 0,
      );
}
