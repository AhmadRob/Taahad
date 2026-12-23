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

  @override
  State<ShellPage> createState() => _ShellPageState();
}

class _ShellPageState extends State<ShellPage> {
  late int _index = widget.initialIndex;

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    return ShellScope(
      go: (i) => setState(() => _index = i),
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
          onTap: (i) => setState(() => _index = i),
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
