/// Offline cache for Qasas narration files.
///
/// Mirrors the existing audio cache split: pure helpers here, an IO
/// implementation on mobile/desktop and a no-op stub on the web (selected by
/// conditional import), so the web build keeps compiling.
library;

import 'qasas_audio_cache_stub.dart'
    if (dart.library.io) 'qasas_audio_cache_io.dart' as impl;

/// Supabase storage bucket that human narration is uploaded to. The bucket
/// must be created by an additive migration before any file exists.
const String qasasAudioBucket = 'qasas-audio';

/// Safe file name for one narration file (no path separators).
String qasasAudioFileName(String storyId, String chapterId) {
  final safeStory = storyId.replaceAll(RegExp('[^a-zA-Z0-9_-]'), '_');
  final safeChapter = chapterId.replaceAll(RegExp('[^a-zA-Z0-9_-]'), '_');
  return '$safeStory--$safeChapter.mp3';
}

class QasasAudioCache {
  QasasAudioCache();

  final impl.QasasAudioCacheImpl _impl = impl.QasasAudioCacheImpl();

  /// False on the web, where there is no writable app directory.
  bool get supported => _impl.supported;

  /// Local file path when the narration is already downloaded.
  Future<String?> cachedPath(String storyId, String chapterId) =>
      _impl.cachedPath(qasasAudioFileName(storyId, chapterId));

  /// Size of the downloaded file in bytes, 0 when absent.
  Future<int> cachedSize(String storyId, String chapterId) =>
      _impl.size(qasasAudioFileName(storyId, chapterId));

  /// Downloads [url] to the cache and returns the local path.
  Future<String?> download(String url, String storyId, String chapterId) =>
      _impl.download(url, qasasAudioFileName(storyId, chapterId));

  Future<void> delete(String storyId, String chapterId) =>
      _impl.delete(qasasAudioFileName(storyId, chapterId));
}
