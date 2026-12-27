import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart'
    show
        Brightness,
        BuildContext,
        Center,
        Directionality,
        MaterialApp,
        Offset,
        Scaffold,
        Scrollable,
        ScrollableState,
        Size,
        SizedBox,
        State,
        StatefulWidget,
        TextDirection,
        Widget;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran/quran.dart' as q;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:taahad/core/day.dart';
import 'package:taahad/core/theme.dart';
import 'package:taahad/data/hadiths.dart';
import 'package:taahad/data/qpc_data.dart';
import 'package:taahad/data/tafsir_data.dart';
import 'package:taahad/models/parcel.dart';
import 'package:taahad/services/mushaf_download.dart';
import 'package:taahad/services/parcel_builder.dart';
import 'package:taahad/core/strings.dart';
import 'package:taahad/pages/mushaf_page.dart' 
    show extraRoom, fitMushafPage, mushafLineRoom;
import 'package:taahad/data/line_room.dart';
import 'package:taahad/data/quran_source.dart';
import 'package:taahad/models/portion.dart';
import 'package:taahad/models/question.dart';
import 'package:taahad/models/verse_ref.dart';
import 'package:taahad/models/card_state.dart';
import 'package:taahad/services/fsrs.dart';
import 'package:taahad/services/similar_verses.dart';
import 'package:taahad/services/page_joins.dart';
import 'package:taahad/services/prayer.dart';
import 'package:taahad/services/ramadan.dart';
import 'package:taahad/data/mushaf_data.dart';
import 'package:taahad/services/question_generator.dart';
import 'package:taahad/state/app_state.dart';
import 'package:taahad/data/hizb.dart';
import 'package:taahad/pages/opening_page.dart';
import 'package:taahad/pages/quran_search_page.dart';
import 'package:taahad/widgets/brand.dart';
import 'package:taahad/widgets/common.dart';
import 'package:taahad/widgets/portion_picker.dart';
import 'package:taahad/widgets/mark.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => QuranSource.init());

  group('Page to page', () {
    List<VerseRef> pages(Iterable<int> ps) => [
          for (final p in ps)
            for (final v in QuranSource.versesOnPage(p)) VerseRef(v[0], v[1])
        ];

    test('only turns with both sides memorized, inside one surah', () {
      final joins = PageJoin.inside(pages([562, 563, 564, 566]));
      for (final j in joins) {
        expect(j.first.surah, j.last.surah);
        expect(j.first.ayah, j.last.ayah + 1);
      }
      expect([for (final j in joins) j.page], contains(562));
      expect([for (final j in joins) j.page], isNot(contains(564)));
      expect(PageJoin.inside(pages([562, 564])), isEmpty);
    });

    test('the weakest beginnings come first', () {
      final portion = pages([for (var p = 3; p <= 20; p++) p]);
      final weak = {
        for (final p in [9, 14])
          VerseRef(QuranSource.versesOnPage(p).first[0],
              QuranSource.versesOnPage(p).first[1])
      };
      final picked = PageJoin.pick(
          portion,
          (v) => weak.contains(v) ? MemoryLevel.weak : MemoryLevel.mastered,
          Random(1));
      expect(picked.length, 10);
      expect({picked[0].page, picked[1].page}, {8, 13});
    });

    test('the lines shown are the words of the verses at the turn', () async {
      await MushafData.load();
      final all = PageJoin.inside(pages([for (var p = 1; p <= 604; p++) p]));
      expect(all.length, greaterThan(400));
      for (final j in all) {
        final end = MushafData.words(j.last).join(' ');
        final begin = MushafData.words(j.first).join(' ');
        final a = PageJoin.line(j.page, last: true);
        final b = PageJoin.line(j.page + 1, last: false);
        expect(a.endsWith(end) || end.endsWith(a), isTrue, reason: '${j.page}');
        expect(b.startsWith(begin) || begin.startsWith(b), isTrue,
            reason: '${j.page + 1}');
      }
    });
  });

  group('An answer', () {
    test('wakes no other screen, is saved at once, and joins the rest after',
        () async {
      SharedPreferences.setMockInitialValues({});
      final state = await AppState.load();
      var told = 0;
      state.addListener(() => told++);
      const v = VerseRef(67, 1), w = VerseRef(67, 2);
      await state.recordVerse(v, true);
      await state.recordVerse(w, false);
      expect(told, 0);

      // Closed in the middle: nothing is lost.
      final middle = await AppState.load();
      expect(middle.cards.keys, containsAll([v.key, w.key]));
      expect(middle.history[todayNumber()]!.answered, 2);

      await state.settle();
      expect(told, 1);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('cards_fresh'), isNull);
      final after = await AppState.load();
      expect(after.cards[w.key]!.wrong, 1);
      expect(after.cards.length, 2);
      await state.settle();
      expect(told, 1);
    });
  });

  testWidgets('the two dots show only for a wait long enough to notice',
      (tester) async {
    Future<void> show(bool loading) => tester.pumpWidget(Directionality(
        textDirection: TextDirection.rtl,
        child: Center(
            child: LoadingMark(
                loading: loading,
                ink: MarkInk.reverse,
                child: const SizedBox.square(dimension: 18)))));
    await show(true);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(BrandLoader), findsNothing);
    await show(false);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(BrandLoader), findsNothing);
    await show(true);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(BrandLoader), findsOneWidget);
    expect(tester.getSize(find.byType(LoadingMark)), const Size(18, 18));
    await show(false);
    expect(find.byType(BrandLoader), findsNothing);
  });

  test('every tafsir names its source, and its edition when it has one', () {
    for (final b in TafsirData.books) {
      expect(b.sourceAr, isNotEmpty);
      expect(b.sourceEn, isNotEmpty);
    }
    expect(Strings('en').textSource('A', 'B', '1.1.2'),
        'Source: A, from B, version 1.1.2');
    expect(Strings('en').textSource('A', 'B', null), 'Source: A, from B');
  });

  test('every book has every verse, but for those known to have no text', () {
    final empty = <String>[];
    for (final b in TafsirData.books) {
      for (var s = 1; s <= 114; s++) {
        final d = jsonDecode(
                File('assets/tafsir/${b.id}_$s.json').readAsStringSync())
            as Map<String, dynamic>;
        expect((d['at'] as List).length, QuranSource.verseCount(s),
            reason: '${b.id} $s');
        for (var a = 1; a <= QuranSource.verseCount(s); a++) {
          if (TafsirData.pick(d, a).text.isEmpty) empty.add('${b.id} $s:$a');
        }
      }
    }
    expect(empty, [
      for (final v in ['2:3', '4:98', '14:49', '37:165', '42:49'])
        'enmukhtasar $v'
    ]);
  });

  test("As-Sa'di: the text shown is the text on that verse", () {
    // He prints the verses he speaks of: {5} or {5 - 7}.
    final marks = RegExp(r'\{\s*(\d+)\s*(?:[ـ\-–،, ]+\s*(\d+))?\s*\}');
    final off = <String>[];
    for (var s = 1; s <= 114; s++) {
      final d = jsonDecode(File('assets/tafsir/saadi_$s.json').readAsStringSync())
          as Map<String, dynamic>;
      for (var a = 1; a <= QuranSource.verseCount(s); a++) {
        final all = marks.allMatches(TafsirData.pick(d, a).text).toList();
        if (all.isEmpty) continue;
        if (!all.any((m) =>
            int.parse(m[1]!) <= a && a <= int.parse(m[2] ?? m[1]!))) {
          off.add('$s:$a');
        }
      }
    }
    // Read one by one: the book prints them in the passage that is shown.
    expect(off, [
      '1:3', '2:200', '2:201', '2:202', '3:63', '4:139', '6:105', //
      '6:106', '6:107', '6:131', '8:44', '16:64', '19:1', '19:81', '19:82',
      '20:119', '22:10', '28:1', '31:1', '32:1', '36:1', '41:1', '43:14',
      '46:1', '104:9'
    ]);
  });

  test("As-Sa'di: verses explained together are shown together", () {
    void group(int s, int from, int to) {
      final d = jsonDecode(File('assets/tafsir/saadi_$s.json').readAsStringSync())
          as Map<String, dynamic>;
      for (var a = from; a <= to; a++) {
        final x = TafsirData.pick(d, a);
        expect((x.from, x.to), (from, to), reason: '$s:$a');
      }
    }

    group(3, 59, 63);
    group(6, 105, 108);
    group(16, 64, 65);
    group(19, 81, 84);
    group(43, 9, 14);
  });

  test('a translation keeps its footnotes', () {
    final d = jsonDecode(File('assets/tafsir/saheeh_67.json').readAsStringSync())
        as Map<String, dynamic>;
    final v = TafsirData.pick(d, 16);
    expect(v.text, contains('He who is above[1718]'));
    expect(v.notes, contains('[1718]'));
    expect(TafsirData.pick(d, 17).notes, isNull);
  });

  test('the hadiths and their explanations are there in both languages',
      () async {
    final ids = [
      for (final h in Hadiths.daily)
        if (h.explained != null) h.explained!
    ];
    expect(ids.length, 6);
    for (final id in ids) {
      final ar = await HadithExplained.read(id, ar: true);
      expect(ar.grade, 'صحيح');
      expect(ar.explanation, isNotEmpty);
      final en = await HadithExplained.read(id, ar: false);
      expect(en.explanation, isNotEmpty);
      expect(ar.lessons, isNotEmpty); // two have none in English
    }
  });

  test('a tafsir the app no longer has gives way to the first', () async {
    SharedPreferences.setMockInitialValues({'tafsir_ar': 'jalalayn'});
    final state = await AppState.load();
    expect(state.settings.lang, 'ar');
    expect(state.tafsirBook, 'muyassar');
    await state.setTafsirBook('saadi');
    expect(state.tafsirBook, 'saadi');
  });

  group('Saving the Mushaf on the phone', () {
    const soon = Duration(milliseconds: 5);
    Future<void> until(bool Function() ok) async {
      for (var i = 0; i < 2000 && !ok(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      expect(ok(), isTrue);
    }

    test('pauses, goes on where it stopped, and finishes', () async {
      final store = _MemoryStore()..have.addAll([1, 2, 3]);
      final d = MushafDownload(store, soon);
      var once = true;
      d.addListener(() {
        if (once && d.saved == 100) {
          once = false;
          d.pause();
        }
      });
      await d.start();
      expect(d.state, DownloadState.paused);
      expect(d.saved, 100);
      expect(store.leftOn, isFalse);
      await d.start();
      expect(d.done, isTrue);
      expect(d.state, DownloadState.idle);
      expect(store.have.length, MushafDownload.pages);
      expect(store.asked.where((p) => p <= 3), isEmpty);
    });

    test('a cut in the internet: waits, then goes on by itself', () async {
      final store = _MemoryStore();
      final d = MushafDownload(store, soon);
      var cut = false;
      d.addListener(() {
        if (!cut && d.saved == 200) {
          cut = true;
          store.online = false;
        }
      });
      await d.start();
      expect(d.state, DownloadState.waiting);
      final kept = d.saved!;
      expect(kept, inInclusiveRange(200, 204));
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(d.state, DownloadState.waiting);
      expect(d.saved, kept);
      store.online = true;
      await until(() => d.done && !d.running);
      expect(d.state, DownloadState.idle);
    });

    test('the Wi-Fi goes: the mobile data is not used unasked', () async {
      final store = _MemoryStore();
      final d = MushafDownload(store, soon);
      var once = true;
      d.addListener(() {
        if (once && d.saved == 200) {
          once = false;
          store.mobile = true;
        }
      });
      await d.start();
      expect(d.state, DownloadState.onMobile);
      final asked = store.asked.length;
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(store.asked.length, asked);
      // The user says so.
      await d.start();
      expect(d.done, isTrue);
    });

    test('no room left stops it, and it can go on later', () async {
      final store = _MemoryStore()..room = 50;
      final d = MushafDownload(store, soon);
      await d.start();
      expect(d.state, DownloadState.full);
      store.room = 1000;
      await d.start();
      expect(d.done, isTrue);
    });

    test('goes on after the app was closed, not after a pause', () async {
      final store = _MemoryStore()
        ..have.addAll([for (var p = 1; p < 300; p++) p])
        ..leftOn = true;
      final d = MushafDownload(store, soon);
      await d.goOn();
      expect(d.done, isTrue);
      expect(store.leftOn, isFalse);
      final other = _MemoryStore();
      await MushafDownload(other, soon).goOn();
      expect(other.asked, isEmpty);
    });

    test('removing stops the download and frees everything', () async {
      final store = _MemoryStore();
      final d = MushafDownload(store, soon);
      final run = d.start();
      await until(() => (d.saved ?? 0) >= 50);
      await d.remove();
      await run;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(store.have, isEmpty);
      expect(d.saved, 0);
      expect(d.state, DownloadState.idle);
    });
  });

  testWidgets('a page kept whole does not jump under a fast scroll',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = (await tester.runAsync(AppState.load))!;
    _LateRowState.looked = 0;
    await tester.pumpWidget(ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
            theme: AppTheme.build(AppStyle.teal, Brightness.light),
            home: PushedPage(title: 'x', whole: true, children: [
              for (var i = 0; i < 20; i++) SizedBox(height: 60.0 + i * 9),
              const _LateRow(),
              for (var i = 0; i < 20; i++) SizedBox(height: 60.0 + i * 9),
            ]))));
    await tester.pump(const Duration(seconds: 2));
    final position =
        tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    final length = position.maxScrollExtent;
    for (final to in [length, 0.0, length / 2, length, 0.0]) {
      position.jumpTo(to);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(position.maxScrollExtent, length);
      expect(position.pixels, to);
    }
    expect(_LateRowState.looked, 1);
  });

  test('the diamonds of the opening cover every screen, then leave it', () {
    for (final size in const [Size(320, 568), Size(393, 873), Size(1440, 900)]) {
      final cover = CurtainTiles(size);
      expect(cover.tiles.length, lessThan(200));
      final whole = cover.standing(0);
      for (var x = 1.0; x < size.width; x += 13) {
        for (var y = 1.0; y < size.height; y += 13) {
          expect(whole.contains(Offset(x, y)), isTrue, reason: '$size $x $y');
        }
      }
      expect(cover.standing(1).getBounds().isEmpty, isTrue);
    }
  });

  group('No needless work', () {
    test('the theme is the same object each time', () {
      expect(
          identical(AppTheme.build(AppStyle.teal, Brightness.dark),
              AppTheme.build(AppStyle.teal, Brightness.dark)),
          isTrue);
    });

    test('the juz of every verse is the one in the quran package', () {
      for (var s = 1; s <= 114; s++) {
        for (var a = 1; a <= QuranSource.verseCount(s); a++) {
          expect(QuranSource.juzOf(s, a), q.getJuzNumber(s, a),
              reason: '$s:$a');
        }
      }
    });

    test('the juz follow one another without a gap or a shared verse', () {
      final all = [
        for (var j = 1; j <= 30; j++)
          for (final e in QuranSource.juzRanges(j).entries)
            for (var a = e.value[0]; a <= e.value[1]; a++) '${e.key}:$a'
      ];
      expect(all.length, 6236);
      expect(all.toSet().length, 6236);
      expect(QuranSource.juzOf(9, 92), 10);
      expect(QuranSource.juzOf(9, 93), 11);
    });

    test('kept counts follow every answer', () async {
      SharedPreferences.setMockInitialValues({
        'portion': jsonEncode(const Portion(juz: {30}).toJson()),
      });
      final state = await AppState.load();
      final v = state.portionByPage.values.first.first;
      final fresh = state.newCount, seen = state.versesToday;
      expect(state.weakVerses(), isEmpty);
      await state.recordVerse(v, false);
      expect(state.newCount, fresh - 1);
      expect(state.versesToday, seen + 1);
      expect(state.weakVerses(), [v]);
    });

    test('all cards are written, even when saved bit by bit', () async {
      SharedPreferences.setMockInitialValues({
        'portion': jsonEncode(
            Portion(juz: {for (var j = 1; j <= 30; j++) j}).toJson()),
      });
      final state = await AppState.load();
      for (final v in state.portionVerses.take(700)) {
        state.recordVerse(v, true);
      }
      final saving = state.settle();
      // An answer while they are being written.
      final last = state.portionVerses[2000];
      await state.recordVerse(last, false);
      await saving;
      expect((await AppState.load()).cards.length, 701);
      await state.settle();
      final again = await AppState.load();
      expect(again.cards.length, 701);
      expect(again.cards[last.key]!.wrong, 1);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('cards_fresh'), isNull);
    });

    test('kept levels are the counted ones', () async {
      SharedPreferences.setMockInitialValues({
        'portion': jsonEncode(const Portion(juz: {29, 30}).toJson()),
      });
      final state = await AppState.load();
      final (page, verses) =
          (state.portionByPage.keys.first, state.portionByPage.values.first);
      expect(state.levelOfPage(page), MemoryLevel.fresh);
      await state.recordVerse(verses.first, false);
      expect(state.levelOfPage(page), MemoryLevel.weak);
      expect(state.retentionOfJuz(29),
          state.retentionOf(state.versesOfJuz(29)));
      expect(state.versesOfJuz(29).length + state.versesOfJuz(30).length,
          state.portionVerses.length);
    });

    test('pages read are all there after a restart, today and before',
        () async {
      final before = todayNumber() - 1;
      SharedPreferences.setMockInitialValues({
        'reading': jsonEncode({
          '$before': (ReadingDay()..pages.add(9)..seconds = 60).toJson()
        }),
      });
      final state = await AppState.load();
      await state.addReading(20, 600);
      await state.addReading(21, 600);
      final again = await AppState.load();
      expect(again.reading[before]!.pages, contains(9));
      expect(again.reading[todayNumber()]!.pages, containsAll([20, 21]));
      expect(again.readingSecondsTotal, state.readingSecondsTotal);
    });
  });

  group('Ramadan timer', () {
    test('starts where Umm al-Qura has it', () {
      final r = Ramadan.from(DateTime(2026, 12, 25));
      expect([r[0].start.year, r[0].start.month, r[0].start.day], [2027, 2, 8]);
      expect([r[1].start.year, r[1].start.month, r[1].start.day], [2028, 1, 28]);
      expect(Ramadan.from(DateTime(2027, 2, 20))[0].start.year, 2027);
      expect(Ramadan.from(DateTime(2027, 3, 12))[0].start.year, 2028);
    });

    test('a fast is one Fajr then one Maghrib, day after day', () {
      final r = Ramadan.from(DateTime(2026, 12, 25)).first;
      for (final city in prayerCities) {
        final all = r
            .timesIn(city)
            .split(';')
            .expand((e) => e.split(','))
            .map(int.parse)
            .toList();
        expect(all.length, (r.days + 1) * 2);
        for (var i = 1; i < all.length; i++) {
          final hours = (all[i] - all[i - 1]) / 3600000;
          expect(hours, inInclusiveRange(9, 15), reason: city.en);
        }
      }
    });

    test('Taraweeh begins the evening before the first fast', () {
      expect(ramadanNight(DateTime(2027, 2, 6, 20)), isNull);
      expect(ramadanNight(DateTime(2027, 2, 7, 20)), 1);
      expect(ramadanNight(DateTime(2027, 2, 8, 1)), 1);
      expect(ramadanNight(DateTime(2027, 2, 8, 20)), 2);
    });
  });

  group('FSRS memory engine', () {
    test('no mistake ever makes a verse stronger, no right answer weaker', () {
      final rng = Random(5);
      for (var n = 0; n < 1500; n++) {
        CardState? c;
        var day = 100;
        for (var i = 0; i < 30; i++) {
          final right = rng.nextInt(10) < 6;
          final next = Fsrs.review(c, right, day);
          if (c != null) {
            expect(next.stability,
                right ? greaterThanOrEqualTo(c.stability) : lessThanOrEqualTo(c.stability));
          }
          expect(next.dueDay, greaterThanOrEqualTo(day));
          c = next;
          day += const [0, 1, 1, 2, 5, 20, 90][rng.nextInt(7)];
        }
      }
    });

    test('a right answer on a new verse schedules it days ahead', () {
      final c = Fsrs.review(null, true, 100);
      expect(c.stability, closeTo(Fsrs.w[2], 1e-9));
      expect(c.dueDay, greaterThan(100));
      expect(c.lastCorrect, isTrue);
    });

    test('a wrong answer is due again today and lowers stability', () {
      var c = Fsrs.review(null, true, 100);
      c = Fsrs.review(c, true, c.dueDay);
      final before = c.stability;
      final after = Fsrs.review(c, false, c.dueDay + 2);
      expect(after.dueDay, c.dueDay + 2);
      expect(after.stability, lessThan(before));
      expect(after.isWeak, isTrue);
    });

    test('spaced right answers grow stability', () {
      var c = Fsrs.review(null, true, 0);
      final first = c.stability;
      for (var i = 0; i < 4; i++) {
        c = Fsrs.review(c, true, c.dueDay);
      }
      expect(c.stability, greaterThan(first * 5));
      expect(c.isMastered, isTrue);
    });

    test('recall chance is 90% after one stability period', () {
      expect(Fsrs.retrievability(10, 10), closeTo(0.9, 1e-6));
      expect(Fsrs.intervalDays(10), 10);
    });

    test('old v1.0 saved cards still load', () {
      final c = CardState.fromJson(
          {'b': 4, 'd': 500, 'c': 3, 'w': 1, 'l': 490});
      expect(c.stability, 14);
      expect(c.lastCorrect, isTrue);
    });
  });

  testWidgets('"Clear" goes when the last surah is unselected', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = (await tester.runAsync(AppState.load))!;
    var chosen = const Portion();
    await tester.pumpWidget(ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
            theme: AppTheme.build(AppStyle.teal, Brightness.light),
            home: Scaffold(
                body: PortionPicker(
                    initial: chosen, onChanged: (p) => chosen = p)))));
    await tester.pump();
    final clear = find.text(state.t.clear, skipOffstage: false);
    expect(clear, findsNothing);
    final surah = find.text(state.t.surahName(1));
    await tester.tap(surah);
    await tester.pump(const Duration(milliseconds: 400));
    expect(clear, findsOneWidget);
    await tester.tap(surah);
    await tester.pump(const Duration(milliseconds: 400));
    expect(chosen.expand(), isEmpty);
    expect(chosen.exclude, isEmpty);
    expect(clear, findsNothing);
  });

  test('Mushaf lines never run into each other, on any screen', () {
    // Width and height of the page itself; a full line is about 15.6 letters.
    for (final (w, h) in const [
      (366.0, 760.0), (336.0, 540.0), (744.0, 958.0), (776.0, 1140.0),
      (860.0, 1010.0), (1000.0, 1290.0),
    ]) {
      final full = w / 15.6;
      final fit = fitMushafPage(width: w, height: h, fullSize: full);
      final room = fit.line / fit.size;
      expect(room, greaterThanOrEqualTo(mushafLineRoom - 1e-9));
      expect(fit.top + 15 * fit.line, lessThanOrEqualTo(h));
      // The highest mark of all, 1.48 over the baseline, stays under the
      // header: the baseline is (room / 2 + 0.25) below the line's top.
      expect(fit.top / fit.size + room / 2 + 0.25, greaterThanOrEqualTo(1.48));
      // The tightest places get the room they need.
      for (final MapEntry(key: page, value: lines) in tightLines.entries) {
        final extra = extraRoom(page, fit.line, fit.size);
        for (final MapEntry(key: line, value: need) in lines.entries) {
          expect((fit.line + (extra[line] ?? 0)) / fit.size,
              greaterThan(need + 0.03));
        }
      }
      expect(fit.width, lessThanOrEqualTo(w));
      // Letters and width shrink together: the line stays as printed.
      expect(fit.width / fit.size, closeTo(15.6, 1e-6));
    }
    // A phone keeps the full width.
    expect(
        fitMushafPage(width: 366, height: 760, fullSize: 366 / 15.6)
            .width,
        366);
  });

  group('Portion', () {
    test('juz 30 has 564 verses', () {
      expect(const Portion(juz: {30}).expand().length, 564);
    });

    test('overlapping surah and juz are not counted twice', () {
      expect(const Portion(surahs: {78}, juz: {30}).expand().length, 564);
    });

    test('whole Quran minus one surah', () {
      final all = {for (var j = 1; j <= 30; j++) j};
      final p = Portion(juz: all, exclude: {2});
      expect(p.expand().length, 6236 - 286);
      expect(p.expand().any((v) => v.surah == 2), isFalse);
    });

    test('summary counts what is really included', () {
      final t = Strings('ar');
      expect(t.portionSummary(Portion(juz: {for (var j = 1; j <= 30; j++) j})),
          'القرآن كاملًا');
      expect(t.portionSummary(const Portion(juz: {30})), '٣٧ سورة');
    });

    test('Al-Fatiha has 7 verses', () {
      expect(const Portion(surahs: {1}).expand().length, 7);
    });
  });

  group('Question generator', () {
    final gen = QuestionGenerator(Random(1));

    test('next verse: right answer is the following verse', () {
      final q = gen.build(const VerseRef(2, 255), {QuestionType.nextVerse})!;
      expect(q.correctOption, QuranSource.verse(2, 256));
      expect(q.options.toSet().length, q.options.length);
      expect(q.options.length, QuestionGenerator.optionCount);
    });

    test('no "next verse" question on the last verse of a surah', () {
      expect(gen.build(const VerseRef(1, 7), {QuestionType.nextVerse}),
          isNull);
    });

    test('no "previous verse" question on the first verse', () {
      expect(gen.build(const VerseRef(2, 1), {QuestionType.previousVerse}),
          isNull);
    });

    test('which surah: one right answer, no other surah with the same verse',
        () {
      final q = gen.build(const VerseRef(2, 255), {QuestionType.whichSurah})!;
      expect(q.correctOption, '2');
      expect(q.options.toSet().length, 4);
    });

    test('a repeated verse gets no next-verse question', () {
      // 55:13 is the first «فبأي آلاء ربكما تكذبان»
      expect(gen.build(const VerseRef(55, 13), {QuestionType.nextVerse}),
          isNull);
    });

    test('Ar-Rahman never gets a duplicate correct option', () {
      for (var a = 13; a <= 77; a += 3) {
        final q = gen.build(VerseRef(55, a), {QuestionType.nextVerse});
        if (q == null) continue;
        final matches =
            q.options.where((o) => o == q.correctOption).length;
        expect(matches, 1, reason: '55:$a');
      }
    });

    test('complete the verse: prompt + answer rebuild the verse', () {
      final q =
          gen.build(const VerseRef(2, 255), {QuestionType.completeVerse})!;
      final head = q.prompt.replaceAll(' …', '');
      final full = QuranSource.verse(2, 255)
          .split(RegExp(r'\s+'))
          .where((w) => w.isNotEmpty)
          .join(' ');
      expect('$head ${q.correctOption}', full);
    });
  });

  group('Every verse, every question', () {
    String key(String s) => SimilarVerses.words(s).$2.join(' ');
    late Set<String> whole;
    setUpAll(() async {
      whole = {
        for (var i = 0; i < QuranSource.verseTotal; i++)
          key(QuranSource.verseAt(i))
      };
      await SimilarVerses.load();
    });

    for (final type in QuestionType.values) {
      test('$type: four different choices and one right answer', () {
        final gen = QuestionGenerator(Random(11));
        var asked = 0;
        for (final v in [
          for (var s = 1; s <= 114; s++)
            for (var a = 1; a <= QuranSource.verseCount(s); a++) VerseRef(s, a)
        ]) {
          final q = gen.build(v, {type});
          if (q == null) continue;
          asked++;
          final why = '$type ${v.key}';
          expect(q.options.length, 4, reason: why);
          final keys = q.optionsAreSurahs
              ? q.options.toSet()
              : q.options.map(key).toSet();
          expect(keys.length, 4, reason: why);
          if (type == QuestionType.completeVerse) {
            for (final (k, o) in q.options.indexed) {
              expect(whole.contains(key('${q.prompt.replaceAll('…', '')} $o')),
                  k == q.correctIndex,
                  reason: why);
            }
          }
          if (type == QuestionType.nextVerse) {
            expect(q.correctOption, QuranSource.verse(v.surah, v.ayah + 1));
          }
          if (q.optionsAreSurahs) {
            final has = QuranSource.surahsContaining(
                QuranSource.verse(v.surah, v.ayah));
            expect(q.options.where((o) => has.contains(int.parse(o))),
                [q.correctOption],
                reason: why);
          }
        }
        expect(asked, greaterThan(100));
      }, timeout: const Timeout(Duration(minutes: 4)));
    }
  });

  group('Verse text', () {
    test('the basmala is only verse 1 of Al-Fatiha', () {
      expect(QuranSource.plain(67, 1).startsWith('تبارك'), isTrue);
      expect(QuranSource.plain(1, 1), 'بسم الله الرحمن الرحيم');
    });

    test('verse text has no ayah number at the end', () {
      expect(RegExp(r'[\u0660-\u0669]$').hasMatch(QuranSource.verse(2, 255)),
          isFalse);
    });
  });

  group('Pages', () {
    test('Al-Fatiha is page 1 and Al-Baqarah starts page 2', () {
      expect(QuranSource.page(1, 1), 1);
      expect(QuranSource.page(2, 1), 2);
      expect(QuranSource.versesOnPage(1).length, 7);
    });

    test('page start question only on the first verse of a page', () {
      final gen = QuestionGenerator(Random(2));
      expect(gen.build(const VerseRef(2, 1), {QuestionType.pageStart}),
          isNotNull);
      expect(gen.build(const VerseRef(2, 2), {QuestionType.pageStart}),
          isNull);
    });
  });

  group('Similar verses', () {
    late final List<List<int>> pairs;
    setUpAll(() => pairs = buildSimilarPairs(QuranSource.allPlain));

    test('finds many look-alike pairs', () {
      expect(pairs.length, greaterThan(150));
    });

    test('no pair is two identical texts or two neighbours', () {
      for (final r in pairs.take(300)) {
        final a = QuranSource.verse(r[0], r[1]);
        final b = QuranSource.verse(r[2], r[3]);
        expect(a == b, isFalse);
        if (r[0] == r[2]) expect((r[1] - r[3]).abs() > 1, isTrue);
      }
    });

    test('differences marks only changed words', () {
      final d = SimilarVerses.differences(
          ['a', 'b', 'c', 'd'], ['a', 'x', 'c', 'd']);
      expect(d, [false, true, false, false]);
    });
  });

  group('Strings', () {
    test('Arabic digits', () {
      expect(Strings('ar').number(2026), '٢٠٢٦');
      expect(Strings('en').number(2026), '2026');
    });

    test('Arabic verse counting', () {
      final t = Strings('ar');
      expect(t.verseCountLabel(1), 'آية واحدة');
      expect(t.verseCountLabel(2), 'آيتان');
      expect(t.verseCountLabel(5), '٥ آيات');
      expect(t.verseCountLabel(20), '٢٠ آية');
    });
  });

  group('Gentle streak', () {
    test('counts days in a row', () {
      expect(AppState.gentleStreak({10, 9, 8}, 10), 3);
    });
    test('today not done yet still shows yesterday\'s streak', () {
      expect(AppState.gentleStreak({9, 8}, 10), 2);
    });
    test('one missed day is forgiven', () {
      expect(AppState.gentleStreak({10, 8, 7}, 10), 3);
    });
    test('two missed days in a row end it', () {
      expect(AppState.gentleStreak({10, 7, 6}, 10), 1);
    });
    test('nothing done is zero', () {
      expect(AppState.gentleStreak({}, 10), 0);
    });
  });

  group('v1.3 strings', () {
    test('minutes and questions in Arabic', () {
      final t = Strings('ar');
      expect(t.minutes(5), '٥ دقائق');
      expect(t.minutes(15), '١٥ دقيقة');
      expect(t.aboutQuestions(20), 'نحو ٢٠ سؤالًا');
      expect(t.correctOf(17, 20), '١٧ إجابة صحيحة من ٢٠');
      expect(t.streakDays(12), '١٢ يومًا من المواظبة');
    });
    test('what next explains return days', () {
      final t = Strings('ar');
      expect(t.whatNextBody(3, 17, 3, 7),
          'الآيات التي أخطأت فيها تعود إليك غدًا، والباقية تعود بعد ٣ إلى ٧ أيام، ثم تتباعد كلما ثبتت.');
    });
  });

  group('Memory levels (map colours)', () {
    test('a wrong answer on a new verse is red at once', () {
      final c = Fsrs.review(null, false, 100);
      expect(AppState.levelFor(c, 100), MemoryLevel.weak);
    });
    test('one right answer is steady, not mastered', () {
      final c = Fsrs.review(null, true, 100);
      expect(AppState.levelFor(c, 100), MemoryLevel.steady);
    });
    test('never asked is not revised yet', () {
      expect(AppState.levelFor(null, 100), MemoryLevel.fresh);
    });
    test('right after a mistake stays red until it holds', () {
      var c = Fsrs.review(null, false, 100);
      c = Fsrs.review(c, true, 100);
      expect(AppState.levelFor(c, 100), MemoryLevel.weak);
    });
  });

  group('How verses move between levels (FSRS schedule)', () {
    MemoryLevel lv(CardState c, int day) => AppState.levelFor(c, day);

    test('right, right, right on the due days: steady, steady, mastered', () {
      var c = Fsrs.review(null, true, 0);
      expect(lv(c, 0), MemoryLevel.steady);
      expect(c.dueDay, 4); // comes back after 4 days
      c = Fsrs.review(c, true, 4);
      expect(lv(c, 4), MemoryLevel.steady);
      expect(c.dueDay, 19); // then after 15 days
      c = Fsrs.review(c, true, 19);
      expect(lv(c, 19), MemoryLevel.mastered); // 3 right answers over ~3 weeks
    });

    test('many right answers on one day do not make it mastered', () {
      var c = Fsrs.review(null, true, 0);
      for (var i = 0; i < 10; i++) {
        c = Fsrs.review(c, true, 0);
      }
      expect(lv(c, 0), isNot(MemoryLevel.mastered));
    });

    test('after a mistake it takes longer: mastered only on the 4th right review', () {
      var c = Fsrs.review(null, false, 0);
      expect(lv(c, 0), MemoryLevel.weak);
      c = Fsrs.review(c, true, 1);
      expect(lv(c, 1), MemoryLevel.weak); // still fragile
      c = Fsrs.review(c, true, c.dueDay);
      expect(lv(c, c.lastDay), MemoryLevel.steady);
      c = Fsrs.review(c, true, c.dueDay);
      expect(lv(c, c.lastDay), MemoryLevel.steady);
      c = Fsrs.review(c, true, c.dueDay);
      expect(lv(c, c.lastDay), MemoryLevel.mastered);
    });

    test('a mastered verse that is missed turns red at once', () {
      var c = Fsrs.review(null, true, 0);
      c = Fsrs.review(c, true, 4);
      c = Fsrs.review(c, true, 19);
      expect(lv(c, 19), MemoryLevel.mastered);
      c = Fsrs.review(c, false, 70);
      expect(lv(c, 70), MemoryLevel.weak);
      expect(c.dueDay, 70); // and is due again the same day
    });

    test('a steady verse left alone fades to needs-revision', () {
      final c = Fsrs.review(null, true, 0);
      expect(lv(c, 5), MemoryLevel.steady);
      expect(lv(c, 10), MemoryLevel.weak); // recall chance below 80%
    });

    test('repeating a verse the same day adds nothing', () {
      final once = Fsrs.review(null, true, 0);
      var c = once;
      for (var i = 0; i < 20; i++) {
        c = Fsrs.review(c, true, 0);
      }
      expect(c.stability, closeTo(once.stability, 1e-9));
      expect(c.dueDay, once.dueDay);
    });

    test('drilling a verse every day for two weeks is not mastered', () {
      var c = Fsrs.review(null, true, 0);
      for (var d = 1; d <= 14; d++) {
        c = Fsrs.review(c, true, d);
      }
      expect(lv(c, 14), isNot(MemoryLevel.mastered));
      // ...but its next revision is not pulled earlier by the drills.
      expect(c.dueDay, greaterThan(14));
    });

    test('a drill never brings the due day earlier', () {
      var c = Fsrs.review(null, true, 0);
      c = Fsrs.review(c, true, 4); // due on day 19
      final due = c.dueDay;
      c = Fsrs.review(c, true, 5); // a drill the next day
      expect(c.dueDay, greaterThanOrEqualTo(due));
    });

    test('a mistake in a drill still counts at once', () {
      var c = Fsrs.review(null, true, 0);
      c = Fsrs.review(c, true, 4);
      c = Fsrs.review(c, false, 5);
      expect(lv(c, 5), MemoryLevel.weak);
      expect(c.dueDay, 5);
    });

    test('wrong then right on the same day stays red', () {
      var c = Fsrs.review(null, false, 0);
      c = Fsrs.review(c, true, 0);
      expect(lv(c, 0), MemoryLevel.weak);
    });

    test('a page is red if any verse on it is red', () {
      expect(
          AppState.combineLevels(
              [MemoryLevel.mastered, MemoryLevel.weak, MemoryLevel.steady]),
          MemoryLevel.weak);
      expect(
          AppState.combineLevels([MemoryLevel.mastered, MemoryLevel.mastered]),
          MemoryLevel.mastered);
      expect(AppState.combineLevels([MemoryLevel.mastered, MemoryLevel.fresh]),
          MemoryLevel.steady);
      expect(AppState.combineLevels([MemoryLevel.fresh]), MemoryLevel.fresh);
    });
  });

  group('Mushaf search', () {
    test('finds a verse without harakat', () {
      final r = QuranSearch.verses('الله لا اله الا هو الحي القيوم');
      expect(r, contains(const VerseRef(2, 255)));
    });
    test('hamza forms do not matter', () {
      expect(QuranSearch.normalize('إِنَّ'), QuranSearch.normalize('ان'));
    });
    test('finds a surah by name', () {
      expect(QuranSearch.surahs('الكهف'), contains(18));
    });
  });

  group('Hizb', () {
    test('240 quarters, 60 hizbs, in order', () {
      expect(hizbQuarterStarts.length, 240);
      for (var i = 1; i < 240; i++) {
        expect(hizbQuarterStarts[i] > hizbQuarterStarts[i - 1], isTrue);
      }
    });
    test('known starts', () {
      expect(hizbStart(1), const VerseRef(1, 1));
      expect(quarterStart(2), const VerseRef(2, 26));
      expect(hizbStart(60), const VerseRef(87, 1));
      expect(hizbOf(const VerseRef(67, 1)), 57);
    });
    test('King Fahd quarter in Al-Hijr starts at 49', () {
      expect(quarterOf(const VerseRef(15, 49)), quarterOf(const VerseRef(15, 50)));
      expect(quarterOf(const VerseRef(15, 48)) + 1, quarterOf(const VerseRef(15, 49)));
    });
  });

  group('Reading stats', () {
    test('letters are counted without harakat', () {
      expect(QuranSource.countLetters('بِسْمِ'), 3);
    });
    test('a page has a realistic letter count and read time', () {
      final f = QuranSource.lettersOnPage(1);
      expect(f, inInclusiveRange(100, 200));
      final p = QuranSource.lettersOnPage(50);
      expect(p, inInclusiveRange(400, 1200));
      expect(QuranSource.readSecondsFor(1), greaterThanOrEqualTo(20));
      expect(QuranSource.readSecondsFor(50), inInclusiveRange(25, 80));
    });
  });

  group('Tafsir passages', () {
    final d = {
      't': ['{1} one {2 - 3} two and three\n{4} four', 'alone'],
      'at': [0, 0, 0, 0, 1],
      'intro': 'about',
    };
    d['t'] = ['{1} one\n{2 - 3} two and three\n{4} four', 'alone'];
    test('a verse inside a passage gets its own lines', () {
      final x = TafsirData.pick(d, 3);
      expect((x.from, x.to), (1, 4));
      expect(x.own, 'two and three');
      expect(x.intro, isNull);
    });
    test('the introduction comes only with the first verse', () {
      expect(TafsirData.pick(d, 1).intro, 'about');
      expect(TafsirData.pick(d, 5).intro, isNull);
      expect(TafsirData.pick(d, 5).own, isNull);
    });
  });

  test('no juz is longer than a row of the wall', () {
    for (var j = 1; j <= 30; j++) {
      final pages = {
        for (final e in QuranSource.juzRanges(j).entries)
          for (var a = e.value[0]; a <= e.value[1]; a++)
            QuranSource.page(e.key, a)
      };
      expect(pages.length, lessThanOrEqualTo(23), reason: 'juz $j');
    }
  });

  group('Which surah?', () {
    final all = QuestionType.values.toSet();
    test('is never asked inside one or two surahs', () {
      for (final surahs in [{2}, {2, 3}]) {
        final left = QuestionGenerator.fitting(all, surahs);
        expect(left, isNot(contains(QuestionType.whichSurah)));
        expect(left, isNot(contains(QuestionType.similarSurah)));
        expect(left, contains(QuestionType.nextVerse));
      }
      expect(QuestionGenerator.fitting(all, {2, 3, 4}), all);
    });
    test('alone in the settings, something else is asked instead', () {
      expect(QuestionGenerator.fitting({QuestionType.whichSurah}, {67}),
          {QuestionType.nextVerse, QuestionType.completeVerse});
    });
    test('wrong endings come from nearby', () {
      final gen = QuestionGenerator(Random(5));
      final near = {
        for (var i = QuranSource.indexOf(78, 1); i < 6236; i++)
          QuranSource.verseAt(i)
      };
      for (var a = 1; a <= 5; a++) {
        final q = gen.build(VerseRef(98, a), {QuestionType.completeVerse});
        if (q == null) continue;
        for (final o in q.options) {
          expect(near.any((v) => v.endsWith(o)), isTrue, reason: o);
        }
      }
    });
  });

  group('A test sent to a friend', () {
    final types = QuestionType.daily.toSet();
    final verses = [
      for (var s = 78; s <= 90; s++)
        for (var a = 1; a <= QuranSource.verseCount(s); a++) VerseRef(s, a)
    ];
    Parcel sent() => Parcel(
          id: 'abc',
          from: 'أحمد',
          at: DateTime(2026, 12, 24),
          questions: ParcelBuilder(Random(3)).make(verses, 20, types),
          intro: 'one',
          good: 'two',
          more: 'three',
          reply: const ParcelResult(testId: 'x', by: 'عمر', marks: [
            (VerseRef(78, 1), true),
            (VerseRef(78, 2), false),
          ]),
        );
    Map<String, dynamic> wire(Parcel p) =>
        jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>;

    test('arrives whole, with the same questions', () {
      final a = sent(), b = Parcel.fromJson(wire(a))!;
      expect((b.id, b.from, b.intro, b.good, b.more),
          ('abc', 'أحمد', 'one', 'two', 'three'));
      expect(b.reply!.right, 1);
      final x = ParcelBuilder.openAll(a.questions);
      final y = ParcelBuilder.openAll(b.questions);
      expect(x.length, 20);
      expect([for (final q in y) q.options], [for (final q in x) q.options]);
      expect([for (final q in y) q.correctIndex],
          [for (final q in x) q.correctIndex]);
    });
    test('carries no Quran text', () {
      final p = sent();
      final text = jsonEncode(p.toJson());
      for (final q in p.questions) {
        expect(text, isNot(contains(
            QuranSource.verse(q.verse.surah, q.verse.ayah))));
      }
    });
    test('never asks the same page question twice', () {
      for (var i = 0; i < 20; i++) {
        final qs = ParcelBuilder.openAll(ParcelBuilder(Random(i)).make(
            verses, 20, {QuestionType.pageStart, QuestionType.nextVerse}));
        final pages = [for (final q in qs) if (q.page != null) q.page];
        expect(pages.toSet().length, pages.length);
      }
    });
    test('a broken or changed file is refused or trimmed', () {
      expect(Parcel.fromJson({'kind': 'test'}), isNull);
      expect(Parcel.fromJson({'kind': 'backup'}), isNull);
      final j = wire(sent());
      j['questions'] = [
        ['nextVerse', 115, 1, 5],
        ['nextVerse', 2, 999, 5],
        ['nothing', 2, 1, 5],
        'x',
        ['nextVerse', 2, 6, 5],
        for (var i = 0; i < 99; i++) ['nextVerse', 2, 6, i],
      ];
      j['intro'] = 'a\n\u202eb${'c' * 900}';
      j['from'] = 7;
      final p = Parcel.fromJson(j)!;
      expect(p.questions.length, lessThanOrEqualTo(Parcel.maxQuestions));
      expect(p.questions.first.verse, const VerseRef(2, 6));
      expect(p.intro.length, Parcel.messageMax);
      expect(p.intro, startsWith('a b'));
      expect(p.from, isEmpty);
    });
    test('odd fields never crash it', () {
      for (final bad in [1, 'x', null, <String, dynamic>{}, [1]]) {
        for (final k in ['questions', 'reply', 'at', 'id', 'good']) {
          final j = wire(sent())..[k] = bad;
          expect(() => Parcel.fromJson(j), returnsNormally, reason: '$k $bad');
        }
      }
    });
    test('which surah goes when only one surah is left', () {
      final b = ParcelBuilder(Random(1));
      final qs = b.settle([
        for (var a = 1; a < 6; a++)
          ParcelQuestion(QuestionType.whichSurah, VerseRef(2, a * 10), a)
      ]);
      expect(qs, isNotEmpty);
      expect(qs.any((q) => q.type == QuestionType.whichSurah), isFalse);
    });
    test('most right means more than half', () {
      ParcelResult r(int ok, int n) => ParcelResult(testId: '', by: '', marks: [
            for (var i = 0; i < n; i++) (const VerseRef(1, 1), i < ok)
          ]);
      expect(r(6, 10).most, isTrue);
      expect(r(5, 10).most, isFalse);
    });
  });

  test('the printed pages: no spaces, and every verse has its mark', () {
    final raw = jsonDecode(
        File('assets/quran/qpc2.json').readAsStringSync()) as Map;
    final pages = QpcData.parsePages(raw['pages'] as List);
    final marked = <VerseRef>[], spaced = <VerseRef>[];
    for (final page in pages) {
      for (final l in page) {
        for (final w in l.words) {
          if (w.glyphs.contains(' ')) spaced.add(w.verse);
          if (w.mark.isNotEmpty) marked.add(w.verse);
        }
      }
    }
    // Only بِهِۦ وَمَنۡ, where the font lets the two words touch.
    expect(spaced, [const VerseRef(13, 10)]);
    expect(marked.length, QuranSource.verseTotal);
    expect(marked.toSet().length, QuranSource.verseTotal);
  });
}

/// A row that is empty until it has looked something up.
class _LateRow extends StatefulWidget {
  const _LateRow();
  @override
  State<_LateRow> createState() => _LateRowState();
}

class _LateRowState extends State<_LateRow> {
  static int looked = 0;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    looked++;
    Future<void>.delayed(const Duration(milliseconds: 50), () {
      if (mounted) setState(() => _ready = true);
    });
  }

  @override
  Widget build(BuildContext context) => SizedBox(height: _ready ? 260 : 0);
}

class _MemoryStore implements PageStore {
  final have = <int>{};
  final asked = <int>[];
  bool online = true, mobile = false, leftOn = false;
  int room = 1000;

  @override
  Future<int> count() async => have.length;
  @override
  Future<bool> exists(int page) async => have.contains(page);
  @override
  Future<void> write(int page, Uint8List bytes) async {
    if (have.length >= room) throw const FileSystemException('full');
    have.add(page);
  }

  @override
  Future<void> clear() async => have.clear();
  @override
  Future<int> size() async => have.length * 250000;
  @override
  Future<Uint8List?> fetch(int page) async {
    asked.add(page);
    await Future<void>.delayed(Duration.zero);
    return online ? Uint8List(2000) : null;
  }

  @override
  void abort() {}
  @override
  Future<bool> metered() async => mobile;
  @override
  Future<bool> left() async => leftOn;
  @override
  Future<void> setLeft(bool on) async => leftOn = on;
}
