import 'halaqah_models.dart' show generateInviteCode, normalizeInviteCode, shortUserId;

/// How one para of a group Khatm is doing.
enum KhatmParaStatus { open, claimed, completed }

KhatmParaStatus khatmStatusFrom(Object? value) => switch (value) {
      'completed' => KhatmParaStatus.completed,
      'claimed' => KhatmParaStatus.claimed,
      _ => KhatmParaStatus.open,
    };

/// One row of `public.khatm_groups`.
class KhatmGroup {
  const KhatmGroup({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.inviteCode,
    this.createdAt,
    this.completedAt,
  });

  final String id;
  final String ownerId;
  final String name;
  final String inviteCode;
  final DateTime? createdAt;
  final DateTime? completedAt;

  bool isOwner(String? uid) => uid != null && ownerId == uid;

  bool get isComplete => completedAt != null;

  static KhatmGroup fromRow(Map<String, dynamic> row) => KhatmGroup(
        id: row['id'] as String,
        ownerId: row['owner_id'] as String? ?? '',
        name: row['name'] as String? ?? '',
        inviteCode: row['invite_code'] as String? ?? '',
        createdAt: DateTime.tryParse(row['created_at'] as String? ?? ''),
        completedAt: DateTime.tryParse(row['completed_at'] as String? ?? ''),
      );
}

/// One row of `public.khatm_members`.
class KhatmMember {
  const KhatmMember({
    required this.groupId,
    required this.userId,
    this.role = 'member',
    this.joinedAt,
  });

  final String groupId;
  final String userId;
  final String role;
  final DateTime? joinedAt;

  bool get isOwner => role == 'owner';

  static KhatmMember fromRow(Map<String, dynamic> row) => KhatmMember(
        groupId: row['group_id'] as String? ?? '',
        userId: row['user_id'] as String? ?? '',
        role: row['role'] as String? ?? 'member',
        joinedAt: DateTime.tryParse(row['joined_at'] as String? ?? ''),
      );
}

/// One row of `public.khatm_assignments`: who holds para [paraNo].
class KhatmAssignment {
  const KhatmAssignment({
    required this.groupId,
    required this.paraNo,
    this.userId,
    this.status = KhatmParaStatus.open,
    this.completedAt,
  });

  final String groupId;
  final int paraNo;
  final String? userId;
  final KhatmParaStatus status;
  final DateTime? completedAt;

  bool isMine(String? uid) => uid != null && userId == uid;

  static KhatmAssignment fromRow(Map<String, dynamic> row) => KhatmAssignment(
        groupId: row['group_id'] as String? ?? '',
        paraNo: (row['para_no'] as num?)?.toInt() ?? 0,
        userId: row['user_id'] as String?,
        status: khatmStatusFrom(row['status']),
        completedAt: DateTime.tryParse(row['completed_at'] as String? ?? ''),
      );
}

/// One row of the `khatm_progress` RPC.
class KhatmProgress {
  const KhatmProgress({
    required this.memberId,
    this.claimedCount = 0,
    this.completedCount = 0,
  });

  final String memberId;
  final int claimedCount;
  final int completedCount;

  static KhatmProgress fromRow(Map<String, dynamic> row) => KhatmProgress(
        memberId: row['member_id'] as String? ?? '',
        claimedCount: (row['claimed_count'] as num?)?.toInt() ?? 0,
        completedCount: (row['completed_count'] as num?)?.toInt() ?? 0,
      );
}

/// Number of paras in a full Khatm.
const int khatmParaCount = 30;

/// Round-robin split of the 30 paras, matching `split_khatm_paras` in the
/// database (members in join order). Empty when there are no members.
Map<String, List<int>> splitKhatmParas(
  List<String> memberIds, {
  int paras = khatmParaCount,
}) {
  final result = <String, List<int>>{
    for (final id in memberIds) id: <int>[],
  };
  if (memberIds.isEmpty || paras <= 0) return result;
  for (var para = 1; para <= paras; para++) {
    result[memberIds[(para - 1) % memberIds.length]]!.add(para);
  }
  return result;
}

/// Paras marked complete.
int khatmCompletedCount(Iterable<KhatmAssignment> assignments) =>
    assignments.where((item) => item.status == KhatmParaStatus.completed).length;

/// Paras claimed but not yet complete.
int khatmClaimedCount(Iterable<KhatmAssignment> assignments) =>
    assignments.where((item) => item.status == KhatmParaStatus.claimed).length;

/// 0..1 share of the 30 paras completed.
double khatmCompletion(Iterable<KhatmAssignment> assignments) =>
    (khatmCompletedCount(assignments) / khatmParaCount).clamp(0.0, 1.0);

/// Short label for an account id, matching the halaqah screens.
String khatmMemberLabel(String id) => shortUserId(id);

/// Re-exported so the screens use one helper set for codes.
String khatmInviteCode() => generateInviteCode();

String khatmNormalizeCode(String raw) => normalizeInviteCode(raw);
