import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:share_plus/share_plus.dart';

/// Thrown when an imported backup is not a valid Noor AI export.
class BackupFormatException implements Exception {
  const BackupFormatException(this.message);

  /// Human-readable reason, safe to show to the user.
  final String message;

  @override
  String toString() => message;
}

/// Encodes, validates and shares the study-data backup produced by
/// `StudyRepository.exportAll`.
///
/// The exported shape is a JSON object keyed by collection, where every value
/// is a list of document objects:
///
/// ```json
/// { "bookmarks": [ { "id": "…", "globalNumber": 1 } ], "users": [ … ] }
/// ```
class BackupService {
  const BackupService();

  static const JsonEncoder _encoder = JsonEncoder.withIndent('  ');

  /// Pretty-printed JSON for the clipboard, files and tests.
  String encode(Map<String, List<Map<String, dynamic>>> data) =>
      _encoder.convert(data);

  /// Parses and validates a pasted backup.
  ///
  /// Throws [BackupFormatException] with a clear message when [source] is not
  /// JSON, is not an object of collections, or holds something other than
  /// document objects.
  Map<String, List<Map<String, dynamic>>> decode(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException catch (error) {
      throw BackupFormatException('This is not valid JSON: ${error.message}');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const BackupFormatException(
        'A backup must be a JSON object whose keys are collections.',
      );
    }

    final result = <String, List<Map<String, dynamic>>>{};
    for (final entry in decoded.entries) {
      final value = entry.value;
      if (value is! List) {
        throw BackupFormatException(
          '“${entry.key}” must be a list of documents.',
        );
      }
      final documents = <Map<String, dynamic>>[];
      for (final document in value) {
        if (document is! Map<String, dynamic>) {
          throw BackupFormatException(
            'Every document in “${entry.key}” must be a JSON object.',
          );
        }
        documents.add(Map<String, dynamic>.from(document));
      }
      result[entry.key] = documents;
    }
    if (result.isEmpty) {
      throw const BackupFormatException('This backup is empty.');
    }
    return result;
  }

  /// Shares [data] as a pretty-printed JSON file through the share sheet.
  ///
  /// share_plus materialises `XFile.fromData` into a temporary file (via
  /// path_provider) on mobile and desktop, and shares the bytes directly on
  /// web, so this stays web-safe without importing `dart:io`.
  Future<ShareResult> shareBackup(
    Map<String, List<Map<String, dynamic>>> data, {
    String? subject,
    Rect? sharePositionOrigin,
    DateTime? now,
  }) {
    final at = now ?? DateTime.now();
    String two(int value) => value.toString().padLeft(2, '0');
    final fileName =
        'noor-ai-backup-${at.year}${two(at.month)}${two(at.day)}'
        '_${two(at.hour)}${two(at.minute)}.json';
    final file = XFile.fromData(
      Uint8List.fromList(utf8.encode(encode(data))),
      mimeType: 'application/json',
      name: fileName,
    );
    return SharePlus.instance.share(
      ShareParams(
        files: <XFile>[file],
        fileNameOverrides: <String>[fileName],
        subject: subject,
        sharePositionOrigin: sharePositionOrigin,
      ),
    );
  }
}

/// Convenience for callers that only hold the JSON string: validates it and
/// returns the parsed snapshot.
Map<String, List<Map<String, dynamic>>> parseBackup(String source) =>
    const BackupService().decode(source);
