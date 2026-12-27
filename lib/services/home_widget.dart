import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Android home-screen widget. The widget reads two saved lines
/// (shared_preferences keeps them as "flutter.widget_title" and
/// "flutter.widget_line"); the channel only asks Android to redraw it.
class HomeWidget {
  HomeWidget._();

  static const _channel = MethodChannel('taahad/widget');

  /// Whether this phone has Taahad's widgets.
  static bool get supported => _supported;

  /// The widgets, in the order they are shown in the app.
  static const names = ['today', 'ramadan', 'chain', 'hifz'];

  static Future<T?> _ask<T>(String what, [String? name]) async {
    try {
      return await _channel.invokeMethod<T>(what, name);
    } catch (e) {
      debugPrint('Widgets: $e');
      return null;
    }
  }

  /// Whether the phone's home screen takes a widget from an app.
  static Future<bool> canPin() async => await _ask<bool>('canPin') ?? false;

  /// The ones already on the home screen.
  static Future<Set<String>> placed() async =>
      {...?(await _ask<List<Object?>>('placed'))?.cast<String>()};

  /// The widget as it looks now.
  static Future<Uint8List?> picture(String name) =>
      _ask<Uint8List>('picture', name);

  /// Opens Android's own window, where the widget can be held and dragged to
  /// its place. False when the phone refuses.
  static Future<bool> pin(String name) async =>
      await _ask<bool>('pin', name) ?? false;

  static bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Saves what the widgets show, then asks Android to redraw them.
  /// widget_strip: one letter per page bar (m mastered, s steady, w weak,
  /// f new); widget_weak: one surah per line, "name|count".
  static Future<void> update(
      SharedPreferences prefs, Map<String, String> values) async {
    if (!_supported) return;
    try {
      for (final e in values.entries) {
        await prefs.setString(e.key, e.value);
      }
      await _channel.invokeMethod('update');
    } catch (e) {
      debugPrint('Widget update failed: $e');
    }
  }
}
