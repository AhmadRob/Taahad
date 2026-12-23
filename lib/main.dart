import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/theme.dart';
import 'data/quran_source.dart';
import 'demo.dart';
import 'pages/onboarding_page.dart';
import 'pages/shell_page.dart';
import 'services/reminder_service.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(statusBarColor: Colors.transparent));
  await QuranSource.init();
  final state = await AppState.load();
  await ReminderService.init();
  final demoHome = await Demo.setup(state);
  if (demoHome == null) state.refreshToday();
  runApp(ChangeNotifierProvider.value(
      value: state, child: TaahadApp(demoHome: demoHome)));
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
