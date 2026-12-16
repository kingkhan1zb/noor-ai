import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Coalesces a burst of change notifications into a single signal.
///
/// Every [add] restarts the [interval] timer, so a batch of row changes (for
/// example a sync that touches many documents) produces one emission instead
/// of one per row. That is also the deduplication step: identical changes that
/// arrive inside the same window collapse together.
class ChangeDebouncer {
  ChangeDebouncer({this.interval = const Duration(milliseconds: 400)});

  /// Quiet period that must elapse before a signal is emitted.
  final Duration interval;

  final StreamController<void> _controller = StreamController<void>.broadcast();
  Timer? _timer;

  /// Broadcast stream of coalesced signals.
  Stream<void> get stream => _controller.stream;

  /// Records one change; repeated calls inside [interval] collapse into one.
  void add() {
    if (_controller.isClosed) return;
    _timer?.cancel();
    _timer = Timer(interval, _emit);
  }

  void _emit() {
    _timer = null;
    if (!_controller.isClosed) _controller.add(null);
  }

  /// Cancels any pending signal and closes [stream].
  Future<void> dispose() async {
    _timer?.cancel();
    _timer = null;
    await _controller.close();
  }
}

/// Realtime subscription on `study_documents` scoped to one user.
///
/// Wraps a Supabase Realtime channel filtered by `uid=eq.<uid>` and exposes
/// [changes], a debounced stream that fires whenever one of the user's rows is
/// inserted, updated or deleted (on any device, including this one).
///
/// It follows the auth session: while signed out it does nothing, after
/// sign-in it subscribes for the new uid, and when the channel errors, times
/// out or closes it re-subscribes with exponential backoff. The Realtime
/// client also rejoins channels after a socket reconnect; the retry covers the
/// cases where it reports an error instead.
///
/// The row-level security policies in `supabase/migrations/002_study_documents.sql`
/// already scope what a subscriber may see, and `003_realtime.sql` adds the
/// table to the `supabase_realtime` publication.
class StudyRealtime {
  StudyRealtime(
    this._client, {
    Duration debounce = const Duration(milliseconds: 400),
  }) : _debouncer = ChangeDebouncer(interval: debounce) {
    _authSubscription = _client.auth.onAuthStateChange.listen(_onAuthState);
    unawaited(_resubscribe());
  }

  /// Table watched for changes; mirrors `SupabaseStudyDataSource.table`.
  static const String table = 'study_documents';

  /// First retry delay after a channel error; doubles up to [_retryMax].
  static const Duration _retryBase = Duration(seconds: 1);
  static const Duration _retryMax = Duration(seconds: 30);

  final SupabaseClient _client;
  final ChangeDebouncer _debouncer;

  StreamSubscription<AuthState>? _authSubscription;
  RealtimeChannel? _channel;
  Timer? _retryTimer;
  String? _uid;
  int _attempt = 0;
  int _generation = 0;
  bool _subscribed = false;
  bool _disposed = false;

  /// Debounced notifications for inserts, updates and deletes on this user's
  /// rows. Emits nothing while signed out.
  Stream<void> get changes => _debouncer.stream;

  void _onAuthState(AuthState state) {
    // Token refreshes and other events for the same user keep the channel.
    if (state.session?.user.id == _uid) return;
    _attempt = 0;
    unawaited(_resubscribe());
  }

  /// Tears the current channel down (if any) and subscribes for the signed-in
  /// user. Concurrent calls are ordered by [_generation]: only the newest one
  /// may create a channel.
  Future<void> _resubscribe() async {
    final generation = ++_generation;
    _retryTimer?.cancel();
    _retryTimer = null;

    final uid = _client.auth.currentUser?.id;
    _uid = uid;

    final previous = _channel;
    _channel = null;
    _subscribed = false;
    if (previous != null) {
      try {
        await _client.removeChannel(previous);
      } on Object {
        // Already closed; nothing left to release.
      }
    }

    if (_disposed || generation != _generation || uid == null) return;
    // The session may have changed while the old channel was leaving.
    if (_client.auth.currentUser?.id != uid) return;

    final channel = _client.channel('$table:$uid');
    channel.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: table,
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'uid',
        value: uid,
      ),
      callback: (_) => _debouncer.add(),
    );
    _channel = channel;
    try {
      channel.subscribe((status, _) => _onStatus(channel, status));
    } on Object {
      _scheduleRetry();
    }
  }

  void _onStatus(RealtimeChannel channel, RealtimeSubscribeStatus status) {
    // Ignore callbacks from channels we already replaced or removed.
    if (_disposed || !identical(channel, _channel)) return;
    if (status == RealtimeSubscribeStatus.subscribed) {
      // A rejoin (socket reconnect or retry) may have missed changes, so ask
      // listeners to reload once the subscription is live again.
      final rejoined = _subscribed || _attempt > 0;
      _subscribed = true;
      _attempt = 0;
      if (rejoined) _debouncer.add();
    } else {
      _subscribed = false;
      _scheduleRetry();
    }
  }

  void _scheduleRetry() {
    if (_disposed || _retryTimer != null) return;
    if (_client.auth.currentUser == null) return;
    final delay = _backoff(_attempt);
    _attempt++;
    _retryTimer = Timer(delay, () {
      _retryTimer = null;
      if (_disposed) return;
      unawaited(_resubscribe());
    });
  }

  Duration _backoff(int attempt) {
    final exponent = attempt < 0 ? 0 : (attempt > 5 ? 5 : attempt);
    final millis = _retryBase.inMilliseconds * (1 << exponent);
    final maxMillis = _retryMax.inMilliseconds;
    return Duration(milliseconds: millis > maxMillis ? maxMillis : millis);
  }

  /// Leaves the channel and releases the auth listener and [changes].
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _generation++;
    _retryTimer?.cancel();
    _retryTimer = null;

    final auth = _authSubscription;
    _authSubscription = null;
    await auth?.cancel();

    final channel = _channel;
    _channel = null;
    _uid = null;
    if (channel != null) {
      try {
        await _client.removeChannel(channel);
      } on Object {
        // Already closed; nothing left to release.
      }
    }
    await _debouncer.dispose();
  }
}
