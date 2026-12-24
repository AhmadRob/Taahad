import 'dart:async';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:provider/provider.dart';

import '../widgets/icons.dart';

import '../core/day.dart';
import '../core/theme.dart';
import '../data/quran_source.dart';
import '../models/verse_ref.dart';
import '../services/fsrs.dart';
import '../services/recitation.dart';
import '../state/app_state.dart';
import '../widgets/aura.dart';
import '../widgets/common.dart';

/// Revision without looking at the screen: a verse plays, a pause leaves
/// time to recite the next one, then the next verse plays so you can check.
class HandsFreePage extends StatefulWidget {
  const HandsFreePage({super.key});

  @override
  State<HandsFreePage> createState() => _HandsFreePageState();
}

enum _Phase { idle, prompt, pause, answer }

class _HandsFreePageState extends State<HandsFreePage> {
  late final List<VerseRef> _items = _pick(context.read<AppState>());
  int _index = 0;
  int _pause = 6;
  _Phase _phase = _Phase.idle;
  bool _running = false;
  int _countdown = 0;
  int _runId = 0;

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
    return [...due, ...rest].take(30).toList();
  }

  @override
  void dispose() {
    _runId++;
    Recitation.stop();
    super.dispose();
  }

  Future<void> _waitForEnd(int id) async {
    try {
      await Recitation.player.processingStateStream
          .firstWhere((s) => s == ProcessingState.completed || _runId != id)
          .timeout(const Duration(seconds: 90));
    } catch (_) {}
  }

  Future<void> _run() async {
    final id = ++_runId;
    setState(() => _running = true);
    while (mounted && id == _runId && _index < _items.length) {
      final v = _items[_index];
      setState(() => _phase = _Phase.prompt);
      await Recitation.play(v);
      await _waitForEnd(id);
      if (id != _runId || !mounted) return;
      setState(() => _phase = _Phase.pause);
      for (var s = _pause; s > 0; s--) {
        if (id != _runId || !mounted) return;
        setState(() => _countdown = s);
        await Future.delayed(const Duration(seconds: 1));
      }
      if (id != _runId || !mounted) return;
      setState(() => _phase = _Phase.answer);
      await Recitation.play(VerseRef(v.surah, v.ayah + 1));
      await _waitForEnd(id);
      if (id != _runId || !mounted) return;
      await Future.delayed(const Duration(milliseconds: 1200));
      setState(() => _index++);
    }
    if (mounted && id == _runId) {
      setState(() {
        _running = false;
        _phase = _Phase.idle;
      });
    }
  }

  void _stop() {
    _runId++;
    Recitation.stop();
    setState(() {
      _running = false;
      _phase = _Phase.idle;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final done = _index >= _items.length;
    final v = done || _items.isEmpty ? null : _items[_index];

    final label = switch (_phase) {
      _Phase.prompt => t.handsListen,
      _Phase.pause => t.handsRecite(_countdown),
      _Phase.answer => t.handsCheck,
      _Phase.idle => done ? t.sessionDone : t.handsReady,
    };

    return Aura(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back_rounded)),
                ),
                PageHeader(title: t.handsFree, subtitle: t.handsFreeHint),
                const Spacer(),
                // One large, calm status, readable at a glance.
                Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    width: 200,
                    height: 200,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: p.surface.withValues(alpha: 0.8),
                      boxShadow: [
                        BoxShadow(
                          color: p.accent.withValues(
                              alpha: _phase == _Phase.pause ? 0.45 : 0.2),
                          blurRadius: _phase == _Phase.pause ? 70 : 40,
                        ),
                      ],
                    ),
                    child: Center(
                      child: Icon(
                        switch (_phase) {
                          _Phase.prompt => Icons.headphones_rounded,
                          _Phase.pause => Icons.record_voice_over_rounded,
                          _Phase.answer => Icons.check_rounded,
                          _Phase.idle => Icons.play_arrow_rounded,
                        },
                        size: 72,
                        color: p.accent,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: Gap.xl),
                Text(label,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall),
                if (v != null)
                  Text(
                      '${t.verseRef(v)} · ${t.number(_index + 1)} / ${t.number(_items.length)}',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall),
                const Spacer(),
                Text(t.pauseLength, style: theme.textTheme.bodySmall),
                const SizedBox(height: Gap.xs),
                Wrap(
                  spacing: Gap.s,
                  children: [
                    for (final s in const [4, 6, 10, 15])
                      ChoiceChip(
                        showCheckmark: false,
                        selected: _pause == s,
                        label: Text(t.seconds(s)),
                        onSelected: (_) => setState(() => _pause = s),
                      ),
                  ],
                ),
                const SizedBox(height: Gap.l),
                if (_items.isEmpty)
                  Text(t.nothingToQuiz, textAlign: TextAlign.center)
                else
                  FilledButton.icon(
                    onPressed: _running
                        ? _stop
                        : () {
                            if (done) setState(() => _index = 0);
                            _run();
                          },
                    icon: SoundIcon(playing: _running, size: 18),
                    label: Text(_running ? t.stop : t.handsStart),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
