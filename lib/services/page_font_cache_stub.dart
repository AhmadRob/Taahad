import 'dart:typed_data';

/// On the web the browser caches the font downloads itself.
const supported = false;
Future<Uint8List?> read(int page) async => null;
Future<void> write(int page, Uint8List bytes) async {}
Future<bool> exists(int page) async => false;
Future<int> count() async => 0;
Future<int> size() async => 0;
Future<void> clear() async {}
