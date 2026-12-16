import 'dart:math';

/// One row of `public.halaqahs`: a study circle with a shared goal.
class Halaqah {
  const Halaqah({
    required this.id,
    required this.name,
    required this.ownerId,
    required this.inviteCode,
    this.goalVerses = 0,
    this.startDate,
    this.endDate,
    this.createdAt,
  });

  final String id;
  final String name;
  final String ownerId;
  final String inviteCode;
  final int goalVerses;
  final DateTime? startDate;
  final DateTime? endDate;
  final DateTime? createdAt;

  bool isOwner(String uid) => ownerId == uid;

  static Halaqah fromRow(Map<String, dynamic> row) => Halaqah(
        id: row['id'] as String,
        name: row['name'] as String? ?? '',
        ownerId: row['owner_id'] as String? ?? '',
        inviteCode: row['invite_code'] as String? ?? '',
        goalVerses: (row['goal_verses'] as num?)?.toInt() ?? 0,
        startDate: DateTime.tryParse(row['start_date'] as String? ?? ''),
        endDate: DateTime.tryParse(row['end_date'] as String? ?? ''),
        createdAt: DateTime.tryParse(row['created_at'] as String? ?? ''),
      );
}

/// One row of `public.halaqah_members`.
class HalaqahMember {
  const HalaqahMember({
    required this.halaqahId,
    required this.userId,
    this.role = 'member',
    this.joinedAt,
  });

  final String halaqahId;
  final String userId;
  final String role;
  final DateTime? joinedAt;

  bool get isOwner => role == 'owner';

  static HalaqahMember fromRow(Map<String, dynamic> row) => HalaqahMember(
        halaqahId: row['halaqah_id'] as String? ?? '',
        userId: row['user_id'] as String? ?? '',
        role: row['role'] as String? ?? 'member',
        joinedAt: DateTime.tryParse(row['joined_at'] as String? ?? ''),
      );
}

/// One row of the `halaqah_progress` RPC: an aggregate per member.
class HalaqahProgress {
  const HalaqahProgress({
    required this.userId,
    this.versesRead = 0,
    this.lastActive,
  });

  final String userId;
  final int versesRead;
  final DateTime? lastActive;

  static HalaqahProgress fromRow(Map<String, dynamic> row) => HalaqahProgress(
        userId: row['user_id'] as String? ?? '',
        versesRead: (row['verses_read'] as num?)?.toInt() ?? 0,
        lastActive: DateTime.tryParse(row['last_active'] as String? ?? ''),
      );
}

/// Invite-code alphabet without look-alike characters (no I, O, 0 or 1), so a
/// code read aloud or copied by hand stays unambiguous.
const String inviteCodeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

/// Random invite code, e.g. `K7QMA2XP`. Pass [random] for deterministic tests.
String generateInviteCode({Random? random, int length = 8}) {
  final rng = random ?? Random.secure();
  final buffer = StringBuffer();
  for (var i = 0; i < length; i++) {
    buffer.write(inviteCodeAlphabet[rng.nextInt(inviteCodeAlphabet.length)]);
  }
  return buffer.toString();
}

/// What the user typed, cleaned up: trimmed, uppercased, separators removed.
String normalizeInviteCode(String raw) =>
    raw.trim().toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');

/// 0..1 fraction of the group goal reached; 0 when no goal is set.
double halaqahGoalProgress(int versesRead, int goalVerses) {
  if (goalVerses <= 0 || versesRead <= 0) return 0;
  return (versesRead / goalVerses).clamp(0.0, 1.0);
}

/// Short, stable label for an account id (names live in `auth.users`).
String shortUserId(String id) => id.length <= 8 ? id : id.substring(0, 8);
