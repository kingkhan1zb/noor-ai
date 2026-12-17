/// Web fallback for [AudioCacheStore].
///
/// Browsers have no writable file system for cached recitations, so every
/// operation degrades to "not cached" and downloads are refused.
class AudioCacheStore {
  bool get supported => false;

  Future<String?> localPath(String reciterId, int globalAyahNumber) async =>
      null;

  Future<bool> exists(String reciterId, int globalAyahNumber) async => false;

  Future<String> write(
    String reciterId,
    int globalAyahNumber,
    Stream<List<int>> bytes,
  ) async {
    throw UnsupportedError(
      'Offline recitation downloads are available in the mobile app only.',
    );
  }

  Future<void> delete(String reciterId, int globalAyahNumber) async {}

  Future<Map<int, int>> sizesByAyah(String reciterId) async => <int, int>{};
}
