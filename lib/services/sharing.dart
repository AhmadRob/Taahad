import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Files Taahad shares: a full backup, or a student's progress for a teacher.
class Sharing {
  Sharing._();

  /// Set by the robot test, which can't use the phone's share sheet.
  static void Function(String name, String text)? intercept;

  static Future<void> shareBytes(Uint8List bytes, String name, String mime,
      {String? text}) async {
    if (intercept != null && mime == 'application/json') {
      return intercept!(name, utf8.decode(bytes));
    }
    await Share.shareXFiles([XFile.fromData(bytes, name: name, mimeType: mime)],
        text: text, fileNameOverrides: [name]);
  }

  static Future<void> shareJson(Map<String, dynamic> data, String name,
      {String? text}) =>
      shareBytes(Uint8List.fromList(utf8.encode(jsonEncode(data))), name,
          'application/json',
          text: text);

  /// Every saved value, so the app can be restored exactly.
  static Future<Map<String, dynamic>> backup() async {
    final prefs = await SharedPreferences.getInstance();
    final data = <String, dynamic>{};
    for (final k in prefs.getKeys()) {
      if (k == 'mushaf_download_on') continue; // about this phone only
      final v = prefs.get(k);
      data[k] = switch (v) {
        bool b => {'t': 'b', 'v': b},
        int i => {'t': 'i', 'v': i},
        double d => {'t': 'd', 'v': d},
        String s => {'t': 's', 'v': s},
        List l => {'t': 'l', 'v': l.cast<String>()},
        _ => null,
      };
    }
    data.removeWhere((_, v) => v == null);
    return {
      'app': 'taahad',
      'kind': 'backup',
      'version': 1,
      'saved': DateTime.now().toIso8601String(),
      'data': data,
    };
  }

  static Future<bool> restore(Map<String, dynamic> file) async {
    if (file['app'] != 'taahad' || file['kind'] != 'backup') return false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    final data = file['data'] as Map<String, dynamic>;
    for (final e in data.entries) {
      final m = e.value as Map<String, dynamic>;
      switch (m['t']) {
        case 'b':
          await prefs.setBool(e.key, m['v'] as bool);
        case 'i':
          await prefs.setInt(e.key, m['v'] as int);
        case 'd':
          await prefs.setDouble(e.key, (m['v'] as num).toDouble());
        case 's':
          await prefs.setString(e.key, m['v'] as String);
        case 'l':
          await prefs.setStringList(e.key, (m['v'] as List).cast<String>());
      }
    }
    return true;
  }

  /// Picks a Taahad file. Null if cancelled or not readable.
  /// The file the user picks: whether one was chosen, and what it holds
  /// (null when it is not a Taahad file).
  static Future<(bool, Map<String, dynamic>?)> pick() async {
    var chosen = false;
    try {
      final r = await FilePicker.platform.pickFiles(
          type: FileType.any, withData: true, allowMultiple: false);
      if (r == null) return (false, null);
      chosen = true;
      final bytes = r.files.single.bytes;
      if (bytes == null) return (true, null);
      final j = jsonDecode(utf8.decode(bytes));
      return (
        true,
        j is Map<String, dynamic> && j['app'] == 'taahad' ? j : null
      );
    } catch (e) {
      debugPrint('Pick failed: $e');
      return (chosen, null);
    }
  }
}
