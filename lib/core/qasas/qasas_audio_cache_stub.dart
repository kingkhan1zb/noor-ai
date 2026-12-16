/// Web stub for the Qasas narration cache: nothing can be stored.
library;

class QasasAudioCacheImpl {
  bool get supported => false;

  Future<String?> cachedPath(String fileName) async => null;

  Future<int> size(String fileName) async => 0;

  Future<String?> download(String url, String fileName) async => null;

  Future<void> delete(String fileName) async {}
}
