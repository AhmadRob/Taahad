import 'dart:math';

import '../data/mushaf_data.dart';
import '../data/quran_source.dart';
import '../models/verse_ref.dart';
import '../state/app_state.dart' show MemoryLevel;

/// The place where one page ends and the next begins.
class PageJoin {
  const PageJoin(this.page, this.last, this.first);

  /// The page that ends here; the next is [page] + 1.
  final int page;
  final VerseRef last, first;

  /// The joins inside [portion]: both sides memorized, and the surah goes on
  /// (after a surah ends, the question would be another one).
  static List<PageJoin> inside(Iterable<VerseRef> portion) {
    final known = portion.toSet();
    final out = <PageJoin>[];
    for (var p = 1; p < 604; p++) {
      final a = QuranSource.versesOnPage(p).last;
      final b = QuranSource.versesOnPage(p + 1).first;
      final last = VerseRef(a[0], a[1]), first = VerseRef(b[0], b[1]);
      if (last.surah != first.surah || first.ayah != last.ayah + 1) continue;
      if (known.contains(last) && known.contains(first)) {
        out.add(PageJoin(p, last, first));
      }
    }
    return out;
  }

  /// Up to [count] joins, the weakest beginnings first, mixed within a level.
  static List<PageJoin> pick(Iterable<VerseRef> portion,
      MemoryLevel Function(VerseRef) levelOf, Random random,
      {int count = 10}) {
    int rank(PageJoin j) => switch (levelOf(j.first)) {
          MemoryLevel.weak => 0,
          MemoryLevel.fresh => 1,
          MemoryLevel.steady => 2,
          MemoryLevel.mastered => 3,
        };
    final all = inside(portion)..shuffle(random);
    final ranked = [for (final j in all) (rank(j), j)];
    return [
      for (var r = 0; r < 4; r++)
        for (final (k, j) in ranked)
          if (k == r) j
    ].take(count).toList();
  }

  /// A printed line of a page, word for word: the last one, or the first.
  static String line(int page, {required bool last}) {
    final lines = MushafData.page(page)
        .where((l) => l.kind == LineKind.text)
        .toList();
    final l = last ? lines.last : lines.first;
    return [
      for (final r in l.runs)
        ...MushafData.words(r.verse).sublist(
            r.from, min(r.to + 1, MushafData.words(r.verse).length))
    ].join(' ');
  }
}
