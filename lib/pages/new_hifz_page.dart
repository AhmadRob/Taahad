import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../widgets/icons.dart';
import '../widgets/mushaf_marks.dart';

import '../core/theme.dart';
import '../data/quran_source.dart';
import '../models/verse_ref.dart';
import '../services/reader_player.dart';
import '../state/app_state.dart';
import '../widgets/aura.dart';
import '../widgets/common.dart';

/// New memorization in three steps, a few verses at a time:
/// listen three times, read three times, then recite with the text hidden.
class NewHifzPage extends StatefulWidget {
  const NewHifzPage({super.key});

  @override
  State<NewHifzPage> createState() => _NewHifzPageState();
}

class _NewHifzPageState extends State<NewHifzPage> {
  static const chunk = 3;
  late int _surah = () {
    final s = context.read<AppState>().settings.memorizing;
    return s == 0 ? 67 : s;
  }();
  late int _from = context.read<AppState>().newHifzStart(_surah);
  int _step = 0; // 0 listen, 1 read, 2 recite
  int _reads = 0;
  bool _revealed = false;
  final _player = ReaderPlayer.instance;

  int get _to =>
      (_from + chunk - 1).clamp(1, QuranSource.verseCount(_surah)).toInt();
  bool get _surahDone => _from > QuranSource.verseCount(_surah);

  @override
  void initState() {
    super.initState();
    _player.addListener(_onPlayer);
  }

  void _onPlayer() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _player.removeListener(_onPlayer);
    _player.stop();
    super.dispose();
  }

  void _listen() => _player.playRange(
      VerseRef(_surah, _from), VerseRef(_surah, _to), 3);

  Future<void> _pickSurah() async {
    final t = context.read<AppState>().t;
    final s = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        // Padded like every other list (the rows used to touch the edge).
        builder: (ctx, c) => ListView.separated(
          controller: c,
          padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xl),
          itemCount: 114,
          separatorBuilder: (_, __) =>
              Divider(height: 1, color: Palette.of(ctx).line),
          itemBuilder: (ctx, k) {
            final i = k + 1;
            return InkWell(
              onTap: () => Navigator.pop(ctx, i),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: Gap.m),
                child: Row(
                  children: [
                    SizedBox(
                        width: 36,
                        child: Center(child: VerseNumber(i, size: 22))),
                    const SizedBox(width: Gap.m),
                    Expanded(
                        child: Text(t.surahName(i),
                            style: Theme.of(ctx).textTheme.titleMedium)),
                    Text(t.verseCount(QuranSource.verseCount(i)),
                        style: Theme.of(ctx).textTheme.bodySmall),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
    if (s == null || !mounted) return;
    await _player.stop();
    setState(() {
      _surah = s;
      _from = context.read<AppState>().newHifzStart(s);
      _step = 0;
      _reads = 0;
      _revealed = false;
    });
  }

  Future<void> _learned() async {
    final state = context.read<AppState>();
    await _player.stop();
    final next = _to + 1;
    await state.learnedChunk(_surah, next);
    if (!mounted) return;
    setState(() {
      _from = next;
      _step = 0;
      _reads = 0;
      _revealed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final verses = [for (var a = _from; a <= _to; a++) VerseRef(_surah, a)];
    final hidden = _step == 2 && !_revealed;

    return Aura(
      strength: 0.8,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xxl),
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back_rounded)),
              ),
              PageHeader(title: t.newHifz, subtitle: t.newHifzHint),
              Panel(
                onTap: _pickSurah,
                padding: const EdgeInsets.all(Gap.l),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t.surahName(_surah), style: theme.textTheme.titleMedium),
                          Text(
                              _surahDone
                                  ? t.surahLearned
                                  : t.chunkLine(_from, _to,
                                      QuranSource.verseCount(_surah)),
                              style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                    Text(t.edit,
                        style: theme.textTheme.labelLarge?.copyWith(color: p.accent)),
                  ],
                ),
              ),
              if (!_surahDone) ...[
                const SizedBox(height: Gap.l),
                // The three steps
                Row(
                  children: [
                    for (final (i, label) in [
                      (0, t.stepListen),
                      (1, t.stepRead),
                      (2, t.stepRecite),
                    ])
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: Column(
                            children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 250),
                                height: 4,
                                decoration: BoxDecoration(
                                  color: i <= _step ? p.accent : p.line,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              const SizedBox(height: Gap.xs),
                              Text(label,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                      color: i == _step ? p.accent : p.muted)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: Gap.l),
                Panel(
                  padding: const EdgeInsets.all(Gap.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final v in verses)
                        Padding(
                          padding: const EdgeInsets.only(bottom: Gap.s),
                          child: hidden
                              ? Container(
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: p.sunken,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                )
                              : AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  decoration: BoxDecoration(
                                    color: _player.current == v
                                        ? p.accent.withValues(alpha: 0.12)
                                        : null,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    QuranSource.verse(v.surah, v.ayah) +
                                        QuranSource.verseEndSymbol(v.ayah),
                                    textDirection: TextDirection.rtl,
                                    textAlign: TextAlign.start,
                                    style: AppTheme.quran(context,
                                            size: 22,
                                            scale: state.settings.quranFontScale)
                                        .copyWith(height: 2),
                                  ),
                                ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: Gap.m),
                Text(
                    switch (_step) {
                      0 => t.stepListenHint,
                      1 => t.stepReadHint(_reads),
                      _ => t.stepReciteHint,
                    },
                    style: theme.textTheme.bodyMedium?.copyWith(color: p.muted)),
                const SizedBox(height: Gap.l),
                ...switch (_step) {
                  0 => [
                      FilledButton.icon(
                        onPressed: _player.active ? _player.stop : _listen,
                        icon: SoundIcon(playing: _player.active, size: 18),
                        label: Text(_player.active ? t.stop : t.listenThree),
                      ),
                      const SizedBox(height: Gap.s),
                      OutlinedButton(
                          onPressed: () {
                            _player.stop();
                            setState(() => _step = 1);
                          },
                          child: Text(t.next)),
                    ],
                  1 => [
                      FilledButton(
                        onPressed: () => setState(() {
                          _reads++;
                          if (_reads >= 3) _step = 2;
                        }),
                        child: Text(t.readOnce(_reads + 1)),
                      ),
                    ],
                  _ => [
                      if (!_revealed)
                        FilledButton(
                            onPressed: () => setState(() => _revealed = true),
                            child: Text(t.revealToCheck))
                      else ...[
                        FilledButton(onPressed: _learned, child: Text(t.iKnewIt)),
                        const SizedBox(height: Gap.s),
                        OutlinedButton(
                            onPressed: () => setState(() {
                                  _step = 0;
                                  _reads = 0;
                                  _revealed = false;
                                }),
                            child: Text(t.againFromListening)),
                      ],
                    ],
                },
              ],
            ],
          ),
        ),
      ),
    );
  }
}
