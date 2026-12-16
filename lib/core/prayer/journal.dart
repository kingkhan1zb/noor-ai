/// Private reflection journal with a mood per entry.
///
/// Purely local: the screen persists this in SharedPreferences under
/// `noor_journal_v1`. Nothing is uploaded and no existing data is touched.
///
/// No Flutter imports, so it runs on the Dart VM in unit tests.
library;

/// How the writer felt, used for the mood chip and the entry colour.
enum JournalMood { grateful, hopeful, peaceful, thoughtful, sad, anxious }

JournalMood journalMoodFrom(Object? value) => switch (value) {
      'hopeful' => JournalMood.hopeful,
      'peaceful' => JournalMood.peaceful,
      'thoughtful' => JournalMood.thoughtful,
      'sad' => JournalMood.sad,
      'anxious' => JournalMood.anxious,
      _ => JournalMood.grateful,
    };

/// One dated reflection.
class JournalEntry {
  const JournalEntry({
    required this.id,
    required this.date,
    required this.text,
    this.mood = JournalMood.grateful,
  });

  final String id;
  final DateTime date;
  final String text;
  final JournalMood mood;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'date': date.toIso8601String(),
        'mood': mood.name,
        'text': text,
      };

  /// Tolerant parser: empty text and missing ids are rejected.
  static JournalEntry? fromJson(Object? value) {
    if (value is! Map) return null;
    final id = value['id'] as String?;
    final text = (value['text'] as String? ?? '').trim();
    final date = DateTime.tryParse(value['date'] as String? ?? '');
    if (id == null || id.isEmpty || text.isEmpty || date == null) return null;
    return JournalEntry(id: id, date: date, text: text, mood: journalMoodFrom(value['mood']));
  }
}

/// The whole journal, newest first.
class JournalLog {
  const JournalLog([this.entries = const <JournalEntry>[]]);

  final List<JournalEntry> entries;

  bool get isEmpty => entries.isEmpty;

  /// Adds a new entry or replaces the one with the same id.
  JournalLog save(JournalEntry entry) {
    final kept = <JournalEntry>[for (final item in entries) if (item.id != entry.id) item];
    return JournalLog(<JournalEntry>[entry, ...kept]);
  }

  JournalLog remove(String id) =>
      JournalLog(<JournalEntry>[for (final entry in entries) if (entry.id != id) entry]);

  JournalEntry? byId(String id) {
    for (final entry in entries) {
      if (entry.id == id) return entry;
    }
    return null;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'version': 1,
        'entries': <Map<String, dynamic>>[for (final entry in entries) entry.toJson()],
      };

  factory JournalLog.fromJson(Map<String, dynamic> json) {
    final raw = json['entries'];
    if (raw is! List) return const JournalLog();
    return JournalLog(<JournalEntry>[
      for (final item in raw) ?JournalEntry.fromJson(item),
    ]);
  }
}
