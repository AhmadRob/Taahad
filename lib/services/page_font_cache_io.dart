import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// Page fonts saved in the app's own storage.
const supported = true;

Directory? _dir;

Future<Directory> _folder() async {
  if (_dir != null) return _dir!;
  final base = await getApplicationSupportDirectory();
  final d = Directory('${base.path}/qpc2');
  if (!await d.exists()) await d.create(recursive: true);
  return _dir = d;
}

Future<File> _file(int page) async =>
    File('${(await _folder()).path}/p$page.ttf');

Future<Uint8List?> read(int page) async {
  final f = await _file(page);
  return await f.exists() ? await f.readAsBytes() : null;
}

Future<void> write(int page, Uint8List bytes) async {
  final f = await _file(page);
  // Whole or not at all: a page cut short would never be asked for again.
  final part = File('${f.path}.${_parts++}.part');
  try {
    await part.writeAsBytes(bytes, flush: true);
    await part.rename(f.path);
  } catch (_) {
    if (await part.exists()) await part.delete();
    rethrow;
  }
}

int _parts = 0;

Future<bool> exists(int page) async => (await _file(page)).exists();

Future<int> count() async {
  final d = await _folder();
  return d.listSync().where((e) => e.path.endsWith('.ttf')).length;
}

/// How many bytes the saved pages take.
Future<int> size() async {
  var n = 0;
  await for (final e in (await _folder()).list()) {
    if (e is File) n += await e.length();
  }
  return n;
}

Future<void> clear() async {
  final files = await (await _folder()).list().toList();
  for (final e in files) {
    if (e is! File) continue;
    try {
      await e.delete();
    } on FileSystemException catch (_) {
      // Already gone.
    }
  }
}
