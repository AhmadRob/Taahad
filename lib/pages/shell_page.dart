import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../widgets/common.dart';
import 'home_page.dart';
import 'map_page.dart';
import 'practice_page.dart';

/// Lets a tab switch to another tab (e.g. Today → My hifz).
class ShellScope extends InheritedWidget {
  const ShellScope({super.key, required this.go, required super.child});
  final ValueChanged<int> go;

  static void goTo(BuildContext context, int index) =>
      context.dependOnInheritedWidgetOfExactType<ShellScope>()?.go(index);

  @override
  bool updateShouldNotify(ShellScope old) => false;
}

/// Three tabs: Today (the daily revision), Practice (optional drills),
/// My hifz (map and progress). Settings opens from Today's header.
class ShellPage extends StatefulWidget {
  const ShellPage({super.key, this.initialIndex = 0});
  final int initialIndex;

  static const today = 0, practice = 1, hifz = 2;

  /// The open tab. Screens on top of the tabs (e.g. results) can set it.
  static final tab = ValueNotifier<int>(0);

  @override
  State<ShellPage> createState() => _ShellPageState();
}

class _ShellPageState extends State<ShellPage> {
  int get _index => ShellPage.tab.value;

  @override
  void initState() {
    super.initState();
    ShellPage.tab.value = widget.initialIndex;
    ShellPage.tab.addListener(_onTab);
  }

  void _onTab() => setState(() {});

  @override
  void dispose() {
    ShellPage.tab.removeListener(_onTab);
    super.dispose();
  }

  void _go(int i) => ShellPage.tab.value = i;

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    return ShellScope(
      go: _go,
      child: Scaffold(
        extendBody: true,
        body: SafeArea(
          bottom: false,
          child: IndexedStack(
            index: _index,
            children: const [HomePage(), PracticePage(), HifzPage()],
          ),
        ),
        bottomNavigationBar: FloatingNavBar(
          index: _index,
          onTap: _go,
          items: [
            NavItem(Icons.wb_sunny_outlined, Icons.wb_sunny_rounded, t.navToday),
            NavItem(Icons.track_changes_outlined, Icons.track_changes_rounded,
                t.navPractice),
            NavItem(Icons.menu_book_outlined, Icons.menu_book_rounded, t.navHifz),
          ],
        ),
      ),
    );
  }
}
