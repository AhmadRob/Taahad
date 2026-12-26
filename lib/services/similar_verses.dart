import 'package:flutter/foundation.dart';

import '../data/quran_source.dart';
import '../models/verse_ref.dart';

/// Two verses that read almost the same (mutashabihat).
class SimilarPair {
  final VerseRef a;
  final VerseRef b;
  final double score; // 0..1, share of common word triples
  const SimilarPair(this.a, this.b, this.score);

  VerseRef other(VerseRef v) => v == a ? b : a;
}

/// Finds similar verses across the whole Quran by comparing word triples
/// (after removing diacritics). Built once, in the background.
class SimilarVerses {
  SimilarVerses._();

  static List<SimilarPair>? _pairs;
  static Map<VerseRef, List<SimilarPair>>? _byVerse;
  static Future<void>? _loading;

  static bool get isReady => _pairs != null;
  static List<SimilarPair> get pairs => _pairs ?? const [];

  static List<SimilarPair> partnersOf(VerseRef v) =>
      _byVerse?[v] ?? const [];

  static Future<void> load() => _loading ??= () async {
        final raw = await compute(buildSimilarPairs, QuranSource.allPlain);
        final list = [
          for (final r in raw)
            SimilarPair(VerseRef(r[0], r[1]), VerseRef(r[2], r[3]), r[4] / 1000)
        ];
        final by = <VerseRef, List<SimilarPair>>{};
        for (final p in list) {
          by.putIfAbsent(p.a, () => []).add(p);
          by.putIfAbsent(p.b, () => []).add(p);
        }
        _byVerse = by;
        _pairs = list;
      }();

  // ---- text helpers (also used to show differences) ------------------------

  static final _marks = RegExp(
      '[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640\u200f\u200e]');

  static final _alefs = RegExp('[ٱأإآ]');
  static final _spaces = RegExp(r'\s+');

  static String normalizeWord(String w) => w
      .replaceAll(_marks, '')
      .replaceAll(_alefs, 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي');

  /// Original words and their normalized forms, without empty tokens.
  static (List<String>, List<String>) words(String text) {
    final orig = <String>[], norm = <String>[];
    for (final w in text.split(_spaces)) {
      final n = normalizeWord(w);
      if (n.isEmpty) continue;
      orig.add(w);
      norm.add(n);
    }
    return (orig, norm);
  }

  /// For each word of [a], true if it is not part of the longest common
  /// word sequence with [b] — i.e. it is a difference to watch.
  static List<bool> differences(List<String> a, List<String> b) {
    final n = a.length, m = b.length;
    final dp = List.generate(n + 1, (_) => List.filled(m + 1, 0));
    for (var i = n - 1; i >= 0; i--) {
      for (var j = m - 1; j >= 0; j--) {
        dp[i][j] = a[i] == b[j]
            ? dp[i + 1][j + 1] + 1
            : (dp[i + 1][j] > dp[i][j + 1] ? dp[i + 1][j] : dp[i][j + 1]);
      }
    }
    final diff = List.filled(n, true);
    var i = 0, j = 0;
    while (i < n && j < m) {
      if (a[i] == b[j]) {
        diff[i] = false;
        i++;
        j++;
      } else if (dp[i + 1][j] >= dp[i][j + 1]) {
        i++;
      } else {
        j++;
      }
    }
    return diff;
  }
}

/// Runs in a background isolate. [plain] holds the plain text of every verse
/// in Mushaf order. Returns [s1, a1, s2, a2, score*1000] rows.
List<List<int>> buildSimilarPairs(List<String> plain) {
  const minWords = 4, maxBucket = 16, minScore = 0.3;
  final refs = <List<int>>[];
  final shingles = <Set<String>>[];
  final texts = <String>[];
  var idx = 0;
  for (var s = 1; s <= QuranSource.surahCount; s++) {
    final count = QuranSource.verseCount(s);
    for (var a = 1; a <= count; a++, idx++) {
      final (_, norm) = SimilarVerses.words(plain[idx]);
      if (norm.length < minWords) continue;
      final set = <String>{};
      for (var i = 0; i + 2 < norm.length; i++) {
        set.add('${norm[i]} ${norm[i + 1]} ${norm[i + 2]}');
      }
      refs.add([s, a]);
      shingles.add(set);
      texts.add(norm.join(' '));
    }
  }

  final index = <String, List<int>>{};
  for (var i = 0; i < shingles.length; i++) {
    for (final sh in shingles[i]) {
      index.putIfAbsent(sh, () => []).add(i);
    }
  }

  final shared = <int, int>{};
  for (final bucket in index.values) {
    if (bucket.length < 2 || bucket.length > maxBucket) continue;
    for (var x = 0; x < bucket.length; x++) {
      for (var y = x + 1; y < bucket.length; y++) {
        final key = bucket[x] * 8000 + bucket[y];
        shared[key] = (shared[key] ?? 0) + 1;
      }
    }
  }

  final out = <List<int>>[];
  shared.forEach((key, common) {
    if (common < 2) return;
    final i = key ~/ 8000, j = key % 8000;
    if (texts[i] == texts[j]) return; // identical: nothing to tell apart
    final ri = refs[i], rj = refs[j];
    if (ri[0] == rj[0] && (ri[1] - rj[1]).abs() <= 1) return; // neighbours
    final union = shingles[i].length + shingles[j].length - common;
    final score = common / union;
    if (score < minScore) return;
    out.add([ri[0], ri[1], rj[0], rj[1], (score * 1000).round()]);
  });
  out.sort((x, y) => y[4] - x[4]);
  return out;
}
