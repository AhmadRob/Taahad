import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/mushaf_data.dart';
import '../data/hizb.dart';
import '../data/qpc_data.dart';
import '../data/reciters.dart';
import '../data/quran_source.dart';
import '../models/verse_ref.dart';
import '../services/page_fonts.dart';
import '../services/reader_player.dart';
import '../services/similar_verses.dart';
import '../state/app_state.dart';
import '../widgets/aura.dart';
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
  /// Test yourself: 0 off, 1 first word of each line, 2/3/4 hide the last
  /// quarter/half/three quarters of each line, 5 hide everything.
  int _hideLevel = 0;
  bool get _hide => _hideLevel > 0;
  final Set<VerseRef> _missed = {}; // verses counted wrong this session
  int? _scrubPage;
  Timer? _readTimer;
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
    PageFonts.prefetch(_page);
    _startReadTimer(context.read<AppState>(), _page);
    if (!_hintShown) {
      _hintShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            duration: const Duration(seconds: 4),
            content: Text(context.read<AppState>().t.readerHowTo)));
      });
    }
    _clearHighlightLater();
    // Show the controls on open, then get out of the way of the page.
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && !_touched) setState(() => _chrome = false);
    });
  }

  bool _touched = false;
  static bool _hintShown = false;

  void _clearHighlightLater() {
    if (_highlight == null) return;
    Future.delayed(const Duration(seconds: 4), () {
      if (mounted) setState(() => _highlight = null);
    });
  }

  @override
  void dispose() {
    _readTimer?.cancel();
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

  void _toggleChrome() => setState(() {
        _touched = true;
        _chrome = !_chrome;
      });

  void _reciteFromPageTop() {
    final first = QuranSource.versesOnPage(_page).first;
    _player.start(VerseRef(first[0], first[1]));
  }

  Future<void> _toggleHide(AppState state) async {
    final t = state.t;
    final level = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.l),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(t.hideMode, style: Theme.of(ctx).textTheme.titleMedium),
              Text(t.hideModeHint, style: Theme.of(ctx).textTheme.bodySmall),
              const SizedBox(height: Gap.m),
              for (final (lvl, label) in [
                (1, t.hideFirstWords),
                (2, t.hideQuarter),
                (3, t.hideHalf),
                (4, t.hideThreeQuarters),
                (5, t.hideAll),
                (0, t.hideOff),
              ])
                RadioListTile<int>(
                  contentPadding: EdgeInsets.zero,
                  value: lvl,
                  groupValue: _hideLevel,
                  title: Text(label),
                  onChanged: (v) => Navigator.pop(ctx, v),
                ),
            ],
          ),
        ),
      ),
    );
    if (level == null || !mounted) return;
    setState(() {
      _hideLevel = level;
      _shown.clear();
      _shownWords.clear();
      _missed.clear();
    });
  }

  /// Revealing a hidden word means it wasn't remembered: the word is noted,
  /// and the verse counts as a mistake once.
  void _reveal(AppState state, VerseRef v, String key) {
    final i = int.tryParse(key.split(':').last);
    setState(() => _shownWords.add(key));
    HapticFeedback.selectionClick();
    if (i != null) state.addWordMiss(v, i);
    if (_missed.add(v) && state.portionVerses.contains(v)) {
      state.recordVerse(v, false);
    }
  }

  /// A page you stay on for 8 seconds counts as read (khatma).
  void _startReadTimer(AppState state, int page) {
    _readTimer?.cancel();
    if (!state.khatmaActive) return;
    _readTimer = Timer(const Duration(seconds: 8), () {
      if (mounted && _page == page) state.markPageRead(page);
    });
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
                onTap: _toggleChrome,
                child: PageView.builder(
                  controller: _controller,
                  itemCount: MushafPage.pageCount,
                  onPageChanged: (i) {
                    HapticFeedback.selectionClick();
                    setState(() => _page = i + 1);
                    state.setLastPage(i + 1);
                    PageFonts.prefetch(i + 1);
                    _startReadTimer(state, i + 1);
                  },
                  itemBuilder: (context, i) => MushafPageView(
                    page: i + 1,
                    colours: state.mushafColours && !_hide,
                    hide: _hide,
                    hideLevel: _hideLevel,
                    shown: _shown,
                    shownWords: _shownWords,
                    playing: _player.current,
                    highlight: _highlight,
                    textScale: state.readerScale,
                    onWord: (v, key) {
                      if (_hide &&
                          !_shown.contains(v) &&
                          !_shownWords.contains(key)) {
                        _reveal(state, v, key);
                      } else {
                        _toggleChrome();
                      }
                    },
                    onWordLong: (v) {
                      if (_hide) {
                        setState(() => _shown.add(v));
                        if (_missed.add(v) && state.portionVerses.contains(v)) {
                          state.recordVerse(v, false);
                        }
                      } else {
                        HapticFeedback.mediumImpact();
                        verseSheet(context, v);
                      }
                    },
                  ),
                ),
              ),
            ),
          ),

          // Soft breathing light while the recitation plays.
          if (_player.active)
            const Positioned(
                left: 0, right: 0, bottom: 0, height: 260, child: _BreathingGlow()),

          // Edge scrubber: slide along the left edge to fly through pages.
          Positioned(
            left: 0,
            top: 90,
            bottom: 150,
            width: 26,
            child: LayoutBuilder(builder: (context, c) {
              int pageAt(double dy) =>
                  (1 + (dy / c.maxHeight).clamp(0.0, 1.0) * 603).round();
              return GestureDetector(
                behavior: HitTestBehavior.translucent,
                onVerticalDragStart: (d) => setState(() {
                  _touched = true;
                  _scrubPage = pageAt(d.localPosition.dy);
                }),
                onVerticalDragUpdate: (d) {
                  final pg = pageAt(d.localPosition.dy);
                  if (pg == _scrubPage) return;
                  final before = QuranSource.versesOnPage(_scrubPage ?? pg).first[0];
                  final now = QuranSource.versesOnPage(pg).first[0];
                  if (before != now) HapticFeedback.selectionClick();
                  setState(() => _scrubPage = pg);
                },
                onVerticalDragEnd: (_) {
                  final pg = _scrubPage;
                  setState(() => _scrubPage = null);
                  if (pg != null) _jump(pg);
                },
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: _chrome || _scrubPage != null ? 1 : 0,
                    child: Container(
                      width: 3,
                      margin: const EdgeInsets.only(left: 4),
                      decoration: BoxDecoration(
                        color: p.accent.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
          if (_scrubPage != null)
            Positioned.fill(
              child: IgnorePointer(
                child: Center(
                  child: Glass(
                    radius: BorderRadius.circular(Gap.radius),
                    padding: const EdgeInsets.symmetric(
                        horizontal: Gap.xl, vertical: Gap.l),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          QpcData.surahNameGlyph(
                              QuranSource.versesOnPage(_scrubPage!).first[0]),
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(
                              fontFamily: 'QpcSurahNames',
                              fontSize: 44,
                              height: 1.2,
                              color: p.accent),
                        ),
                        Text(t.juzAndPage(
                            QuranSource.juzOf(
                                QuranSource.versesOnPage(_scrubPage!).first[0],
                                QuranSource.versesOnPage(_scrubPage!).first[1]),
                            _scrubPage!),
                            style: theme.textTheme.bodyMedium),
                      ],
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
                                Text(
                                    t.juzHizbPage(juz,
                                        quarterOf(VerseRef(first[0], first[1])),
                                        showPage),
                                    style: theme.textTheme.bodySmall),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (state.readerScale != 1.0)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 4),
                          child: ActionChip(
                            visualDensity: VisualDensity.compact,
                            avatar: const Icon(Icons.restart_alt_rounded, size: 18),
                            label: Text(t.exactPage),
                            onPressed: () => state.setReaderScale(1.0),
                          ),
                        ),
                      IconButton(
                        tooltip: t.search,
                        onPressed: _openSearch,
                        icon: const Icon(Icons.search_rounded),
                      ),
                      IconButton(
                        tooltip: t.textSize,
                        onPressed: () => readerOptions(context),
                        icon: const Icon(Icons.text_fields_rounded),
                      ),

                    ],
                  ),
                ),
              ),
            ),
          ),

          // Legend, so the colours always explain themselves.
          AnimatedPositioned(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            top: _chrome && state.mushafColours && !_hide
                ? MediaQuery.paddingOf(context).top + 62
                : -60,
            left: 0,
            right: 0,
            child: const Center(child: _Legend()),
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
                        _PageTrack(
                          page: _dragPage?.round() ?? _page,
                          onDrag: (pg) {
                            if (pg != _dragPage?.round()) {
                              HapticFeedback.selectionClick();
                            }
                            setState(() {
                              _touched = true;
                              _dragPage = pg.toDouble();
                            });
                          },
                          onEnd: (pg) {
                            setState(() => _dragPage = null);
                            _jump(pg);
                          },
                        ),
                        const SizedBox(height: Gap.xs),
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
                                    ? Icons.visibility_off_rounded
                                    : Icons.visibility_outlined,
                                label: t.hideMode,
                                active: _hide,
                                onTap: () => _toggleHide(state)),
                            _ColoursTool(
                              on: state.mushafColours,
                              onTap: () {
                                final on = !state.mushafColours;
                                state.setMushafColours(on);
                                HapticFeedback.selectionClick();
                              },
                            ),
                            _Tool(
                                icon: pageMarked
                                    ? Icons.bookmark_rounded
                                    : Icons.bookmark_outline_rounded,
                                label: t.bookmarksTab,
                                active: pageMarked,
                                onTap: () => _openIndex(3)),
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
                  Text(
                      t.isAr
                          ? reciterOf(context.read<AppState>().reciter).ar
                          : reciterOf(context.read<AppState>().reciter).en,
                      style: theme.textTheme.bodySmall),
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
              const SizedBox(width: Gap.m),
              Text(t.speedLabel, style: theme.textTheme.bodySmall),
              const SizedBox(width: Gap.s),
              for (final sp in const [0.75, 1.0, 1.25, 1.5])
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: Gap.xs),
                  child: ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    showCheckmark: false,
                    selected: player.speed == sp,
                    selectedColor: p.accentSoft,
                    label: Text('${sp}x'),
                    onSelected: (_) => player.setSpeed(sp),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Shared look for verse tints (memory colours, recitation, search hit).
Color? verseTint(BuildContext context, VerseRef v,
    {required bool colours, VerseRef? playing, VerseRef? highlight}) {
  final p = Palette.of(context);
  if (playing == v) return p.accent.withAlpha(70);
  if (highlight == v) return p.warn.withAlpha(80);
  if (!colours) return null;
  return switch (context.read<AppState>().levelOf(v)) {
    MemoryLevel.fresh => null,
    MemoryLevel.weak => p.bad.withAlpha(48),
    MemoryLevel.steady => p.accent.withAlpha(14),
    MemoryLevel.mastered => p.accent.withAlpha(26),
  };
}

/// One Mushaf page. At the normal size it is the exact printed page (page
/// font); if the page font isn't on the phone yet it is drawn from the
/// line data meanwhile; with a larger or smaller text size the text flows.
class MushafPageView extends StatefulWidget {
  const MushafPageView({
    super.key,
    required this.page,
    this.colours = true,
    this.hide = false,
    this.hideLevel = 0,
    this.shown = const {},
    this.shownWords = const {},
    this.playing,
    this.highlight,
    this.textScale = 1.0,
    this.onWord,
    this.onWordLong,
  });

  final int page;
  final bool colours;
  final bool hide;
  final int hideLevel;
  final Set<VerseRef> shown;
  final Set<String> shownWords;
  final VerseRef? playing;
  final VerseRef? highlight;
  final double textScale;
  final void Function(VerseRef v, String wordKey)? onWord;
  final void Function(VerseRef v)? onWordLong;

  @override
  State<MushafPageView> createState() => _MushafPageViewState();
}

class _MushafPageViewState extends State<MushafPageView> {
  @override
  void initState() {
    super.initState();
    QpcData.load().then((_) {
      if (mounted) setState(() {});
    });
    PageFonts.ensure(widget.page).then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final w = widget;
    final first = QuranSource.versesOnPage(w.page).first;

    final Widget body;
    if (w.textScale != 1.0) {
      body = _FlowingPage(page: w.page, view: w);
    } else if (QpcData.isLoaded && PageFonts.isLoaded(w.page)) {
      body = _ExactPage(page: w.page, view: w);
    } else {
      body = _ApproxPage(page: w.page, view: w);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: [
          SizedBox(
            height: 26,
            child: Row(
              children: [
                Text(t.surahName(first[0]), style: theme.textTheme.bodySmall),
                const Spacer(),
                Text(t.juzName(QuranSource.juzOf(first[0], first[1])),
                    style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          Expanded(child: body),
          SizedBox(
            height: 30,
            child: Center(child: _PageNumber(page: w.page, color: p.accent)),
          ),
        ],
      ),
    );
  }
}

class _PageNumber extends StatelessWidget {
  const _PageNumber({required this.page, required this.color});
  final int page;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 18, height: 1, color: color.withAlpha(90)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(t.number(page),
              style: Theme.of(context)
                  .textTheme
                  .labelMedium
                  ?.copyWith(color: color)),
        ),
        Container(width: 18, height: 1, color: color.withAlpha(90)),
      ],
    );
  }
}

/// The exact printed page, with the page's own font.
class _ExactPage extends StatelessWidget {
  const _ExactPage({required this.page, required this.view});
  final int page;
  final MushafPageView view;

  @override
  Widget build(BuildContext context) {
    final lines = QpcData.page(page);
    final opening = page <= 2;
    final family = PageFonts.family(page);

    return LayoutBuilder(builder: (context, c) {
      final width = c.maxWidth;
      final lineH = c.maxHeight / 15;
      TextStyle style(double s) => TextStyle(
          fontFamily: family, fontSize: s, height: 1.0, color: Palette.of(context).quran);

      // Size the font so the widest line of the page fits.
      var widest = 0.0;
      for (final l in lines) {
        if (!l.isText) continue;
        var sum = 0.0;
        for (final wd in l.words) {
          sum += _textWidth(wd.glyphs, style(100));
        }
        sum += 100 * 0.12 * (l.words.length - 1);
        if (sum > widest) widest = sum;
      }
      final target = opening ? width * 0.78 : width;
      var size = widest == 0 ? 20.0 : 100 * target / widest;
      if (size > lineH / 1.45) size = lineH / 1.45;

      Widget line(QpcLine l) {
        if (l.surah > 0) return _SurahHeader(surah: l.surah, height: lineH, fontSize: size);
        if (l.basmala) {
          return SizedBox(
            height: lineH,
            child: Center(
              child: Text(QpcData.basmala,
                  textDirection: TextDirection.rtl,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                      fontFamily: 'QpcBasmala',
                      fontSize: size * 0.95,
                      height: 1,
                      color: Palette.of(context).quran)),
            ),
          );
        }
        final words = <(VerseRef, int, String)>[];
        final counter = <VerseRef, int>{};
        for (final wd in l.words) {
          final i = counter.update(wd.verse, (n) => n + 1, ifAbsent: () => 0);
          words.add((wd.verse, i, wd.glyphs));
        }
        return SizedBox(
          height: lineH,
          child: _TextLine(
            words: words,
            width: target,
            fontSize: size,
            style: style,
            centered: opening,
            view: view,
            lineKey: l.hashCode,
          ),
        );
      }

      return Column(
        mainAxisAlignment:
            opening ? MainAxisAlignment.center : MainAxisAlignment.spaceBetween,
        children: [for (final l in lines) line(l)],
      );
    });
  }
}

double _textWidth(String text, TextStyle style) {
  final tp = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.rtl,
    textScaler: TextScaler.noScaling,
    maxLines: 1,
  )..layout();
  return tp.width;
}

/// While a page font downloads (or offline): the same page from line
/// data and the Hafs font.
class _ApproxPage extends StatelessWidget {
  const _ApproxPage({required this.page, required this.view});
  final int page;
  final MushafPageView view;

  @override
  Widget build(BuildContext context) {
    if (!MushafData.isLoaded) return const SizedBox();
    final lines = MushafData.page(page);
    final opening = page <= 2;
    return LayoutBuilder(builder: (context, c) {
      final width = c.maxWidth;
      final lineH = c.maxHeight / 15;
      final byWidth = MushafData.fontSizeFor(width);
      final byHeight = lineH / 1.62;
      final size = byWidth < byHeight ? byWidth : byHeight;
      TextStyle style(double s) =>
          AppTheme.quran(context, size: s).copyWith(height: 1.0);

      Widget line(MushafLine l) => switch (l.kind) {
            LineKind.header =>
              _SurahHeader(surah: l.surah, height: lineH, fontSize: size),
            LineKind.basmala => SizedBox(
                height: lineH,
                child: Center(
                  child: Text(QpcData.basmala,
                      textDirection: TextDirection.rtl,
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                          fontFamily: 'QpcBasmala',
                          fontSize: size * 0.95,
                          height: 1,
                          color: Palette.of(context).quran)),
                ),
              ),
            LineKind.empty => SizedBox(height: lineH),
            LineKind.text => SizedBox(
                height: lineH,
                child: _TextLine(
                  words: [
                    for (final r in l.runs)
                      for (var i = r.from;
                          i <= r.to && i < MushafData.words(r.verse).length;
                          i++)
                        (r.verse, i, MushafData.words(r.verse)[i])
                  ],
                  width: opening ? width * 0.8 : width,
                  fontSize: size,
                  style: style,
                  centered: opening,
                  view: view,
                  lineKey: l.hashCode,
                ),
              ),
          };

      return Column(
        mainAxisAlignment:
            opening ? MainAxisAlignment.center : MainAxisAlignment.start,
        children: [for (final l in lines) line(l)],
      );
    });
  }
}

/// Larger or smaller text: the page's verses flow freely.
class _FlowingPage extends StatefulWidget {
  const _FlowingPage({required this.page, required this.view});
  final int page;
  final MushafPageView view;

  @override
  State<_FlowingPage> createState() => _FlowingPageState();
}

class _FlowingPageState extends State<_FlowingPage> {
  final _taps = <LongPressGestureRecognizer>[];

  void _clear() {
    for (final r in _taps) {
      r.dispose();
    }
    _taps.clear();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    context.watch<AppState>();
    final view = widget.view;
    final p = Palette.of(context);
    final size = 22.0 * view.textScale;
    final base = AppTheme.quran(context, size: size).copyWith(height: 2.0);
    _clear();
    final blocks = <Widget>[];
    var spans = <InlineSpan>[];
    void flush() {
      if (spans.isEmpty) return;
      blocks.add(Text.rich(
        TextSpan(children: spans),
        textAlign: TextAlign.justify,
        textDirection: TextDirection.rtl,
        textScaler: TextScaler.noScaling,
        style: base,
      ));
      spans = [];
    }

    for (final x in QuranSource.versesOnPage(widget.page)) {
      final v = VerseRef(x[0], x[1]);
      if (v.ayah == 1) {
        flush();
        blocks.add(
            _SurahHeader(surah: v.surah, height: size * 2.2, fontSize: size));
        if (v.surah != 1 && v.surah != 9) {
          blocks.add(Center(
            child: Text(QpcData.basmala,
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                    fontFamily: 'QpcBasmala',
                    fontSize: size * 1.1,
                    height: 1.8,
                    color: p.quran)),
          ));
        }
      }
      final hidden = view.hide && !view.shown.contains(v);
      final tint = verseTint(context, v,
          colours: view.colours,
          playing: view.playing,
          highlight: view.highlight);
      // Tap passes through to show/hide the bars; long press opens the verse.
      final tap = LongPressGestureRecognizer()
        ..onLongPress = () => view.onWordLong?.call(v);
      _taps.add(tap);
      spans.add(TextSpan(
        text:
            '${QuranSource.verse(v.surah, v.ayah)}${QuranSource.verseEndSymbol(v.ayah)} ',
        recognizer: tap,
        style: TextStyle(
          backgroundColor: hidden ? p.sunken : tint,
          color: hidden ? Colors.transparent : p.quran,
        ),
      ));
    }
    flush();
    return ListView(
      padding: const EdgeInsets.only(top: 4, bottom: 24),
      children: blocks,
    );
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
        padding: EdgeInsets.symmetric(vertical: height * 0.1),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(height),
            gradient: LinearGradient(colors: [
              p.accent.withAlpha(0),
              p.accent.withAlpha(34),
              p.accent.withAlpha(34),
              p.accent.withAlpha(0),
            ], stops: const [0, 0.25, 0.75, 1]),
          ),
          child: Center(
            child: Text(
              QpcData.surahNameGlyph(surah),
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                  fontFamily: 'QpcSurahNames',
                  fontSize: height * 0.62,
                  height: 1,
                  color: p.accent),
            ),
          ),
        ),
      ),
    );
  }
}

/// A text line, justified like the printed page: words are measured, and
/// the leftover width is shared between the gaps.
class _TextLine extends StatelessWidget {
  const _TextLine({
    required this.words,
    required this.width,
    required this.fontSize,
    required this.style,
    required this.centered,
    required this.view,
    required this.lineKey,
  });

  final List<(VerseRef, int, String)> words;
  final double width;
  final double fontSize;
  final TextStyle Function(double) style;
  final bool centered;
  final MushafPageView view;
  final int lineKey;

  @override
  Widget build(BuildContext context) {
    context.watch<AppState>();
    final p = Palette.of(context);
    var size = fontSize;
    double measure(double s) {
      var sum = 0.0;
      for (final w in words) {
        sum += _textWidth(w.$3, style(s));
      }
      return sum;
    }

    var natural = measure(size);
    final need = natural + size * 0.12 * (words.length - 1);
    if (need > width) {
      size = size * width / need * 0.995;
      natural = measure(size);
    }
    final fullGap = words.length < 2
        ? 0.0
        : ((width - natural) / (words.length - 1))
            .clamp(0.0, double.infinity)
            .toDouble();
    final narrow = centered || fullGap > size * 1.2;
    final gap = words.length < 2
        ? 0.0
        : narrow
            ? size * 0.3
            : fullGap;

    final h = size * 1.55;
    final children = <Widget>[];
    for (var k = 0; k < words.length; k++) {
      final (v, i, text) = words[k];
      final tint = verseTint(context, v,
          colours: view.colours, playing: view.playing, highlight: view.highlight);
      final key = '${v.key}:$i';
      final n = words.length;
      final byLevel = switch (view.hideLevel) {
        0 => false,
        1 => k > 0, // only the first word of the line shows
        2 => k >= n * 0.75,
        3 => k >= n * 0.5,
        4 => k >= n * 0.25,
        _ => true,
      };
      final hidden = byLevel &&
          !view.shown.contains(v) &&
          !view.shownWords.contains(key);
      final missed = !view.hide && view.colours &&
          context.read<AppState>().wordMissCount(v, i) > 0;
      if (k > 0) {
        final sameVerse = words[k - 1].$1 == v;
        children.add(Container(
            width: gap, height: h, color: sameVerse && !view.hide ? tint : null));
      }
      children.add(GestureDetector(
        onTap: view.onWord == null ? null : () => view.onWord!(v, key),
        onLongPress: view.onWordLong == null ? null : () => view.onWordLong!(v),
        child: Container(
          height: h,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: hidden ? p.sunken : tint,
            borderRadius: hidden ? BorderRadius.circular(5) : null,
            border: missed
                ? Border(bottom: BorderSide(color: p.bad, width: 2))
                : null,
          ),
          child: Text(
            text,
            maxLines: 1,
            softWrap: false,
            textDirection: TextDirection.rtl,
            textScaler: TextScaler.noScaling,
            style: style(size).copyWith(
                color: hidden ? Colors.transparent : p.quran),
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
              const SizedBox(height: Gap.s),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  _rangeSheet(context, v);
                },
                icon: const Icon(Icons.repeat_rounded),
                label: Text(t.repeatRange),
              ),
              _LookAlikes(verse: v),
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

/// Reader options: text size (with reset to the exact page), memory
/// colours, and saving the whole Mushaf for offline reading.
void readerOptions(BuildContext context) {
  final state = context.read<AppState>();
  final t = state.t;
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (ctx) => ListenableBuilder(
      listenable: state,
      builder: (ctx, _) {
        final theme = Theme.of(ctx);
        final p = Palette.of(ctx);
        final scale = state.readerScale;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.l),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(t.textSize, style: theme.textTheme.titleMedium)),
                    TextButton.icon(
                      onPressed: scale == 1.0 ? null : () => state.setReaderScale(1.0),
                      icon: const Icon(Icons.restart_alt_rounded),
                      label: Text(t.resetSize),
                    ),
                  ],
                ),
                Text(scale == 1.0 ? t.exactPageHint : t.flowingHint,
                    style: theme.textTheme.bodySmall),
                Row(
                  children: [
                    Text('ا', style: AppTheme.quran(ctx, size: 16)),
                    Expanded(
                      child: Slider(
                        min: 0.8,
                        max: 2.2,
                        divisions: 14,
                        value: scale.clamp(0.8, 2.2).toDouble(),
                        label: '${(scale * 100).round()}%',
                        onChanged: state.setReaderScale,
                      ),
                    ),
                    Text('ا', style: AppTheme.quran(ctx, size: 30)),
                  ],
                ),
                const Divider(),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: state.mushafColours,
                  onChanged: state.setMushafColours,
                  title: Text(t.coloursOn),
                  subtitle: Text(t.coloursHint),
                ),
                if (PageFonts.canSaveOffline) _OfflineRow(color: p.accent),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _OfflineRow extends StatefulWidget {
  const _OfflineRow({required this.color});
  final Color color;
  @override
  State<_OfflineRow> createState() => _OfflineRowState();
}

class _OfflineRowState extends State<_OfflineRow> {
  int? _saved;
  int? _progress;
  bool _stop = false;

  @override
  void initState() {
    super.initState();
    PageFonts.savedCount().then((n) {
      if (mounted) setState(() => _saved = n);
    });
  }

  @override
  void dispose() {
    _stop = true;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    final theme = Theme.of(context);
    final all = (_saved ?? 0) >= 604;
    return Padding(
      padding: const EdgeInsets.only(top: Gap.s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.offlineTitle, style: theme.textTheme.titleMedium),
                    Text(
                        _progress != null
                            ? t.offlineProgress(_progress!)
                            : all
                                ? t.offlineDone
                                : t.offlineHint(_saved ?? 0),
                        style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              if (!all && _progress == null)
                FilledButton.tonal(
                  onPressed: () async {
                    setState(() => _progress = 0);
                    await PageFonts.downloadAll(
                        (d) { if (mounted) setState(() => _progress = d); },
                        cancelled: () => _stop);
                    final n = await PageFonts.savedCount();
                    if (mounted) setState(() { _progress = null; _saved = n; });
                  },
                  child: Text(t.download),
                ),
            ],
          ),
          if (_progress != null) ...[
            const SizedBox(height: Gap.s),
            LinearProgressIndicator(value: _progress! / 604, color: widget.color),
          ],
        ],
      ),
    );
  }
}


/// Repeat a stretch from [from] to a chosen verse, a chosen number of times.
void _rangeSheet(BuildContext context, VerseRef from) {
  final t = context.read<AppState>().t;
  final last = QuranSource.verseCount(from.surah);
  var end = (from.ayah + 4).clamp(from.ayah, last).toInt();
  var loops = 3;
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) {
        final theme = Theme.of(ctx);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.l),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(t.repeatRange, style: theme.textTheme.titleMedium),
                Text(t.rangeLine(from, end), style: theme.textTheme.bodySmall),
                if (last > from.ayah)
                  Slider(
                    min: from.ayah.toDouble(),
                    max: last.toDouble(),
                    divisions: last - from.ayah,
                    value: end.toDouble(),
                    label: t.number(end),
                    onChanged: (v) => setS(() => end = v.round()),
                  ),
                Wrap(
                  spacing: Gap.s,
                  children: [
                    for (final n in const [1, 3, 5, 10, 0])
                      ChoiceChip(
                        showCheckmark: false,
                        selected: loops == n,
                        label: Text(n == 0 ? t.untilStopped : t.repeatTimes(n)),
                        onSelected: (_) => setS(() => loops = n),
                      ),
                  ],
                ),
                const SizedBox(height: Gap.l),
                FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    ReaderPlayer.instance
                        .playRange(from, VerseRef(from.surah, end), loops);
                  },
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(t.recite),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// Look-alike verses of [verse], with the words that differ highlighted.
class _LookAlikes extends StatefulWidget {
  const _LookAlikes({required this.verse});
  final VerseRef verse;
  @override
  State<_LookAlikes> createState() => _LookAlikesState();
}

class _LookAlikesState extends State<_LookAlikes> {
  @override
  void initState() {
    super.initState();
    if (!SimilarVerses.isReady) {
      SimilarVerses.load().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!SimilarVerses.isReady) return const SizedBox();
    final pairs = SimilarVerses.partnersOf(widget.verse);
    if (pairs.isEmpty) return const SizedBox();
    final t = context.watch<AppState>().t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final (_, mine) = SimilarVerses.words(
        QuranSource.verse(widget.verse.surah, widget.verse.ayah));
    return Padding(
      padding: const EdgeInsets.only(top: Gap.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t.lookAlikesTitle(pairs.length), style: theme.textTheme.titleMedium),
          Text(t.lookAlikesHint, style: theme.textTheme.bodySmall),
          for (final pair in pairs.take(4)) ...[
            const SizedBox(height: Gap.m),
            Builder(builder: (context) {
              final o = pair.other(widget.verse);
              final (orig, norm) =
                  SimilarVerses.words(QuranSource.verse(o.surah, o.ayah));
              final diff = SimilarVerses.differences(norm, mine);
              final base = AppTheme.quran(context, size: 19).copyWith(height: 1.9);
              return InkWell(
                borderRadius: BorderRadius.circular(Gap.radiusSmall),
                onTap: () {
                  Navigator.pop(context);
                  MushafPage.open(context, QuranSource.page(o.surah, o.ayah),
                      highlight: o);
                },
                child: Container(
                  padding: const EdgeInsets.all(Gap.m),
                  decoration: BoxDecoration(
                    color: p.sunken,
                    borderRadius: BorderRadius.circular(Gap.radiusSmall),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text.rich(
                        TextSpan(children: [
                          for (var i = 0; i < orig.length; i++)
                            TextSpan(
                              text: '${orig[i]} ',
                              style: diff[i]
                                  ? base.copyWith(
                                      color: p.accent,
                                      fontWeight: FontWeight.w700)
                                  : base,
                            ),
                        ]),
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.start,
                      ),
                      Text(t.verseRef(o), style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}

/// A soft light that slowly breathes while the recitation plays.
class _BreathingGlow extends StatefulWidget {
  const _BreathingGlow();
  @override
  State<_BreathingGlow> createState() => _BreathingGlowState();
}

class _BreathingGlowState extends State<_BreathingGlow>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 3200))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final v = Curves.easeInOut.transform(_c.value);
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, 1.2),
                radius: 1.1 + v * 0.25,
                colors: [
                  p.accent.withValues(alpha: 0.18 + v * 0.12),
                  p.accent.withValues(alpha: 0),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}


/// Memory-colours switch: three small swatches, filled when on.
class _ColoursTool extends StatelessWidget {
  const _ColoursTool({required this.on, required this.onTap});
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    Widget dot(Color c) => Container(
          width: 7,
          height: 16,
          margin: const EdgeInsets.symmetric(horizontal: 1.5),
          decoration: BoxDecoration(
            color: on ? c : Colors.transparent,
            border: Border.all(color: on ? c : p.muted, width: 1.3),
            borderRadius: BorderRadius.circular(3),
          ),
        );
    return InkWell(
      borderRadius: BorderRadius.circular(Gap.radiusSmall),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.s, vertical: Gap.xs),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 24,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                dot(p.accent),
                dot(Color.alphaBlend(p.accent.withAlpha(110), p.surface)),
                dot(p.bad),
              ]),
            ),
            const SizedBox(height: 2),
            Text(t.coloursShort,
                style: theme.textTheme.labelSmall
                    ?.copyWith(color: on ? p.accent : p.ink)),
          ],
        ),
      ),
    );
  }
}

/// What the colours mean, shown while they are on.
class _Legend extends StatelessWidget {
  const _Legend();
  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    Widget item(Color c, String label) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                    color: c, borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 4),
            Text(label, style: theme.textTheme.labelSmall),
          ]),
        );
    return Glass(
      radius: BorderRadius.circular(20),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        item(p.accent.withAlpha(90), t.legendStrong),
        item(p.accent.withAlpha(45), t.legendSteady),
        item(p.bad.withAlpha(120), t.legendWeak),
      ]),
    );
  }
}

/// A slim track for the whole Mushaf: drag to move through pages; small
/// ticks mark each juz. Right to left, like the book.
class _PageTrack extends StatelessWidget {
  const _PageTrack(
      {required this.page, required this.onDrag, required this.onEnd});
  final int page;
  final ValueChanged<int> onDrag;
  final ValueChanged<int> onEnd;

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final first = QuranSource.versesOnPage(page).first;
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      int pageAt(double dx) {
        // Right edge = page 1.
        final f = 1 - (dx / w).clamp(0.0, 1.0);
        return (1 + f * 603).round();
      }

      final x = w * (1 - (page - 1) / 603);
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: (d) => onDrag(pageAt(d.localPosition.dx)),
        onHorizontalDragEnd: (_) => onEnd(page),
        onTapUp: (d) => onEnd(pageAt(d.localPosition.dx)),
        child: SizedBox(
          height: 40,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Track
              Positioned(
                left: 0,
                right: 0,
                top: 25,
                child: Container(
                  height: 3,
                  decoration: BoxDecoration(
                    color: p.line,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              // Read so far (from the right)
              Positioned(
                left: x,
                right: 0,
                top: 25,
                child: Container(
                  height: 3,
                  decoration: BoxDecoration(
                    color: p.accent.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              // Juz ticks
              for (var j = 2; j <= 30; j++)
                Positioned(
                  left: w * (1 - (MushafData.juzStartPage(j) - 1) / 603) - 0.5,
                  top: 23,
                  child: Container(width: 1, height: 7, color: p.muted.withValues(alpha: 0.5)),
                ),
              // Thumb
              Positioned(
                left: x - 7,
                top: 19.5,
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: p.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: p.accent, width: 3),
                  ),
                ),
              ),
              // Where you are
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: Text(
                  '${t.surahName(first[0])} · ${t.pageShort(page)}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelMedium,
                ),
              ),
            ],
          ),
        ),
      );
    });
  }
}
