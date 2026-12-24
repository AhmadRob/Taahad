import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/theme.dart';
import 'pages/onboarding_page.dart';
import 'pages/shell_page.dart';
import 'state/app_state.dart';

/// Starts the app again with freshly loaded data (after a restore).
Future<void> restartApp() async {
  final state = await AppState.load();
  state.refreshToday();
  runApp(ChangeNotifierProvider.value(value: state, child: const TaahadApp()));
}

class TaahadApp extends StatelessWidget {
  const TaahadApp({super.key, this.demoHome});

  /// Screen opened directly in web demo mode.
  final Widget? demoHome;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final style = state.settings.style;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: state.t.appName,
      theme: AppTheme.build(style, Brightness.light),
      darkTheme: AppTheme.build(style, Brightness.dark),
      themeMode: state.settings.themeMode,
      locale: Locale(state.settings.lang),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: demoHome ??
          (state.onboarded ? const ShellPage() : const OnboardingPage()),
    );
  }
}
