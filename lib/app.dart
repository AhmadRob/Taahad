import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/strings.dart';
import 'core/theme.dart';
import 'pages/onboarding_page.dart';
import 'pages/opening_page.dart';
import 'pages/shell_page.dart';
import 'services/download_notice.dart';
import 'state/app_state.dart';

/// Starts the app again with freshly loaded data (after a restore).
Future<void> restartApp() async {
  final state = await AppState.load();
  state.refreshToday();
  DownloadNotice.init(state);
  runApp(ChangeNotifierProvider.value(value: state, child: const TaahadApp()));
}

class TaahadApp extends StatelessWidget {
  const TaahadApp({super.key, this.demoHome});

  /// Screen opened directly in web demo mode.
  final Widget? demoHome;

  @override
  Widget build(BuildContext context) {
    // Only what the app's frame itself needs: an answer or a page read must
    // not rebuild it.
    final (style, lang, themeMode, onboarded) = context.select(
        (AppState s) => (
              s.settings.style,
              s.settings.lang,
              s.settings.themeMode,
              s.onboarded
            ));
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: Strings(lang).appName,
      theme: AppTheme.build(style, Brightness.light),
      darkTheme: AppTheme.build(style, Brightness.dark),
      themeMode: themeMode,
      locale: Locale(lang),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: demoHome ??
          Opening(
              child: onboarded
                  ? const ShellPage()
                  : const OnboardingPage()),
      // Status-bar icons follow the theme; green covers set their own.
      builder: (context, child) {
        final dark = Theme.of(context).brightness == Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
              .copyWith(
                  statusBarColor: Colors.transparent,
                  systemNavigationBarColor: Palette.of(context).bg),
          child: child!,
        );
      },
    );
  }
}
