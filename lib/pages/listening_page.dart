import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../widgets/ask.dart';
import '../widgets/icons.dart';

import '../core/day.dart';
import '../core/theme.dart';
import '../data/quran_source.dart';
import '../models/verse_ref.dart';
import '../services/fsrs.dart';
import '../services/recitation.dart';
import '../state/app_state.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import '../widgets/aura.dart';

/// Listening: hear a verse, recite the next one from memory, reveal it,
/// then say honestly whether you had it right.
class ListeningPage extends StatefulWidget {
  const ListeningPage({super.key, this.demoRevealed = false});

  /// Demo mode only: open with the answer showing.
  final bool demoRevealed;

  @override
  State<ListeningPage> createState() => _ListeningPageState();
}

class _ListeningPageState extends State<ListeningPage> {
  late final List<VerseRef> _items = _pick(context.read<AppState>());
  int _index = 0;
  late bool _revealed = widget.demoRevealed;
  int _right = 0;

  /// Up to 10 verses that have a next verse: due ones first.
  static List<VerseRef> _pick(AppState state) {
    final today = todayNumber();
    final withNext = state.portionVerses
        .where((v) => v.ayah < QuranSource.verseCount(v.surah))
        .toList();
    final due = <VerseRef>[], rest = <VerseRef>[];
    for (final v in withNext) {
      final c = state.cards[v.key];
      (c != null && Fsrs.isDue(c, today) ? due : rest).add(v);
    }
    due.shuffle();
    rest.shuffle();
    return [...due, ...rest].take(10).toList();
  }

  VerseRef get _v => _items[_index];
  VerseRef get _next => VerseRef(_v.surah, _v.ayah + 1);

  late final AppState _state;

  @override
  void initState() {
    super.initState();
    _state = context.read<AppState>();
    if (!widget.demoRevealed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_items.isNotEmpty) Recitation.play(_v);
      });
    }
  }

  @override
  void dispose() {
    Future.delayed(const Duration(milliseconds: 100), _state.settle);
    Recitation.stop();
    super.dispose();
  }

  void _reveal() {
    setState(() => _revealed = true);
    Recitation.play(_next);
  }

  Future<void> _rate(bool right) async {
    final state = context.read<AppState>();
    await state.recordVerse(_v, right);
    if (right) _right++;
    if (!mounted) return;
    if (_index + 1 >= _items.length) {
      await Recitation.stop();
      await state.refreshToday();
      if (!mounted) return;
      final t = state.t;
      Navigator.of(context).pop();
      notify(ScaffoldMessenger.of(context),
          '${t.sessionDone}. ${t.correctOf(_right, _items.length)}');
      return;
    }
    setState(() {
      _index++;
      _revealed = false;
    });
    Recitation.play(_v);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final scale = state.settings.quranFontScale;

    if (_items.isEmpty) {
      return PushedPage(title: t.listening, children: [
        Text(t.nothingToQuiz, style: theme.textTheme.bodyMedium),
      ]);
    }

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
                      for (var i = 0; i < _index + (_revealed ? 1 : 0); i++) i
                    },
                    current: _index,
                  )),
                  const SizedBox(width: Gap.m),
                  Text('${t.number(_index + 1)} / ${t.number(_items.length)}',
                      style: theme.textTheme.labelMedium),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding:
                    const EdgeInsets.fromLTRB(Gap.page, Gap.l, Gap.page, Gap.xxl),
                children: [
                  Text(t.listenTitle, style: theme.textTheme.titleLarge),
                  Text(t.surahName(_v.surah), style: theme.textTheme.bodySmall),
                  const SizedBox(height: Gap.xs),
                  Text(t.listenInstruction,
                      style: theme.textTheme.bodyMedium?.copyWith(color: p.muted)),
                  const SizedBox(height: Gap.l),
                  _VerseBox(
                    verse: _v,
                    scale: scale,
                    muted: false,
                  ),
                  const SizedBox(height: Gap.m),
                  _PlayButton(verse: _v, label: t.playVerse),
                  const SizedBox(height: Gap.xl),
                  if (_revealed) ...[
                    _VerseBox(verse: _next, scale: scale, muted: false, accent: true),
                    const SizedBox(height: Gap.s),
                    Text(t.verseRef(_next), style: theme.textTheme.bodySmall),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.m),
          child: !_revealed
              ? FilledButton(onPressed: _reveal, child: Text(t.reveal))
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
                          onPressed: () => _rate(true), child: Text(t.iKnewIt)),
                    ),
                  ],
                ),
        ),
      ),
    ),
    );
  }
}

class _VerseBox extends StatelessWidget {
  const _VerseBox(
      {required this.verse,
      required this.scale,
      required this.muted,
      this.accent = false});
  final VerseRef verse;
  final double scale;
  final bool muted;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(Gap.xl),
      decoration: BoxDecoration(
        color: accent ? p.accentSoft : p.sunken,
        borderRadius: BorderRadius.circular(Gap.radius),
      ),
      child: Text(
        QuranSource.verse(verse.surah, verse.ayah) +
            QuranSource.verseEndSymbol(verse.ayah),
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.start,
        style: AppTheme.quran(context, size: 23, scale: scale),
      ),
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.verse, required this.label});
  final VerseRef verse;
  final String label;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: Recitation.state,
      builder: (context, snap) {
        final key = Recitation.verseKey(verse);
        final active = Recitation.isActive(key, snap.data);
        return Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton.icon(
            onPressed: () => active ? Recitation.stop() : Recitation.play(verse),
            icon: active && Recitation.isLoading(snap.data)
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : SoundIcon(playing: active, size: 18),
            label: Text(label),
          ),
        );
      },
    );
  }
}
