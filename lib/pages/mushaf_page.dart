import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/mushaf_data.dart';
import '../data/quran_source.dart';
import '../models/verse_ref.dart';
import '../services/reader_player.dart';
import '../state/app_state.dart';
import 'home_page.dart';
import 'map_page.dart';
import 'mushaf_home_page.dart';
import 'quran_search_page.dart';

/// The Mushaf reader: real Madinah pages (15 lines), swipe like a printed
/// copy, tap the page to show or hide the controls.
class MushafPage extends StatefulWidget {
  const MushafPage({super.key, required this.startPage, this.highlight});
  final int startPage;

  /// A verse to mark briefly (after a search or a jump).
  final VerseRef? highlight;

  static const pageCount = 604;

  static void open(BuildContext context, int page, {VerseRef? highlight}) {
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => MushafPage(startPage: page, highlight: highlight)));
  }

  @override
  State<MushafPage> createState() => _MushafPageState();
}

class _MushafPageState extends State<MushafPage> {
  late final _controller = PageController(initialPage: widget.startPage - 1);
  late int _page = widget.startPage;
  late VerseRef? _highlight = widget.highlight;
  bool _chrome = true;
  bool _hide = false;
  final Set<VerseRef> _shown = {};
  final Set<String> _shownWords = {};
  double? _dragPage;
  final _player = ReaderPlayer.instance;

  @override
  void initState() {
    super.initState();
    _player.addListener(_followPlayer);
    MushafData.load().then((_) {
      if (mounted) setState(() {});
    });
    context.read<AppState>().setLastPage(_page);
    _clearHighlightLater();
    // Show the controls on open, then get out of the way of the page.
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && !_touched) setState(() => _chrome = false);
    });
  }

  bool _touched = false;

  void _clearHighlightLater() {
    if (_highlight == null) return;
    Future.delayed(const Duration(seconds: 4), () {
      if (mounted) setState(() => _highlight = null);
    });
  }

  @override
  void dispose() {
    _player.removeListener(_followPlayer);
    _player.stop();
    _controller.dispose();
    super.dispose();
  }

  /// Turn the page when the recitation moves past it.
  void _followPlayer() {
    final v = _player.current;
    if (v != null) {
      final pg = QuranSource.page(v.surah, v.ayah);
      if (pg != _page && _controller.hasClients) {
        _controller.animateToPage(pg - 1,
            duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
      }
    }
    if (mounted) setState(() {});
  }

  void _jump(int page) {
    if (!_controller.hasClients) return;
    if ((page - _page).abs() > 3) {
      _controller.jumpToPage(page - 1);
    } else {
      _controller.animateToPage(page - 1,
          duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }
  }

  Future<void> _openIndex([int tab = 0]) async {
    final page = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        maxChildSize: 0.95,
        builder: (ctx, controller) => MushafIndex(
          scrollController: controller,
          initialTab: tab,
          onOpen: (p, v) => Navigator.pop(ctx, p),
        ),
      ),
    );
    if (page != null) _jump(page);
  }

  Future<void> _openSearch() async {
    final result = await Navigator.of(context).push<(int, VerseRef?)>(
        MaterialPageRoute(builder: (_) => const QuranSearchPage(pick: true)));
    if (result == null) return;
    _jump(result.$1);
    if (result.$2 != null) {
      setState(() => _highlight = result.$2);
      _clearHighlightLater();
    }
  }

  void _reciteFromPageTop() {
    final first = QuranSource.versesOnPage(_page).first;
    _player.start(VerseRef(first[0], first[1]));
  }

  void _toggleHide(AppState state) {
    setState(() {
      _hide = !_hide;
      _shown.clear();
      _shownWords.clear();
    });
    if (_hide) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(state.t.hideModeHint)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);

    if (!MushafData.isLoaded) {
      return Scaffold(
          backgroundColor: p.surface,
          body: const Center(child: CircularProgressIndicator()));
    }

    final showPage = _dragPage?.round() ?? _page;
    final first = QuranSource.versesOnPage(showPage).first;
    final juz = QuranSource.juzOf(first[0], first[1]);
    final surahs = {for (final v in QuranSource.versesOnPage(showPage)) v[0]};
    final pageMarked = state.bookmarks
        .any((b) => QuranSource.page(b.surah, b.ayah) == _page);

    return Scaffold(
      backgroundColor: p.surface,
      body: Stack(
        children: [
          Positioned.fill(
            child: SafeArea(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () => setState(() {
                  _touched = true;
                  _chrome = !_chrome;
                }),
                child: PageView.builder(
                  controller: _controller,
                  itemCount: MushafPage.pageCount,
                  onPageChanged: (i) {
                    setState(() => _page = i + 1);
                    state.setLastPage(i + 1);
                  },
                  itemBuilder: (context, i) => MushafPageView(
                    page: i + 1,
                    colours: state.mushafColours && !_hide,
                    hide: _hide,
                    shown: _shown,
                    shownWords: _shownWords,
                    playing: _player.current,
                    highlight: _highlight,
                    onWord: (v, key) {
                      if (_hide &&
                          !_shown.contains(v) &&
                          !_shownWords.contains(key)) {
                        setState(() => _shownWords.add(key));
                      } else {
                        verseSheet(context, v);
                      }
                    },
                    onWordLong: (v) {
                      if (_hide) {
                        setState(() => _shown.add(v));
                      } else {
                        verseSheet(context, v);
                      }
                    },
                  ),
                ),
              ),
            ),
          ),

          // Top bar
          AnimatedPositioned(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            top: _chrome ? 0 : -140,
            left: 0,
            right: 0,
            child: Material(
              color: p.surface,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                      Gap.xs, Gap.xs, Gap.xs, Gap.xs),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(Gap.radiusSmall),
                          onTap: _openIndex,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                vertical: 4, horizontal: 4),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  Flexible(
                                    child: Text(
                                        surahs.map(t.surahName).join(' · '),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.titleMedium),
                                  ),
                                  Icon(Icons.expand_more_rounded,
                                      size: 20, color: p.muted),
                                ]),
                                Text(t.juzAndPage(juz, showPage),
                                    style: theme.textTheme.bodySmall),
                              ],
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: t.search,
                        onPressed: _openSearch,
                        icon: const Icon(Icons.search_rounded),
                      ),
                      IconButton(
                        tooltip:
                            state.mushafColours ? t.coloursOff : t.coloursOn,
                        onPressed: () {
                          final on = !state.mushafColours;
                          state.setMushafColours(on);
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(SnackBar(
                                duration: const Duration(seconds: 3),
                                content:
                                    Text(on ? t.coloursHint : t.coloursOff)));
                        },
                        icon: Icon(
                            state.mushafColours
                                ? Icons.format_color_fill_rounded
                                : Icons.format_color_reset_outlined,
                            color:
                                state.mushafColours ? p.accent : p.muted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Bottom: player, or page slider and tools
          AnimatedPositioned(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            bottom: _chrome || _player.active ? 0 : -240,
            left: 0,
            right: 0,
            child: Material(
              color: p.surface,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding:
                      const EdgeInsets.fromLTRB(Gap.l, Gap.xs, Gap.l, Gap.s),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_player.active) _PlayerBar(player: _player),
                      if (_chrome && !_player.active) ...[
                        Row(
                          children: [
                            Text(t.number(1), style: theme.textTheme.bodySmall),
                            Expanded(
                              child: Slider(
                                min: 1,
                                max: MushafPage.pageCount.toDouble(),
                                divisions: MushafPage.pageCount - 1,
                                value: _dragPage ?? _page.toDouble(),
                                label:
                                    '${t.pageShort(showPage)} · ${t.surahName(first[0])}',
                                onChanged: (v) => setState(() {
                                  _touched = true;
                                  _dragPage = v;
                                }),
                                onChangeEnd: (v) {
                                  setState(() => _dragPage = null);
                                  _jump(v.round());
                                },
                              ),
                            ),
                            Text(t.number(MushafPage.pageCount),
                                style: theme.textTheme.bodySmall),
                          ],
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _Tool(
                                icon: Icons.format_list_bulleted_rounded,
                                label: t.index,
                                onTap: () => _openIndex()),
                            _Tool(
                                icon: Icons.play_circle_outline_rounded,
                                label: t.recite,
                                onTap: _reciteFromPageTop),
                            _Tool(
                                icon: _hide
                                    ? Icons.visibility_rounded
                                    : Icons.visibility_off_outlined,
                                label: t.hideMode,
                                active: _hide,
                                onTap: () => _toggleHide(state)),
                            _Tool(
                                icon: pageMarked
                                    ? Icons.bookmark_rounded
                                    : Icons.bookmark_outline_rounded,
                                label: t.bookmarksTab,
                                active: pageMarked,
                                onTap: () => _openIndex(2)),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tool extends StatelessWidget {
  const _Tool(
      {required this.icon,
      required this.label,
      required this.onTap,
      this.active = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final c = active ? p.accent : p.ink;
    return InkWell(
      borderRadius: BorderRadius.circular(Gap.radiusSmall),
      onTap: onTap,
      child: Padding(
        padding:
            const EdgeInsets.symmetric(horizontal: Gap.s, vertical: Gap.xs),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: c),
            const SizedBox(height: 2),
            Text(label, style: theme.textTheme.labelSmall?.copyWith(color: c)),
          ],
        ),
      ),
    );
  }
}

class _PlayerBar extends StatelessWidget {
  const _PlayerBar({required this.player});
  final ReaderPlayer player;

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final v = player.current!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.nowReciting(v), style: theme.textTheme.titleMedium),
                  Text(t.recitationNote, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            // In RTL the "previous" icon points right, toward earlier verses.
            IconButton(
                onPressed: player.previous,
                icon: const Icon(Icons.skip_previous_rounded)),
            IconButton.filled(
                onPressed: player.stop, icon: const Icon(Icons.stop_rounded)),
            IconButton(
                onPressed: player.next,
                icon: const Icon(Icons.skip_next_rounded)),
          ],
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Text(t.repeatLabel, style: theme.textTheme.bodySmall),
              const SizedBox(width: Gap.s),
              for (final n in const [1, 3, 5, 10])
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: Gap.xs),
                  child: ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    showCheckmark: false,
                    selected: player.repeat == n,
                    selectedColor: p.accentSoft,
                    label: Text(t.repeatTimes(n)),
                    onSelected: (_) => player.setRepeat(n),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One Mushaf page, drawn line by line with the printed line breaks.
class MushafPageView extends StatelessWidget {
  const MushafPageView({
    super.key,
    required this.page,
    this.colours = true,
    this.hide = false,
    this.shown = const {},
    this.shownWords = const {},
    this.playing,
    this.highlight,
    this.onWord,
    this.onWordLong,
  });

  final int page;
  final bool colours;
  final bool hide;
  final Set<VerseRef> shown;
  final Set<String> shownWords;
  final VerseRef? playing;
  final VerseRef? highlight;
  final void Function(VerseRef v, String wordKey)? onWord;
  final void Function(VerseRef v)? onWordLong;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final lines = MushafData.page(page);
    final opening = page <= 2;
    final first = QuranSource.versesOnPage(page).first;

    return LayoutBuilder(builder: (context, c) {
      const sidePad = 14.0;
      final width = c.maxWidth - sidePad * 2;
      const headerH = 26.0, footerH = 26.0;
      final area = c.maxHeight - headerH - footerH - 4;
      final lineH = area / 15;
      final lineW = opening ? width * 0.8 : width;
      final byWidth = MushafData.fontSizeFor(width);
      final byHeight = lineH / 1.62;
      final fontSize = byWidth < byHeight ? byWidth : byHeight;

      Widget lineWidget(MushafLine l) => switch (l.kind) {
            LineKind.header => _SurahHeader(
                surah: l.surah, height: lineH, fontSize: fontSize),
            LineKind.basmala => SizedBox(
                height: lineH,
                child: Center(
                  child: Text(QuranSource.verse(1, 1),
                      textDirection: TextDirection.rtl,
                      textScaler: TextScaler.noScaling,
                      style: AppTheme.quran(context, size: fontSize)
                          .copyWith(height: 1)),
                ),
              ),
            LineKind.empty => SizedBox(height: lineH),
            LineKind.text => SizedBox(
                height: lineH,
                child: _TextLine(
                  line: l,
                  width: lineW,
                  fontSize: fontSize,
                  centered: opening,
                  colours: colours,
                  hide: hide,
                  shown: shown,
                  shownWords: shownWords,
                  playing: playing,
                  highlight: highlight,
                  onWord: onWord,
                  onWordLong: onWordLong,
                ),
              ),
          };

      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: sidePad),
        child: Column(
          children: [
            SizedBox(
              height: headerH,
              child: Row(
                children: [
                  Text(t.surahName(first[0]), style: theme.textTheme.bodySmall),
                  const Spacer(),
                  Text(t.juzName(QuranSource.juzOf(first[0], first[1])),
                      style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: Column(
                mainAxisAlignment:
                    opening ? MainAxisAlignment.center : MainAxisAlignment.start,
                children: [for (final l in lines) lineWidget(l)],
              ),
            ),
            SizedBox(
              height: footerH,
              child: Center(
                child: Text(t.number(page),
                    style:
                        theme.textTheme.labelMedium?.copyWith(color: p.muted)),
              ),
            ),
          ],
        ),
      );
    });
  }
}

class _SurahHeader extends StatelessWidget {
  const _SurahHeader(
      {required this.surah, required this.height, required this.fontSize});
  final int surah;
  final double height;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return SizedBox(
      height: height,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: height * 0.12),
        child: Container(
          decoration: BoxDecoration(
            color: p.accentSoft,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: p.accent.withAlpha(90)),
          ),
          child: Row(
            children: [
              _Ornament(color: p.accent),
              Expanded(
                child: Center(
                  child: Text(
                    'سُورَةُ ${MushafData.surahName(surah)}',
                    textDirection: TextDirection.rtl,
                    textScaler: TextScaler.noScaling,
                    style: AppTheme.quran(context,
                            size: fontSize * 0.9, color: p.accent)
                        .copyWith(height: 1),
                  ),
                ),
              ),
              _Ornament(color: p.accent),
            ],
          ),
        ),
      ),
    );
  }
}

class _Ornament extends StatelessWidget {
  const _Ornament({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Transform.rotate(
          angle: 0.785,
          child: Container(
            width: 9,
            height: 9,
            decoration:
                BoxDecoration(border: Border.all(color: color, width: 1.4)),
          ),
        ),
      );
}

/// A text line, justified like the printed page: the words are measured,
/// and the leftover width is shared between the gaps.
class _TextLine extends StatelessWidget {
  const _TextLine({
    required this.line,
    required this.width,
    required this.fontSize,
    required this.centered,
    required this.colours,
    required this.hide,
    required this.shown,
    required this.shownWords,
    required this.playing,
    required this.highlight,
    required this.onWord,
    required this.onWordLong,
  });

  final MushafLine line;
  final double width;
  final double fontSize;
  final bool centered;
  final bool colours;
  final bool hide;
  final Set<VerseRef> shown;
  final Set<String> shownWords;
  final VerseRef? playing;
  final VerseRef? highlight;
  final void Function(VerseRef v, String wordKey)? onWord;
  final void Function(VerseRef v)? onWordLong;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final p = Palette.of(context);

    final words = <(VerseRef, int, String)>[];
    for (final r in line.runs) {
      final w = MushafData.words(r.verse);
      for (var i = r.from; i <= r.to && i < w.length; i++) {
        words.add((r.verse, i, w[i]));
      }
    }

    var size = fontSize;
    TextStyle style(double s) =>
        AppTheme.quran(context, size: s).copyWith(height: 1.0);
    double measure(double s) {
      var sum = 0.0;
      for (final w in words) {
        final tp = TextPainter(
          text: TextSpan(text: w.$3, style: style(s)),
          textDirection: TextDirection.rtl,
          textScaler: TextScaler.noScaling,
          maxLines: 1,
        )..layout();
        sum += tp.width;
      }
      return sum;
    }

    var natural = measure(size);
    final need = natural + size * 0.2 * (words.length - 1);
    if (need > width) {
      // A rare long line: shrink it a little rather than overflow.
      size = size * width / need * 0.995;
      natural = measure(size);
    }
    // Justify with the gaps, but never spread a short line so far that
    // the words float apart; such a line is centred instead.
    final maxGap = size * 1.1;
    final fullGap = words.length < 2
        ? 0.0
        : ((width - natural) / (words.length - 1))
            .clamp(0.0, double.infinity)
            .toDouble();
    final narrow = centered || fullGap > maxGap;
    final gap = words.length < 2
        ? 0.0
        : centered
            ? size * 0.35
            : (fullGap > maxGap ? size * 0.45 : fullGap);

    Color? tintOf(VerseRef v) {
      if (playing == v) return p.accent.withAlpha(70);
      if (highlight == v) return p.warn.withAlpha(80);
      if (!colours) return null;
      return switch (state.levelOf(v)) {
        MemoryLevel.fresh => null,
        MemoryLevel.weak => p.bad.withAlpha(48),
        MemoryLevel.steady => p.accent.withAlpha(14),
        MemoryLevel.mastered => p.accent.withAlpha(26),
      };
    }

    final h = size * 1.6;
    final children = <Widget>[];
    for (var k = 0; k < words.length; k++) {
      final (v, i, text) = words[k];
      final tint = tintOf(v);
      final key = '${v.key}:$i';
      final hidden = hide && !shown.contains(v) && !shownWords.contains(key);
      if (k > 0) {
        final sameVerse = words[k - 1].$1 == v;
        children.add(Container(
            width: gap, height: h, color: sameVerse && !hide ? tint : null));
      }
      children.add(GestureDetector(
        onTap: onWord == null ? null : () => onWord!(v, key),
        onLongPress: onWordLong == null ? null : () => onWordLong!(v),
        child: Container(
          height: h,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: hidden ? p.sunken : tint,
            borderRadius: hidden ? BorderRadius.circular(5) : null,
          ),
          child: Text(
            text,
            maxLines: 1,
            softWrap: false,
            textDirection: TextDirection.rtl,
            textScaler: TextScaler.noScaling,
            style: style(size)
                .copyWith(color: hidden ? Colors.transparent : p.quran),
          ),
        ),
      ));
    }

    return Center(
      child: Row(
        mainAxisSize: narrow ? MainAxisSize.min : MainAxisSize.max,
        textDirection: TextDirection.rtl,
        children: children,
      ),
    );
  }
}

/// A verse: its level, actions and tafsir.
void verseSheet(BuildContext context, VerseRef v) {
  final state = context.read<AppState>();
  final t = state.t;
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.92,
      builder: (ctx, controller) => ListenableBuilder(
        listenable: state,
        builder: (ctx, _) {
          final p = Palette.of(ctx);
          final theme = Theme.of(ctx);
          final level = state.levelOf(v);
          final inPortion = state.portionVerses.contains(v);
          final levelText = !inPortion
              ? t.outsidePortion
              : switch (level) {
                  MemoryLevel.fresh => t.legendNew,
                  MemoryLevel.weak => t.legendWeak,
                  MemoryLevel.steady => t.legendSteady,
                  MemoryLevel.mastered => t.legendStrong,
                };
          return ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xl),
            children: [
              Text(
                QuranSource.verse(v.surah, v.ayah) +
                    QuranSource.verseEndSymbol(v.ayah),
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.start,
                style: AppTheme.quran(ctx,
                    size: 22, scale: state.settings.quranFontScale),
              ),
              const SizedBox(height: Gap.s),
              Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                        color: strengthColor(level, p),
                        borderRadius: BorderRadius.circular(3)),
                  ),
                  const SizedBox(width: Gap.s),
                  Expanded(
                    child: Text('${t.verseRef(v)} · $levelText',
                        style: theme.textTheme.bodySmall),
                  ),
                ],
              ),
              const SizedBox(height: Gap.l),
              Wrap(
                spacing: Gap.s,
                runSpacing: Gap.s,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      ReaderPlayer.instance.start(v);
                    },
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(t.reciteFromHere),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => state.toggleBookmark(v),
                    icon: Icon(state.isBookmarked(v)
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_outline_rounded),
                    label:
                        Text(state.isBookmarked(v) ? t.bookmarked : t.bookmark),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(
                          text:
                              '${QuranSource.verse(v.surah, v.ayah)} ﴿${t.surahName(v.surah)}: ${v.ayah}﴾'));
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(t.copied)));
                    },
                    icon: const Icon(Icons.copy_rounded),
                    label: Text(t.copy),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      final page = QuranSource.page(v.surah, v.ayah);
                      HomePage.startSession(context, only: [
                        for (final x in QuranSource.versesOnPage(page))
                          VerseRef(x[0], x[1])
                      ]);
                    },
                    icon: const Icon(Icons.quiz_outlined),
                    label: Text(t.revisePage),
                  ),
                ],
              ),
              const SizedBox(height: Gap.xl),
              Text(t.tafsirTitle, style: theme.textTheme.titleMedium),
              const SizedBox(height: Gap.s),
              FutureBuilder<String>(
                future: MushafData.tafsir(v),
                builder: (ctx, snap) => Text(
                  snap.data ?? t.tafsirLoading,
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.8),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}
