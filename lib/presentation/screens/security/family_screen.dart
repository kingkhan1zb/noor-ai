import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/date_utils.dart';
import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/profile_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/quran_models.dart';
import '../../../state/study_controller.dart';
import '../../widgets/noor_ornaments.dart';

/// One row of `public.family_links`: a teacher/student relationship.
class FamilyLink {
  const FamilyLink({
    required this.id,
    required this.teacherId,
    required this.studentId,
    required this.status,
    this.createdAt,
  });

  final String id;
  final String teacherId;
  final String studentId;
  final String status;
  final DateTime? createdAt;

  bool isTeacher(String uid) => teacherId == uid;
  bool isStudent(String uid) => studentId == uid;
  bool get isPending => status == 'pending';
  bool get isAccepted => status == 'accepted';
  bool get isDeclined => status == 'declined';

  String otherId(String uid) => uid == teacherId ? studentId : teacherId;

  static FamilyLink fromRow(Map<String, dynamic> row) => FamilyLink(
        id: row['id'] as String,
        teacherId: row['teacher_id'] as String,
        studentId: row['student_id'] as String,
        status: row['status'] as String? ?? 'pending',
        createdAt: DateTime.tryParse(row['created_at'] as String? ?? ''),
      );
}

/// One ayah reference attached to an assignment, stored as `{surah, ayah}`.
class AyahRef {
  const AyahRef({required this.surah, required this.ayah});

  final int surah;
  final int ayah;

  String get label => '$surah:$ayah';

  Map<String, dynamic> toJson() => <String, dynamic>{'surah': surah, 'ayah': ayah};

  static AyahRef? fromJson(Object? value) {
    if (value is! Map) return null;
    final surah = (value['surah'] as num?)?.toInt();
    final ayah = (value['ayah'] as num?)?.toInt();
    if (surah == null || ayah == null) return null;
    return AyahRef(surah: surah, ayah: ayah);
  }

  @override
  bool operator ==(Object other) =>
      other is AyahRef && other.surah == surah && other.ayah == ayah;

  @override
  int get hashCode => Object.hash(surah, ayah);
}

/// One row of `public.assignments`: work a teacher set for a student.
class Assignment {
  const Assignment({
    required this.id,
    required this.teacherId,
    required this.studentId,
    required this.title,
    this.detail = '',
    this.refs = const <AyahRef>[],
    this.status = 'assigned',
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String teacherId;
  final String studentId;
  final String title;
  final String detail;
  final List<AyahRef> refs;
  final String status;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  static const List<String> statuses = <String>['assigned', 'in_progress', 'done'];

  bool isTeacher(String uid) => teacherId == uid;
  bool isStudent(String uid) => studentId == uid;

  static Assignment fromRow(Map<String, dynamic> row) {
    final rawRefs = row['refs'];
    final refs = rawRefs is List
        ? rawRefs.map(AyahRef.fromJson).whereType<AyahRef>().toList(growable: false)
        : const <AyahRef>[];
    return Assignment(
      id: row['id'] as String,
      teacherId: row['teacher_id'] as String,
      studentId: row['student_id'] as String,
      title: row['title'] as String? ?? '',
      detail: row['detail'] as String? ?? '',
      refs: refs,
      status: row['status'] as String? ?? 'assigned',
      createdAt: DateTime.tryParse(row['created_at'] as String? ?? ''),
      updatedAt: DateTime.tryParse(row['updated_at'] as String? ?? ''),
    );
  }
}

/// One row of `public.assignment_comments`.
class AssignmentComment {
  const AssignmentComment({
    required this.id,
    required this.assignmentId,
    required this.authorId,
    required this.body,
    this.createdAt,
  });

  final String id;
  final String assignmentId;
  final String authorId;
  final String body;
  final DateTime? createdAt;

  static AssignmentComment fromRow(Map<String, dynamic> row) => AssignmentComment(
        id: row['id'] as String,
        assignmentId: row['assignment_id'] as String? ?? '',
        authorId: row['author_id'] as String? ?? '',
        body: row['body'] as String? ?? '',
        createdAt: DateTime.tryParse(row['created_at'] as String? ?? ''),
      );
}

/// Read-only summary of a linked student's study documents.
///
/// Only the collections a teacher needs are counted; the raw rows never leave
/// this screen. Pure so it can be unit-tested without a backend.
class StudentProgress {
  const StudentProgress({
    required this.versesRead,
    required this.readingStreak,
    required this.memorizedVerses,
    required this.hifzPlans,
    this.lastActive,
  });

  final int versesRead;
  final int readingStreak;
  final int memorizedVerses;
  final int hifzPlans;
  final DateTime? lastActive;

  bool get isEmpty =>
      versesRead == 0 && memorizedVerses == 0 && hifzPlans == 0 && lastActive == null;

  /// Builds the summary from `study_documents` rows
  /// (`collection`, `doc_id`, `data`, `updated_at`).
  factory StudentProgress.fromRows(
    List<Map<String, dynamic>> rows, {
    DateTime? now,
  }) {
    var verses = 0;
    final activeDays = <String>{};
    var memorized = 0;
    var plans = 0;
    DateTime? lastActive;
    void touch(DateTime? value) {
      if (value != null && (lastActive == null || value.isAfter(lastActive!))) {
        lastActive = value;
      }
    }

    for (final row in rows) {
      final collection = row['collection'] as String? ?? '';
      final raw = row['data'];
      final data = raw is Map ? Map<String, dynamic>.from(raw) : const <String, dynamic>{};
      touch(DateTime.tryParse(row['updated_at'] as String? ?? ''));
      if (collection == 'readingLog') {
        final count = (data['verses'] as num?)?.toInt() ?? 0;
        if (count <= 0) continue;
        verses += count;
        final day = data['date'] as String? ?? row['doc_id'] as String? ?? '';
        if (day.isNotEmpty) activeDays.add(day);
      } else if (collection == 'memorizedVerses') {
        memorized++;
      } else if (collection == 'hifzPlans') {
        if (data['active'] as bool? ?? true) plans++;
      } else if (collection == 'readingProgress') {
        touch(DateTime.tryParse(data['updatedAt'] as String? ?? ''));
      }
    }

    return StudentProgress(
      versesRead: verses,
      readingStreak: readingStreakFor(activeDays, now ?? DateTime.now()),
      memorizedVerses: memorized,
      hifzPlans: plans,
      lastActive: lastActive,
    );
  }

  /// Consecutive days with reading, ending today or yesterday.
  static int readingStreakFor(Set<String> days, DateTime now) {
    if (days.isEmpty) return 0;
    var cursor = startOfDay(now);
    if (!days.contains(dayKey(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    var streak = 0;
    while (days.contains(dayKey(cursor))) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }
}

/// Supabase access for family links. RLS on `family_links` limits every query
/// to rows where the caller is the teacher or the student, and the
/// `invite_student` RPC resolves an email without exposing `auth.users`.
class FamilyService {
  FamilyService(this._client);

  final SupabaseClient _client;

  String? get uid => _client.auth.currentUser?.id;

  Future<List<FamilyLink>> loadLinks() async {
    final rows = await _client
        .from('family_links')
        .select('id, teacher_id, student_id, status, created_at')
        .order('created_at', ascending: false);
    return rows.map(FamilyLink.fromRow).toList(growable: false);
  }

  Future<void> invite(String email) => _client.rpc(
        'invite_student',
        params: <String, dynamic>{'email': email.trim()},
      );

  Future<void> answer(FamilyLink link, String status) => _client
      .from('family_links')
      .update(<String, dynamic>{'status': status})
      .eq('id', link.id);

  Future<void> remove(FamilyLink link) =>
      _client.from('family_links').delete().eq('id', link.id);

  Future<StudentProgress> progressFor(String studentId) async {
    final rows = await _client
        .from('study_documents')
        .select('collection, doc_id, data, updated_at')
        .eq('uid', studentId);
    return StudentProgress.fromRows(rows);
  }

  // ── Assignments ─────────────────────────────────────────────────────────

  static const String _assignmentColumns =
      'id, teacher_id, student_id, title, detail, refs, status, created_at, updated_at';

  Future<List<Assignment>> loadAssignments() async {
    final rows = await _client
        .from('assignments')
        .select(_assignmentColumns)
        .order('created_at', ascending: false);
    return rows.map(Assignment.fromRow).toList(growable: false);
  }

  Future<void> createAssignment({
    required String studentId,
    required String title,
    required String detail,
    required List<AyahRef> refs,
  }) async {
    final teacher = uid;
    if (teacher == null) throw StateError('Sign in required');
    await _client.from('assignments').insert(<String, dynamic>{
      'teacher_id': teacher,
      'student_id': studentId,
      'title': title.trim(),
      'detail': detail.trim(),
      'refs': refs.map((ref) => ref.toJson()).toList(growable: false),
    });
  }

  Future<void> setAssignmentStatus(Assignment assignment, String status) =>
      _client.from('assignments').update(<String, dynamic>{'status': status}).eq('id', assignment.id);

  Future<void> deleteAssignment(Assignment assignment) =>
      _client.from('assignments').delete().eq('id', assignment.id);

  Future<List<AssignmentComment>> loadComments(String assignmentId) async {
    final rows = await _client
        .from('assignment_comments')
        .select('id, assignment_id, author_id, body, created_at')
        .eq('assignment_id', assignmentId)
        .order('created_at');
    return rows.map(AssignmentComment.fromRow).toList(growable: false);
  }

  Future<void> addComment(String assignmentId, String body) async {
    final author = uid;
    if (author == null) throw StateError('Sign in required');
    await _client.from('assignment_comments').insert(<String, dynamic>{
      'assignment_id': assignmentId,
      'author_id': author,
      'body': body.trim(),
    });
  }
}

/// Teacher / family mode: invite a student by email, accept or decline
/// invites, and view a linked student's progress read-only.
class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key});

  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  final TextEditingController _inviteEmail = TextEditingController();

  FamilyService? _service;
  String? _uid;
  List<FamilyLink> _links = const <FamilyLink>[];
  List<Assignment> _assignments = const <Assignment>[];
  bool _loading = true;
  bool _assignmentsLoading = true;
  bool _inviting = false;
  String? _error;
  String? _assignmentError;

  @override
  void initState() {
    super.initState();
    try {
      final client = Supabase.instance.client;
      _service = FamilyService(client);
      _uid = client.auth.currentUser?.id;
    } on Object {
      _service = null;
    }
    _load();
    _loadAssignments();
  }

  @override
  void dispose() {
    _inviteEmail.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final service = _service;
    if (service == null || _uid == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final links = await service.loadLinks();
      if (!mounted) return;
      setState(() {
        _links = links;
        _loading = false;
      });
    } on PostgrestException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _friendly(error, context.strings);
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  String _friendly(
    PostgrestException error,
    NoorStrings strings, {
    String migrationKey = 'profile.familyMigrationMissing',
    String deniedKey = 'profile.familyDenied',
  }) {
    final code = error.code ?? '';
    if (code == '42P01' ||
        code == 'PGRST205' ||
        code == '42883' ||
        code == 'PGRST202') {
      return strings.profile(migrationKey);
    }
    if (code == '42501') return strings.profile(deniedKey);
    final message = error.message.toLowerCase();
    if (message.contains('no account')) {
      return strings.profile('profile.familyInviteMissing');
    }
    if (message.contains('cannot invite yourself')) {
      return strings.profile('profile.familyDenied');
    }
    if (message.contains('students may only change the status')) {
      return strings.profile('assignments.denied');
    }
    return error.message;
  }

  Future<void> _invite() async {
    final service = _service;
    final email = _inviteEmail.text.trim();
    if (service == null || email.isEmpty) return;
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _inviting = true);
    try {
      await service.invite(email);
      _inviteEmail.clear();
      messenger.showSnackBar(
        SnackBar(content: Text(strings.profile('profile.familyInviteSent'))),
      );
      await _load();
    } on PostgrestException catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${strings.profile('profile.familyInviteFailed')}: '
            '${_friendly(error, strings)}',
          ),
        ),
      );
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('${strings.profile('profile.familyInviteFailed')}: $error'),
        ),
      );
    } finally {
      if (mounted) setState(() => _inviting = false);
    }
  }

  Future<void> _answer(FamilyLink link, String status) async {
    final service = _service;
    if (service == null) return;
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await service.answer(link, status);
      await _load();
    } on PostgrestException catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text(_friendly(error, strings))),
      );
    } on Object catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  Future<void> _remove(FamilyLink link) async {
    final service = _service;
    if (service == null) return;
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.profile('profile.familyRemove')),
        content: Text(strings.profile('profile.familyRemoveConfirm')),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(strings.t('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(strings.profile('profile.familyRemove')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await service.remove(link);
      await _load();
    } on PostgrestException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(_friendly(error, strings))));
    } on Object catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  Future<void> _showProgress(FamilyLink link) async {
    final service = _service;
    if (service == null) return;
    final strings = context.strings;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.profile('profile.familyProgressTitle')),
        content: SizedBox(
          width: 420,
          child: FutureBuilder<StudentProgress>(
            future: service.progressFor(link.studentId),
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const SizedBox(
                  height: 120,
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snapshot.hasError) {
                final error = snapshot.error;
                final message = error is PostgrestException
                    ? _friendly(error, strings)
                    : error.toString();
                return Text('${strings.profile('profile.familyProgressFailed')}: $message');
              }
              final progress = snapshot.data;
              if (progress == null || progress.isEmpty) {
                return Text(strings.profile('profile.familyNoProgress'));
              }
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _ProgressRow(
                    icon: Icons.menu_book_outlined,
                    label: strings.profile('profile.familyVersesRead'),
                    value: '${progress.versesRead}',
                  ),
                  _ProgressRow(
                    icon: Icons.local_fire_department_outlined,
                    label: strings.profile('profile.familyStreak'),
                    value: strings
                        .profile('profile.familyDays')
                        .replaceAll('{count}', '${progress.readingStreak}'),
                  ),
                  _ProgressRow(
                    icon: Icons.psychology_outlined,
                    label: strings.profile('profile.familyHifz'),
                    value: '${progress.memorizedVerses}',
                  ),
                  _ProgressRow(
                    icon: Icons.flag_outlined,
                    label: strings.profile('profile.familyHifzPlans'),
                    value: '${progress.hifzPlans}',
                  ),
                  _ProgressRow(
                    icon: Icons.schedule_outlined,
                    label: strings.profile('profile.familyLastActive'),
                    value: progress.lastActive == null
                        ? strings.profile('profile.familyNever')
                        : formatDate(progress.lastActive!),
                  ),
                ],
              );
            },
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(strings.t('common.close')),
          ),
        ],
      ),
    );
  }

  // ── Assignments ─────────────────────────────────────────────────────────

  Future<void> _loadAssignments() async {
    final service = _service;
    if (service == null || _uid == null) {
      if (mounted) setState(() => _assignmentsLoading = false);
      return;
    }
    setState(() {
      _assignmentsLoading = true;
      _assignmentError = null;
    });
    try {
      final assignments = await service.loadAssignments();
      if (!mounted) return;
      setState(() {
        _assignments = assignments;
        _assignmentsLoading = false;
      });
    } on PostgrestException catch (error) {
      if (!mounted) return;
      setState(() {
        _assignmentsLoading = false;
        _assignmentError = _friendly(
          error,
          context.strings,
          migrationKey: 'assignments.migrationMissing',
          deniedKey: 'assignments.denied',
        );
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _assignmentsLoading = false;
        _assignmentError = error.toString();
      });
    }
  }

  Future<void> _assign(FamilyLink link) async {
    final service = _service;
    if (service == null) return;
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    final study = context.read<StudyController>();
    await study.loadQuran();
    if (!mounted) return;
    final draft = await showDialog<_AssignmentDraft>(
      context: context,
      builder: (_) => _AssignmentFormDialog(
        students: <_StudentOption>[
          _StudentOption(
            id: link.studentId,
            label: strings
                .profile('profile.familyAccount')
                .replaceAll('{id}', _short(link.studentId)),
          ),
        ],
        initialStudentId: link.studentId,
        surahs: study.quran.surahs,
      ),
    );
    if (draft == null) return;
    try {
      await service.createAssignment(
        studentId: draft.studentId,
        title: draft.title,
        detail: draft.detail,
        refs: draft.refs,
      );
      messenger.showSnackBar(
        SnackBar(content: Text(strings.profile('assignments.created'))),
      );
      await _loadAssignments();
    } on PostgrestException catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${strings.profile('assignments.createFailed')}: '
            '${_friendly(error, strings, migrationKey: 'assignments.migrationMissing', deniedKey: 'assignments.denied')}',
          ),
        ),
      );
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('${strings.profile('assignments.createFailed')}: $error'),
        ),
      );
    }
  }

  Future<void> _setAssignmentStatus(Assignment assignment, String status) async {
    final service = _service;
    if (service == null) return;
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await service.setAssignmentStatus(assignment, status);
      await _loadAssignments();
    } on PostgrestException catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${strings.profile('assignments.statusFailed')}: '
            '${_friendly(error, strings, migrationKey: 'assignments.migrationMissing', deniedKey: 'assignments.denied')}',
          ),
        ),
      );
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('${strings.profile('assignments.statusFailed')}: $error')),
      );
    }
  }

  Future<void> _openAssignment(Assignment assignment) async {
    final service = _service;
    final uid = _uid;
    if (service == null || uid == null) return;
    await showDialog<void>(
      context: context,
      builder: (_) => _AssignmentThreadDialog(
        assignment: assignment,
        service: service,
        uid: uid,
      ),
    );
    if (mounted) await _loadAssignments();
  }

  Future<void> _deleteAssignment(Assignment assignment) async {
    final service = _service;
    if (service == null) return;
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.profile('assignments.delete')),
        content: Text(strings.profile('assignments.deleteConfirm')),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(strings.t('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(strings.profile('assignments.delete')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await service.deleteAssignment(assignment);
      messenger.showSnackBar(
        SnackBar(content: Text(strings.profile('assignments.deleted'))),
      );
      await _loadAssignments();
    } on PostgrestException catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${strings.profile('assignments.deleteFailed')}: '
            '${_friendly(error, strings, migrationKey: 'assignments.migrationMissing', deniedKey: 'assignments.denied')}',
          ),
        ),
      );
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('${strings.profile('assignments.deleteFailed')}: $error')),
      );
    }
  }

  String _short(String id) => id.length <= 8 ? id : id.substring(0, 8);

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final theme = Theme.of(context);
    final uid = _uid;
    final incoming = uid == null
        ? const <FamilyLink>[]
        : _links.where((link) => link.isStudent(uid) && link.isPending).toList();
    final sent = uid == null
        ? const <FamilyLink>[]
        : _links.where((link) => link.isTeacher(uid) && link.isPending).toList();
    final accepted = uid == null
        ? const <FamilyLink>[]
        : _links.where((link) => link.isAccepted).toList();
    final declined = uid == null
        ? const <FamilyLink>[]
        : _links.where((link) => link.isDeclined).toList();
    return Scaffold(
      appBar: AppBar(title: Text(strings.profile('profile.familyTitle'))),
      body: NoorPage(
        scrollable: true,
        maxWidth: 640,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (_service == null || uid == null)
              SoftCard(child: Text(strings.profile('profile.familyUnavailable')))
            else ...<Widget>[
              SectionHeader(
                title: strings.profile('profile.familyInvite'),
                subtitle: strings.profile('profile.familySubtitle'),
              ),
              const SizedBox(height: 10),
              SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    TextField(
                      controller: _inviteEmail,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.done,
                      decoration: InputDecoration(
                        labelText: strings.profile('profile.familyInvite'),
                        hintText: strings.profile('profile.familyInviteHint'),
                        prefixIcon: const Icon(Icons.alternate_email_rounded),
                      ),
                      onSubmitted: (_) => _inviting ? null : _invite(),
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: FilledButton.icon(
                        onPressed: _inviting ? null : _invite,
                        icon: _inviting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.send_rounded, size: 18),
                        label: Text(strings.profile('profile.familyInviteSend')),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
            ],
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (_error != null) ...<Widget>[
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
              const SizedBox(height: 12),
            ],
            if (incoming.isNotEmpty) ...<Widget>[
              SectionHeader(title: strings.profile('profile.familyMyInvites')),
              const SizedBox(height: 10),
              for (final link in incoming) ...<Widget>[
                _LinkCard(
                  link: link,
                  title: strings.profile('profile.familyTeacher'),
                  subtitle: _accountLabel(strings, link.otherId(uid!)),
                  onAccept: () => _answer(link, 'accepted'),
                  onDecline: () => _answer(link, 'declined'),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 12),
            ],
            if (sent.isNotEmpty) ...<Widget>[
              SectionHeader(title: strings.profile('profile.familySentInvites')),
              const SizedBox(height: 10),
              for (final link in sent) ...<Widget>[
                _LinkCard(
                  link: link,
                  title: strings.profile('profile.familyStudent'),
                  subtitle: _accountLabel(strings, link.studentId),
                  onRemove: () => _remove(link),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 12),
            ],
            if (accepted.isNotEmpty) ...<Widget>[
              SectionHeader(title: strings.profile('profile.familyLinks')),
              const SizedBox(height: 10),
              for (final link in accepted) ...<Widget>[
                _LinkCard(
                  link: link,
                  title: link.isTeacher(uid!)
                      ? strings.profile('profile.familyStudent')
                      : strings.profile('profile.familyTeacher'),
                  subtitle: _accountLabel(strings, link.otherId(uid)),
                  onViewProgress: link.isTeacher(uid) ? () => _showProgress(link) : null,
                  onAssign: link.isTeacher(uid) ? () => _assign(link) : null,
                  onRemove: () => _remove(link),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 12),
            ],
            if (declined.isNotEmpty) ...<Widget>[
              SectionHeader(title: strings.profile('profile.familyStatusDeclined')),
              const SizedBox(height: 10),
              for (final link in declined) ...<Widget>[
                _LinkCard(
                  link: link,
                  title: link.isTeacher(uid!)
                      ? strings.profile('profile.familyStudent')
                      : strings.profile('profile.familyTeacher'),
                  subtitle: _accountLabel(strings, link.otherId(uid)),
                  onRemove: () => _remove(link),
                ),
                const SizedBox(height: 10),
              ],
            ],
            if (_service != null && uid != null) ...<Widget>[
              const SizedBox(height: 22),
              SectionHeader(
                title: strings.profile('assignments.title'),
                subtitle: strings.profile('assignments.subtitle'),
              ),
              const SizedBox(height: 10),
              if (_assignmentsLoading)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_assignmentError != null)
                SoftCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        _assignmentError!,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: _loadAssignments,
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: Text(strings.profile('assignments.retry')),
                      ),
                    ],
                  ),
                )
              else if (_assignments.isEmpty)
                SoftCard(child: Text(strings.profile('assignments.empty')))
              else
                for (final assignment in _assignments) ...<Widget>[
                  _AssignmentCard(
                    assignment: assignment,
                    uid: uid,
                    onOpen: () => _openAssignment(assignment),
                    onStatus: assignment.isStudent(uid)
                        ? (status) => _setAssignmentStatus(assignment, status)
                        : null,
                    onDelete: assignment.isTeacher(uid)
                        ? () => _deleteAssignment(assignment)
                        : null,
                  ),
                  const SizedBox(height: 10),
                ],
            ],
          ],
        ),
      ),
    );
  }

  String _accountLabel(NoorStrings strings, String id) =>
      strings.profile('profile.familyAccount').replaceAll('{id}', _short(id));
}

/// A compact card for one family link, with the actions valid for its state.
class _LinkCard extends StatelessWidget {
  const _LinkCard({
    required this.link,
    required this.title,
    required this.subtitle,
    this.onAccept,
    this.onDecline,
    this.onRemove,
    this.onViewProgress,
    this.onAssign,
  });

  final FamilyLink link;
  final String title;
  final String subtitle;
  final VoidCallback? onAccept;
  final VoidCallback? onDecline;
  final VoidCallback? onRemove;
  final VoidCallback? onViewProgress;
  final VoidCallback? onAssign;

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final theme = Theme.of(context);
    final statusColor = switch (link.status) {
      'accepted' => theme.colorScheme.primary,
      'declined' => theme.colorScheme.error,
      _ => theme.colorScheme.tertiary,
    };
    final statusLabel = switch (link.status) {
      'accepted' => strings.profile('profile.familyStatusAccepted'),
      'declined' => strings.profile('profile.familyStatusDeclined'),
      _ => strings.profile('profile.familyStatusPending'),
    };
    return SoftCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              CircleAvatar(
                radius: 18,
                backgroundColor: theme.colorScheme.primaryContainer,
                child: Icon(
                  link.isAccepted ? Icons.school_outlined : Icons.person_outline,
                  size: 20,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(title, style: theme.textTheme.titleSmall),
                    Text(subtitle, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(NoorRadii.pill),
                  border: Border.all(color: statusColor.withValues(alpha: 0.4)),
                ),
                child: Text(
                  statusLabel,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: statusColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (onAccept != null || onDecline != null || onRemove != null || onViewProgress != null || onAssign != null) ...<Widget>[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: <Widget>[
                if (onViewProgress != null)
                  TextButton.icon(
                    onPressed: onViewProgress,
                    icon: const Icon(Icons.insights_outlined, size: 18),
                    label: Text(strings.profile('profile.familyViewProgress')),
                  ),
                if (onAssign != null)
                  TextButton.icon(
                    onPressed: onAssign,
                    icon: const Icon(Icons.assignment_outlined, size: 18),
                    label: Text(strings.profile('assignments.assign')),
                  ),
                if (onRemove != null)
                  TextButton.icon(
                    onPressed: onRemove,
                    icon: const Icon(Icons.link_off_rounded, size: 18),
                    label: Text(strings.profile('profile.familyRemove')),
                  ),
                if (onDecline != null)
                  OutlinedButton(
                    onPressed: onDecline,
                    child: Text(strings.profile('profile.familyDecline')),
                  ),
                if (onAccept != null)
                  FilledButton(
                    onPressed: onAccept,
                    child: Text(strings.profile('profile.familyAccept')),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ProgressRow extends StatelessWidget {
  const _ProgressRow({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(label)),
          Text(value, style: theme.textTheme.titleSmall),
        ],
      ),
    );
  }
}

// ── Assignment widgets ─────────────────────────────────────────────────────

/// A student the assignment form can target.
class _StudentOption {
  const _StudentOption({required this.id, required this.label});

  final String id;
  final String label;
}

class _AssignmentDraft {
  const _AssignmentDraft({
    required this.studentId,
    required this.title,
    required this.detail,
    required this.refs,
  });

  final String studentId;
  final String title;
  final String detail;
  final List<AyahRef> refs;
}

String _assignmentStatusLabel(NoorStrings strings, String status) => switch (status) {
      'in_progress' => strings.profile('assignments.statusInProgress'),
      'done' => strings.profile('assignments.statusDone'),
      _ => strings.profile('assignments.statusAssigned'),
    };

String _shortAccount(String id) => id.length <= 8 ? id : id.substring(0, 8);

String _accountLabelFor(NoorStrings strings, String id) =>
    strings.profile('profile.familyAccount').replaceAll('{id}', _shortAccount(id));

String _assignmentErrorMessage(PostgrestException error, NoorStrings strings) {
  final code = error.code ?? '';
  if (code == '42P01' ||
      code == 'PGRST205' ||
      code == '42883' ||
      code == 'PGRST202') {
    return strings.profile('assignments.migrationMissing');
  }
  if (code == '42501') return strings.profile('assignments.denied');
  if (error.message.toLowerCase().contains('students may only change the status')) {
    return strings.profile('assignments.denied');
  }
  return error.message;
}

Widget _assignmentStatusChip(BuildContext context, String status) {
  final strings = context.strings;
  final theme = Theme.of(context);
  final color = switch (status) {
    'done' => theme.colorScheme.primary,
    'in_progress' => theme.colorScheme.tertiary,
    _ => theme.colorScheme.secondary,
  };
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(NoorRadii.pill),
      border: Border.all(color: color.withValues(alpha: 0.4)),
    ),
    child: Text(
      _assignmentStatusLabel(strings, status),
      style: theme.textTheme.labelSmall?.copyWith(
        color: color,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

/// One assignment: title, ayah refs and the actions valid for the caller.
class _AssignmentCard extends StatelessWidget {
  const _AssignmentCard({
    required this.assignment,
    required this.uid,
    this.onOpen,
    this.onStatus,
    this.onDelete,
  });

  final Assignment assignment;
  final String uid;
  final VoidCallback? onOpen;
  final ValueChanged<String>? onStatus;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final theme = Theme.of(context);
    final isTeacher = assignment.isTeacher(uid);
    final counterpart = isTeacher ? assignment.studentId : assignment.teacherId;
    return SoftCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              CircleAvatar(
                radius: 18,
                backgroundColor: theme.colorScheme.primaryContainer,
                child: Icon(
                  Icons.assignment_outlined,
                  size: 20,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(assignment.title, style: theme.textTheme.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      (isTeacher
                              ? strings.profile('assignments.to')
                              : strings.profile('assignments.from'))
                          .replaceAll('{id}', _shortAccount(counterpart)),
                      style: theme.textTheme.bodySmall,
                    ),
                    if (assignment.createdAt != null) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        strings
                            .profile('assignments.createdOn')
                            .replaceAll('{date}', formatDate(assignment.createdAt!)),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _assignmentStatusChip(context, assignment.status),
            ],
          ),
          if (assignment.detail.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(assignment.detail, style: theme.textTheme.bodyMedium),
          ],
          if (assignment.refs.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final ref in assignment.refs)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(NoorRadii.pill),
                    ),
                    child: Text(
                      strings
                          .profile('assignments.ayahLabel')
                          .replaceAll('{surah}', '${ref.surah}')
                          .replaceAll('{ayah}', '${ref.ayah}'),
                      textDirection: TextDirection.ltr,
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              if (onStatus != null)
                DropdownButton<String>(
                  value: assignment.status,
                  isDense: true,
                  borderRadius: BorderRadius.circular(NoorRadii.small),
                  items: <DropdownMenuItem<String>>[
                    for (final status in Assignment.statuses)
                      DropdownMenuItem<String>(
                        value: status,
                        child: Text(_assignmentStatusLabel(strings, status)),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null && value != assignment.status) onStatus!(value);
                  },
                ),
              if (onOpen != null)
                TextButton.icon(
                  onPressed: onOpen,
                  icon: const Icon(Icons.forum_outlined, size: 18),
                  label: Text(strings.profile('assignments.comments')),
                ),
              if (onDelete != null)
                TextButton.icon(
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  label: Text(strings.profile('assignments.delete')),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Create form: title, details, optional ayah refs picked from the Qur'an
/// repository already loaded by [StudyController].
class _AssignmentFormDialog extends StatefulWidget {
  const _AssignmentFormDialog({
    required this.students,
    required this.surahs,
    this.initialStudentId,
  });

  final List<_StudentOption> students;
  final List<SurahMeta> surahs;
  final String? initialStudentId;

  @override
  State<_AssignmentFormDialog> createState() => _AssignmentFormDialogState();
}

class _AssignmentFormDialogState extends State<_AssignmentFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _detail = TextEditingController();
  final _ayah = TextEditingController();
  final List<AyahRef> _refs = <AyahRef>[];
  String? _studentId;
  int? _surah;
  String? _refError;

  @override
  void initState() {
    super.initState();
    _studentId = widget.initialStudentId ??
        (widget.students.isEmpty ? null : widget.students.first.id);
    _surah = widget.surahs.isEmpty ? null : widget.surahs.first.number;
  }

  @override
  void dispose() {
    _title.dispose();
    _detail.dispose();
    _ayah.dispose();
    super.dispose();
  }

  SurahMeta? get _selectedSurah {
    final number = _surah;
    if (number == null) return null;
    for (final surah in widget.surahs) {
      if (surah.number == number) return surah;
    }
    return null;
  }

  void _addRef() {
    final surah = _selectedSurah;
    final ayah = int.tryParse(_ayah.text.trim());
    final strings = context.strings;
    if (surah == null || ayah == null || ayah < 1 || ayah > surah.numberOfAyahs) {
      setState(() {
        _refError = strings
            .profile('assignments.ayahRange')
            .replaceAll('{max}', '${surah?.numberOfAyahs ?? 0}');
      });
      return;
    }
    setState(() {
      _refError = null;
      final ref = AyahRef(surah: surah.number, ayah: ayah);
      if (!_refs.contains(ref)) _refs.add(ref);
      _ayah.clear();
    });
  }

  void _submit() {
    final studentId = _studentId;
    if (studentId == null) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(
      _AssignmentDraft(
        studentId: studentId,
        title: _title.text.trim(),
        detail: _detail.text.trim(),
        refs: List<AyahRef>.unmodifiable(_refs),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final theme = Theme.of(context);
    final surah = _selectedSurah;
    return AlertDialog(
      title: Text(strings.profile('assignments.create')),
      content: SizedBox(
        width: 460,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (widget.students.length > 1)
                  DropdownButtonFormField<String>(
                    initialValue: _studentId,
                    decoration: InputDecoration(
                      labelText: strings.profile('assignments.create'),
                      prefixIcon: const Icon(Icons.person_outline_rounded),
                    ),
                    items: <DropdownMenuItem<String>>[
                      for (final student in widget.students)
                        DropdownMenuItem<String>(
                          value: student.id,
                          child: Text(student.label, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (value) => setState(() => _studentId = value),
                  )
                else if (widget.students.isNotEmpty)
                  Text(
                    strings
                        .profile('assignments.createTitle')
                        .replaceAll('{student}', widget.students.first.label),
                    style: theme.textTheme.bodySmall,
                  ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _title,
                  autofocus: true,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: strings.profile('assignments.fieldTitle'),
                    hintText: strings.profile('assignments.titleHint'),
                    prefixIcon: const Icon(Icons.title_rounded),
                  ),
                  validator: (value) => (value?.trim().isNotEmpty ?? false)
                      ? null
                      : strings.profile('assignments.fieldTitle'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _detail,
                  minLines: 2,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: strings.profile('assignments.fieldDetail'),
                    hintText: strings.profile('assignments.detailHint'),
                    prefixIcon: const Icon(Icons.notes_rounded),
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  strings.profile('assignments.refs'),
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                if (widget.surahs.isEmpty)
                  Text(
                    strings.profile('assignments.refsNone'),
                    style: theme.textTheme.bodySmall,
                  )
                else ...<Widget>[
                  DropdownButtonFormField<int>(
                    initialValue: _surah,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: strings.profile('assignments.surah'),
                    ),
                    items: <DropdownMenuItem<int>>[
                      for (final item in widget.surahs)
                        DropdownMenuItem<int>(
                          value: item.number,
                          child: Text(
                            '${item.number}. ${item.englishName}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) => setState(() => _surah = value),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _ayah,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: strings.profile('assignments.ayah'),
                      helperText: surah == null ? null : '1–${surah.numberOfAyahs}',
                      errorText: _refError,
                      errorMaxLines: 2,
                    ),
                    onSubmitted: (_) => _addRef(),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: FilledButton.tonalIcon(
                      onPressed: _addRef,
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(strings.profile('assignments.addRef')),
                    ),
                  ),
                  if (_refs.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: <Widget>[
                        for (final ref in _refs)
                          InputChip(
                            label: Text(ref.label, textDirection: TextDirection.ltr),
                            onDeleted: () => setState(() => _refs.remove(ref)),
                          ),
                      ],
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.t('common.cancel')),
        ),
        FilledButton(
          onPressed: widget.students.isEmpty ? null : _submit,
          child: Text(strings.profile('assignments.send')),
        ),
      ],
    );
  }
}

/// The assignment thread: details, comments and a composer.
class _AssignmentThreadDialog extends StatefulWidget {
  const _AssignmentThreadDialog({
    required this.assignment,
    required this.service,
    required this.uid,
  });

  final Assignment assignment;
  final FamilyService service;
  final String uid;

  @override
  State<_AssignmentThreadDialog> createState() => _AssignmentThreadDialogState();
}

class _AssignmentThreadDialogState extends State<_AssignmentThreadDialog> {
  final _comment = TextEditingController();
  late Future<List<AssignmentComment>> _comments;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _comments = widget.service.loadComments(widget.assignment.id);
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final body = _comment.text.trim();
    if (body.isEmpty || _sending) return;
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _sending = true);
    try {
      await widget.service.addComment(widget.assignment.id, body);
      if (!mounted) return;
      _comment.clear();
      setState(() => _comments = widget.service.loadComments(widget.assignment.id));
    } on PostgrestException catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${strings.profile('assignments.commentFailed')}: '
            '${_assignmentErrorMessage(error, strings)}',
          ),
        ),
      );
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('${strings.profile('assignments.commentFailed')}: $error'),
        ),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final theme = Theme.of(context);
    final assignment = widget.assignment;
    final isTeacher = assignment.isTeacher(widget.uid);
    return AlertDialog(
      title: Text(assignment.title),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                _assignmentStatusChip(context, assignment.status),
                const Spacer(),
                Flexible(
                  child: Text(
                    (isTeacher
                            ? strings.profile('assignments.to')
                            : strings.profile('assignments.from'))
                        .replaceAll(
                      '{id}',
                      _shortAccount(
                        isTeacher ? assignment.studentId : assignment.teacherId,
                      ),
                    ),
                    style: theme.textTheme.bodySmall,
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
            if (assignment.detail.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(assignment.detail, style: theme.textTheme.bodyMedium),
            ],
            if (assignment.refs.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final ref in assignment.refs)
                    Chip(
                      label: Text(ref.label, textDirection: TextDirection.ltr),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            Text(
              strings.profile('assignments.comments'),
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: FutureBuilder<List<AssignmentComment>>(
                future: _comments,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError) {
                    final error = snapshot.error;
                    return Text(
                      '${strings.profile('assignments.commentsFailed')}: '
                      '${error is PostgrestException ? _assignmentErrorMessage(error, strings) : error}',
                      style: TextStyle(color: theme.colorScheme.error),
                    );
                  }
                  final comments = snapshot.data ?? const <AssignmentComment>[];
                  if (comments.isEmpty) {
                    return Text(
                      strings.profile('assignments.noComments'),
                      style: theme.textTheme.bodySmall,
                    );
                  }
                  return SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        for (final comment in comments)
                          _CommentTile(
                            comment: comment,
                            isMine: comment.authorId == widget.uid,
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _comment,
                    minLines: 1,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText: strings.profile('assignments.commentHint'),
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: strings.profile('assignments.commentSend'),
                  onPressed: _sending ? null : _send,
                  icon: _sending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send_rounded),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.t('common.close')),
        ),
      ],
    );
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({required this.comment, required this.isMine});

  final AssignmentComment comment;
  final bool isMine;

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                isMine
                    ? strings.profile('halaqah.you')
                    : _accountLabelFor(strings, comment.authorId),
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (comment.createdAt != null) ...<Widget>[
                const SizedBox(width: 8),
                Text(
                  formatDate(comment.createdAt!),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ],
          ),
          const SizedBox(height: 2),
          Text(comment.body, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}

/// Assignments hub opened from the profile: everything the caller set or
/// received, with status changes, discussion and (for teachers) creation.
class AssignmentsScreen extends StatefulWidget {
  const AssignmentsScreen({super.key});

  @override
  State<AssignmentsScreen> createState() => _AssignmentsScreenState();
}

class _AssignmentsScreenState extends State<AssignmentsScreen> {
  FamilyService? _service;
  String? _uid;
  List<Assignment> _assignments = const <Assignment>[];
  List<_StudentOption> _students = const <_StudentOption>[];
  bool _loading = true;
  bool _creating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    try {
      final client = Supabase.instance.client;
      _service = FamilyService(client);
      _uid = client.auth.currentUser?.id;
    } on Object {
      _service = null;
    }
    _load();
  }

  Future<void> _load() async {
    final service = _service;
    final uid = _uid;
    if (service == null || uid == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    final strings = context.strings;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final assignments = await service.loadAssignments();
      var students = const <_StudentOption>[];
      try {
        final links = await service.loadLinks();
        students = links
            .where((link) => link.isAccepted && link.isTeacher(uid))
            .map(
              (link) => _StudentOption(
                id: link.studentId,
                label: _accountLabelFor(strings, link.studentId),
              ),
            )
            .toList(growable: false);
      } on PostgrestException {
        // The list still works without links; only creation needs them.
      }
      if (!mounted) return;
      setState(() {
        _assignments = assignments;
        _students = students;
        _loading = false;
      });
    } on PostgrestException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _assignmentErrorMessage(error, strings);
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _create() async {
    final service = _service;
    if (service == null || _students.isEmpty || _creating) return;
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    final study = context.read<StudyController>();
    await study.loadQuran();
    if (!mounted) return;
    final draft = await showDialog<_AssignmentDraft>(
      context: context,
      builder: (_) => _AssignmentFormDialog(
        students: _students,
        surahs: study.quran.surahs,
      ),
    );
    if (draft == null) return;
    setState(() => _creating = true);
    try {
      await service.createAssignment(
        studentId: draft.studentId,
        title: draft.title,
        detail: draft.detail,
        refs: draft.refs,
      );
      messenger.showSnackBar(
        SnackBar(content: Text(strings.profile('assignments.created'))),
      );
      await _load();
    } on PostgrestException catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${strings.profile('assignments.createFailed')}: '
            '${_assignmentErrorMessage(error, strings)}',
          ),
        ),
      );
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('${strings.profile('assignments.createFailed')}: $error'),
        ),
      );
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _open(Assignment assignment) async {
    final service = _service;
    final uid = _uid;
    if (service == null || uid == null) return;
    await showDialog<void>(
      context: context,
      builder: (_) => _AssignmentThreadDialog(
        assignment: assignment,
        service: service,
        uid: uid,
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _setStatus(Assignment assignment, String status) async {
    final service = _service;
    if (service == null) return;
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await service.setAssignmentStatus(assignment, status);
      await _load();
    } on PostgrestException catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${strings.profile('assignments.statusFailed')}: '
            '${_assignmentErrorMessage(error, strings)}',
          ),
        ),
      );
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('${strings.profile('assignments.statusFailed')}: $error')),
      );
    }
  }

  Future<void> _delete(Assignment assignment) async {
    final service = _service;
    if (service == null) return;
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.profile('assignments.delete')),
        content: Text(strings.profile('assignments.deleteConfirm')),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(strings.t('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(strings.profile('assignments.delete')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await service.deleteAssignment(assignment);
      messenger.showSnackBar(
        SnackBar(content: Text(strings.profile('assignments.deleted'))),
      );
      await _load();
    } on PostgrestException catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${strings.profile('assignments.deleteFailed')}: '
            '${_assignmentErrorMessage(error, strings)}',
          ),
        ),
      );
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('${strings.profile('assignments.deleteFailed')}: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final theme = Theme.of(context);
    final uid = _uid;
    final available = _service != null && uid != null;
    final setByMe = uid == null
        ? const <Assignment>[]
        : _assignments.where((assignment) => assignment.isTeacher(uid)).toList();
    final forMe = uid == null
        ? const <Assignment>[]
        : _assignments.where((assignment) => assignment.isStudent(uid)).toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.profile('assignments.title')),
        actions: <Widget>[
          if (available && _students.isNotEmpty)
            IconButton(
              tooltip: strings.profile('assignments.create'),
              onPressed: _creating ? null : _create,
              icon: const Icon(Icons.add_circle_outline_rounded),
            ),
        ],
      ),
      body: NoorPage(
        scrollable: true,
        maxWidth: 640,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (!available)
              SoftCard(child: Text(strings.profile('assignments.unavailable')))
            else if (_loading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: Text(strings.profile('assignments.retry')),
                    ),
                  ],
                ),
              )
            else ...<Widget>[
              if (_assignments.isEmpty)
                SoftCard(child: Text(strings.profile('assignments.empty'))),
              if (setByMe.isNotEmpty) ...<Widget>[
                SectionHeader(title: strings.profile('assignments.setSection')),
                const SizedBox(height: 10),
                for (final assignment in setByMe) ...<Widget>[
                  _AssignmentCard(
                    assignment: assignment,
                    uid: _uid!,
                    onOpen: () => _open(assignment),
                    onDelete: () => _delete(assignment),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
              if (forMe.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                SectionHeader(title: strings.profile('assignments.receivedSection')),
                const SizedBox(height: 10),
                for (final assignment in forMe) ...<Widget>[
                  _AssignmentCard(
                    assignment: assignment,
                    uid: _uid!,
                    onOpen: () => _open(assignment),
                    onStatus: (status) => _setStatus(assignment, status),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ],
          ],
        ),
      ),
    );
  }
}
