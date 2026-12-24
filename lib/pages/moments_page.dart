import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/quran_source.dart';
import '../services/sharing.dart';
import '../state/app_state.dart';
import '../widgets/brand.dart';
import '../widgets/mark.dart';
import '../widgets/week_chain.dart';
import 'shell_page.dart';

const _green = Color(0xFF004D40);
const _mist = Color(0xFFEAF6F4);

/// Today is done: the two dots meet, on the brand's own green.
class DayCompletePage extends StatelessWidget {
  const DayCompletePage({super.key, required this.session, this.mistakes = 0});

  /// The session's own page, one tap away.
  final Widget session;
  final int mistakes;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final theme = Theme.of(context);
    return BrandCover(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: Gap.xxl),
              child: Column(
                children: [
                  const TaahadMark(
                      from: 0,
                      apart: 2.6,
                      width: 340,
                      ink: MarkInk.reverse,
                      duration: Duration(milliseconds: 1200)),
                  const SizedBox(height: Gap.xl),
                  Text(t.dotsMet,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium
                          ?.copyWith(color: Colors.white, fontSize: 32)),
                  const SizedBox(height: Gap.s),
                  Text(t.dayDoneBody(state.versesToday),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyLarge
                          ?.copyWith(color: _mist.withAlpha(215))),
                  const SizedBox(height: Gap.xxl * 1.4),
                  const WeekChain(reverse: true, names: false),
                  const SizedBox(height: Gap.m),
                  Text(t.daysLinked(state.streak),
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(color: _mist.withAlpha(215))),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding:
                const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.s),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FilledButton(
                  style: coverButton,
                  onPressed: () {
                    ShellPage.tab.value = ShellPage.today;
                    Navigator.of(context).pop();
                  },
                  child: Text(t.done),
                ),
                const SizedBox(height: Gap.xs),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: _mist),
                  onPressed: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute(builder: (_) => session)),
                  child: Text(
                      mistakes > 0 ? t.seeMistakes(mistakes) : t.seeSession),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A whole juz held, or a khatma finished: the only place the overlap
/// turns gold. [juz] null means a khatma.
class MilestonePage extends StatelessWidget {
  const MilestonePage({super.key, this.juz, this.next});
  final int? juz;

  /// Shown after this one; without it, the page just closes.
  final Widget? next;

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final j = juz;
    return Container(
      decoration: BoxDecoration(
        color: p.bg,
        gradient: RadialGradient(
          center: const Alignment(0, -0.35),
          radius: 0.95,
          colors: [
            Color.alphaBlend(
                Palette.gold.withAlpha(dark ? 46 : 74), dark ? p.bg : Colors.white),
            dark ? p.bg : Colors.white,
          ],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: Gap.xxl),
              child: Column(
                children: [
                  const TaahadMark(
                      from: 0,
                      apart: 2.4,
                      width: 360,
                      ink: MarkInk.gold,
                      duration: Duration(milliseconds: 1200)),
                  const SizedBox(height: Gap.xl),
                  Text(j == null ? t.khatmaDone : t.juzHeld(j),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium
                          ?.copyWith(fontSize: 30)),
                  const SizedBox(height: Gap.s),
                  Text(j == null ? t.khatmaDoneHint : t.juzHeldBody,
                      textAlign: TextAlign.center,
                      style:
                          theme.textTheme.bodyLarge?.copyWith(color: p.muted)),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding:
                const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.s),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FilledButton(
                  onPressed: () => showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    showDragHandle: true,
                    builder: (_) => MilestoneCardSheet(juz: j),
                  ),
                  child: Text(t.shareImage),
                ),
                const SizedBox(height: Gap.xs),
                TextButton(
                  onPressed: () {
                    final n = next;
                    if (n == null) {
                      Navigator.of(context).pop();
                    } else {
                      Navigator.of(context).pushReplacement(
                          MaterialPageRoute(builder: (_) => n));
                    }
                  },
                  child: Text(next == null ? t.back : t.next),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The card to share: white, framed by the chain, always in the brand's
/// own colours.
class MilestoneCardSheet extends StatefulWidget {
  const MilestoneCardSheet({super.key, this.juz});
  final int? juz;

  @override
  State<MilestoneCardSheet> createState() => _MilestoneCardSheetState();
}

class _MilestoneCardSheetState extends State<MilestoneCardSheet> {
  final _card = GlobalKey();
  bool _sharing = false;

  Future<void> _share() async {
    setState(() => _sharing = true);
    try {
      final boundary =
          _card.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data != null) {
        await Sharing.shareBytes(
            data.buffer.asUint8List(), 'taahad-card.png', 'image/png');
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    final theme = Theme.of(context);
    final j = widget.juz;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RepaintBoundary(
              key: _card,
              // The card keeps the light brand colours in every theme.
              child: Theme(
                data: AppTheme.build(AppStyle.teal, Brightness.light),
                child: Builder(
                  builder: (context) => Container(
                    color: Colors.white,
                    child: Column(
                      children: [
                        _band(),
                        const SizedBox(height: Gap.xxl),
                        const TaahadMark(
                            apart: 1, width: 92, ink: MarkInk.gold),
                        const SizedBox(height: Gap.l),
                        Text(t.cardTitle,
                            style: theme.textTheme.headlineMedium
                                ?.copyWith(color: _green)),
                        const SizedBox(height: Gap.xs),
                        Padding(
                          padding:
                              const EdgeInsets.symmetric(horizontal: Gap.xl),
                          child: Text(
                              j == null ? t.khatmaCardLine : t.juzCardLine(j),
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyLarge
                                  ?.copyWith(color: const Color(0xFF12302B))),
                        ),
                        const SizedBox(height: Gap.l),
                        Padding(
                          padding:
                              const EdgeInsets.symmetric(horizontal: Gap.xl),
                          child: Text(
                              '${QuranSource.verse(54, 17)}${QuranSource.verseEndSymbol(17)}',
                              textAlign: TextAlign.center,
                              textDirection: TextDirection.rtl,
                              style: AppTheme.quran(context,
                                  size: 20, color: _green)),
                        ),
                        const SizedBox(height: Gap.l),
                        Wordmark(
                            width: t.isAr ? 76 : 96,
                            latin: !t.isAr,
                            color: _green),
                        const SizedBox(height: Gap.s),
                        Text(t.cardDate(DateTime.now()),
                            style: theme.textTheme.bodySmall
                                ?.copyWith(color: const Color(0xFF54706A))),
                        const SizedBox(height: Gap.xl),
                        _band(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: Gap.l),
            FilledButton(
              onPressed: _sharing ? null : _share,
              child: Text(t.shareImage),
            ),
          ],
        ),
      ),
    );
  }

  Widget _band() => Chain(
      count: 16, done: {for (var i = 0; i < 16; i++) i}, maxHeight: 60);
}
