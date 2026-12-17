import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// File-system backed store for downloaded recitation audio.
///
/// Files live under `<appSupportDir>/noor_audio/<reciterId>/<ayah>.mp3` and a
/// small JSON index (also in that directory) records which ayahs are cached so
/// existence checks do not have to stat every possible file.
class AudioCacheStore {
  static const String _indexFileName = 'index.json';
  static const int _indexVersion = 1;

  Directory? _root;
  Map<String, Map<String, String>>? _index;

  bool get supported => true;

  Future<Directory> _rootDirectory() async {
    final cached = _root;
    if (cached != null) return cached;
    final support = await getApplicationSupportDirectory();
    final root = Directory('${support.path}/noor_audio');
    await root.create(recursive: true);
    return _root = root;
  }

  Future<File> _indexFile() async =>
      File('${(await _rootDirectory()).path}/$_indexFileName');

  String _directoryName(String reciterId) =>
      reciterId.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');

  Future<File> _audioFile(String reciterId, int globalAyahNumber) async => File(
    '${(await _rootDirectory()).path}/${_directoryName(reciterId)}/'
    '$globalAyahNumber.mp3',
  );

  Future<Map<String, Map<String, String>>> _loadIndex() async {
    final cached = _index;
    if (cached != null) return cached;

    final index = <String, Map<String, String>>{};
    final file = await _indexFile();
    try {
      if (await file.exists()) {
        final decoded = jsonDecode(await file.readAsString());
        if (decoded is Map<String, dynamic>) {
          final entries = decoded['entries'];
          if (entries is Map<String, dynamic>) {
            entries.forEach((reciterId, value) {
              if (value is! Map<String, dynamic>) return;
              final files = <String, String>{};
              value.forEach((ayah, name) {
                if (name is String) files[ayah] = name;
              });
              index[reciterId] = files;
            });
          }
        }
      }
    } on Object {
      // A corrupt or unreadable index is treated as empty; entries are rebuilt
      // as ayahs are downloaded again.
    }
    return _index = index;
  }

  Future<void> _saveIndex() async {
    final index = _index;
    if (index == null) return;
    final file = await _indexFile();
    final temp = File('${file.path}.part');
    await temp.writeAsString(
      jsonEncode(<String, Object>{'version': _indexVersion, 'entries': index}),
      flush: true,
    );
    if (await file.exists()) await file.delete();
    await temp.rename(file.path);
  }

  Future<String?> localPath(String reciterId, int globalAyahNumber) async {
    final index = await _loadIndex();
    if (index[reciterId]?['$globalAyahNumber'] == null) return null;
    final file = await _audioFile(reciterId, globalAyahNumber);
    if (!await file.exists()) {
      index[reciterId]?.remove('$globalAyahNumber');
      await _saveIndex();
      return null;
    }
    return file.path;
  }

  Future<bool> exists(String reciterId, int globalAyahNumber) async =>
      await localPath(reciterId, globalAyahNumber) != null;

  /// Streams [bytes] into a temporary file and renames it into place, so a
  /// reader never sees a partially written ayah.
  Future<String> write(
    String reciterId,
    int globalAyahNumber,
    Stream<List<int>> bytes,
  ) async {
    final file = await _audioFile(reciterId, globalAyahNumber);
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.part');
    try {
      final sink = temp.openWrite();
      try {
        await sink.addStream(bytes);
        await sink.flush();
      } finally {
        await sink.close();
      }
      if (await file.exists()) await file.delete();
      await temp.rename(file.path);
    } on Object {
      if (await temp.exists()) await temp.delete();
      rethrow;
    }

    final index = await _loadIndex();
    (index[reciterId] ??= <String, String>{})['$globalAyahNumber'] =
        '$globalAyahNumber.mp3';
    await _saveIndex();
    return file.path;
  }

  Future<void> delete(String reciterId, int globalAyahNumber) async {
    final file = await _audioFile(reciterId, globalAyahNumber);
    if (await file.exists()) await file.delete();
    final index = await _loadIndex();
    index[reciterId]?.remove('$globalAyahNumber');
    if (index[reciterId]?.isEmpty ?? false) index.remove(reciterId);
    await _saveIndex();
  }

  /// Bytes stored per ayah for [reciterId], keyed by global ayah number.
  ///
  /// Reads the index once and stats each file, so the download manager can
  /// show per-surah sizes without one query per surah.
  Future<Map<int, int>> sizesByAyah(String reciterId) async {
    final index = await _loadIndex();
    final files = index[reciterId];
    if (files == null) return <int, int>{};
    final sizes = <int, int>{};
    for (final ayah in files.keys) {
      final number = int.tryParse(ayah);
      if (number == null) continue;
      final file = await _audioFile(reciterId, number);
      if (await file.exists()) sizes[number] = await file.length();
    }
    return sizes;
  }
}
