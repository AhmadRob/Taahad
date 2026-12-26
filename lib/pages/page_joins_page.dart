import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/mushaf_data.dart';
import '../services/page_joins.dart';
import '../state/app_state.dart';
import '../widgets/ask.dart';
import '../widgets/aura.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import '../widgets/mark.dart';

/// Page to page: the last line of a page is shown, the reader recites how
/// the next one begins, then sees it. Pages known well are often lost at
/// the turn between them.
class PageJoinsPage extends StatefulWidget {
  const PageJoinsPage({super.key, this.demoRevealed = false});

  /// Demo mode only: open with the answer showing.
  final bool demoRevealed;

  @override
  State<PageJoinsPage> createState() => _PageJoinsPageState();
}

class _PageJoinsPageState extends State<PageJoinsPage> {
  late final List<PageJoin> _items = () {
    final state = context.read<AppState>();
    return PageJoin.pick(state.portionVerses, state.levelOf,
        widget.demoRevealed ? Random(2) : Random());
  }();
  int _index = 0;
  int _right = 0;
  late bool _revealed = widget.demoRevealed;

  late final AppState _state;

  @override
  void initState() {
    super.initState();
    _state = context.read<AppState>();
    MushafData.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    Future.delayed(const Duration(milliseconds: 100), _state.settle);
    super.dispose();
  }

  Future<void> _rate(bool right) async {
    final state = context.read<AppState>();
    // What was recalled is how the next page begins.
    await state.recordVerse(_items[_index].first, right);
    if (right) _right++;
    if (!mounted) return;
    if (_index + 1 < _items.length) {
      setState(() {
        _index++;
        _revealed = false;
      });
      return;
    }
    await state.refreshToday();
    if (!mounted) return;
    final t = state.t;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    notify(messenger, '${t.sessionDone}. ${t.correctOf(_right, _items.length)}');
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final scale = state.settings.quranFontScale;

    if (_items.isEmpty) {
      return PushedPage(title: t.pageJoins, children: [
        Text(t.pageJoinsNone, style: theme.textTheme.bodyMedium),
      ]);
    }
    final join = _items[_index];

    Widget side(int page, {required bool last}) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.xs),
              child: Text(last ? t.pageEnds(page) : t.pageBegins(page),
                  style: theme.textTheme.labelMedium
                      ?.copyWith(color: last ? p.muted : p.accent)),
            ),
            const SizedBox(height: Gap.s),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(Gap.xl),
              decoration: BoxDecoration(
                color: last ? p.sunken : p.accentSoft,
                borderRadius: BorderRadius.circular(Gap.radius),
              ),
              child: Text(
                PageJoin.line(page, last: last),
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.start,
                style: AppTheme.quran(context, size: 23, scale: scale),
              ),
            ),
          ],
        );

    return Aura(
      strength: 0.45,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                    Gap.page - 13, Gap.s, Gap.page, Gap.s),
                child: Row(
                  children: [
                    SizedBox(
                      width: 40,
                      height: 40,
                      child: InkResponse(
                        onTap: () => Navigator.of(context).pop(),
                        radius: 22,
                        child: Icon(Icons.close_rounded, size: 24, color: p.ink),
                      ),
                    ),
                    const SizedBox(width: Gap.s),
                    Expanded(
                      child: Chain(
                        count: _items.length,
                        maxHeight: 40,
                        done: {
                          for (var i = 0; i < _index + (_revealed ? 1 : 0); i++)
                            i
                        },
                        current: _index,
                      ),
                    ),
                    const SizedBox(width: Gap.m),
                    Text('${t.number(_index + 1)} / ${t.number(_items.length)}',
                        style: theme.textTheme.labelMedium),
                  ],
                ),
              ),
              Expanded(
                child: !MushafData.isLoaded
                    ? const Center(child: BrandLoader())
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(
                            Gap.page, Gap.l, Gap.page, Gap.xxl),
                        children: [
                          Text(t.pageJoinsAsk,
                              style: theme.textTheme.titleLarge),
                          Text(t.surahName(join.last.surah),
                              style: theme.textTheme.bodySmall),
                          const SizedBox(height: Gap.xl),
                          side(join.page, last: true),
                          // The two pages, apart until the turn is made.
                          Padding(
                            padding:
                                const EdgeInsets.symmetric(vertical: Gap.xl),
                            child: Center(
                              child: TaahadMark(
                                  key: ValueKey(_index),
                                  width: 62,
                                  closeness: _revealed ? 1 : 0,
                                  duration: const Duration(milliseconds: 420)),
                            ),
                          ),
                          if (_revealed)
                            side(join.page + 1, last: false)
                          else
                            Text(t.pageJoinsHow,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyMedium
                                    ?.copyWith(color: p.muted)),
                        ],
                      ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding:
                const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.m),
            child: !_revealed
                ? FilledButton(
                    onPressed: () => setState(() => _revealed = true),
                    child: Text(t.pageJoinsReveal))
                : Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                            onPressed: () => _rate(false),
                            child: Text(t.iMissedIt)),
                      ),
                      const SizedBox(width: Gap.s),
                      Expanded(
                        child: FilledButton(
                            onPressed: () => _rate(true),
                            child: Text(t.iKnewIt)),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
