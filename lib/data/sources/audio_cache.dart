import 'package:http/http.dart' as http;

import '../../core/audio/audio_cache_store_stub.dart'
    if (dart.library.io) '../../core/audio/audio_cache_store_io.dart'
    as platform;
import '../../core/audio/reciter.dart';

/// Outcome of a bulk (whole-surah) download.
class BulkDownloadResult {
  const BulkDownloadResult({required this.downloaded, required this.failed});

  static const BulkDownloadResult empty = BulkDownloadResult(
    downloaded: 0,
    failed: 0,
  );

  /// Ayahs available offline afterwards (including ones already cached).
  final int downloaded;

  /// Ayahs that could not be fetched or written.
  final int failed;

  /// Whether every ayah of the batch is available offline.
  bool get complete => failed == 0;

  /// Ayahs handled by the batch.
  int get total => downloaded + failed;
}

/// Offline cache of recitation audio, keyed by reciter and global ayah number.
///
/// On the web (and any host without a writable app support directory) the
/// cache is disabled: [supported] is false, lookups return null and [download]
/// throws an [UnsupportedError] with a friendly message.
class AudioCache {
  AudioCache({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  final platform.AudioCacheStore _store = platform.AudioCacheStore();

  /// Whether this platform can store downloads on disk.
  bool get supported => _store.supported;

  /// Absolute path of a cached ayah, or null when it is not downloaded.
  Future<String?> localPath(int globalAyahNumber, String reciterId) =>
      _store.localPath(reciterId, globalAyahNumber);

  Future<bool> isDownloaded(int globalAyahNumber, String reciterId) =>
      _store.exists(reciterId, globalAyahNumber);

  Future<void> delete(int globalAyahNumber, String reciterId) =>
      _store.delete(reciterId, globalAyahNumber);

  /// Downloads one ayah and returns its local path.
  ///
  /// [url] overrides the CDN URL; by default it is built from [reciterId].
  /// An already cached ayah is returned without touching the network.
  Future<String> download(
    int globalAyahNumber,
    String reciterId, {
    String? url,
  }) async {
    if (!supported) {
      throw UnsupportedError(
        'Offline recitation downloads are available in the mobile app only.',
      );
    }
    final existing = await localPath(globalAyahNumber, reciterId);
    if (existing != null) return existing;

    final target = url ?? Reciter.byId(reciterId)?.ayahUrl(globalAyahNumber);
    if (target == null) {
      throw ArgumentError.value(reciterId, 'reciterId', 'Unknown reciter');
    }

    final response = await _client.send(http.Request('GET', Uri.parse(target)));
    if (response.statusCode != 200) {
      throw StateError(
        'Recitation download failed (HTTP ${response.statusCode}).',
      );
    }
    return _store.write(reciterId, globalAyahNumber, response.stream);
  }

  /// Downloads every ayah in [globalAyahNumbers] for [reciterId].
  ///
  /// Ayahs already cached are skipped (the single-ayah [download] handles
  /// that). [onProgress] is called after each ayah with the number handled so
  /// far and the batch size, so the UI can show a progress bar. A failed ayah
  /// does not abort the batch; it is counted in [BulkDownloadResult.failed].
  ///
  /// Throws [UnsupportedError] on platforms without a writable cache (web).
  Future<BulkDownloadResult> downloadMany(
    Iterable<int> globalAyahNumbers,
    String reciterId, {
    String Function(int globalAyahNumber)? urlFor,
    void Function(int completed, int total)? onProgress,
  }) async {
    if (!supported) {
      throw UnsupportedError(
        'Offline recitation downloads are available in the mobile app only.',
      );
    }
    final numbers = globalAyahNumbers.toList(growable: false);
    var downloaded = 0;
    var failed = 0;
    for (var index = 0; index < numbers.length; index++) {
      final number = numbers[index];
      try {
        await download(number, reciterId, url: urlFor?.call(number));
        downloaded++;
      } on Object {
        failed++;
      }
      onProgress?.call(index + 1, numbers.length);
    }
    return BulkDownloadResult(downloaded: downloaded, failed: failed);
  }

  /// Number of [globalAyahNumbers] already cached for [reciterId].
  Future<int> countDownloaded(
    Iterable<int> globalAyahNumbers,
    String reciterId,
  ) async {
    if (!supported) return 0;
    var count = 0;
    for (final number in globalAyahNumbers) {
      try {
        if (await isDownloaded(number, reciterId)) count++;
      } on Object {
        // An unreadable cache entry simply counts as missing.
      }
    }
    return count;
  }

  /// Deletes every ayah in [globalAyahNumbers] for [reciterId].
  Future<void> deleteMany(
    Iterable<int> globalAyahNumbers,
    String reciterId,
  ) async {
    for (final number in globalAyahNumbers) {
      await delete(number, reciterId);
    }
  }

  /// Bytes stored per ayah for [reciterId], keyed by global ayah number.
  Future<Map<int, int>> sizesByAyah(String reciterId) =>
      _store.sizesByAyah(reciterId);

  /// Releases the underlying HTTP client.
  void dispose() => _client.close();
}
