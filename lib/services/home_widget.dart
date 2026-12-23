import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Android home-screen widget. The widget reads two saved lines
/// (shared_preferences keeps them as "flutter.widget_title" and
/// "flutter.widget_line"); the channel only asks Android to redraw it.
class HomeWidget {
  HomeWidget._();

  static const _channel = MethodChannel('taahad/widget');

  static bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<void> update(
      SharedPreferences prefs, String title, String line) async {
    if (!_supported) return;
    try {
      await prefs.setString('widget_title', title);
      await prefs.setString('widget_line', line);
      await _channel.invokeMethod('update');
    } catch (e) {
      debugPrint('Widget update failed: $e');
    }
  }
}
