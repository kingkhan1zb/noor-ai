/// IO implementation of the Qasas narration cache.
library;

import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

class QasasAudioCacheImpl {
  bool get supported => true;

  Directory? _dir;

  Future<Directory> _directory() async {
    final cached = _dir;
    if (cached != null) return cached;
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}${Platform.pathSeparator}qasas_audio');
    if (!await dir.exists()) await dir.create(recursive: true);
    return _dir = dir;
  }

  Future<File> _file(String fileName) async {
    final dir = await _directory();
    return File('${dir.path}${Platform.pathSeparator}$fileName');
  }

  Future<String?> cachedPath(String fileName) async {
    final file = await _file(fileName);
    return await file.exists() ? file.path : null;
  }

  Future<int> size(String fileName) async {
    final file = await _file(fileName);
    return await file.exists() ? file.length() : 0;
  }

  Future<String?> download(String url, String fileName) async {
    if (url.trim().isEmpty) return null;
    final response = await http.get(Uri.parse(url));
    if (response.statusCode != 200) {
      throw HttpException('HTTP ${response.statusCode}', uri: Uri.parse(url));
    }
    final file = await _file(fileName);
    await file.writeAsBytes(response.bodyBytes, flush: true);
    return file.path;
  }

  Future<void> delete(String fileName) async {
    final file = await _file(fileName);
    if (await file.exists()) await file.delete();
  }
}
