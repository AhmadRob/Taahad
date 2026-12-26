import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'data/quran_source.dart';
import 'demo.dart';
import 'services/download_notice.dart';
import 'services/now_playing.dart';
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
  if (demoHome != null) return;
  DownloadNotice.init(state);
  await NowPlaying.init(state);
}

