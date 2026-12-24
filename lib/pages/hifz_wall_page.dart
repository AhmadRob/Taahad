import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/quran_source.dart';
import '../state/app_state.dart';
import '../widgets/aura.dart';
import '../widgets/brand.dart';
import '../widgets/mark.dart';
import 'map_page.dart';
import 'mushaf_page.dart';

/// All 604 pages as one wall, coloured by memory. Pinch to zoom, tap a
/// page to open it. Juz are separated by a small gap.
class HifzWallPage extends StatefulWidget {
  const HifzWallPage({super.key});

  @override
  State<HifzWallPage> createState() => _HifzWallPageState();
}

class _HifzWallPageState extends State<HifzWallPage> {
  final _zoom = TransformationController();
  int? _hover;

  static const cols = 23; // one row per juz; the longest has 23 pages
  static const cell = 16.0, gap = 2.0;

  /// Row per juz, column = page within the juz.
  static final List<List<int>> _rows = () {
    final rows = <List<int>>[];
    for (var j = 1; j <= 30; j++) {
      final r = QuranSource.juzRanges(j);
      final s = r.keys.reduce((a, b) => a < b ? a : b);
      final start = QuranSource.page(s, r[s]![0]);
      final e = r.keys.reduce((a, b) => a > b ? a : b);
      final end = QuranSource.page(e, r[e]![1]);
      rows.add([for (var p = start; p <= end; p++) p]);
    }
    // A page shared by two juz stays in the first.
    for (var i = 1; i < rows.length; i++) {
      if (rows[i].isNotEmpty && rows[i - 1].contains(rows[i].first)) {
        rows[i].removeAt(0);
      }
    }
    return rows;
  }();

  int? _pageAt(Offset scene) {
    final row = (scene.dy / (cell + gap * 3)).floor();
    final col = (scene.dx / (cell + gap)).floor();
    if (row < 0 || row >= _rows.length || col < 0) return null;
    // RTL: column 0 on the right.
    final rtlCol = cols - 1 - col;
    final r = _rows[row];
    return rtlCol >= 0 && rtlCol < r.length ? r[rtlCol] : null;
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final portion = state.portionVerses.toSet();
    final byPage = state.portionByPage;
    Color colorOf(int page) {
      if (!byPage.containsKey(page)) return p.line.withValues(alpha: 0.5);
      return strengthColor(state.levelOfVerses(byPage[page]!), p);
    }

    final width = cols * (cell + gap);
    final height = _rows.length * (cell + gap * 3);

    return Aura(
      strength: 0.7,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(4, Gap.s, Gap.page, 0),
                child: Row(
                  children: [
                    IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.arrow_back_rounded)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t.wallTitle, style: theme.textTheme.titleLarge),
                          Text(t.wallHint, style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Gap.s),
              SizedBox(
                height: 40,
                child: Center(
                  child: Text(
                    _hover == null
                        ? t.pagesInPortion(byPage.length)
                        : t.pageAndSurah(_hover!,
                            t.surahName(QuranSource.versesOnPage(_hover!).first[0])),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ),
              Expanded(
                child: LayoutBuilder(builder: (context, c) {
                  // All thirty juz in view at once, however tall the phone.
                  final fit = math.min((c.maxWidth - 32) / width,
                      (c.maxHeight - 32) / height);
                  final side = (c.maxWidth - width * fit) / 2;
                  return InteractiveViewer(
                    transformationController: _zoom,
                    minScale: 0.5,
                    maxScale: 8,
                    boundaryMargin: const EdgeInsets.all(200),
                    constrained: false,
                    child: Padding(
                      padding:
                          EdgeInsets.symmetric(horizontal: side, vertical: 16),
                      child: GestureDetector(
                        onTapUp: (d) {
                          final pg = _pageAt(d.localPosition / fit);
                          if (pg == null) return;
                          HapticFeedback.selectionClick();
                          setState(() => _hover = pg);
                          MushafPage.open(context, pg);
                        },
                        onLongPressStart: (d) =>
                            setState(() => _hover = _pageAt(d.localPosition / fit)),
                        onLongPressMoveUpdate: (d) {
                          final pg = _pageAt(d.localPosition / fit);
                          if (pg != _hover) {
                            HapticFeedback.selectionClick();
                            setState(() => _hover = pg);
                          }
                        },
                        child: CustomPaint(
                          size: Size(width * fit, height * fit),
                          painter: _WallPainter(
                            rows: _rows,
                            colorOf: colorOf,
                            scale: fit,
                            highlight: _hover,
                            outline: p.ink,
                            portion: portion.isNotEmpty,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.l),
                child: Wrap(
                  spacing: Gap.l,
                  runSpacing: Gap.s,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final (l, label) in [
                      (MemoryLevel.mastered, t.legendStrong),
                      (MemoryLevel.steady, t.legendSteady),
                      (MemoryLevel.weak, t.legendWeak),
                      (MemoryLevel.fresh, t.legendNew),
                    ])
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        DiamondDot(strengthColor(l, p)),
                        const SizedBox(width: 6),
                        Text(label, style: theme.textTheme.bodySmall),
                      ]),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WallPainter extends CustomPainter {
  _WallPainter({
    required this.rows,
    required this.colorOf,
    required this.scale,
    required this.highlight,
    required this.outline,
    required this.portion,
  });
  final List<List<int>> rows;
  final Color Function(int) colorOf;
  final double scale;
  final int? highlight;
  final Color outline;
  final bool portion;

  @override
  void paint(Canvas canvas, Size size) {
    const cell = _HifzWallPageState.cell, gap = _HifzWallPageState.gap;
    const cols = _HifzWallPageState.cols;
    canvas.scale(scale);
    final paint = Paint();
    for (var r = 0; r < rows.length; r++) {
      for (var i = 0; i < rows[r].length; i++) {
        final pg = rows[r][i];
        final x = (cols - 1 - i) * (cell + gap);
        final y = r * (cell + gap * 3);
        final mid = Offset(x + cell / 2, y + cell / 2);
        final shape = Diamond.reaching(mid, cell / 2 + 1.2);
        paint
          ..color = colorOf(pg)
          ..style = PaintingStyle.fill;
        canvas.drawPath(shape, paint);
        if (pg == highlight) {
          canvas.drawPath(
              Diamond.reaching(mid, cell / 2 + 3),
              Paint()
                ..color = outline
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.5);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_WallPainter old) => true;
}

/// Small helper so other screens can open the wall.
void openHifzWall(BuildContext context) => Navigator.of(context)
    .push(MaterialPageRoute(builder: (_) => const HifzWallPage()));

