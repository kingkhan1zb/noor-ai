/// Size helpers for the offline download manager.
library;

/// Human-readable byte size, e.g. `820 B`, `12.4 KB`, `76.3 MB`.
String formatBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  const units = <String>['B', 'KB', 'MB', 'GB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  return '${value.toStringAsFixed(unit == 0 ? 0 : 1)} ${units[unit]}';
}

/// What is stored for one surah of one reciter.
class SurahDownloadSummary {
  const SurahDownloadSummary({
    required this.downloaded,
    required this.total,
    required this.bytes,
  });

  final int downloaded;
  final int total;
  final int bytes;

  bool get complete => total > 0 && downloaded >= total;

  bool get hasAny => downloaded > 0;

  double get progress => total == 0 ? 0 : (downloaded / total).clamp(0.0, 1.0).toDouble();
}

/// Counts cached ayahs and their bytes for [globalAyahNumbers] using the
/// reciter's size index.
SurahDownloadSummary summarizeSurahDownload(
  Iterable<int> globalAyahNumbers,
  Map<int, int> sizesByAyah,
) {
  var downloaded = 0;
  var total = 0;
  var bytes = 0;
  for (final number in globalAyahNumbers) {
    total++;
    final size = sizesByAyah[number];
    if (size != null) {
      downloaded++;
      bytes += size;
    }
  }
  return SurahDownloadSummary(downloaded: downloaded, total: total, bytes: bytes);
}
