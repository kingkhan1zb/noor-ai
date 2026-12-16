import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// One write that has not reached Supabase yet.
///
/// The queue keeps FIFO order so a replay preserves the user's intent (for
/// example an upsert followed by a remove of the same document).
class PendingStudyOp {
  const PendingStudyOp({
    required this.op,
    required this.collection,
    required this.docId,
    this.data,
  });

  factory PendingStudyOp.upsert({
    required String collection,
    required String docId,
    required Map<String, dynamic> data,
  }) {
    return PendingStudyOp(
      op: upsertOp,
      collection: collection,
      docId: docId,
      data: data,
    );
  }

  factory PendingStudyOp.remove({
    required String collection,
    required String docId,
  }) {
    return PendingStudyOp(op: removeOp, collection: collection, docId: docId);
  }

  static const String upsertOp = 'upsert';
  static const String removeOp = 'remove';

  /// Either [upsertOp] or [removeOp].
  final String op;
  final String collection;
  final String docId;

  /// The full document for an upsert; null for a remove.
  final Map<String, dynamic>? data;

  bool get isUpsert => op == upsertOp;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'op': op,
        'collection': collection,
        'docId': docId,
        if (data != null) 'data': data,
      };

  factory PendingStudyOp.fromJson(Map<String, dynamic> json) {
    final rawData = json['data'];
    return PendingStudyOp(
      op: json['op'] as String,
      collection: json['collection'] as String,
      docId: json['docId'] as String,
      data: rawData == null ? null : Map<String, dynamic>.from(rawData as Map),
    );
  }
}

/// Offline snapshot of study data plus the queue of writes still waiting for
/// Supabase, persisted in [SharedPreferences] so it works on every target
/// (including web).
///
/// Every access goes through [_locked], a future chain that serialises
/// read-modify-write cycles: two concurrent [enqueue] calls can never lose an
/// operation by reading the same queue.
class StudyCache {
  /// [preferences] is injectable for tests; it defaults to the app instance.
  StudyCache([this._preferences]);

  static const String cacheKeyPrefix = 'noor_study_cache_';
  static const String pendingKeyPrefix = 'noor_study_pending_';

  static String cacheKey(String uid) => '$cacheKeyPrefix$uid';

  static String pendingKey(String uid) => '$pendingKeyPrefix$uid';

  final SharedPreferences? _preferences;
  SharedPreferences? _resolved;
  Future<void> _tail = Future<void>.value();

  Future<SharedPreferences> _prefs() async {
    final existing = _preferences ?? _resolved;
    if (existing != null) return existing;
    return _resolved = await SharedPreferences.getInstance();
  }

  /// Runs [action] after every previously queued cache operation finished.
  Future<T> _locked<T>(Future<T> Function(SharedPreferences prefs) action) {
    final result = _tail.then((_) async => action(await _prefs()));
    // Keep the chain alive after a failure; the error still reaches the caller
    // through [result].
    _tail = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {},
    );
    return result;
  }

  /// Cached study snapshot for [uid], or null when nothing was cached yet.
  Future<Map<String, List<Map<String, dynamic>>>?> readAll(String uid) {
    return _locked((prefs) async {
      final raw = prefs.getString(cacheKey(uid));
      return raw == null ? null : _decodeSnapshot(raw);
    });
  }

  Future<void> writeAll(
    String uid,
    Map<String, List<Map<String, dynamic>>> data,
  ) {
    return _locked((prefs) async {
      await prefs.setString(cacheKey(uid), jsonEncode(data));
    });
  }

  /// Queues [op] and applies it to the cached snapshot (when one exists).
  ///
  /// Both happen in one locked step so the snapshot and the queue can never
  /// disagree about which writes are still in flight.
  Future<void> enqueue(String uid, PendingStudyOp op) {
    return _locked((prefs) async {
      final pending = _decodePending(prefs.getString(pendingKey(uid)))
        ..add(op);
      await prefs.setString(pendingKey(uid), _encodePending(pending));

      final raw = prefs.getString(cacheKey(uid));
      if (raw != null) {
        final updated = applyOp(_decodeSnapshot(raw), op);
        await prefs.setString(cacheKey(uid), jsonEncode(updated));
      }
    });
  }

  Future<List<PendingStudyOp>> readPending(String uid) {
    return _locked(
      (prefs) async => _decodePending(prefs.getString(pendingKey(uid))),
    );
  }

  Future<void> clearPending(String uid) {
    return _locked((prefs) async {
      await prefs.remove(pendingKey(uid));
    });
  }

  /// Drops the first [count] queued operations (the ones a flush processed).
  ///
  /// New operations are only ever appended, so removing from the front cannot
  /// discard a write enqueued while a flush was running.
  Future<void> removeFirstPending(String uid, int count) {
    if (count <= 0) return Future<void>.value();
    return _locked((prefs) async {
      final pending = _decodePending(prefs.getString(pendingKey(uid)));
      if (pending.isEmpty) return;
      final remaining =
          pending.length <= count ? <PendingStudyOp>[] : pending.sublist(count);
      if (remaining.isEmpty) {
        await prefs.remove(pendingKey(uid));
      } else {
        await prefs.setString(pendingKey(uid), _encodePending(remaining));
      }
    });
  }

  /// Returns [snapshot] with every queued operation replayed on top, without
  /// touching storage.
  ///
  /// Used after a network load so unsynced local writes are not hidden by the
  /// server copy.
  Future<Map<String, List<Map<String, dynamic>>>> mergePendingInto(
    String uid,
    Map<String, List<Map<String, dynamic>>> snapshot,
  ) async {
    final pending = await readPending(uid);
    var merged = snapshot;
    for (final op in pending) {
      merged = applyOp(merged, op);
    }
    return merged;
  }

  /// Applies one operation to a grouped snapshot without mutating [snapshot].
  static Map<String, List<Map<String, dynamic>>> applyOp(
    Map<String, List<Map<String, dynamic>>> snapshot,
    PendingStudyOp op,
  ) {
    final next = snapshot.map(
      (collection, docs) =>
          MapEntry(collection, List<Map<String, dynamic>>.of(docs)),
    );

    if (op.isUpsert) {
      final data = Map<String, dynamic>.from(
        op.data ?? const <String, dynamic>{},
      );
      // Mirror `SupabaseStudyDataSource.loadAll`, which stamps the row's
      // doc_id into `id`, so cached and fetched documents stay identifiable.
      data.putIfAbsent('id', () => op.docId);
      final docs = next[op.collection] ?? <Map<String, dynamic>>[];
      final index = docs.indexWhere((doc) => _matches(doc, op.docId));
      if (index == -1) {
        docs.add(data);
      } else {
        docs[index] = data;
      }
      next[op.collection] = docs;
    } else {
      final docs = next[op.collection];
      if (docs != null) {
        docs.removeWhere((doc) => _matches(doc, op.docId));
        if (docs.isEmpty) next.remove(op.collection);
      }
    }
    return next;
  }

  /// Documents are keyed by `id`; the singleton collections (`users`,
  /// `readingProgress`) use the uid as doc id and older rows may lack `id`.
  static bool _matches(Map<String, dynamic> doc, String docId) {
    final id = doc['id'];
    return id != null ? id == docId : doc['uid'] == docId;
  }

  static Map<String, List<Map<String, dynamic>>> _decodeSnapshot(String raw) {
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return decoded.map(
      (collection, value) => MapEntry(
        collection,
        (value as List<dynamic>)
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList(),
      ),
    );
  }

  static List<PendingStudyOp> _decodePending(String? raw) {
    if (raw == null) return <PendingStudyOp>[];
    return (jsonDecode(raw) as List<dynamic>)
        .map(
          (item) =>
              PendingStudyOp.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
  }

  static String _encodePending(List<PendingStudyOp> pending) =>
      jsonEncode(pending.map((op) => op.toJson()).toList());
}
