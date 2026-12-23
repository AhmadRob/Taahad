import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../widgets/common.dart';
import 'home_page.dart';
import 'map_page.dart';
import 'progress_page.dart';
import 'settings_page.dart';

class ShellPage extends StatefulWidget {
  const ShellPage({super.key, this.initialIndex = 0});
  final int initialIndex;

  @override
  State<ShellPage> createState() => _ShellPageState();
}

class _ShellPageState extends State<ShellPage> {
  late int _index = widget.initialIndex;

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    return Scaffold(
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: _index,
          children: const [HomePage(), MapPage(), ProgressPage(), SettingsPage()],
        ),
      ),
      bottomNavigationBar: FloatingNavBar(
        index: _index,
        onTap: (i) => setState(() => _index = i),
        items: [
          NavItem(Icons.home_outlined, Icons.home_rounded, t.navHome),
          NavItem(Icons.grid_view_outlined, Icons.grid_view_rounded, t.navMap),
          NavItem(Icons.insights_outlined, Icons.insights_rounded, t.navProgress),
          NavItem(Icons.tune_outlined, Icons.tune_rounded, t.navSettings),
        ],
      ),
    );
  }
}
