import 'package:supabase_flutter/supabase_flutter.dart';

import 'study_cache.dart';
import 'study_realtime.dart';
import 'study_remote_data_source.dart';

/// Supabase Postgres persistence for study data with an offline cache.
///
/// Every document lives in `study_documents` under the signed-in user's uid,
/// which row-level security enforces (see `supabase/migrations/002_study_documents.sql`).
/// The (collection, doc_id) pair mirrors the old Firestore layout so the
/// repository code above this boundary does not change.
///
/// Reads fall back to the [StudyCache] snapshot when the network fails, and
/// writes are queued there first so they survive an offline session or an app
/// restart. [flushPending] replays the queue when connectivity returns.
class SupabaseStudyDataSource implements StudyRemoteDataSource {
  /// [realtime] is injectable for tests; it defaults to a subscription on
  /// [_client] that follows the auth session.
  SupabaseStudyDataSource(
    this._client, {
    StudyCache? cache,
    StudyRealtime? realtime,
  })  : _cache = cache ?? StudyCache(),
        _realtime = realtime ?? StudyRealtime(_client);

  final SupabaseClient _client;
  final StudyCache _cache;
  final StudyRealtime _realtime;

  /// Debounced notifications when this user's rows change on another device.
  ///
  /// Feed them into `StudyController.hydrate` (see the class docs above):
  /// `loadAll` merges the pending write queue over the server copy, so a
  /// refresh cannot clobber unsynced local writes.
  Stream<void> get remoteChanges => _realtime.changes;

  /// Leaves the Realtime channel. Call it when the data source is no longer
  /// used (app shutdown); the source itself keeps working afterwards.
  Future<void> disposeRealtime() => _realtime.dispose();

  /// Single-flight guard: overlapping [flushPending] calls share one run.
  Future<void>? _flushing;

  static const String table = 'study_documents';

  @override
  Future<Map<String, List<Map<String, dynamic>>>> loadAll(String uid) async {
    final Map<String, List<Map<String, dynamic>>> grouped;
    try {
      final rows = await _client
          .from(table)
          .select('collection, doc_id, data')
          .eq('uid', uid);
      grouped = <String, List<Map<String, dynamic>>>{};
      for (final row in rows) {
        final collection = row['collection'] as String;
        final data = Map<String, dynamic>.from(row['data'] as Map);
        data.putIfAbsent('id', () => row['doc_id']);
        (grouped[collection] ??= <Map<String, dynamic>>[]).add(data);
      }
    } on Object catch (error, stackTrace) {
      try {
        final cached = await _cache.readAll(uid);
        if (cached != null) return cached;
      } on Object {
        // Ignore cache failures and surface the network error below.
      }
      Error.throwWithStackTrace(error, stackTrace);
    }

    // Replay unsynced local writes so the returned view matches what the user
    // last saw, then cache that merged view. Caching is best-effort: a
    // storage failure must not hide a successful network load.
    var result = grouped;
    try {
      result = await _cache.mergePendingInto(uid, grouped);
      await _cache.writeAll(uid, result);
    } on Object {
      // Keep the network copy.
    }
    return result;
  }

  String get _uid {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw StateError('No Supabase session.');
    return uid;
  }

  @override
  Future<void> upsert({
    required String collection,
    required String docId,
    required Map<String, dynamic> data,
  }) async {
    // Cache + queue first: the write survives even if the network call below
    // fails and the app closes before the next attempt.
    await _cache.enqueue(
      _uid,
      PendingStudyOp.upsert(
        collection: collection,
        docId: docId,
        data: data,
      ),
    );
    await flushPending();
  }

  @override
  Future<void> remove({
    required String collection,
    required String docId,
  }) async {
    await _cache.enqueue(
      _uid,
      PendingStudyOp.remove(collection: collection, docId: docId),
    );
    await flushPending();
  }

  /// Replays queued writes in order, stopping at the first failure so the
  /// remaining operations stay queued for the next attempt.
  ///
  /// Never throws: it is safe to call fire-and-forget, and safe to call
  /// repeatedly because concurrent calls share one run.
  Future<void> flushPending() {
    return _flushing ??= _flush().whenComplete(() => _flushing = null);
  }

  Future<void> _flush() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return;

    // Drain in batches so writes enqueued while a batch was in flight are not
    // left behind. Stops as soon as one op fails (offline or rejected).
    while (true) {
      List<PendingStudyOp> pending;
      try {
        pending = await _cache.readPending(uid);
      } on Object {
        return;
      }
      if (pending.isEmpty) return;

      var processed = 0;
      var failed = false;
      for (final op in pending) {
        try {
          await _push(uid, op);
        } on Object {
          failed = true;
          break;
        }
        processed++;
      }

      if (processed > 0) {
        try {
          await _cache.removeFirstPending(uid, processed);
        } on Object {
          // The ops stay queued; they are idempotent so replaying them is safe.
          return;
        }
      }

      if (failed) return;
    }
  }

  Future<void> _push(String uid, PendingStudyOp op) {
    if (!op.isUpsert) return _delete(uid, op.collection, op.docId);
    return _upsert(
      uid,
      collection: op.collection,
      docId: op.docId,
      data: op.data ?? const <String, dynamic>{},
    );
  }

  Future<void> _upsert(
    String uid, {
    required String collection,
    required String docId,
    required Map<String, dynamic> data,
  }) async {
    await _client.from(table).upsert(
      <String, dynamic>{
        'uid': uid,
        'collection': collection,
        'doc_id': docId,
        'data': data,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      onConflict: 'uid,collection,doc_id',
    );
  }

  Future<void> _delete(String uid, String collection, String docId) async {
    await _client
        .from(table)
        .delete()
        .eq('uid', uid)
        .eq('collection', collection)
        .eq('doc_id', docId);
  }
}
