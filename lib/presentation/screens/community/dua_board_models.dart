/// Rows of the dua request board.
library;

/// One `public.dua_posts` row with the viewer's Ameen state attached.
class DuaPost {
  const DuaPost({
    required this.id,
    required this.authorId,
    required this.body,
    this.anonymous = false,
    this.status = 'visible',
    this.ameenCount = 0,
    this.createdAt,
    this.myAmeen = false,
  });

  final String id;
  final String authorId;
  final String body;
  final bool anonymous;
  final String status;
  final int ameenCount;
  final DateTime? createdAt;

  /// Whether the signed-in viewer has said Ameen.
  final bool myAmeen;

  bool isMine(String? uid) => uid != null && authorId == uid;

  DuaPost copyWith({int? ameenCount, bool? myAmeen, String? status}) => DuaPost(
        id: id,
        authorId: authorId,
        body: body,
        anonymous: anonymous,
        status: status ?? this.status,
        ameenCount: ameenCount ?? this.ameenCount,
        createdAt: createdAt,
        myAmeen: myAmeen ?? this.myAmeen,
      );

  static DuaPost fromRow(Map<String, dynamic> row) => DuaPost(
        id: row['id'] as String? ?? '',
        authorId: row['author_id'] as String? ?? '',
        body: row['body'] as String? ?? '',
        anonymous: row['anonymous'] as bool? ?? false,
        status: row['status'] as String? ?? 'visible',
        ameenCount: (row['ameen_count'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.tryParse(row['created_at'] as String? ?? ''),
      );
}
