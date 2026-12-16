import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../core/date_utils.dart';
import '../../../data/sources/word_by_word_source.dart';

/// Self-grade buttons on a flashcard.
enum VocabGrade { again, good, easy }

/// Scheduled state of one vocabulary card, persisted per word.
@immutable
class VocabCardState {
  const VocabCardState({
    required this.dueAt,
    this.ease = 2.5,
    this.intervalDays = 0,
    this.repetitions = 0,
    this.lapses = 0,
  });

  factory VocabCardState.initial(DateTime now) => VocabCardState(dueAt: now);

  /// Lowest/highest ease factor the SM-2-like scheduler allows.
  static const double minEase = 1.3;
  static const double maxEase = 2.8;

  final DateTime dueAt;
  final double ease;
  final int intervalDays;
  final int repetitions;
  final int lapses;

  bool isDue(DateTime now) => !dueAt.isAfter(now);

  /// Applies one self-grade and returns the next state.
  ///
  /// "Again" lapses the card and retries it in ten minutes; "Good" and "Easy"
  /// grow the interval geometrically with the ease factor, due at the start of
  /// the target day so it can be studied any time that day.
  VocabCardState review(VocabGrade grade, DateTime now) {
    if (grade == VocabGrade.again) {
      return VocabCardState(
        dueAt: now.add(const Duration(minutes: 10)),
        ease: (ease - 0.2).clamp(minEase, maxEase).toDouble(),
        intervalDays: 0,
        repetitions: 0,
        lapses: lapses + 1,
      );
    }
    final nextReps = repetitions + 1;
    final int nextInterval;
    final double nextEase;
    if (grade == VocabGrade.easy) {
      nextEase = (ease + 0.15).clamp(minEase, maxEase).toDouble();
      nextInterval = nextReps == 1
          ? 2
          : math.max(4, (intervalDays * ease * 1.3).round());
    } else {
      nextEase = ease;
      nextInterval = nextReps == 1
          ? 1
          : nextReps == 2
          ? 3
          : math.max(4, (intervalDays * ease).round());
    }
    final today = DateTime(now.year, now.month, now.day);
    return VocabCardState(
      dueAt: today.add(Duration(days: nextInterval)),
      ease: nextEase,
      intervalDays: nextInterval,
      repetitions: nextReps,
      lapses: lapses,
    );
  }

  factory VocabCardState.fromJson(Map<String, dynamic> json) {
    final due = (json['due'] as num?)?.toInt() ?? 0;
    return VocabCardState(
      dueAt: DateTime.fromMillisecondsSinceEpoch(due),
      ease: ((json['ease'] as num?)?.toDouble() ?? 2.5)
          .clamp(minEase, maxEase)
          .toDouble(),
      intervalDays: (json['interval'] as num?)?.toInt() ?? 0,
      repetitions: (json['reps'] as num?)?.toInt() ?? 0,
      lapses: (json['lapses'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'due': dueAt.millisecondsSinceEpoch,
    'ease': ease,
    'interval': intervalDays,
    'reps': repetitions,
    'lapses': lapses,
  };
}

/// One aggregated vocabulary word with its most common meaning.
@immutable
class VocabCard {
  const VocabCard({
    required this.key,
    required this.arabic,
    required this.meaning,
    required this.transliteration,
    required this.count,
    required this.exampleReference,
  });

  /// Diacritic-free grouping key.
  final String key;

  /// Display form (most frequent spelling in the dataset).
  final String arabic;

  final String meaning;
  final String transliteration;

  /// Times the word appears in the loaded dataset.
  final int count;

  /// First `surah:ayah` the word appears in.
  final String exampleReference;
}

final RegExp _trailingMarks = RegExp(r'[\s\u06D6-\u06ED]+$');
final RegExp _diacritics = RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED\u0640]');

String _cleanToken(String token) => token.replaceAll(_trailingMarks, '').trim();

String _groupKey(String token) => token.replaceAll(_diacritics, '').trim();

class _Accumulator {
  _Accumulator(this.key);

  final String key;
  int count = 0;
  final Map<String, int> forms = <String, int>{};
  final Map<String, int> meanings = <String, int>{};
  final Map<String, int> transliterations = <String, int>{};
  String? exampleReference;
}

String _mostCommon(Map<String, int> counts) {
  var best = '';
  var bestCount = 0;
  for (final entry in counts.entries) {
    if (entry.value > bestCount) {
      best = entry.key;
      bestCount = entry.value;
    }
  }
  return best;
}

/// Aggregates identical Arabic tokens across the word-by-word dataset and
/// keeps the [limit] most frequent ones, most common meaning first.
List<VocabCard> buildVocabDeck(
  Map<String, List<WordByWordEntry>> data, {
  int limit = 300,
}) {
  final byWord = <String, _Accumulator>{};
  for (final entry in data.entries) {
    for (final word in entry.value) {
      final display = _cleanToken(word.arabic);
      if (display.isEmpty) continue;
      final key = _groupKey(display);
      if (key.isEmpty) continue;
      final accumulator = byWord.putIfAbsent(key, () => _Accumulator(key));
      accumulator.count += 1;
      accumulator.forms[display] = (accumulator.forms[display] ?? 0) + 1;
      accumulator.exampleReference ??= entry.key;
      final meaning = word.meaning.trim();
      if (meaning.isNotEmpty) {
        accumulator.meanings[meaning] =
            (accumulator.meanings[meaning] ?? 0) + 1;
      }
      final transliteration = word.transliteration.trim();
      if (transliteration.isNotEmpty) {
        accumulator.transliterations[transliteration] =
            (accumulator.transliterations[transliteration] ?? 0) + 1;
      }
    }
  }

  final cards =
      <VocabCard>[
        for (final accumulator in byWord.values)
          VocabCard(
            key: accumulator.key,
            arabic: _mostCommon(accumulator.forms),
            meaning: _mostCommon(accumulator.meanings),
            transliteration: _mostCommon(accumulator.transliterations),
            count: accumulator.count,
            exampleReference: accumulator.exampleReference ?? '',
          ),
      ].where((card) => card.meaning.isNotEmpty).toList()..sort((a, b) {
        final byCount = b.count.compareTo(a.count);
        if (byCount != 0) return byCount;
        return a.key.compareTo(b.key);
      });
  if (cards.length <= limit) return List<VocabCard>.unmodifiable(cards);
  return List<VocabCard>.unmodifiable(cards.sublist(0, limit));
}

/// Due cards first (oldest due date first), then unseen cards, capped at
/// [size]. Already-scheduled cards that are not due yet are skipped.
List<VocabCard> dueSession(
  List<VocabCard> deck,
  Map<String, VocabCardState> states,
  DateTime now, {
  int size = 20,
}) {
  final due = <VocabCard>[];
  final fresh = <VocabCard>[];
  for (final card in deck) {
    final state = states[card.key];
    if (state == null) {
      fresh.add(card);
    } else if (state.isDue(now)) {
      due.add(card);
    }
  }
  due.sort((a, b) => states[a.key]!.dueAt.compareTo(states[b.key]!.dueAt));
  final session = <VocabCard>[...due, ...fresh];
  if (session.length <= size) return List<VocabCard>.unmodifiable(session);
  return List<VocabCard>.unmodifiable(session.sublist(0, size));
}

/// Advances a day streak for a study session on [now].
///
/// Same day leaves it unchanged, yesterday extends it, anything older (or a
/// first session) restarts it at one.
int advanceStreak({
  required int streak,
  required String? lastDay,
  required DateTime now,
}) {
  final today = dayKey(now);
  if (lastDay == today) return streak;
  final yesterday = dayKey(now.subtract(const Duration(days: 1)));
  return lastDay == yesterday ? streak + 1 : 1;
}
