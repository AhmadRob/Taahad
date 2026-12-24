import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// A Taahad file opened from another app (WhatsApp, Files, mail): Android
/// hands its text to the app, which asks for it here.
class Incoming {
  Incoming._();
  static const _channel = MethodChannel('taahad/files');

  static bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Calls [onFile] for a file that opened the app and for later ones.
  static Future<void> listen(
      void Function(Map<String, dynamic>? file) onFile) async {
    if (!_supported) return;
    Future<void> take() async {
      try {
        final text = await _channel.invokeMethod<String>('take');
        if (text != null) onFile(parse(text));
      } catch (e) {
        debugPrint('Incoming file: $e');
      }
    }

    _channel.setMethodCallHandler((c) async {
      if (c.method == 'arrived') await take();
    });
    await take();
  }

  static void stop() {
    if (_supported) _channel.setMethodCallHandler(null);
  }

  /// The file's data, or null when it is not one of ours.
  static Map<String, dynamic>? parse(String text) {
    try {
      final j = jsonDecode(text);
      return j is Map<String, dynamic> && j['app'] == 'taahad' ? j : null;
    } catch (_) {
      return null;
    }
  }
}
