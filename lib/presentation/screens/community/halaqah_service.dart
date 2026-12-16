import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/date_utils.dart';
import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/profile_strings.dart';
import 'halaqah_models.dart';

/// Supabase access for halaqah (study circles).
///
/// RLS on `halaqahs` / `halaqah_members` limits every query to circles the
/// caller belongs to; joining goes through the `join_halaqah` RPC and progress
/// through `halaqah_progress`, which never exposes raw study documents.
class HalaqahService {
  HalaqahService(this._client);

  final SupabaseClient _client;

  String? get uid => _client.auth.currentUser?.id;

  static const String _circleColumns =
      'id, name, owner_id, invite_code, goal_verses, start_date, end_date, created_at';

  Future<List<Halaqah>> loadMine() async {
    final rows = await _client
        .from('halaqahs')
        .select(_circleColumns)
        .order('created_at', ascending: false);
    return rows.map(Halaqah.fromRow).toList(growable: false);
  }

  /// Member count per circle, keyed by halaqah id. RLS only returns rows of
  /// circles the caller can already see.
  Future<Map<String, int>> memberCounts() async {
    final rows = await _client.from('halaqah_members').select('halaqah_id');
    final counts = <String, int>{};
    for (final row in rows) {
      final id = row['halaqah_id'] as String?;
      if (id == null) continue;
      counts[id] = (counts[id] ?? 0) + 1;
    }
    return counts;
  }

  /// Creates a circle and returns it (the database trigger adds the owner as
  /// its first member). Retries when the random invite code collides.
  Future<Halaqah> create({
    required String name,
    int goalVerses = 0,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final owner = uid;
    if (owner == null) throw StateError('Sign in required');
    PostgrestException? lastCollision;
    for (var attempt = 0; attempt < 4; attempt++) {
      try {
        final row = await _client
            .from('halaqahs')
            .insert(<String, dynamic>{
              'name': name.trim(),
              'owner_id': owner,
              'invite_code': generateInviteCode(),
              'goal_verses': goalVerses < 0 ? 0 : goalVerses,
              'start_date': startDate == null ? null : dayKey(startDate),
              'end_date': endDate == null ? null : dayKey(endDate),
            })
            .select(_circleColumns)
            .single();
        return Halaqah.fromRow(row);
      } on PostgrestException catch (error) {
        if (error.code != '23505') rethrow;
        lastCollision = error;
      }
    }
    throw lastCollision ?? StateError('Could not generate an invite code');
  }

  /// Joins the circle with [code] and returns its id.
  Future<String> join(String code) async {
    final id = await _client.rpc(
      'join_halaqah',
      params: <String, dynamic>{'code': normalizeInviteCode(code)},
    );
    return id as String;
  }

  Future<List<HalaqahMember>> loadMembers(String halaqahId) async {
    final rows = await _client
        .from('halaqah_members')
        .select('halaqah_id, user_id, role, joined_at')
        .eq('halaqah_id', halaqahId)
        .order('joined_at');
    return rows.map(HalaqahMember.fromRow).toList(growable: false);
  }

  Future<List<HalaqahProgress>> loadProgress(String halaqahId) async {
    final rows = await _client.rpc(
      'halaqah_progress',
      params: <String, dynamic>{'halaqah_id': halaqahId},
    );
    return (rows as List<dynamic>)
        .map((row) => HalaqahProgress.fromRow(Map<String, dynamic>.from(row as Map)))
        .toList(growable: false);
  }

  Future<void> leave(String halaqahId) async {
    final member = uid;
    if (member == null) throw StateError('Sign in required');
    await _client
        .from('halaqah_members')
        .delete()
        .eq('halaqah_id', halaqahId)
        .eq('user_id', member);
  }

  Future<void> delete(Halaqah halaqah) =>
      _client.from('halaqahs').delete().eq('id', halaqah.id);
}

/// A user-facing message for a halaqah failure, including the not-yet-migrated
/// case (missing table or RPC) so the screen can explain what to run.
String halaqahErrorMessage(Object error, NoorStrings strings) {
  if (error is PostgrestException) {
    final code = error.code ?? '';
    if (code == '42P01' ||
        code == 'PGRST205' ||
        code == '42883' ||
        code == 'PGRST202') {
      return strings.profile('halaqah.migrationMissing');
    }
    if (code == '42501') return strings.profile('halaqah.denied');
    final message = error.message.toLowerCase();
    if (message.contains('no circle uses that code')) {
      return strings.profile('halaqah.joinInvalid');
    }
    return error.message;
  }
  return error.toString();
}
