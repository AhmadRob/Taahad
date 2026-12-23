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
  await f.writeAsBytes(bytes, flush: true);
}

Future<bool> exists(int page) async => (await _file(page)).exists();

Future<int> count() async {
  final d = await _folder();
  return d.listSync().where((e) => e.path.endsWith('.ttf')).length;
}
