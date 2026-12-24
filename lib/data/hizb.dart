import '../models/verse_ref.dart';
import 'quran_source.dart';

/// The 240 hizb quarters (ارباع الأحزاب): the verse each one starts with,
/// as a number from 1 (Al-Fatiha 1) to 6236. Standard Hafs list (Tanzil,
/// via quran-meta), with Al-Hijr 49 as in the King Fahd Mushaf
/// (the list says 50). The King Fahd text marks these with ۞.
const hizbQuarterStarts = <int>[
  1, 33, 51, 67, 82, 99, 113, 131, 149, 165, 184, 196,
  210, 226, 240, 250, 260, 270, 279, 290, 308, 326, 345, 368,
  386, 406, 426, 446, 464, 479, 494, 505, 517, 529, 551, 567,
  581, 593, 607, 628, 641, 656, 670, 681, 696, 710, 720, 736,
  751, 766, 778, 802, 825, 848, 863, 884, 900, 916, 930, 940,
  955, 985, 1001, 1019, 1042, 1071, 1096, 1110, 1125, 1143, 1161, 1182,
  1201, 1221, 1236, 1254, 1269, 1281, 1295, 1310, 1328, 1346, 1357, 1375,
  1390, 1417, 1435, 1454, 1479, 1497, 1514, 1534, 1557, 1581, 1603, 1626,
  1649, 1673, 1697, 1712, 1726, 1742, 1760, 1778, 1803, 1851, 1902, 1931,
  1952, 1976, 1991, 2012, 2030, 2052, 2079, 2099, 2128, 2157, 2172, 2191,
  2215, 2239, 2272, 2309, 2349, 2403, 2431, 2459, 2484, 2512, 2534, 2566,
  2596, 2614, 2633, 2655, 2674, 2709, 2748, 2792, 2812, 2826, 2844, 2856,
  2876, 2908, 2933, 2984, 3043, 3113, 3160, 3186, 3215, 3241, 3264, 3281,
  3303, 3328, 3341, 3366, 3386, 3410, 3440, 3463, 3491, 3514, 3534, 3551,
  3564, 3584, 3593, 3616, 3630, 3652, 3675, 3701, 3733, 3765, 3810, 3871,
  3933, 3991, 4022, 4066, 4090, 4111, 4134, 4154, 4174, 4199, 4227, 4243,
  4265, 4285, 4299, 4323, 4349, 4382, 4431, 4485, 4511, 4531, 4555, 4578,
  4601, 4613, 4626, 4657, 4706, 4759, 4810, 4855, 4902, 4980, 5054, 5091,
  5105, 5118, 5137, 5157, 5178, 5192, 5218, 5230, 5242, 5272, 5324, 5394,
  5448, 5495, 5552, 5610, 5673, 5759, 5830, 5885, 5949, 6024, 6091, 6155
];

/// Verse for a number from 1 to 6236.
VerseRef verseAt(int n) {
  var left = n;
  for (var s = 1; s <= 114; s++) {
    final c = QuranSource.verseCount(s);
    if (left <= c) return VerseRef(s, left);
    left -= c;
  }
  return const VerseRef(114, 6);
}

/// First verse of quarter [q] (1..240).
VerseRef quarterStart(int q) => verseAt(hizbQuarterStarts[q - 1]);

/// First verse of hizb [h] (1..60).
VerseRef hizbStart(int h) => quarterStart((h - 1) * 4 + 1);

/// Quarter (1..240) that holds [v].
int quarterOf(VerseRef v) {
  final n = QuranSource.indexOf(v.surah, v.ayah) + 1;
  var lo = 0, hi = hizbQuarterStarts.length - 1;
  while (lo < hi) {
    final mid = (lo + hi + 1) >> 1;
    if (hizbQuarterStarts[mid] <= n) {
      lo = mid;
    } else {
      hi = mid - 1;
    }
  }
  return lo + 1;
}

/// Hizb (1..60) that holds [v].
int hizbOf(VerseRef v) => (quarterOf(v) - 1) ~/ 4 + 1;
