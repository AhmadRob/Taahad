
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/mushaf_data.dart';
import '../data/qpc_data.dart';
import '../data/reciters.dart';
import '../data/quran_source.dart';
import '../data/tafsir_data.dart';
import '../models/verse_ref.dart';
import '../services/page_fonts.dart';
import '../services/reader_player.dart';
import '../services/similar_verses.dart';
import '../state/app_state.dart';
import '../widgets/ask.dart';
import '../widgets/brand.dart';
import '../widgets/tafsir_section.dart';
import '../widgets/aura.dart';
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
    _pics.onStale = _prepare;
    PageFonts.ensure(_page).then((_) => _rest());
    WidgetsBinding.instance.addObserver(this);
    _dwell.start();
    _offerOffline();
    if (!_hintShown) {
      _hintShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        notify(ScaffoldMessenger.of(context),
            context.read<AppState>().t.readerHowTo,
            seconds: 6);
      });
    }
    _clearHighlightLater();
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
      await PageFonts.downloadAll((_) {});
      notify(messenger, t.offlineDone);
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
  // Nothing but sliding happens while a page moves: this page and the ones
  // on either side are ready as finished pictures. Saving, fonts and new
  // pictures wait until the page has come to rest.
  final _read = <(int, int)>[];
  final _pics = _Pictures();

  /// The page slider, opened by a tap on the page number.
  final _slider = ValueNotifier<bool>(false);
  final _drawing = ValueNotifier<int?>(null);
  final _drawingKey = GlobalKey();
  Completer<void>? _drawn;
  int _round = 0;
  bool _moving = false;
  int _direction = 1;
  Timer? _restTimer;

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0) return false;
    if (n is ScrollStartNotification) {
      _moving = true;
      if (n.dragDetails != null) _slider.value = false; // turned by hand
      _restTimer?.cancel();
      _outsideBuild(() {
        _stopDrawing();
        _pics.move();
      });
    } else if (n is ScrollEndNotification) {
      _moving = false;
      _restTimer?.cancel();
      _restTimer = Timer(const Duration(milliseconds: 140), _rest);
    }
    return false;
  }

  /// Turning the phone can start a scroll in the middle of a layout.
  void _outsideBuild(VoidCallback f) {
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) f();
      });
    } else {
      f();
    }
  }

  void _stopDrawing() {
    _round++;
    _drawing.value = null;
    if (!(_drawn?.isCompleted ?? true)) _drawn!.complete();
  }

  bool _still() => mounted && !_moving;

  Future<void> _rest() async {
    if (!_still()) return;
    _pics.rest(_page);
    _state.setLastPage(_page);
    _saveRead();
    await PageFonts.prefetch(_page, _still, near: true);
    if (!_still()) return;
    await _prepare();
    if (!_still()) return;
    await PageFonts.prefetch(_page, _still);
  }

  /// Makes the pictures of this page and its neighbours, one at a time and
  /// a few lines a frame: the side being read towards first.
  Future<void> _prepare() async {
    if (!_still()) return;
    _stopDrawing();
    final round = _round;
    if (_state.readerScale != 1.0 ||
        MediaQuery.orientationOf(context) != Orientation.portrait) {
      return _pics.clear();
    }
    _pics.begin(_Pictures.stampOf(context), _page);
    final d = _direction;
    for (final p in [_page, _page + d, _page - d, _page + 2 * d]) {
      if (p < 1 || p > MushafPage.pageCount || _pics.has(p)) continue;
      if (!QpcData.isLoaded || !await PageFonts.ensure(p)) continue;
      if (!_still() || round != _round) return;
      final done = _drawn = Completer<void>();
      _drawing.value = p;
      await done.future;
      if (!_still() || round != _round) return;
    }
    _drawing.value = null;
  }

  /// The hidden page is complete and painted: keep its picture.
  void _keep(int page) {
    if (!mounted || _drawing.value != page) return;
    final box = _drawingKey.currentContext?.findRenderObject();
    if (box is RenderRepaintBoundary && box.hasSize && !box.size.isEmpty) {
      try {
        _pics.add(
            page,
            box.toImageSync(
                pixelRatio: MediaQuery.devicePixelRatioOf(context)));
      } catch (e) {
        debugPrint('Page picture $page: $e'); // the live page is drawn
      }
    }
    if (!(_drawn?.isCompleted ?? true)) _drawn!.complete();
  }

  @override
  void didHaveMemoryPressure() {
    _stopDrawing();
    _pics.clear();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    // Pictures live on the graphics chip, which forgets in the background.
    if (s == AppLifecycleState.paused) {
      _stopDrawing();
      _pics.clear();
    }
    if (s == AppLifecycleState.resumed) {
      if (!_pics.has(_page)) _prepare();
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
    _logPage(_page);
    final state = _state, read = [..._read], page = _page;
    // After this frame: other screens may not be told in the middle of one.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      state.setLastPage(page);
      for (final (p, secs) in read) {
        state.addReading(p, secs);
      }
    });
    if (!(_drawn?.isCompleted ?? true)) _drawn!.complete();
    _drawing.dispose();
    _slider.dispose();
    _pics.dispose();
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

  void _jump(int page, [VerseRef? mark]) {
    if (_controller.hasClients) _controller.jumpToPage(page - 1);
    if (mark != null) {
      _mark.value = mark;
      _clearHighlightLater();
    }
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
    final upright = MediaQuery.orientationOf(context) == Orientation.portrait;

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
                // A page being made ready, hidden behind this one for the
                // few frames it takes, then kept as a picture.
                if (upright && scale == 1.0)
                  ValueListenableBuilder<int?>(
                    valueListenable: _drawing,
                    builder: (context, n, _) => n == null
                        ? const SizedBox()
                        : ExcludeSemantics(
                            child: IgnorePointer(
                              // Clipped to nothing: it is recorded for its
                              // picture, but never drawn on the screen.
                              child: ClipRect(
                                clipper: const _Nothing(),
                                child: RepaintBoundary(
                                  key: _drawingKey,
                                  child: Padding(
                                    padding: _pageInset,
                                    child: _ExactPage(
                                        key: ValueKey('draw-$n'),
                                        page: n,
                                        onReady: () => _keep(n),
                                        view: MushafPageView(
                                            page: n,
                                            colours: state.mushafColours,
                                            bitByBit: true)),
                                  ),
                                ),
                              ),
                            ),
                          ),
                  ),
                PageView.builder(
                  controller: _controller,
                  // Keeps the pages on either side built and ready, so a
                  // swipe never waits for a page to be laid out.
                  allowImplicitScrolling: true,
                  physics: pinching
                      ? const NeverScrollableScrollPhysics()
                      : const _TurnPhysics(),
                  itemCount: MushafPage.pageCount,
                  onPageChanged: (i) {
                    _logPage(_page);
                    _direction = i + 1 >= _page ? 1 : -1;
                    _page = i + 1;
                  },
                  itemBuilder: (context, i) => ColoredBox(
                    color: p.surface,
                    child: ListenableBuilder(
                      listenable:
                          Listenable.merge([state.lens, _player, _mark]),
                      builder: (context, _) => MushafPageView(
                        page: i + 1,
                        // Not on screen yet: build it a few lines a frame.
                        bitByBit: _moving && i + 1 != _page,
                        colours: state.mushafColours,
                        pictures: upright && scale == 1.0 ? _pics : null,
                        playing: _player.active ? _player.current : null,
                        highlight: _mark.value,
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
                          verseSheet(context, v);
                        },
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

class _Nothing extends CustomClipper<Rect> {
  const _Nothing();
  @override
  Rect getClip(Size size) => Rect.zero;
  @override
  bool shouldReclip(_Nothing old) => false;
}

/// Where the text sits in a page: the sides, the header and the footer.
const _pageInset = EdgeInsets.fromLTRB(12, 36, 12, 30);

/// The page follows the finger as usual, then closes a little quicker.
class _TurnPhysics extends PageScrollPhysics {
  const _TurnPhysics({super.parent});

  @override
  _TurnPhysics applyTo(ScrollPhysics? ancestor) =>
      _TurnPhysics(parent: buildParent(ancestor));

  @override
  SpringDescription get spring => SpringDescription.withDampingRatio(
      mass: 0.5, stiffness: 240, ratio: 1.05);
}

/// Finished pictures of the page being read and the ones around it. Sliding
/// a picture costs next to nothing; drawing two pages of calligraphy on
/// every frame does not.
class _Pictures extends ChangeNotifier {
  static const _reach = 3;
  final _images = <int, ui.Image>{};

  /// What the pictures were made with: size, colours and memory levels.
  Object? _stamp;
  bool moving = false;
  int? settled;
  VoidCallback? onStale;
  bool _asked = false;

  static Object stampOf(BuildContext context) {
    final p = Palette.of(context);
    final state = context.read<AppState>();
    final m = MediaQuery.of(context);
    return (
      m.size,
      m.padding,
      m.devicePixelRatio,
      p.quran,
      p.accent,
      p.bad,
      state.mushafColours ? state.levelStamp : null,
    );
  }

  bool has(int page) => _images.containsKey(page);

  ui.Image? of(int page, Object stamp) =>
      stamp == _stamp ? _images[page] : null;

  /// The page at rest no longer looks like its picture: make new ones.
  void check(Object stamp) {
    if (_stamp == null || stamp == _stamp || _asked) return;
    _asked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _asked = false;
      onStale?.call();
    });
  }

  void move() {
    if (moving) return;
    moving = true;
    notifyListeners();
  }

  void rest(int page) {
    moving = false;
    settled = page;
    notifyListeners();
  }

  void begin(Object stamp, int page) {
    if (stamp != _stamp) {
      _drop((_) => true);
      _stamp = stamp;
    } else {
      _drop((p) => (p - page).abs() > _reach);
    }
    notifyListeners();
  }

  void add(int page, ui.Image image) {
    _images.remove(page)?.dispose();
    _images[page] = image;
    notifyListeners();
  }

  void clear() {
    _drop((_) => true);
    _stamp = null;
    notifyListeners();
  }

  void _drop(bool Function(int page) which) {
    for (final p in _images.keys.where(which).toList()) {
      final image = _images.remove(p)!;
      // Still on screen until the next frame.
      WidgetsBinding.instance.addPostFrameCallback((_) => image.dispose());
    }
  }

  @override
  void dispose() {
    onStale = null;
    _drop((_) => true);
    super.dispose();
  }
}

/// A page in the reader: a picture while it moves, the living text (long
/// press, memory colours, recitation) once it rests.
class _TurningPage extends StatefulWidget {
  const _TurningPage(
      {super.key, required this.page, required this.view, required this.pics});
  final int page;
  final MushafPageView view;
  final _Pictures pics;

  @override
  State<_TurningPage> createState() => _TurningPageState();
}

class _TurningPageState extends State<_TurningPage> {
  bool _ready = false;

  bool _onPage(VerseRef? v) =>
      v != null && QuranSource.page(v.surah, v.ayah) == widget.page;

  @override
  Widget build(BuildContext context) {
    final w = widget;
    return ListenableBuilder(
      listenable: w.pics,
      builder: (context, _) {
        final stamp = _Pictures.stampOf(context);
        final settled = !w.pics.moving && w.pics.settled == w.page;
        if (settled) w.pics.check(stamp);
        // A verse lit up on this page is not in its picture.
        final lit = _onPage(w.view.playing) || _onPage(w.view.highlight);
        final picture = lit ? null : w.pics.of(w.page, stamp);
        final build =
            picture == null || settled || (w.pics.moving && _ready);
        if (!build) _ready = false;
        final live = picture == null || (settled && _ready);
        return Stack(
          clipBehavior: Clip.none,
          fit: StackFit.expand,
          children: [
            if (!live)
              Positioned(
                left: -_pageInset.left,
                right: -_pageInset.right,
                top: -_pageInset.top,
                bottom: -_pageInset.bottom,
                child: IgnorePointer(
                  child: RawImage(
                      image: picture,
                      fit: BoxFit.fill,
                      filterQuality: FilterQuality.low),
                ),
              ),
            if (build)
              Offstage(
                key: const ValueKey('live'),
                offstage: !live,
                child: _ExactPage(
                  page: w.page,
                  view: w.view,
                  bitByBit: picture != null || w.view.bitByBit,
                  onReady: () {
                    if (!mounted || _ready) return;
                    setState(() => _ready = true);
                  },
                ),
              ),
          ],
        );
      },
    );
  }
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
          radius: 20,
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
          child: Container(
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
                    child: SoundIcon(
                        playing: player.playing,
                        color: p.onAccent,
                        size: 18)),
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
                thumbShape: _DiamondThumb(dark ? p.deep : p.surface),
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

/// The brand's diamond as the handle.
class _DiamondThumb extends SliderComponentShape {
  const _DiamondThumb(this.around);
  final Color around;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      const Size.square(26);

  @override
  void paint(PaintingContext context, Offset center,
      {required Animation<double> activationAnimation,
      required Animation<double> enableAnimation,
      required bool isDiscrete,
      required TextPainter labelPainter,
      required RenderBox parentBox,
      required SliderThemeData sliderTheme,
      required TextDirection textDirection,
      required double value,
      required double textScaleFactor,
      required Size sizeWithOverflow}) {
    final side = 16 + 3 * activationAnimation.value;
    RRect box(double s) => RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: s, height: s),
        Radius.circular(s * 0.2));
    context.canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..rotate(math.pi / 4)
      ..drawRRect(box(side + 6), Paint()..color = around)
      ..drawRRect(box(side), Paint()..color = sliderTheme.thumbColor!)
      ..restore();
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
    this.pictures,
  });

  final int page;

  /// Ready pictures of the pages, for the swipe.
  final _Pictures? pictures;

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
    PageFonts.ensure(widget.page).then((_) => _fontReady());
    PageFonts.ready.addListener(_fontReady);
  }

  @override
  void dispose() {
    PageFonts.ready.removeListener(_fontReady);
    super.dispose();
  }

  // Redraw as soon as this page's font is in (one frame later, so the
  // engine has it registered and no line is laid out without it).
  late bool _wasLoaded = PageFonts.isLoaded(widget.page);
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
      final pics = w.pictures;
      if (fontIn && pics != null) {
        return _TurningPage(
            key: ValueKey('turn-${w.page}'),
            page: w.page,
            view: w,
            pics: pics);
      }
      if (fontIn) {
        return _ExactPage(
            key: ValueKey('exact-${w.page}'), page: w.page, view: w);
      }
      return _ApproxPage(page: w.page, view: w);
    }

    final label = theme.textTheme.labelMedium?.copyWith(color: p.muted);
    final header = SizedBox(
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
    );
    final footer = SizedBox(
      height: 30,
      child: Center(
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: w.onNumber,
          child: Container(
            height: 30,
            constraints: const BoxConstraints(minWidth: 56),
            alignment: Alignment.center,
            child: _PageNumber(page: w.page, color: p.accent),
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
                  SizedBox(height: width * 1.62, child: body()),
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

/// The exact printed page, with the page's own font. Out of sight it is
/// measured and built a few lines per frame, so no single frame of a swipe
/// has to carry a whole page.
class _ExactPage extends StatefulWidget {
  const _ExactPage(
      {super.key,
      required this.page,
      required this.view,
      this.bitByBit,
      this.onReady});

  /// Whether to spread the work (null: as the view says).
  final bool? bitByBit;

  /// All lines are built and have been painted or laid out once.
  final VoidCallback? onReady;
  final int page;
  final MushafPageView view;

  @override
  State<_ExactPage> createState() => _ExactPageState();
}

class _ExactPageState extends State<_ExactPage> {
  static const _perFrame = 3;
  late final _lines = QpcData.page(widget.page);
  late final _family = PageFonts.family(widget.page);
  late int _measured = 
      (widget.bitByBit ?? widget.view.bitByBit) ? 0 : _lines.length;
  late int _shown = _measured;

  @override
  void initState() {
    super.initState();
    _shown < _lines.length ? _more() : _tell();
  }

  void _tell() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onReady?.call();
      });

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
        _shown < _lines.length ? _more() : _tell();
      });

  static String _joined(QpcLine l) =>
      l.words.map((e) => e.glyphs + e.mark).join();

  TextStyle _style(double s) => TextStyle(
      fontFamily: _family,
      fontSize: s,
      height: 1.0,
      color: Palette.of(context).quran);

  @override
  Widget build(BuildContext context) {
    if (_shown == 0) return const SizedBox.expand();
    final lines = _lines;
    final opening = widget.page <= 2;
    final style = _style;

    return LayoutBuilder(builder: (context, c) {
      final width = c.maxWidth;
      final lineH = c.maxHeight / 15;

      // Every full line is set to the page's width, as printed: their own
      // widths differ by a hair, so each has almost the same size.
      final target = opening ? width * 0.78 : width;
      var widest = 0.0;
      for (final l in lines) {
        if (l.isText) widest = math.max(widest, _textWidth(_joined(l), style(100)));
      }
      var size = widest == 0 ? 20.0 : 100 * target / widest;
      if (size > lineH / 1.12) size = lineH / 1.12;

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

      return Column(
        mainAxisAlignment:
            opening ? MainAxisAlignment.center : MainAxisAlignment.spaceBetween,
        children: [
          for (final (i, l) in lines.indexed)
            i < _shown ? line(l) : SizedBox(height: lineH)
        ],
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

      return Column(
        mainAxisAlignment:
            opening ? MainAxisAlignment.center : MainAxisAlignment.start,
        children: [for (final l in lines) line(l)],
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
              if (!t.isAr) ...[
                const SizedBox(height: Gap.s),
                FutureBuilder(
                  future: TafsirData.read(TafsirData.saheeh, v),
                  builder: (_, snap) => Text(snap.data?.text ?? '',
                      style: theme.textTheme.bodyLarge),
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
        },
      ),
    ),
  );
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

class OfflineMushafRow extends StatefulWidget {
  const OfflineMushafRow({required this.color});
  final Color color;
  @override
  State<OfflineMushafRow> createState() => _OfflineRowState();
}

class _OfflineRowState extends State<OfflineMushafRow> {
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
                  // The app's buttons are full width; in a row that breaks
                  // the layout (it showed as an empty card).
                  style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: Gap.l)),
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

