import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/l10n/khatm_strings.dart';
import '../../../core/l10n/noor_l10n.dart';
import 'khatm_models.dart';

/// Supabase access for Group Khatm.
///
/// Row level security in `supabase/migrations/006_group_khatm.sql` limits
/// every query to groups the caller belongs to; joining, claiming, completing
/// and splitting go through security-definer RPCs, so the tables themselves
/// stay read-only for clients.
class KhatmService {
  KhatmService(this._client);

  final SupabaseClient _client;

  String? get uid => _client.auth.currentUser?.id;

  static const String _groupColumns =
      'id, owner_id, name, invite_code, created_at, completed_at';

  Future<List<KhatmGroup>> loadMine() async {
    final rows = await _client
        .from('khatm_groups')
        .select(_groupColumns)
        .order('created_at', ascending: false);
    return rows.map(KhatmGroup.fromRow).toList(growable: false);
  }

  /// Creates a group; the database trigger adds the owner and the 30 paras.
  Future<KhatmGroup> create(String name) async {
    final owner = uid;
    if (owner == null) throw StateError('Sign in required');
    PostgrestException? lastCollision;
    for (var attempt = 0; attempt < 4; attempt++) {
      try {
        final row = await _client
            .from('khatm_groups')
            .insert(<String, dynamic>{
              'owner_id': owner,
              'name': name.trim(),
              'invite_code': khatmInviteCode(),
            })
            .select(_groupColumns)
            .single();
        return KhatmGroup.fromRow(row);
      } on PostgrestException catch (error) {
        if (error.code != '23505') rethrow;
        lastCollision = error;
      }
    }
    throw lastCollision ?? StateError('Could not generate an invite code');
  }

  /// Joins the group with [code] and returns its id.
  Future<String> join(String code) async {
    final id = await _client.rpc(
      'join_khatm',
      params: <String, dynamic>{'code': khatmNormalizeCode(code)},
    );
    return id as String;
  }

  Future<List<KhatmMember>> loadMembers(String groupId) async {
    final rows = await _client
        .from('khatm_members')
        .select('group_id, user_id, role, joined_at')
        .eq('group_id', groupId)
        .order('joined_at');
    return rows.map(KhatmMember.fromRow).toList(growable: false);
  }

  Future<List<KhatmAssignment>> loadAssignments(String groupId) async {
    final rows = await _client
        .from('khatm_assignments')
        .select('group_id, para_no, user_id, status, completed_at')
        .eq('group_id', groupId)
        .order('para_no');
    return rows.map(KhatmAssignment.fromRow).toList(growable: false);
  }

  Future<List<KhatmProgress>> loadProgress(String groupId) async {
    final rows = await _client.rpc(
      'khatm_progress',
      params: <String, dynamic>{'p_group': groupId},
    );
    return (rows as List<dynamic>)
        .map((row) => KhatmProgress.fromRow(Map<String, dynamic>.from(row as Map)))
        .toList(growable: false);
  }

  Future<void> claim(String groupId, int para) => _client.rpc(
        'claim_khatm_para',
        params: <String, dynamic>{'p_group': groupId, 'p_para': para},
      );

  Future<void> complete(String groupId, int para) => _client.rpc(
        'complete_khatm_para',
        params: <String, dynamic>{'p_group': groupId, 'p_para': para},
      );

  Future<void> reopen(String groupId, int para) => _client.rpc(
        'reopen_khatm_para',
        params: <String, dynamic>{'p_group': groupId, 'p_para': para},
      );

  Future<void> assign(String groupId, int para, String? userId) => _client.rpc(
        'assign_khatm_para',
        params: <String, dynamic>{
          'p_group': groupId,
          'p_para': para,
          'p_user': userId,
        },
      );

  Future<void> splitEvenly(String groupId) => _client.rpc(
        'split_khatm_paras',
        params: <String, dynamic>{'p_group': groupId},
      );

  Future<void> leave(String groupId) async {
    final member = uid;
    if (member == null) throw StateError('Sign in required');
    await _client
        .from('khatm_members')
        .delete()
        .eq('group_id', groupId)
        .eq('user_id', member);
  }

  Future<void> delete(KhatmGroup group) =>
      _client.from('khatm_groups').delete().eq('id', group.id);

  /// Realtime channel for one group's board. The caller removes it with
  /// [unwatch] when the screen closes.
  RealtimeChannel watch(String groupId, {required void Function() onChange}) {
    final channel = _client.channel('khatm:$groupId');
    channel.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'khatm_assignments',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'group_id',
        value: groupId,
      ),
      callback: (_) => onChange(),
    );
    channel.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'khatm_groups',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'id',
        value: groupId,
      ),
      callback: (_) => onChange(),
    );
    channel.subscribe();
    return channel;
  }

  Future<void> unwatch(RealtimeChannel channel) => _client.removeChannel(channel);
}

/// A user-facing message for a Khatm failure, including the not-yet-migrated
/// case so the screen can explain what to run.
String khatmErrorMessage(Object error, NoorStrings strings) {
  if (error is PostgrestException) {
    final code = error.code ?? '';
    if (code == '42P01' ||
        code == 'PGRST205' ||
        code == '42883' ||
        code == 'PGRST202') {
      return strings.khatm('khatm.migrationMissing');
    }
    if (code == '42501') return strings.khatm('khatm.denied');
    final message = error.message.toLowerCase();
    if (message.contains('no khatm uses that code')) {
      return strings.khatm('khatm.joinInvalid');
    }
    if (message.contains('only the owner')) return strings.khatm('khatm.ownerOnly');
    if (message.contains('not your para') ||
        message.contains('not available') ||
        message.contains('not a member')) {
      return strings.khatm('khatm.paraUnavailable');
    }
    return error.message;
  }
  return error.toString();
}
