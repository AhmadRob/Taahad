import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';

import '../services/page_fonts.dart';
import '../data/qpc_data.dart';
import '../data/mushaf_data.dart';
import '../data/quran_source.dart';
import '../services/incoming.dart';
import '../state/app_state.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import 'home_page.dart';
import 'map_page.dart';
import 'mushaf_home_page.dart';
import 'mushaf_page.dart';
import 'practice_page.dart';
import 'settings_page.dart' show openTaahadData;
import '../widgets/aura.dart';
import '../widgets/when_seen.dart';

/// Lets a tab switch to another tab (e.g. Today → My hifz).
class ShellScope extends InheritedWidget {
  const ShellScope({super.key, required this.go, required super.child});
  final ValueChanged<int> go;

  static void goTo(BuildContext context, int index) =>
      context.dependOnInheritedWidgetOfExactType<ShellScope>()?.go(index);

  @override
  bool updateShouldNotify(ShellScope old) => false;
}

/// Four tabs: Today (the daily revision, the app's main job), the Mushaf
/// (reading), Practice (optional drills), My hifz (map and progress).
/// Settings is an icon at the top of every tab.
class ShellPage extends StatefulWidget {
  const ShellPage({super.key, this.initialIndex = 0});
  final int initialIndex;

  static const today = 0, mushaf = 1, practice = 2, hifz = 3;

  /// The open tab. Screens on top of the tabs (e.g. results) can set it.
  static final tab = ValueNotifier<int>(0);

  @override
  State<ShellPage> createState() => _ShellPageState();
}

class _ShellPageState extends State<ShellPage> {
  int get _index => ShellPage.tab.value;
  Timer? _ahead;

  @override
  void initState() {
    super.initState();
    ShellPage.tab.value = widget.initialIndex;
    ShellPage.tab.addListener(_onTab);
    WidgetsBinding.instance.addPostFrameCallback((_) => Incoming.listen((f) {
          if (mounted) openTaahadData(context, f);
        }));
    // The page to open next, and those beside it, ready before it is opened.
    _ahead = Timer(const Duration(seconds: 2), () async {
      await Future.wait([QpcData.load(), MushafData.load()]);
      QuranSource.occurrences(''); // the list that the first exercise needs
      if (!mounted) return;
      await PageFonts.prefetch(context.read<AppState>().readerPage,
          () => mounted && !PageFonts.moving.value,
          near: true);
      if (mounted) {
        await MushafPage.warm(context.read<AppState>().readerPage);
      }
    });
  }

  void _onTab() => setState(() {});

  @override
  void dispose() {
    ShellPage.tab.removeListener(_onTab);
    Incoming.stop();
    _ahead?.cancel();
    super.dispose();
  }

  void _go(int i) {
    ShellPage.tab.value = i;
    if (!_navShown) setState(() => _navShown = true);
  }

  bool _navShown = true;

  bool _onScroll(UserScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    final show = n.direction == ScrollDirection.forward ||
        (n.direction == ScrollDirection.idle && n.metrics.pixels <= 0);
    final hide = n.direction == ScrollDirection.reverse;
    if (hide && _navShown) setState(() => _navShown = false);
    if (show && !_navShown) setState(() => _navShown = true);
    return false;
  }

  @override
  Widget build(BuildContext context) => WhenSeen(
        seen: ModalRoute.isCurrentOf(context) ?? true,
        child: Builder(builder: _shell),
      );

  Widget _shell(BuildContext context) {
    final t = context.watch<AppState>().t;
    return ShellScope(
      go: _go,
      child: Aura(
        child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        body: SafeArea(
          bottom: false,
          child: NotificationListener<UserScrollNotification>(
            onNotification: _onScroll,
            child: IndexedStack(
            index: _index,
            children: [
              for (final (i, tab) in const [
                HomePage(),
                MushafHomePage(),
                PracticePage(),
                HifzPage(),
              ].indexed)
                WhenSeen(seen: i == _index, child: tab),
            ],
          ),
          ),
        ),
        bottomNavigationBar: AnimatedSlide(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          offset: _navShown ? Offset.zero : const Offset(0, 1.6),
          child: FloatingNavBar(
          index: _index,
          onTap: _go,
          items: [
            NavItem(BrandIcon.today, t.navToday),
            NavItem(BrandIcon.mushaf, t.navMushaf),
            NavItem(BrandIcon.practice, t.navPractice),
            NavItem(BrandIcon.hifz, t.navHifz),
          ],
        ),
        ),
      ),
      ),
    );
  }
}
