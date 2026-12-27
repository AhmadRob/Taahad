
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/strings.dart';
import '../core/theme.dart';
import '../data/line_room.dart';
import '../data/mushaf_data.dart';
import '../data/qpc_data.dart';
import '../data/reciters.dart';
import '../data/quran_source.dart';
import '../data/tafsir_data.dart';
import '../models/verse_ref.dart';
import '../services/mushaf_download.dart';
import '../services/page_fonts.dart';
import '../services/reader_player.dart';
import '../services/recitation.dart';
import '../services/reminder_service.dart';
import '../services/similar_verses.dart';
import '../state/app_state.dart';
import '../widgets/ask.dart';
import '../widgets/brand.dart';
import '../widgets/tafsir_section.dart';
import '../widgets/aura.dart';
import '../widgets/diamond_slider.dart';
import '../widgets/icons.dart';
import '../widgets/mark.dart';
import 'home_page.dart';
import 'map_page.dart';
import 'mushaf_home_page.dart';
import 'reader_goto_page.dart';

/// The Mushaf reader: the printed Madinah page and nothing else on screen.
/// The page's own header is the control: tap the surah name to go anywhere,
/// the juz to browse juz and hizb, the memory-lens pill to colour verses.
/// Long-press a verse for its services; pinch to enlarge the text.
class MushafPage extends StatefulWidget {
  const MushafPage(
      {super.key, required this.startPage, this.highlight, this.opening});
  final int startPage;

  /// The page's own way onto the screen: other work waits until it is over.
  final Animation<double>? opening;

  /// A verse to mark briefly (after a search or a jump).
  final VerseRef? highlight;

  static const pageCount = 604;

  static void open(BuildContext context, int page, {VerseRef? highlight}) =>
      Navigator.of(context).push(route(page, highlight: highlight));

  static Route<void> route(int page, {VerseRef? highlight}) {
    late final MaterialPageRoute<void> r;
    r = MaterialPageRoute(
        builder: (_) => MushafPage(
            startPage: page, highlight: highlight, opening: r.animation));
    return r;
  }

  /// Measures [page] ahead, one line at a time, once its font is in: opening
  /// it then has half the work.
  static Future<void> warm(int page) async {
    await QpcData.load();
    if (!PageFonts.isLoaded(page)) return;
    for (final l in QpcData.page(page)) {
      if (!l.isText) continue;
      _textWidth(_joinedLine(l), _printed(PageFonts.family(page), 100));
      await Future<void>.delayed(const Duration(milliseconds: 8));
    }
  }

  @override
  State<MushafPage> createState() => _MushafPageState();
}

class _MushafPageState extends State<MushafPage> with WidgetsBindingObserver {
  late final _controller = PageController(initialPage: widget.startPage - 1);
  late int _page = widget.startPage;
  late final _mark = ValueNotifier<VerseRef?>(widget.highlight);
  final _player = ReaderPlayer.instance;
  // How long the current page has been on screen (reading stats).
  final _dwell = Stopwatch();
  late AppState _state;
  static bool _hintShown = false;

  // Pinch to zoom: raw pointers, so the page swipe is never blocked.
  final Map<int, Offset> _pointers = {};
  double? _pinchStartDistance;
  double _pinchBase = 1.0;
  double? _pinchScale; // live value while pinching

  @override
  void initState() {
    super.initState();
    _player.addListener(_followPlayer);
    MushafData.load().then((_) {
      if (mounted) setState(() {});
    });
    _state = context.read<AppState>();
    _state.setLastPage(_page);
    _whenOpen(() {
      PageFonts.ensure(_page).then((_) => _rest());
      if (_hintShown) return;
      _hintShown = true;
      notify(ScaffoldMessenger.of(context),
          context.read<AppState>().t.readerHowTo,
          seconds: 6);
    });
    WidgetsBinding.instance.addObserver(this);
    _dwell.start();
    _offerOffline();
    _clearHighlightLater();
  }

  /// Nothing but this page is built, and no font goes in, while the page is
  /// still coming onto the screen: that was the stutter after the press.
  void _whenOpen(VoidCallback then) {
    final a = widget.opening;
    if (a == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) then();
      });
      return;
    }
    PageFonts.moving.value = true;
    void look(AnimationStatus s) {
      if (s == AnimationStatus.forward || s == AnimationStatus.reverse) return;
      a.removeStatusListener(look);
      if (!mounted) return;
      if (!_moving) PageFonts.moving.value = false;
      if (s == AnimationStatus.completed) then();
    }

    if (a.isCompleted) {
      WidgetsBinding.instance.addPostFrameCallback((_) => look(a.status));
    } else {
      a.addStatusListener(look);
    }
  }

  /// Once: offer to save every page on the phone, so pages turn
  /// instantly (otherwise each page's font downloads the first time).
  Future<void> _offerOffline() async {
    final state = context.read<AppState>();
    if (!PageFonts.canSaveOffline || state.askedOffline) return;
    if (await PageFonts.savedCount() >= 600 || !mounted) return;
    await Future.delayed(const Duration(seconds: 7));
    // Not over the recitation bar; another time then.
    if (!mounted || _player.active) return;
    await state.setAskedOffline();
    if (!mounted) return;
    final t = state.t;
    final messenger = ScaffoldMessenger.of(context);
    notify(messenger, t.offlineOffer, action: t.download, seconds: 10,
        onAction: () async {
      final d = MushafDownload.instance;
      await d.start();
      if (d.done) notify(messenger, t.offlineDone);
    });
  }

  void _clearHighlightLater() {
    if (_mark.value == null) return;
    Future.delayed(const Duration(seconds: 4), () {
      if (mounted) _mark.value = null;
    });
  }

  /// Hands the time spent on [page] to the reading stats.
  void _logPage(int page) {
    _read.add((page, _dwell.elapsed.inSeconds));
    _dwell
      ..reset()
      ..start();
  }

  void _saveRead() {
    for (final (page, secs) in _read) {
      _state.addReading(page, secs);
    }
    _read.clear();
  }

  // ---- swiping ----
  // Nothing but drawing happens while a page moves; saving and fonts wait
  // until it rests. The page view keeps the page on each side built. Drawing
  // them ahead as well (hidden, or as pictures) was measured, version against
  // version on one machine, and only made the swipe heavier.
  final _read = <(int, int)>[];

  /// The page slider, opened by a tap on the page number.
  final _slider = ValueNotifier<bool>(false);
  bool _moving = false;
  Timer? _restTimer;

  /// The pages (first, last) that may be built. The page view asks for the
  /// page after next in the very first frame of a swipe; building it there
  /// made a quick flick stutter, while a held finger outlasted the work. So
  /// it waits: until the page rests, is about to, or is needed.
  late final _mayBuild = ValueNotifier<(int, int)>(
      widget.opening == null ? (_page - 2, _page) : (_page - 1, _page - 1));

  void _allowAround(int index) => _mayBuild.value = (index - 1, index + 1);

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0) return false;
    if (n is ScrollStartNotification) {
      // A new swipe before the last one rested: its page must be ready.
      if (_moving) _allowAround(_page - 1);
      _moving = PageFonts.moving.value = true;
      if (n.dragDetails != null) _slider.value = false; // turned by hand
      _restTimer?.cancel();
    } else if (n is ScrollUpdateNotification) {
      final at = _controller.page;
      if (at != null) {
        final (first, last) = _mayBuild.value;
        if (at.floor() < first || at.ceil() > last) {
          _allowAround(at.round());
        }
      }
    } else if (n is ScrollEndNotification) {
      _moving = false;
      _restTimer?.cancel();
      _restTimer = Timer(const Duration(milliseconds: 140), _rest);
    }
    return false;
  }

  bool _still() => mounted && !_moving;

  Future<void> _rest() async {
    if (!_still()) return;
    PageFonts.moving.value = false;
    _state.setLastPage(_page);
    _saveRead();
    // The fonts of the pages beside this one first (they are usually on the
    // phone), so those pages are built once and not twice.
    final fonts = PageFonts.prefetch(_page, _still, near: true);
    await Future.any(
        [fonts, Future<void>.delayed(const Duration(milliseconds: 300))]);
    if (!_still()) return;
    _allowAround(_page - 1);
    await fonts;
    if (!_still()) return;
    await PageFonts.prefetch(_page, _still);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      _dwell
        ..reset()
        ..start();
    } else if (_dwell.isRunning) {
      _logPage(_page);
      _saveRead();
      _dwell.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _restTimer?.cancel();
    PageFonts.moving.value = false;
    _logPage(_page);
    final state = _state, read = [..._read], page = _page;
    // After this frame: other screens may not be told in the middle of one.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      state.setLastPage(page);
      for (final (p, secs) in read) {
        state.addReading(p, secs);
      }
    });
    _slider.dispose();
    _mayBuild.dispose();
    _mark.dispose();
    _player.removeListener(_followPlayer);
    _player.stop();
    _controller.dispose();
    super.dispose();
  }

  /// Turn the page when the recitation moves past it.
  void _followPlayer() {
    final v = _player.current;
    if (v != null && _player.playing) {
      final pg = QuranSource.page(v.surah, v.ayah);
      if (pg != _page && _controller.hasClients) {
        _controller.animateToPage(pg - 1,
            duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    }
  }

  bool _jumping = false;

  void _jump(int page, [VerseRef? mark, bool whole = true]) {
    _allowAround(page - 1);
    _jumping = whole; // the page is shown whole, not a few lines a frame
    WidgetsBinding.instance.addPostFrameCallback((_) => _jumping = false);
    if (_controller.hasClients) _controller.jumpToPage(page - 1);
    if (mark != null) {
      _mark.value = mark;
      _clearHighlightLater();
    }
  }

  /// The verse's services. The page behind marks the verse, and follows when
  /// the panel is swiped on to another one.
  Future<void> _openVerse(VerseRef v) async {
    _mark.value = v;
    await verseSheet(context, v, onVerse: (now) {
      if (!mounted) return;
      _mark.value = now;
      final page = QuranSource.page(now.surah, now.ayah);
      // A few lines a frame: the hand may already be on the next verse.
      if (page != _page) _jump(page, null, false);
    });
    if (mounted) _mark.value = null;
  }

  Future<void> _openGoTo(int surah) async {
    final r = await Navigator.of(context).push<(int, VerseRef?)>(
        MaterialPageRoute(builder: (_) => ReaderGoToPage(surah: surah)));
    if (r != null) _jump(r.$1, r.$2);
  }

  Future<void> _openIndex() async {
    final r = await showModalBottomSheet<(int, VerseRef?)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        maxChildSize: 0.95,
        builder: (ctx, controller) => MushafIndex(
          scrollController: controller,
          initialTab: 1,
          onOpen: (p, v) => Navigator.pop(ctx, (p, v)),
        ),
      ),
    );
    if (r != null) _jump(r.$1, r.$2);
  }

  void _recitePage() {
    if (_player.active) {
      _player.toggle();
      return;
    }
    final kept = _player.current;
    if (kept != null && QuranSource.page(kept.surah, kept.ayah) == _page) {
      _player.resume(); // put away on this page: go on from there
      return;
    }
    // A new page: a kept stretch belongs to the old one.
    _player.rangeStart = _player.rangeEnd = null;
    final first = QuranSource.versesOnPage(_page).first;
    _player.start(VerseRef(first[0], first[1]));
  }

  // ---- pinch ----
  double _distance() {
    final pts = _pointers.values.toList();
    return (pts[0] - pts[1]).distance;
  }

  void _down(PointerDownEvent e, AppState state) {
    _pointers[e.pointer] = e.position;
    if (_pointers.length == 2) {
      _pinchStartDistance = _distance();
      _pinchBase = state.readerScale;
      setState(() => _pinchScale = _pinchBase);
    }
  }

  void _move(PointerMoveEvent e) {
    if (!_pointers.containsKey(e.pointer)) return;
    _pointers[e.pointer] = e.position;
    final d0 = _pinchStartDistance;
    if (_pointers.length < 2 || d0 == null || d0 < 10) return;
    var s = (_pinchBase * _distance() / d0).clamp(1.0, 2.4).toDouble();
    if (s < 1.1) s = 1.0; // close to the start: the exact page
    s = (s * 10).round() / 10;
    if (s != _pinchScale) {
      if ((s == 1.0) != (_pinchScale == 1.0)) HapticFeedback.selectionClick();
      setState(() => _pinchScale = s);
    }
  }

  void _up(PointerEvent e, AppState state) {
    _pointers.remove(e.pointer);
    if (_pointers.length < 2 && _pinchScale != null) {
      final s = _pinchScale!;
      _pinchStartDistance = null;
      setState(() => _pinchScale = null);
      state.setReaderScale(s);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Only what this page shows: not every change in the app.
    final scaleNow = context.select((AppState s) => s.readerScale);
    context.select((AppState s) => s.settings.lang);
    final state = _state;
    final p = Palette.of(context);

    if (!MushafData.isLoaded) {
      return Scaffold(
          backgroundColor: p.surface,
          body: const Center(child: BrandLoader()));
    }

    final pinching = _pinchScale != null;
    final scale = _pinchScale ?? scaleNow;

    return Scaffold(
      backgroundColor: p.surface,
      body: Stack(
        children: [
          Positioned.fill(
            child: SafeArea(
              child: Listener(
                onPointerDown: (e) => _down(e, state),
                onPointerMove: _move,
                onPointerUp: (e) => _up(e, state),
                onPointerCancel: (e) => _up(e, state),
                // A tap on the page puts the recitation bar away.
                child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () {
                  if (_slider.value) {
                    _slider.value = false;
                  } else {
                    _player.putAway();
                  }
                },
                child: NotificationListener<ScrollNotification>(
                onNotification: _onScroll,
                child: Stack(
                fit: StackFit.expand,
                children: [
                PageView.custom(
                  controller: _controller,
                  // Keeps the pages on either side built and ready, so a
                  // swipe never waits for a page to be laid out.
                  allowImplicitScrolling: true,
                  physics: pinching
                      ? const NeverScrollableScrollPhysics()
                      : const _TurnPhysics(),
                  onPageChanged: (i) {
                    _logPage(_page);
                    _page = i + 1;
                  },
                  childrenDelegate: SliverChildBuilderDelegate(
                    childCount: MushafPage.pageCount,
                    addRepaintBoundaries: false, // inside _WholePixels
                    (context, i) => _WholePixels(
                    child: RepaintBoundary(
                    child: ColoredBox(
                    color: p.surface,
                    child: _WhenAllowed(
                    index: i,
                    allowed: _mayBuild,
                    builder: (context) => ListenableBuilder(
                      listenable:
                          Listenable.merge([state.lens, _player, _mark]),
                      builder: (context, _) => _SameUntil(
                        // A mark or a recited verse concerns its own page:
                        // the pages beside it are not drawn again.
                        what: (
                          state.mushafColours,
                          _player.playing,
                          _onPage(_player.active ? _player.current : null, i + 1),
                          _onPage(_mark.value, i + 1),
                          scale
                        ),
                        builder: (_) => MushafPageView(
                        page: i + 1,
                        // Not on screen yet: build it a few lines a frame.
                        bitByBit: i + 1 != _page && !_jumping,
                        colours: state.mushafColours,
                        playing: _onPage(
                            _player.active ? _player.current : null, i + 1),
                        highlight: _onPage(_mark.value, i + 1),
                        textScale: scale,
                        onSurah: _openGoTo,
                        onJuz: _openIndex,
                        onNumber: () {
                          HapticFeedback.selectionClick();
                          _slider.value = !_slider.value;
                        },
                        center: _HeaderTools(
                          lensOn: state.mushafColours,
                          playing: _player.playing,
                          onLens: () {
                            HapticFeedback.selectionClick();
                            state.setMushafColours(!state.mushafColours);
                          },
                          onRecite: _recitePage,
                        ),
                        onWordLong: (v) {
                          HapticFeedback.mediumImpact();
                          _openVerse(v);
                        },
                      ),
                      ),
                    ),
                    ),
                    ),
                    ),
                    ),
                  ),
                ),
                ],
                ),
                ),
                ),
              ),
            ),
          ),

          // While pinching: the size, and when it snaps to the exact page.
          if (pinching)
            Positioned.fill(
              child: IgnorePointer(
                child: Center(
                  child: Glass(
                    radius: BorderRadius.circular(40),
                    padding: const EdgeInsets.symmetric(
                        horizontal: Gap.l, vertical: Gap.s),
                    child: Text(
                      scale == 1.0
                          ? state.t.exactPage
                          : '${(scale * 100).round()}%',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ),
              ),
            ),

          // Recitation: one quiet pill at the bottom.
          Positioned(
            left: Gap.m,
            right: Gap.m,
            bottom: MediaQuery.paddingOf(context).bottom + Gap.m,
            child: ListenableBuilder(
              listenable: Listenable.merge([_player, _slider]),
              builder: (context, _) => AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(begin: const Offset(0, 0.5), end: Offset.zero)
                      .animate(CurvedAnimation(
                          parent: a, curve: Curves.easeOutCubic)),
                  child: child,
                ),
              ),
              child: _slider.value
                  ? _PageSlider(
                      key: const ValueKey('slider'),
                      page: _page,
                      onPage: _jump)
                  : _player.active
                  ? Center(
                      key: const ValueKey('bar'),
                      heightFactor: 1,
                      child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: _PlayerPill(player: _player)),
                    )
                  : const SizedBox.shrink(),
            ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The page follows the finger as usual, then closes a little quicker.
/// An empty page until its place comes within the allowed pages, and from
/// then on the page itself.
VerseRef? _onPage(VerseRef? v, int page) =>
    v != null && QuranSource.page(v.surah, v.ayah) == page ? v : null;

/// Hands back the very same widget until [what] changes, so that Flutter
/// leaves it alone.
class _SameUntil extends StatefulWidget {
  const _SameUntil({required this.what, required this.builder});
  final Object what;
  final WidgetBuilder builder;

  @override
  State<_SameUntil> createState() => _SameUntilState();
}

class _SameUntilState extends State<_SameUntil> {
  Object? _what;
  late Widget _child;

  @override
  Widget build(BuildContext context) {
    if (_what != widget.what) {
      _what = widget.what;
      _child = widget.builder(context);
    }
    return _child;
  }
}

class _WhenAllowed extends StatefulWidget {
  const _WhenAllowed(
      {super.key,
      required this.index, required this.allowed, required this.builder});
  final int index;
  final ValueNotifier<(int, int)> allowed;
  final WidgetBuilder builder;

  @override
  State<_WhenAllowed> createState() => _WhenAllowedState();
}

class _WhenAllowedState extends State<_WhenAllowed> {
  late bool _in = _inside();

  bool _inside() {
    final (first, last) = widget.allowed.value;
    return widget.index >= first && widget.index <= last;
  }

  @override
  void initState() {
    super.initState();
    if (!_in) widget.allowed.addListener(_look);
  }

  void _look() {
    if (!_inside()) return;
    widget.allowed.removeListener(_look);
    if (!mounted) return;
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.idle) {
      setState(() => _in = true);
    } else {
      // Told while the pages are being laid out: in the next frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _in = true);
      });
      WidgetsBinding.instance.scheduleFrame();
    }
  }

  @override
  void dispose() {
    widget.allowed.removeListener(_look);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _in ? widget.builder(context) : const SizedBox.expand();
}

/// Draws a page on whole screen pixels while it moves. Letters placed between
/// two pixels are drawn anew for every such place, thousands in a swipe.
class _WholePixels extends SingleChildRenderObjectWidget {
  const _WholePixels({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderWholePixels(MediaQuery.devicePixelRatioOf(context));

  @override
  void updateRenderObject(
          BuildContext context, _RenderWholePixels renderObject) =>
      renderObject.ratio = MediaQuery.devicePixelRatioOf(context);
}

class _RenderWholePixels extends RenderProxyBox {
  _RenderWholePixels(this._ratio);
  double _ratio;
  set ratio(double v) {
    if (v == _ratio) return;
    _ratio = v;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) => super.paint(
      context,
      Offset((offset.dx * _ratio).roundToDouble() / _ratio,
          (offset.dy * _ratio).roundToDouble() / _ratio));
}

class _TurnPhysics extends PageScrollPhysics {
  const _TurnPhysics({super.parent});

  @override
  _TurnPhysics applyTo(ScrollPhysics? ancestor) =>
      _TurnPhysics(parent: buildParent(ancestor));

  @override
  SpringDescription get spring => SpringDescription.withDampingRatio(
      mass: 0.5, stiffness: 240, ratio: 1.05);
}

/// The two controls in the page header: the memory lens and recitation.
class _HeaderTools extends StatelessWidget {
  const _HeaderTools({
    required this.lensOn,
    required this.playing,
    required this.onLens,
    required this.onRecite,
  });
  final bool lensOn;
  final bool playing;
  final VoidCallback onLens;
  final VoidCallback onRecite;

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // The memory lens: the app's main feature, so it has a name and
        // its own colours, and is always on the page.
        Tooltip(
          message: t.lensLegend,
          triggerMode: TooltipTriggerMode.longPress,
          child: Material(
            color: lensOn ? p.accent : p.accentSoft,
            shape: const StadiumBorder(),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: onLens,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 4, 10, 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // The logo itself: apart when off, joined when on.
                    TaahadMark(
                        closeness: lensOn ? 1 : 0,
                        width: 22,
                        duration: const Duration(milliseconds: 160),
                        ink: MarkInk.single(
                            lensOn ? p.onAccent : p.accent)),
                    const SizedBox(width: 6),
                    Text(t.lensName,
                        style: theme.textTheme.labelMedium?.copyWith(
                            color: lensOn ? p.onAccent : p.accent,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: Gap.s),
        InkResponse(
          // The ripple grows 5 past this: 18, a whole circle in the 36 row.
          radius: 13,
          onTap: onRecite,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: SoundIcon(playing: playing, color: p.accent, size: 18),
          ),
        ),
      ],
    );
  }
}

/// The recitation bar: pause and go on, the verse, then repeat and speed,
/// each one tap that cycles. Swiping it down puts it away, like a tap on
/// the page. A soft green light keeps it visible over the text.
class _PlayerPill extends StatelessWidget {
  const _PlayerPill({required this.player});
  final ReaderPlayer player;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final v = player.current!;
    final reciter = reciterOf(state.reciter);
    const repeats = [1, 3, 5, 10];
    const speeds = [1.0, 1.25, 1.5, 0.75];
    Widget chip(String text, VoidCallback onTap) => InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: p.accentSoft,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(text,
                style: theme.textTheme.labelMedium?.copyWith(color: p.accent)),
          ),
        );
    final dark = theme.brightness == Brightness.dark;
    return GestureDetector(
      onVerticalDragEnd: (d) {
        if ((d.primaryVelocity ?? 0) > 150) player.putAway();
      },
      child: AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsetsDirectional.fromSTEB(6, 6, 14, 6),
      decoration: BoxDecoration(
        color: dark ? p.deep : p.surface,
        borderRadius: BorderRadius.circular(40),
        border: Border.all(color: p.linkA.withAlpha(dark ? 120 : 150)),
        boxShadow: [
          BoxShadow(
            color: p.linkA.withAlpha(player.paused ? 60 : (dark ? 110 : 130)),
            blurRadius: 26,
            spreadRadius: 1,
          ),
        ],
      ),
      // In front of the bar's own colour, so the ripples show.
      child: Material(
        type: MaterialType.transparency,
        child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Material(
            color: p.accent,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () {
                HapticFeedback.selectionClick();
                player.toggle();
              },
              child: SizedBox(
                width: 40,
                height: 40,
                child: Center(
                    child: StreamBuilder(
                        stream: Recitation.state,
                        builder: (_, snap) => LoadingMark(
                            loading: player.playing &&
                                Recitation.isLoading(snap.data),
                            ink: MarkInk.single(p.onAccent),
                            child: SoundIcon(
                                playing: player.playing,
                                color: p.onAccent,
                                size: 18)))),
              ),
            ),
          ),
          const SizedBox(width: Gap.s),
          // Tap the verse and reciter for all the options.
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => recitationOptions(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.nowReciting(v), style: theme.textTheme.labelLarge),
                      Text(
                          player.paused
                              ? t.pausedHint
                              : (t.isAr ? reciter.ar : reciter.en),
                          style: theme.textTheme.bodySmall),
                    ],
                  ),
                  Icon(Icons.expand_more_rounded, size: 18, color: p.muted),
                ],
              ),
            ),
          ),
          const SizedBox(width: Gap.m),
          chip('×${t.number(player.repeat)}', () {
            final i = repeats.indexOf(player.repeat);
            player.setRepeat(repeats[(i + 1) % repeats.length]);
          }),
          const SizedBox(width: 6),
          chip('${player.speed}x', () {
            final i = speeds.indexOf(player.speed);
            player.setSpeed(speeds[(i + 1) % speeds.length]);
          }),
        ],
      ),
      ),
      ),
    );
  }
}

/// Slide to any page. The name of the surah and the juz follow the finger;
/// the Mushaf turns once it is let go.
class _PageSlider extends StatefulWidget {
  const _PageSlider({super.key, required this.page, required this.onPage});
  final int page;
  final ValueChanged<int> onPage;

  @override
  State<_PageSlider> createState() => _PageSliderState();
}

class _PageSliderState extends State<_PageSlider> {
  late double _value = widget.page.toDouble();

  static int _juz(int page) {
    final v = QuranSource.versesOnPage(page).first;
    return QuranSource.juzOf(v[0], v[1]);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final page = _value.round();
    final small = theme.textTheme.labelMedium?.copyWith(color: p.muted);
    return GestureDetector(
      onTap: () {}, // the page behind must not take it
      child: Container(
        padding: const EdgeInsets.fromLTRB(Gap.s, Gap.m, Gap.s, Gap.xs),
        decoration: BoxDecoration(
          color: dark ? p.deep : p.surface,
          borderRadius: BorderRadius.circular(Gap.radius),
          border: Border.all(color: p.linkA.withAlpha(dark ? 120 : 150)),
          boxShadow: [
            BoxShadow(
                color: p.linkA.withAlpha(dark ? 90 : 100), blurRadius: 26),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.m),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                        t.surahName(QuranSource.versesOnPage(page).first[0]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge),
                  ),
                  Text(t.number(page),
                      style: theme.textTheme.titleLarge
                          ?.copyWith(color: dark ? p.ink : p.accent)),
                  Expanded(
                    child: Text(t.juzName(_juz(page)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: small),
                  ),
                ],
              ),
            ),
            SliderTheme(
              data: SliderThemeData(
                trackHeight: 4,
                activeTrackColor: p.linkA,
                inactiveTrackColor: p.linkOff,
                thumbColor: dark ? p.linkA : p.accent,
                thumbShape: DiamondThumb(dark ? p.deep : p.surface),
                overlayColor: p.linkA.withAlpha(40),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 22),
              ),
              child: Slider(
                min: 1,
                max: MushafPage.pageCount.toDouble(),
                value: _value,
                semanticFormatterCallback: (v) => t.pageLabel(v.round()),
                onChanged: (v) {
                  if (_juz(v.round()) != _juz(page)) {
                    HapticFeedback.selectionClick();
                  }
                  setState(() => _value = v);
                },
                onChangeEnd: (v) => widget.onPage(v.round()),
              ),
            ),
          ],
        ),
      ),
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
    MemoryLevel.steady => p.accent.withAlpha(16),
    MemoryLevel.mastered => p.accent.withAlpha(32),
  };
}

/// One Mushaf page. At the normal size it is the exact printed page (page
/// font); if the page font isn't on the phone yet it is drawn from the
/// line data meanwhile; enlarged (pinch), the page's verses flow.
/// In landscape the page keeps its printed lines at full width and scrolls.
class MushafPageView extends StatefulWidget {
  const MushafPageView({
    super.key,
    required this.page,
    this.colours = true,
    this.playing,
    this.highlight,
    this.textScale = 1.0,
    this.onWordLong,
    this.onSurah,
    this.onJuz,
    this.onNumber,
    this.center,
    this.bitByBit = false,
  });

  final int page;


  /// Build the lines over several frames (a page still out of sight).
  final bool bitByBit;
  final bool colours;
  final VerseRef? playing;
  final VerseRef? highlight;
  final double textScale;
  final void Function(VerseRef v)? onWordLong;
  final void Function(int surah)? onSurah;
  final VoidCallback? onJuz;

  /// A tap on the page number, and only there.
  final VoidCallback? onNumber;
  final Widget? center;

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
    PageFonts.ensure(widget.page).then((ok) {
      if (!ok && mounted) setState(() => _noFont = true); // offline
      _fontReady();
    });
    PageFonts.ready.addListener(_fontReady);
    if (!_wasLoaded) {
      _patience = Timer(const Duration(seconds: 6), () {
        if (mounted) setState(() => _slow = true);
      });
    }
  }

  @override
  void dispose() {
    PageFonts.ready.removeListener(_fontReady);
    _patience?.cancel();
    super.dispose();
  }

  // Redraw as soon as this page's font is in (one frame later, so the
  // engine has it registered and no line is laid out without it).
  late bool _wasLoaded = PageFonts.isLoaded(widget.page);
  bool _noFont = false;

  // The page is shown once, as printed: until its font is in, the two dots,
  // and not the same words in another font that then jump into place. Only
  // offline, or on a very slow line, is it shown in the app's Quran font,
  // so that it can always be read.
  bool _slow = false;
  Timer? _patience;
  void _fontReady() {
    if (!mounted || _wasLoaded || !PageFonts.isLoaded(widget.page)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _wasLoaded = true);
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  @override
  Widget build(BuildContext context) {
    context.select((AppState s) => (s.settings.lang, s.levelStamp));
    final t = context.read<AppState>().t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final w = widget;
    final first = QuranSource.versesOnPage(w.page).first;
    final exact = w.textScale == 1.0;
    final fontIn = _wasLoaded && QpcData.isLoaded && PageFonts.isLoaded(w.page);

    Widget body() {
      if (!exact) return _FlowingPage(page: w.page, view: w);
      if (fontIn) {
        return _ExactPage(
            key: ValueKey('exact-${w.page}'), page: w.page, view: w);
      }
      if (_noFont || _slow) return _ApproxPage(page: w.page, view: w);
      return const Center(
        child: LoadingMark(
            loading: true,
            size: 40,
            after: Duration(milliseconds: 200),
            child: SizedBox.square(dimension: 40)),
      );
    }

    final label = theme.textTheme.labelMedium?.copyWith(color: p.muted);
    // A Material of its own, in front of the page's colour: a ripple is drawn
    // on the nearest Material, and the one behind the page is out of sight.
    final header = Material(
      type: MaterialType.transparency,
      child: SizedBox(
      height: 36,
      child: Row(
        children: [
          // The surah name opens "go to": any surah and verse, or search.
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: w.onSurah == null ? null : () => w.onSurah!(first[0]),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(t.surahName(first[0]),
                      style: theme.textTheme.labelLarge
                          ?.copyWith(color: p.ink)),
                  Icon(Icons.expand_more_rounded, size: 16, color: p.muted),
                ],
              ),
            ),
          ),
          Expanded(child: Center(child: w.center ?? const SizedBox())),
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: w.onJuz,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Text(t.juzName(QuranSource.juzOf(first[0], first[1])),
                  style: label),
            ),
          ),
        ],
      ),
      ),
    );
    final footer = Material(
      type: MaterialType.transparency,
      child: SizedBox(
      height: 30,
      child: Center(
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: w.onNumber,
          child: Container(
            height: 30,
            constraints: const BoxConstraints(minWidth: 56),
            alignment: Alignment.center,
            // On a slow line the page can be read before its own font is in;
            // the two dots beside the number say that it is still coming.
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(width: 30),
                _PageNumber(page: w.page, color: p.accent),
                SizedBox(
                  width: 30,
                  child: Center(
                    child: LoadingMark(
                        loading: exact && !fontIn && _slow && !_noFont,
                        after: const Duration(milliseconds: 500),
                        size: 16,
                        child: const SizedBox.square(dimension: 16)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      ),
    );

    return LayoutBuilder(builder: (context, c) {
      final landscape = c.maxWidth > c.maxHeight;
      if (landscape && exact) {
        // Printed lines at full width; the page scrolls under the finger.
        final width = (c.maxWidth - 48).clamp(0.0, 1000.0).toDouble();
        return SingleChildScrollView(
          child: Center(
            child: SizedBox(
              width: width,
              child: Column(
                children: [
                  header,
                  SizedBox(height: width * 1.7, child: body()),
                  footer,
                  const SizedBox(height: 70),
                ],
              ),
            ),
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          children: [
            header,
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: body(),
              ),
            ),
            footer,
          ],
        ),
      );
    });
  }
}

class _PageNumber extends StatelessWidget {
  const _PageNumber({required this.page, required this.color});
  final int page;
  final Color color;

  @override
  Widget build(BuildContext context) {
    context.select((AppState s) => s.settings.lang);
    final t = context.read<AppState>().t;
    return Text(t.number(page),
        style: Theme.of(context)
            .textTheme
            .labelMedium
            ?.copyWith(color: color));
  }
}

/// Widths measured once and kept: lines are laid out on every page turn
/// and every colour change, so measuring must not happen twice.
final Map<String, double> _widths = {};

double _textWidth(String text, TextStyle style) {
  // Measured at one size only: a line's width grows evenly with its font.
  final key = '${style.fontFamily}|$text';
  final hit = _widths[key];
  final scale = style.fontSize! / 100;
  if (hit != null) return hit * scale;
  final tp = TextPainter(
    text: TextSpan(text: text, style: style.copyWith(fontSize: 100)),
    textDirection: TextDirection.rtl,
    textScaler: TextScaler.noScaling,
    maxLines: 1,
  )..layout();
  if (_widths.length > 20000) _widths.clear();
  final w = _widths[key] = tp.width;
  tp.dispose();
  return w * scale;
}

String _joinedLine(QpcLine l) => l.words.map((e) => e.glyphs + e.mark).join();

TextStyle _printed(String family, double size) => TextStyle(
    fontFamily: family,
    // The page fonts carry a stray kerning rule that pushes the first word
    // of a page into the second (مَّا لَهُم, page 294). The printed spacing is
    // in the letters themselves: tool/audit_page_fonts.py checks all pages.
    fontFeatures: const [FontFeature.disable('kern')],
    fontSize: size,
    height: 1.0);

/// The least distance between two lines, in letter sizes. Measured on all 604
/// pages (tool/line_room.py): at this distance the marks of one line keep
/// clear of the line above, but for the few places in [tightLines].
const mushafLineRoom = 1.7;

/// How far marks rise above the first line's own box when lines are at the
/// least distance: the highest on any page is 1.48 letter sizes over the
/// baseline. Without this room they were drawn over the header.
double _overFirst(double room) => math.max(0, 1.27 - room / 2);

/// How a page of fifteen lines sits in the room there is. A phone is tall:
/// the lines fill its width. A tablet is wide: at full width the lines would
/// run into each other, so the whole page is made smaller, with a margin on
/// either side, like a printed page. [fullSize] is the letter size at which
/// the lines fill the width; [top] is kept free above the first line.
({double size, double width, double line, double top}) fitMushafPage({
  required double width,
  required double height,
  required double fullSize,
}) {
  height -= 0.5; // against rounding: the lines must never be too tall
  if (height <= 0 || fullSize <= 0) {
    return (size: 1, width: width, line: 0, top: 0);
  }
  var size = fullSize;
  // height = 15 lines of (room x size), and the free space above the first.
  var room = height / size / 15;
  if (_overFirst(room) > 0) room = (height / size - 1.27) / 14.5;
  if (room < mushafLineRoom) {
    room = mushafLineRoom;
    size = height / (15 * room + _overFirst(room));
  }
  return (
    size: size,
    width: width * size / fullSize,
    line: room * size,
    top: _overFirst(room) * size
  );
}

/// The space added above each line (from 1) of [page] so that no mark touches
/// the line above. It is a hair, and is taken evenly from all fifteen lines.
Map<int, double> extraRoom(int page, double lineHeight, double size) => {
      for (final MapEntry(key: line, value: need)
          in (tightLines[page] ?? const <int, double>{}).entries)
        if ((need + 0.04) * size > lineHeight)
          line: (need + 0.04) * size - lineHeight
    };

/// The exact printed page, with the page's own font. Out of sight it is
/// measured and built a few lines per frame, so no single frame of a swipe
/// has to carry a whole page.
class _ExactPage extends StatefulWidget {
  const _ExactPage(
      {super.key,
      required this.page,
      required this.view});
  final int page;
  final MushafPageView view;

  @override
  State<_ExactPage> createState() => _ExactPageState();
}

class _ExactPageState extends State<_ExactPage> {
  static const _perFrame = 3;
  late final _lines = QpcData.page(widget.page);
  late final _family = PageFonts.family(widget.page);
  late int _measured = widget.view.bitByBit ? 0 : _lines.length;
  late int _shown = _measured;

  @override
  void initState() {
    super.initState();
    if (_shown < _lines.length) _more();
  }

  void _more() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_measured < _lines.length) {
          for (final l in _lines.skip(_measured).take(_perFrame)) {
            if (l.isText) _textWidth(_joined(l), _style(100));
          }
          _measured += _perFrame;
          WidgetsBinding.instance.scheduleFrame();
        } else {
          setState(() => _shown += _perFrame);
        }
        if (_shown < _lines.length) _more();
      });

  static String _joined(QpcLine l) => _joinedLine(l);

  TextStyle _style(double s) =>
      _printed(_family, s).copyWith(color: Palette.of(context).quran);

  @override
  Widget build(BuildContext context) {
    if (_shown == 0) return const SizedBox.expand();
    PageFonts.trace?.call('lines ${widget.page} $_shown');
    final lines = _lines;
    final opening = widget.page <= 2;
    final style = _style;

    return LayoutBuilder(builder: (context, c) {
      // Every full line is set to the page's width, as printed: their own
      // widths differ by a hair, so each has almost the same size.
      final full = opening ? c.maxWidth * 0.78 : c.maxWidth;
      var widest = 0.0;
      for (final l in lines) {
        if (l.isText) widest = math.max(widest, _textWidth(_joined(l), style(100)));
      }
      final fullSize = widest == 0 ? 20.0 : 100 * full / widest;
      var (:size, width: target, line: lineH, :top) = fitMushafPage(
          width: full, height: c.maxHeight, fullSize: fullSize);
      var extra = const <int, double>{};
      if (opening) {
        // The first two pages have only a few lines, in the middle: they
        // keep their size, and the lines are as far apart as they need.
        lineH = math.min(math.max(c.maxHeight / 15, fullSize * mushafLineRoom),
            c.maxHeight / (lines.length + 1));
        size = math.min(fullSize, lineH / mushafLineRoom);
        target = full * size / fullSize;
        top = 0;
      } else {
        extra = extraRoom(widget.page, lineH, size);
        lineH -= extra.values.fold(0.0, (a, b) => a + b) / 15;
      }

      Widget line(QpcLine l) {
        if (l.surah > 0) return _SurahHeader(surah: l.surah, height: lineH, fontSize: size);
        if (l.basmala) return _Basmala(height: lineH, size: size);
        return SizedBox(
          height: lineH,
          child: _TextLine(
            words: [
              for (final wd in l.words) ...[
                if (wd.glyphs.isNotEmpty) (wd.verse, wd.glyphs, false),
                if (wd.mark.isNotEmpty) (wd.verse, wd.mark, true),
              ]
            ],
            printed: true,
            width: target,
            fontSize: size,
            style: style,
            centered: opening,
            view: widget.view,
          ),
        );
      }

      return Center(
        child: SizedBox(
          width: opening ? c.maxWidth : target,
          height: c.maxHeight,
          child: Column(
            mainAxisAlignment:
                opening ? MainAxisAlignment.center : MainAxisAlignment.start,
            children: [
              if (top > 0) SizedBox(height: top),
              for (final (i, l) in lines.indexed) ...[
                if (extra[i + 1] case final more?) SizedBox(height: more),
                i < _shown ? line(l) : SizedBox(height: lineH)
              ]
            ],
          ),
        ),
      );
    });
  }
}

class _Basmala extends StatelessWidget {
  const _Basmala({required this.height, required this.size});
  final double height;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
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

/// While a page font downloads (or offline): the same page from line
/// data and the Hafs font.
class _ApproxPage extends StatelessWidget {
  const _ApproxPage({required this.page, required this.view});
  final int page;
  final MushafPageView view;

  @override
  Widget build(BuildContext context) {
    if (!MushafData.isLoaded) return const SizedBox();
    PageFonts.trace?.call('approx $page');
    final lines = MushafData.page(page);
    final opening = page <= 2;
    return LayoutBuilder(builder: (context, c) {
      final (:size, :width, line: lineH, :top) = fitMushafPage(
          width: c.maxWidth,
          height: c.maxHeight,
          fullSize: MushafData.fontSizeFor(c.maxWidth));
      TextStyle style(double s) =>
          AppTheme.quran(context, size: s).copyWith(height: 1.0);

      Widget line(MushafLine l) => switch (l.kind) {
            LineKind.header =>
              _SurahHeader(surah: l.surah, height: lineH, fontSize: size),
            LineKind.basmala => _Basmala(height: lineH, size: size),
            LineKind.empty => SizedBox(height: lineH),
            LineKind.text => SizedBox(
                height: lineH,
                child: _TextLine(
                  words: [
                    for (final r in l.runs)
                      for (var i = r.from;
                          i <= r.to && i < MushafData.words(r.verse).length;
                          i++)
                        (r.verse, MushafData.words(r.verse)[i], false)
                  ],
                  width: opening ? width * 0.8 : width,
                  fontSize: size,
                  style: style,
                  centered: opening,
                  view: view,
                ),
              ),
          };

      return Center(
        child: SizedBox(
          width: width,
          height: c.maxHeight,
          child: Column(
            mainAxisAlignment:
                opening ? MainAxisAlignment.center : MainAxisAlignment.start,
            children: [
              if (!opening && top > 0) SizedBox(height: top),
              for (final l in lines) line(l)
            ],
          ),
        ),
      );
    });
  }
}

/// Enlarged text (pinch): the page's verses flow freely.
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
      final tint = verseTint(context, v,
          colours: view.colours,
          playing: view.playing,
          highlight: view.highlight);
      final tap = LongPressGestureRecognizer()
        ..onLongPress = () => view.onWordLong?.call(v);
      _taps.add(tap);
      spans.add(TextSpan(
        text:
            '${QuranSource.verse(v.surah, v.ayah)}${QuranSource.verseEndSymbol(v.ayah)} ',
        recognizer: tap,
        style: TextStyle(backgroundColor: tint, color: p.quran),
      ));
    }
    flush();
    return ListView(
      padding: const EdgeInsets.only(top: 4, bottom: 90),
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

/// A text line, justified like the printed page. The whole line is one
/// paragraph: words are spans, and the leftover width goes into the word
/// spacing. Cheap enough to redraw instantly when the colours change.
class _TextLine extends StatefulWidget {
  const _TextLine({
    required this.words,
    required this.width,
    required this.fontSize,
    required this.style,
    required this.centered,
    required this.view,
    this.printed = false,
  });

  /// (verse, text, is it the verse-end mark)
  final List<(VerseRef, String, bool)> words;

  /// Page-font glyphs: no spaces, the line stretched to the full width.
  final bool printed;
  final double width;
  final double fontSize;
  final TextStyle Function(double) style;
  final bool centered;
  final MushafPageView view;

  @override
  State<_TextLine> createState() => _TextLineState();
}

class _TextLineState extends State<_TextLine> {
  final _text = GlobalKey();

  // The line as last built, and what it was built from: a page turn or a
  // new verse playing leaves most lines exactly as they are.
  (double, double, Color, String)? _from;
  List<Color?> _tints = const [];
  Widget _line = const SizedBox();

  /// The verse under a long press.
  void _press(LongPressStartDetails d) {
    final words = widget.words;
    var at = 0;
    final box = _text.currentContext?.findRenderObject();
    if (box is RenderParagraph) {
      final offset = box
          .getPositionForOffset(box.globalToLocal(d.globalPosition))
          .offset;
      var end = 0;
      for (at = 0; at < words.length - 1; at++) {
        end += words[at].$2.length + (widget.printed ? 0 : 1);
        if (offset < end) break;
      }
    }
    widget.view.onWordLong?.call(words[at].$1);
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final words = w.words;
    if (words.isEmpty) return const SizedBox();
    final gap = w.printed ? '' : ' ';
    final joined = words.map((e) => e.$2).join(gap);
    final style = w.style(w.fontSize);
    final from = (w.fontSize, w.width, style.color!, '${style.fontFamily}$joined');
    final tints = <Color?>[];
    for (var k = 0; k < words.length; k++) {
      final v = words[k].$1;
      tints.add(k > 0 && words[k - 1].$1 == v
          ? tints.last
          : verseTint(context, v,
              colours: w.view.colours,
              playing: w.view.playing,
              highlight: w.view.highlight));
    }
    if (from == _from && listEquals(tints, _tints)) return _line;
    _from = from;
    _tints = tints;

    var size = w.fontSize;
    var spacing = 0.0;
    final natural = _textWidth(joined, style);
    if (w.printed && !w.centered && natural > w.width * 0.88) {
      size = size * w.width / natural * 0.9985;
    } else if (natural > w.width) {
      size = size * w.width / natural * 0.995;
    } else if (!w.printed && !w.centered && words.length > 1) {
      final extra = (w.width - natural) / (words.length - 1);
      if (extra <= size * 1.2) spacing = extra;
    }

    // One stretch of text per verse, not one per word.
    final marks = Palette.of(context).accent;
    final spans = <InlineSpan>[];
    var k = 0;
    while (k < words.length) {
      final (v, _, mark) = words[k];
      final run = <String>[];
      final tint = tints[k];
      while (k < words.length && words[k].$1 == v && words[k].$3 == mark) {
        run.add(words[k++].$2);
      }
      if (spans.isNotEmpty && gap.isNotEmpty) spans.add(TextSpan(text: gap));
      spans.add(TextSpan(
          text: run.join(gap),
          style: TextStyle(
              backgroundColor: tint,
              color: mark ? marks : null,
              shadows: mark ? const [] : null)));
    }

    return _line = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPressStart: _press,
      child: Center(
        child: Text.rich(
          key: _text,
          TextSpan(
              children: spans,
              style: w
                  .style(size)
                  .copyWith(
                      wordSpacing: spacing,
                      height: 1.5,
                      // The ink of the print: a hair more weight. Light
                      // letters on dark look bolder by themselves.
                      shadows: Theme.of(context).brightness == Brightness.light
                          ? [
                              Shadow(
                                  offset: const Offset(0, 0.32),
                                  color: style.color!)
                            ]
                          : null)),
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.visible,
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          textScaler: TextScaler.noScaling,
        ),
      ),
    );
  }
}

/// A verse: its level, actions and tafsir. A swipe goes on to the next verse
/// or back, the way the pages turn; [onVerse] hears where it is.
Future<void> verseSheet(BuildContext context, VerseRef v,
        {ValueChanged<VerseRef>? onVerse}) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.92,
        builder: (ctx, controller) => _VersePager(
            host: context, first: v, scroll: controller, onVerse: onVerse),
      ),
    );

class _VersePager extends StatefulWidget {
  const _VersePager(
      {required this.host,
      required this.first,
      required this.scroll,
      this.onVerse});
  final BuildContext host;
  final VerseRef first;
  final ScrollController scroll;
  final ValueChanged<VerseRef>? onVerse;

  @override
  State<_VersePager> createState() => _VersePagerState();
}

class _VersePagerState extends State<_VersePager> {
  static bool _nudged = false;
  late final _first =
      QuranSource.indexOf(widget.first.surah, widget.first.ayah);

  /// The verse at rest. As in the reader, nothing is built and no other screen
  /// is told while the panel moves, nor as it glides to its place.
  late final _at = ValueNotifier<int>(_first);
  late final _mayBuild = ValueNotifier<(int, int)>((_first, _first));
  bool _moving = false;
  Timer? _restTimer;

  // Three hundred verses to each side: far more than anyone swipes, and a
  // strip of all 6236 is too long for exact scrolling.
  late final _from = math.max(0, _first - 300);
  late final _count = math.min(QuranSource.verseTotal, _first + 301) - _from;
  late final _pages = PageController(initialPage: _first - _from);

  @override
  void initState() {
    super.initState();
    // The verses on either side once the panel has come up.
    _restTimer = Timer(const Duration(milliseconds: 380), _around);
    if (!_nudged) _nudge();
  }

  void _around() {
    if (mounted) _mayBuild.value = (_at.value - 1, _at.value + 1);
  }

  int get _here => _from + (_pages.page ?? 0).round();

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0) return false;
    if (n is ScrollStartNotification) {
      _restTimer?.cancel();
      if (_moving) _mayBuild.value = (_here - 1, _here + 1); // swipe on swipe
      _moving = PageFonts.moving.value = true;
    } else if (n is ScrollUpdateNotification) {
      final at = _from + (_pages.page ?? 0);
      final (first, last) = _mayBuild.value;
      if (at.floor() < first || at.ceil() > last) {
        _mayBuild.value = (at.floor(), at.ceil());
      }
    } else if (n is ScrollEndNotification) {
      _restTimer?.cancel();
      _restTimer = Timer(const Duration(milliseconds: 160), _rest);
    }
    return false;
  }

  /// One thing after another, each in a frame of its own.
  void _rest() {
    if (!mounted) return;
    _moving = PageFonts.moving.value = false;
    final now = _here;
    if (now != _at.value) {
      _at.value = now;
      _restTimer = Timer(const Duration(milliseconds: 40), () {
        if (!mounted) return;
        widget.onVerse?.call(_verse(now));
        _restTimer = Timer(const Duration(milliseconds: 80), _around);
      });
    } else {
      _around();
    }
  }

  /// Once each time the app is opened: the verse leans aside and returns, to
  /// show that another waits beside it.
  Future<void> _nudge() async {
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (!mounted || !_pages.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) return;
    final home = _pages.position.pixels;
    if (_pages.page != (_at.value - _from).toDouble()) return; // already moving
    _nudged = true;
    await _pages.animateTo(home + 34,
        duration: const Duration(milliseconds: 260), curve: Curves.easeOut);
    if (!mounted || !_pages.hasClients) return;
    if ((_pages.position.pixels - home).abs() > 35) return; // taken by hand
    await _pages.animateTo(home,
        duration: const Duration(milliseconds: 320), curve: Curves.easeInOut);
  }

  static VerseRef _verse(int index) {
    var i = index;
    for (var s = 1; s <= 114; s++) {
      final n = QuranSource.verseCount(s);
      if (i < n) return VerseRef(s, i + 1);
      i -= n;
    }
    return const VerseRef(114, 6);
  }

  @override
  void dispose() {
    _restTimer?.cancel();
    if (_moving) PageFonts.moving.value = false;
    _pages.dispose();
    _at.dispose();
    _mayBuild.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: PageView.builder(
          controller: _pages,
          itemCount: _count,
          // The verses on either side stand ready, so none is laid out under
          // the finger.
          allowImplicitScrolling: true,
          onPageChanged: (_) => HapticFeedback.selectionClick(),
          itemBuilder: (_, k) => _WhenAllowed(
            key: ValueKey(_from + k),
            index: _from + k,
            allowed: _mayBuild,
            builder: (_) => ValueListenableBuilder(
              valueListenable: _at,
              builder: (_, at, panel) => ListView(
                // Only the verse in view moves the sheet up and down.
                controller: _from + k == at ? widget.scroll : null,
                primary: false,
                padding:
                    const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xl),
                children: [panel!],
              ),
              // Built once: coming into view changes nothing in it.
              child: _VersePanel(host: widget.host, verse: _verse(_from + k)),
            ),
          ),
        ),
      );
}

class _VersePanel extends StatelessWidget {
  const _VersePanel({required this.host, required this.verse});
  final BuildContext host;
  final VerseRef verse;

  @override
  Widget build(BuildContext ctx) {
    final state = ctx.watch<AppState>();
    final t = state.t, v = verse, context = host;
    final p = Palette.of(ctx);
    final theme = Theme.of(ctx);
    final level = state.levelOf(v);
    final inPortion = state.inPortion(v);
    final levelText = !inPortion
        ? t.outsidePortion
        : switch (level) {
            MemoryLevel.fresh => t.legendNew,
            MemoryLevel.weak => t.legendWeak,
            MemoryLevel.steady => t.legendSteady,
            MemoryLevel.mastered => t.legendStrong,
          };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          QuranSource.verse(v.surah, v.ayah) +
              QuranSource.verseEndSymbol(v.ayah),
          textDirection: TextDirection.rtl,
          textAlign: TextAlign.start,
          style: AppTheme.quran(ctx,
              size: 22, scale: state.settings.quranFontScale),
        ),
        if (!t.isAr) ...[
          const SizedBox(height: Gap.s),
          FutureBuilder(
            future: TafsirData.read(TafsirData.saheeh, v),
            builder: (_, snap) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(snap.data?.text ?? '', style: theme.textTheme.bodyLarge),
                // Not twice, when the same book is open below.
                if (snap.data?.notes != null &&
                    state.tafsirBook != TafsirData.saheeh)
                  TafsirNotes(snap.data!.notes!, rtl: false),
              ],
            ),
          ),
        ],
        const SizedBox(height: Gap.s),
        Row(
          children: [
            DiamondDot(strengthColor(level, p)),
            const SizedBox(width: Gap.s),
            Expanded(
              child: Text('${t.verseRef(v)} · $levelText',
                  style: theme.textTheme.bodySmall),
            ),
          ],
        ),
        const SizedBox(height: Gap.l),
        // One row of small actions, so the meaning is in view at once.
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _VerseAction(
              icon: SoundIcon(playing: false, size: 20, color: p.onAction),
              label: t.reciteFromHere,
              strong: true,
              onTap: () {
                Navigator.pop(ctx);
                ReaderPlayer.instance.start(v);
              },
            ),
            _VerseAction(
              icon: Icon(Icons.repeat_rounded, size: 22, color: p.accent),
              label: t.repeatRange,
              onTap: () {
                Navigator.pop(ctx);
                _rangeSheet(context, v);
              },
            ),
            _VerseAction(
              icon: BrandGlyph(BrandIcon.practice, color: p.accent),
              label: t.revisePage,
              onTap: () {
                Navigator.pop(ctx);
                final page = QuranSource.page(v.surah, v.ayah);
                HomePage.startSession(context, only: [
                  for (final x in QuranSource.versesOnPage(page))
                    VerseRef(x[0], x[1])
                ]);
              },
            ),
            _VerseAction(
              icon: Icon(
                  state.isBookmarked(v)
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_outline_rounded,
                  size: 22,
                  color: p.accent),
              label: state.isBookmarked(v) ? t.bookmarked : t.bookmark,
              onTap: () => state.toggleBookmark(v),
            ),
            _VerseAction(
              icon: Icon(Icons.copy_rounded, size: 21, color: p.accent),
              label: t.copy,
              onTap: () {
                Clipboard.setData(ClipboardData(
                    text:
                        '${QuranSource.verse(v.surah, v.ayah)} ﴿${t.surahName(v.surah)}: ${v.ayah}﴾'));
                notify(ScaffoldMessenger.of(context), t.copied);
              },
            ),
          ],
        ),
        _LookAlikes(verse: v),
        const SizedBox(height: Gap.xl),
        TafsirSection(verse: v),
      ],
    );
  }
}

class _VerseAction extends StatelessWidget {
  const _VerseAction(
      {required this.icon,
      required this.label,
      required this.onTap,
      this.strong = false});
  final Widget icon;
  final String label;
  final VoidCallback onTap;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Expanded(
      child: Semantics(
        button: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(Gap.radiusButton),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: strong ? p.action : p.sunken,
                    borderRadius: BorderRadius.circular(Gap.radiusButton),
                  ),
                  child: icon,
                ),
                const SizedBox(height: 6),
                Text(label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: p.ink, fontWeight: FontWeight.w500, height: 1.35)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Saving the Mushaf on the phone: how far it is, pause, and remove.
class OfflineMushafRow extends StatefulWidget {
  const OfflineMushafRow({super.key, required this.color});
  final Color color;
  @override
  State<OfflineMushafRow> createState() => _OfflineRowState();
}

class _OfflineRowState extends State<OfflineMushafRow> {
  final _d = MushafDownload.instance;

  @override
  void initState() {
    super.initState();
    _d.look();
  }

  void _start() {
    _d.start();
    // For the bar in the notifications; the download does not wait for it.
    ReminderService.requestPermission();
  }

  Future<void> _remove(Strings t) async {
    final mb = (await _d.size() / 1000000).ceil();
    if (!mounted) return;
    final yes = await ask(context,
        title: t.offlineRemoveTitle,
        body: t.offlineRemoveBody(mb),
        yes: t.remove,
        no: t.cancel,
        danger: true);
    if (yes) await _d.remove();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    final theme = Theme.of(context);
    // The app's buttons are full width; in a row that breaks the layout.
    final small = FilledButton.styleFrom(
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: Gap.l));
    return ListenableBuilder(
      listenable: _d,
      builder: (context, _) {
        final saved = _d.saved ?? 0;
        final part = saved / MushafDownload.pages;
        final midway = _d.state != DownloadState.idle;
        final waits = _d.state == DownloadState.waiting ||
            _d.state == DownloadState.onMobile;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(t.offlineTitle, style: theme.textTheme.titleMedium),
            Text(
                _d.done
                    ? t.offlineDone
                    : switch (_d.state) {
                        DownloadState.idle => t.offlineHint(saved),
                        DownloadState.running => t.offlineProgress(saved),
                        DownloadState.paused => t.offlinePaused(saved),
                        DownloadState.waiting => t.offlineWaiting(saved),
                        DownloadState.onMobile => t.offlineOnMobile(saved),
                        DownloadState.full => t.offlineFull(saved),
                      },
                style: theme.textTheme.bodySmall),
            if (midway && !_d.done) ...[
              const SizedBox(height: Gap.m),
              // The two dots come together as the pages come in.
              Row(
                children: [
                  TaahadMark(closeness: part, width: 30),
                  const SizedBox(width: Gap.m),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                          value: part, minHeight: 4, color: widget.color),
                    ),
                  ),
                  const SizedBox(width: Gap.m),
                  // Never 100% before the last page.
                  Text(t.percent((part * 100).floor() / 100),
                      style: theme.textTheme.labelLarge),
                ],
              ),
            ],
            const SizedBox(height: Gap.m),
            Row(
              children: [
                if (_d.running || waits)
                  FilledButton.tonal(
                      style: small,
                      onPressed: _d.pause,
                      child: Text(t.offlinePause))
                else if (!_d.done)
                  FilledButton.tonal(
                      style: small,
                      onPressed: _start,
                      child: Text(midway ? t.offlineResume : t.download)),
                if (_d.state == DownloadState.onMobile)
                  Flexible(
                    child: TextButton(
                        onPressed: _start, child: Text(t.offlineUseMobile)),
                  ),
                const Spacer(),
                if (saved > 0)
                  TextButton(
                      onPressed: () => _remove(t), child: Text(t.remove)),
              ],
            ),
          ],
        );
      },
    );
  }
}


/// Small labelled group of choice chips, used by the recitation sheets.
Widget _choices<T>(BuildContext ctx, String label, List<T> values, T selected,
    String Function(T) name, void Function(T) onPick) {
  return Padding(
    padding: const EdgeInsets.only(top: Gap.l),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(ctx).textTheme.labelLarge),
        const SizedBox(height: Gap.s),
        Wrap(
          spacing: Gap.s,
          runSpacing: Gap.s,
          children: [
            for (final v in values)
              ChoiceChip(
                showCheckmark: false,
                selected: v == selected,
                label: Text(name(v)),
                onSelected: (_) => onPick(v),
              ),
          ],
        ),
      ],
    ),
  );
}

/// Recitation options, opened from the player: reciter, repeat each
/// verse, speed, and repeating a stretch.
void recitationOptions(BuildContext context) {
  final state = context.read<AppState>();
  final player = ReaderPlayer.instance;
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      builder: (ctx, controller) => ListenableBuilder(
        listenable: Listenable.merge([state, player]),
        builder: (ctx, _) {
          final t = state.t;
          final theme = Theme.of(ctx);
          return ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xl),
            children: [
              Text(t.recitationOptions, style: theme.textTheme.titleLarge),
              _choices<String>(ctx, t.reciterTitle,
                  [for (final r in reciters) r.folder], state.reciter,
                  (f) => t.isAr ? reciterOf(f).ar : reciterOf(f).en, (f) {
                state.setReciter(f);
                // Carry on from the same verse in the new voice.
                final c = player.current;
                if (c != null) player.start(c);
              }),
              _choices<int>(ctx, t.repeatLabel, const [1, 2, 3, 5, 7, 10, 20],
                  player.repeat, t.repeatTimes, player.setRepeat),
              _choices<double>(ctx, t.speedLabel,
                  const [0.5, 0.75, 1.0, 1.25, 1.5, 2.0], player.speed,
                  (v) => '${v}x', player.setSpeed),
              const SizedBox(height: Gap.l),
              if (player.current != null)
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _rangeSheet(context, player.current!);
                  },
                  icon: const Icon(Icons.repeat_rounded),
                  label: Text(t.repeatRange),
                ),
              if (player.current != null) ...[
                const SizedBox(height: Gap.s),
                TextButton(
                  onPressed: () {
                    player.stop();
                    Navigator.pop(ctx);
                  },
                  child: Text(t.stop),
                ),
              ],
            ],
          );
        },
      ),
    ),
  );
}

/// Repeat a stretch: choose where it starts and ends (across surahs too
/// is not needed: within the surah), how many rounds, each verse's
/// repeats, and the speed.
void _rangeSheet(BuildContext context, VerseRef from) {
  final state = context.read<AppState>();
  final t = state.t;
  final player = ReaderPlayer.instance;
  final last = QuranSource.verseCount(from.surah);
  var start = from.ayah;
  var end = (from.ayah + 4).clamp(from.ayah, last).toInt();
  var loops = 3;
  var each = player.repeat;
  var speed = player.speed;
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) {
        final theme = Theme.of(ctx);
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.7,
          maxChildSize: 0.92,
          builder: (ctx, controller) => ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xl),
            children: [
              Text(t.repeatRange, style: theme.textTheme.titleLarge),
              const SizedBox(height: Gap.xs),
              Text(t.rangeFromTo(from.surah, start, end),
                  style: theme.textTheme.titleMedium),
              if (last > 1)
                RangeSlider(
                  min: 1,
                  max: last.toDouble(),
                  divisions: last - 1,
                  values: RangeValues(start.toDouble(), end.toDouble()),
                  labels: RangeLabels(t.number(start), t.number(end)),
                  onChanged: (v) => setS(() {
                    start = v.start.round();
                    end = v.end.round();
                  }),
                ),
              Wrap(
                spacing: Gap.s,
                children: [
                  for (final (label, s0, e0) in [
                    (t.rangeThisVerse, from.ayah, from.ayah),
                    (t.rangeFive, from.ayah, (from.ayah + 4).clamp(1, last).toInt()),
                    (t.rangeTen, from.ayah, (from.ayah + 9).clamp(1, last).toInt()),
                    (t.rangeSurah, 1, last),
                  ])
                    ActionChip(
                      label: Text(label),
                      onPressed: () => setS(() {
                        start = s0;
                        end = e0;
                      }),
                    ),
                ],
              ),
              _choices<int>(ctx, t.rangeRounds, const [1, 2, 3, 5, 7, 10, 20, 0],
                  loops, (n) => n == 0 ? t.untilStopped : t.repeatTimes(n),
                  (n) => setS(() => loops = n)),
              _choices<int>(ctx, t.repeatLabel, const [1, 2, 3, 5, 10], each,
                  t.repeatTimes, (n) => setS(() => each = n)),
              _choices<double>(ctx, t.speedLabel,
                  const [0.5, 0.75, 1.0, 1.25, 1.5], speed, (v) => '${v}x',
                  (v) => setS(() => speed = v)),
              const SizedBox(height: Gap.xl),
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  player.setRepeat(each);
                  player.setSpeed(speed);
                  player.playRange(VerseRef(from.surah, start),
                      VerseRef(from.surah, end), loops);
                },
                icon: const SoundIcon(playing: false, size: 18),
                label: Text(t.recite),
              ),
            ],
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

