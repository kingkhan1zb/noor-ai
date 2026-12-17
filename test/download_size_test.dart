import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/core/audio/download_size.dart';

void main() {
  group('formatBytes', () {
    test('formats each unit', () {
      expect(formatBytes(0), '0 B');
      expect(formatBytes(-5), '0 B');
      expect(formatBytes(512), '512 B');
      expect(formatBytes(1024), '1.0 KB');
      expect(formatBytes(1536), '1.5 KB');
      expect(formatBytes(1024 * 1024), '1.0 MB');
      expect(formatBytes(76 * 1024 * 1024), '76.0 MB');
      expect(formatBytes(3 * 1024 * 1024 * 1024), '3.0 GB');
    });
  });

  group('summarizeSurahDownload', () {
    test('counts cached ayahs and their bytes', () {
      final summary = summarizeSurahDownload(<int>[1, 2, 3, 4], <int, int>{1: 100, 2: 200, 4: 400});
      expect(summary.downloaded, 3);
      expect(summary.total, 4);
      expect(summary.bytes, 700);
      expect(summary.complete, isFalse);
      expect(summary.hasAny, isTrue);
      expect(summary.progress, 0.75);
    });

    test('complete and empty cases', () {
      expect(summarizeSurahDownload(<int>[1, 2], <int, int>{1: 1, 2: 1}).complete, isTrue);
      expect(summarizeSurahDownload(<int>[1], <int, int>{}).hasAny, isFalse);
      final empty = summarizeSurahDownload(const <int>[], <int, int>{});
      expect(empty.total, 0);
      expect(empty.progress, 0);
      expect(empty.complete, isFalse);
    });
  });
}
