/// Qasas-ul-Anbiya reading progress, bookmarks and display preferences.
///
/// One record per story is shared by every mode (text, listen and
/// read-and-listen), so switching mode keeps the same chapter and position.
/// Persisted by the screens in SharedPreferences under [QasasProgress.prefsKey];
/// no existing storage key is touched.
library;

import 'qasas.dart';

/// Stable bookmark / chapter key: `storyId/chapterId`.
String qasasChapterKey(String storyId, String chapterId) => '$storyId/$chapterId';

/// Where the reader left one story.
class QasasPosition {
  const QasasPosition({
    required this.chapterId,
    this.paragraphIndex = 0,
    this.audioSeconds = 0,
    this.mode = 'text',
    this.updatedAt,
  });

  final String chapterId;
  final int paragraphIndex;
  final int audioSeconds;

  /// `text`, `listen` or `readListen`.
  final String mode;
  final DateTime? updatedAt;

  QasasPosition copyWith({
    String? chapterId,
    int? paragraphIndex,
    int? audioSeconds,
    String? mode,
    DateTime? updatedAt,
  }) =>
      QasasPosition(
        chapterId: chapterId ?? this.chapterId,
        paragraphIndex: paragraphIndex ?? this.paragraphIndex,
        audioSeconds: audioSeconds ?? this.audioSeconds,
        mode: mode ?? this.mode,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'chapterId': chapterId,
        'paragraphIndex': paragraphIndex,
        'audioSeconds': audioSeconds,
        'mode': mode,
        'updatedAt': updatedAt?.toIso8601String(),
      };

  factory QasasPosition.fromJson(Map<String, dynamic> json) => QasasPosition(
        chapterId: json['chapterId'] as String? ?? '',
        paragraphIndex: _nonNegative(json['paragraphIndex']),
        audioSeconds: _nonNegative(json['audioSeconds']),
        mode: json['mode'] as String? ?? 'text',
        updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? ''),
      );

  static int _nonNegative(Object? value) {
    final number = (value as num?)?.toInt() ?? 0;
    return number < 0 ? 0 : number;
  }
}

/// Everything the Qasas screens persist locally.
class QasasProgress {
  const QasasProgress({
    this.bookmarks = const <String>{},
    this.positions = const <String, QasasPosition>{},
    this.fontScale = 1.0,
  });

  static const String prefsKey = 'noor_qasas_progress_v1';

  static const double minFontScale = 0.85;
  static const double maxFontScale = 1.6;

  final Set<String> bookmarks;

  /// Keyed by story id.
  final Map<String, QasasPosition> positions;
  final double fontScale;

  bool isBookmarked(String storyId, String chapterId) =>
      bookmarks.contains(qasasChapterKey(storyId, chapterId));

  QasasProgress toggleBookmark(String storyId, String chapterId) {
    final key = qasasChapterKey(storyId, chapterId);
    final next = Set<String>.from(bookmarks);
    if (!next.remove(key)) next.add(key);
    return QasasProgress(bookmarks: next, positions: positions, fontScale: fontScale);
  }

  QasasPosition? positionFor(String storyId) => positions[storyId];

  QasasProgress withPosition(String storyId, QasasPosition position) =>
      QasasProgress(
        bookmarks: bookmarks,
        positions: <String, QasasPosition>{...positions, storyId: position},
        fontScale: fontScale,
      );

  QasasProgress withFontScale(double scale) => QasasProgress(
        bookmarks: bookmarks,
        positions: positions,
        fontScale: scale.clamp(minFontScale, maxFontScale).toDouble(),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'version': 1,
        'bookmarks': bookmarks.toList()..sort(),
        'positions': <String, dynamic>{
          for (final entry in positions.entries) entry.key: entry.value.toJson(),
        },
        'fontScale': fontScale,
      };

  /// Tolerant parser: bad bookmarks, positions and scales are dropped.
  factory QasasProgress.fromJson(Map<String, dynamic> json) {
    final bookmarks = <String>{
      for (final item in (json['bookmarks'] as List<dynamic>? ?? const <dynamic>[]))
        if (item is String && item.contains('/')) item,
    };
    final positions = <String, QasasPosition>{};
    final rawPositions = json['positions'];
    if (rawPositions is Map) {
      for (final entry in rawPositions.entries) {
        final value = entry.value;
        final key = entry.key is String ? entry.key as String : '';
        if (key.isEmpty || value is! Map) continue;
        final position = QasasPosition.fromJson(Map<String, dynamic>.from(value));
        if (position.chapterId.isEmpty) continue;
        positions[key] = position;
      }
    }
    final rawScale = (json['fontScale'] as num?)?.toDouble() ?? 1.0;
    return QasasProgress(
      bookmarks: bookmarks,
      positions: positions,
      fontScale: rawScale.clamp(minFontScale, maxFontScale).toDouble(),
    );
  }
}

/// Narration start of each paragraph, in order, for the highlight logic.
List<int?> paragraphAudioStarts(List<QasasParagraph> paragraphs) =>
    <int?>[for (final paragraph in paragraphs) paragraph.audioStartSeconds];

/// Index of the paragraph that is playing at [position], or null when no
/// timestamp is known yet.
///
/// Timestamps are optional in the scaffold, so a chapter without them never
/// highlights a guess.
int? activeParagraphIndex(List<int?> starts, Duration position) {
  final seconds = position.inMilliseconds / 1000;
  int? active;
  for (var index = 0; index < starts.length; index++) {
    final start = starts[index];
    if (start == null) continue;
    if (start <= seconds) {
      active = index;
    } else {
      break;
    }
  }
  return active;
}
