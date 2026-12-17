import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/phase4_strings.dart';
import 'dua_board_models.dart';

/// Supabase access for the dua request board.
///
/// RLS in `supabase/migrations/008_dua_board.sql` limits reads to visible
/// posts that the viewer has not blocked; Ameen, reports and moderation go
/// through security-definer RPCs.
class DuaBoardService {
  DuaBoardService(this._client);

  final SupabaseClient _client;

  String? get uid => _client.auth.currentUser?.id;

  static const String _columns =
      'id, author_id, body, anonymous, status, ameen_count, created_at';

  Future<List<DuaPost>> loadPosts({bool hiddenOnly = false}) async {
    final rows = await _client
        .from('dua_posts')
        .select(_columns)
        .eq('status', hiddenOnly ? 'hidden' : 'visible')
        .order('created_at', ascending: false)
        .limit(60);
    return rows.map(DuaPost.fromRow).toList(growable: false);
  }

  /// Post ids the viewer has said Ameen to (RLS returns only their rows).
  Future<Set<String>> loadMyAmeens() async {
    final rows = await _client.from('dua_ameens').select('post_id');
    return <String>{
      for (final row in rows)
        if (row['post_id'] is String) row['post_id'] as String,
    };
  }

  Future<DuaPost> addPost({required String body, required bool anonymous}) async {
    final author = uid;
    if (author == null) throw StateError('Sign in required');
    final row = await _client
        .from('dua_posts')
        .insert(<String, dynamic>{
          'author_id': author,
          'body': body.trim(),
          'anonymous': anonymous,
        })
        .select(_columns)
        .single();
    return DuaPost.fromRow(row);
  }

  Future<int> toggleAmeen(String postId) async {
    final total = await _client.rpc(
      'toggle_dua_ameen',
      params: <String, dynamic>{'p_post': postId},
    );
    return (total as num?)?.toInt() ?? 0;
  }

  Future<void> report(String postId, String reason) => _client.rpc(
        'report_dua_post',
        params: <String, dynamic>{'p_post': postId, 'p_reason': reason},
      );

  Future<void> deletePost(String postId) =>
      _client.from('dua_posts').delete().eq('id', postId);

  Future<Set<String>> loadBlocks() async {
    final rows = await _client.from('dua_blocks').select('blocked_id');
    return <String>{
      for (final row in rows)
        if (row['blocked_id'] is String) row['blocked_id'] as String,
    };
  }

  Future<void> block(String userId) async {
    final blocker = uid;
    if (blocker == null) throw StateError('Sign in required');
    await _client.from('dua_blocks').insert(<String, dynamic>{
      'blocker_id': blocker,
      'blocked_id': userId,
    });
  }

  Future<void> unblock(String userId) async {
    final blocker = uid;
    if (blocker == null) throw StateError('Sign in required');
    await _client
        .from('dua_blocks')
        .delete()
        .eq('blocker_id', blocker)
        .eq('blocked_id', userId);
  }

  Future<bool> isModerator() async {
    final rows = await _client.from('dua_moderators').select('user_id').limit(1);
    return rows.isNotEmpty;
  }

  Future<void> setStatus(String postId, String status) => _client.rpc(
        'set_dua_status',
        params: <String, dynamic>{'p_post': postId, 'p_status': status},
      );
}

/// A user-facing message for a dua board failure.
String duaBoardErrorMessage(Object error, NoorStrings strings) {
  if (error is PostgrestException) {
    final code = error.code ?? '';
    if (code == '42P01' ||
        code == 'PGRST205' ||
        code == '42883' ||
        code == 'PGRST202') {
      return strings.p4('dua.migrationMissing');
    }
    if (code == '42501') return strings.p4('dua.denied');
    final message = error.message.toLowerCase();
    if (message.contains('daily post limit')) return strings.p4('dua.limitReached');
    if (message.contains('only moderators')) return strings.p4('dua.moderatorOnly');
    if (message.contains('not available') || message.contains('not found')) {
      return strings.p4('dua.unavailable');
    }
    return error.message;
  }
  return error.toString();
}
