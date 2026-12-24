import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../widgets/icons.dart';

import '../core/theme.dart';
import '../data/hadiths.dart';
import '../data/quran_source.dart';
import '../services/recitation.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

/// Surat al-Kahf for Friday: the text in Mushaf script, with recitation.
class KahfPage extends StatefulWidget {
  const KahfPage({super.key});

  static const surah = 18;

  @override
  State<KahfPage> createState() => _KahfPageState();
}

class _KahfPageState extends State<KahfPage> {
  @override
  void dispose() {
    Recitation.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    const s = KahfPage.surah;
    final count = QuranSource.verseCount(s);
    final quranStyle =
        AppTheme.quran(context, size: 23, scale: state.settings.quranFontScale);

    return Scaffold(
      appBar: AppBar(
        title: Text(t.surahName(s)),
        actions: [
          StreamBuilder(
            stream: Recitation.state,
            builder: (context, snap) {
              final key = Recitation.surahKey(s);
              final active = Recitation.isActive(key, snap.data);
              return Padding(
                padding: const EdgeInsetsDirectional.only(end: Gap.page - 8),
                child: TextButton.icon(
                  onPressed: () =>
                      active ? Recitation.stop() : Recitation.playSurah(s),
                  icon: active && Recitation.isLoading(snap.data)
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : SoundIcon(playing: active, size: 18),
                  label: Text(active ? t.stopAudio : t.listen),
                ),
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.xxl),
        children: [
          Text(t.hadithText(Hadiths.kahf), style: theme.textTheme.bodyMedium),
          const SizedBox(height: Gap.xs),
          Text(t.hadithSource(Hadiths.kahf), style: theme.textTheme.bodySmall),
          const SizedBox(height: Gap.xl),
          Panel(
            padding: const EdgeInsets.fromLTRB(Gap.xl, Gap.l, Gap.xl, Gap.xl),
            child: Column(
              children: [
                Text(QuranSource.verse(1, 1),
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: quranStyle.copyWith(color: p.accent)),
                const SizedBox(height: Gap.s),
                Text.rich(
                  TextSpan(children: [
                    for (var a = 1; a <= count; a++)
                      TextSpan(
                          text:
                              '${QuranSource.verse(s, a)}${QuranSource.verseEndSymbol(a)} '),
                  ]),
                  textAlign: TextAlign.justify,
                  textDirection: TextDirection.rtl,
                  style: quranStyle,
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.m),
          child: state.kahfDoneToday
              ? OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.check_rounded, color: p.accent),
                  label: Text(t.kahfDone),
                )
              : FilledButton(
                  onPressed: () async {
                    await state.markKahfRead();
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  child: Text(t.markRead),
                ),
        ),
      ),
    );
  }
}
