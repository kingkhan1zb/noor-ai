import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'backup_service.dart';

/// One JSON file in the private `backups` bucket.
class CloudBackupInfo {
  const CloudBackupInfo({
    required this.path,
    required this.name,
    this.updatedAt,
    this.size,
  });

  /// Full object path inside the bucket, ready for [CloudBackupService.download].
  final String path;

  /// File name, e.g. `latest.json` or `2026-12-16.json`.
  final String name;

  final DateTime? updatedAt;
  final int? size;

  bool get isLatest => name == 'latest.json';

  /// True for the dated snapshots (`yyyy-MM-dd.json`).
  bool get isDated => _datedName.hasMatch(name);

  static final RegExp _datedName = RegExp(r'^\d{4}-\d{2}-\d{2}\.json$');
}

/// Automatic cloud backup of the study data into Supabase Storage.
///
/// Layout inside the private `backups` bucket (owner-scoped by RLS, see
/// `supabase/migrations/004_family_and_backups.sql`):
///
/// ```
/// <uid>/backups/latest.json
/// <uid>/backups/2026-12-16.json   (one per day, newest 5 kept)
/// ```
///
/// The timestamp of the last successful backup is kept on this device in
/// [lastBackupKey] so the automatic run happens at most once per
/// [minInterval]. Other devices decide independently, which is harmless: the
/// snapshot is idempotent.
class CloudBackupService {
  CloudBackupService(
    this._client, {
    this.export,
  });

  static const String bucket = 'backups';
  static const String lastBackupKey = 'noor_last_cloud_backup_at';
  static const int keepDatedCopies = 5;
  static const Duration minInterval = Duration(hours: 24);

  final SupabaseClient _client;

  /// Produces the study-data snapshot to upload (usually
  /// `StudyController.exportData`).
  final Future<Map<String, List<Map<String, dynamic>>>> Function()? export;

  String? get uid => _client.auth.currentUser?.id;

  bool get isSignedIn => uid != null;

  String _folder(String owner) => '$owner/backups';

  String _latestPath(String owner) => '${_folder(owner)}/latest.json';

  String _datedPath(String owner, DateTime at) => '${_folder(owner)}/${dateKey(at)}.json';

  /// `yyyy-MM-dd` in local time.
  static String dateKey(DateTime at) =>
      '${at.year.toString().padLeft(4, '0')}-'
      '${at.month.toString().padLeft(2, '0')}-'
      '${at.day.toString().padLeft(2, '0')}';

  /// Writes [data] as `latest.json` and a dated copy, then prunes old copies.
  Future<void> backUpNow(
    Map<String, List<Map<String, dynamic>>> data, {
    DateTime? now,
  }) async {
    final owner = uid;
    if (owner == null) {
      throw StateError('Sign in to back up to the cloud.');
    }
    final at = now ?? DateTime.now();
    final bytes = Uint8List.fromList(utf8.encode(const BackupService().encode(data)));
    const options = FileOptions(upsert: true, contentType: 'application/json');
    final storage = _client.storage.from(bucket);
    await storage.uploadBinary(_latestPath(owner), bytes, fileOptions: options);
    await storage.uploadBinary(_datedPath(owner, at), bytes, fileOptions: options);
    await _pruneDatedCopies(owner);
    await _recordBackupTime(at);
  }

  /// Backs up whatever [_export] returns (the study repository snapshot).
  Future<void> backUpFromCurrentData({DateTime? now}) async {
    final export = this.export;
    if (export == null) {
      throw StateError('No study data source was provided for backups.');
    }
    await backUpNow(await export(), now: now);
  }

  /// Runs a backup only when the last one on this device is older than
  /// [interval]. Returns true when a backup was written. Never throws.
  Future<bool> autoBackupIfDue({
    DateTime? now,
    Duration interval = minInterval,
  }) async {
    if (uid == null) return false;
    if (!await isDue(now: now, interval: interval)) return false;
    try {
      await backUpFromCurrentData(now: now);
      return true;
    } on Object {
      return false;
    }
  }

  /// True when no backup was made on this device, or the last one is old.
  Future<bool> isDue({DateTime? now, Duration interval = minInterval}) async {
    final last = await lastBackupAt();
    if (last == null) return true;
    return (now ?? DateTime.now()).difference(last) >= interval;
  }

  Future<DateTime?> lastBackupAt() async {
    final prefs = await SharedPreferences.getInstance();
    final millis = prefs.getInt(lastBackupKey);
    return millis == null ? null : DateTime.fromMillisecondsSinceEpoch(millis);
  }

  /// Newest first; includes both `latest.json` and the dated snapshots.
  Future<List<CloudBackupInfo>> listBackups() async {
    final owner = uid;
    if (owner == null) return const <CloudBackupInfo>[];
    final items = await _client.storage.from(bucket).list(
          path: _folder(owner),
          searchOptions: const SearchOptions(
            sortBy: SortBy(column: 'name', order: 'desc'),
          ),
        );
    return items
        .where((item) => item.name.endsWith('.json'))
        .map(
          (item) => CloudBackupInfo(
            path: '${_folder(owner)}/${item.name}',
            name: item.name,
            updatedAt: DateTime.tryParse(item.updatedAt ?? ''),
            size: (item.metadata?['size'] as num?)?.toInt(),
          ),
        )
        .toList(growable: false);
  }

  /// Downloads and validates one backup, ready for `StudyController.importData`.
  Future<Map<String, List<Map<String, dynamic>>>> download(String path) async {
    final bytes = await _client.storage.from(bucket).download(path);
    return const BackupService().decode(utf8.decode(bytes));
  }

  Future<void> _pruneDatedCopies(String owner) async {
    final items = await _client.storage.from(bucket).list(path: _folder(owner));
    final dated = items
        .where((item) => CloudBackupInfo._datedName.hasMatch(item.name))
        .map((item) => item.name)
        .toList()
      ..sort((a, b) => b.compareTo(a));
    if (dated.length <= keepDatedCopies) return;
    await _client.storage.from(bucket).remove(
          dated.skip(keepDatedCopies).map((name) => '${_folder(owner)}/$name').toList(),
        );
  }

  Future<void> _recordBackupTime(DateTime at) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(lastBackupKey, at.millisecondsSinceEpoch);
  }

  /// The service for the current Supabase session, or null in demo/offline
  /// mode (no Supabase, no signed-in user).
  static CloudBackupService? forCurrentSession({
    Future<Map<String, List<Map<String, dynamic>>>> Function()? export,
  }) {
    try {
      if (!Supabase.instance.isInitialized) return null;
      final client = Supabase.instance.client;
      if (client.auth.currentUser == null) return null;
      return CloudBackupService(client, export: export);
    } on Object {
      return null;
    }
  }

  /// True when the Supabase session belongs to [appUid], the user the app UI
  /// is signed in as.
  ///
  /// Demo and Firebase modes keep an anonymous Supabase identity only for
  /// storage; that identity must never receive someone else's backup.
  static bool matchesCurrentUser(String? appUid) {
    if (appUid == null) return false;
    try {
      if (!Supabase.instance.isInitialized) return false;
      return Supabase.instance.client.auth.currentUser?.id == appUid;
    } on Object {
      return false;
    }
  }

  /// Best-effort automatic backup used at app start / sign-in.
  ///
  /// Reads the study documents already synced to Supabase, so it can run from
  /// the auth layer without depending on the in-memory repository. Never
  /// throws: a failed backup must not block start-up.
  static Future<void> autoBackupCurrentUser({required String appUid, DateTime? now}) async {
    try {
      if (!matchesCurrentUser(appUid)) return;
      final service = CloudBackupService(
        Supabase.instance.client,
        export: _loadStudyExport,
      );
      await service.autoBackupIfDue(now: now);
    } on Object {
      // Best effort.
    }
  }

  static Future<Map<String, List<Map<String, dynamic>>>> _loadStudyExport() async {
    final client = Supabase.instance.client;
    final owner = client.auth.currentUser?.id;
    if (owner == null) return <String, List<Map<String, dynamic>>>{};
    final rows = await client
        .from('study_documents')
        .select('collection, doc_id, data')
        .eq('uid', owner);
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final row in rows) {
      final collection = row['collection'] as String;
      final data = Map<String, dynamic>.from(row['data'] as Map);
      data.putIfAbsent('id', () => row['doc_id']);
      (grouped[collection] ??= <Map<String, dynamic>>[]).add(data);
    }
    return grouped;
  }
}
