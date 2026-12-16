import 'package:flutter/foundation.dart';

import '../core/ai_safety.dart';
import '../data/models/ai_models.dart';
import '../data/models/quran_models.dart';
import '../data/models/user_models.dart';
import '../data/sources/chat_history_store.dart';
import '../domain/repositories/ai_repository.dart';
import '../domain/repositories/quran_repository.dart';
import '../domain/repositories/study_repository.dart';
import '../domain/services/revision_scheduler.dart';

class AiController extends ChangeNotifier {
  AiController({
    required this.repository,
    required this.study,
    required this.quran,
    ChatHistoryStore? history,
  }) : _history = history ?? ChatHistoryStore();

  final AiRepository repository;
  final StudyRepository study;
  final QuranRepository quran;
  final RevisionScheduler _scheduler = const RevisionScheduler();
  final ChatHistoryStore _history;

  List<AiPlan> _plans = <AiPlan>[];
  AiPlan? _selected;
  GeneratedQuizSet? _quiz;
  String? _notice;
  bool _busy = false;
  List<Conversation> _conversations = const <Conversation>[];
  Conversation? _active;
  bool _historyLoaded = false;

  List<AiPlan> get plans => List.unmodifiable(_plans);
  AiPlan? get selected => _selected;
  GeneratedQuizSet? get quiz => _quiz;
  String? get notice => _notice;
  bool get busy => _busy;
  String get disclaimer => aiDisclaimer;
  String get configurationSummary => repository.configurationSummary;
  String? get fallbackReason => repository.lastFallbackReason;

  /// Saved companion conversations, newest first.
  List<Conversation> get conversations => List.unmodifiable(_conversations);
  Conversation? get activeConversation => _active;
  List<ChatMessage> get activeMessages =>
      List.unmodifiable(_active?.messages ?? const <ChatMessage>[]);
  String get activeTitle => _active?.title ?? '';

  Future<void> load() async {
    _plans = await repository.cachedPlans(study.uid);
    if (_selected == null && _plans.isNotEmpty) _selected = _plans.first;
    notifyListeners();
  }

  /// Loads saved conversations from local storage.
  Future<void> loadHistory() async {
    final stored = await _history.read();
    _conversations = stored;
    _historyLoaded = true;
    final activeId = _active?.id;
    if (activeId != null) {
      final index = stored.indexWhere((conversation) => conversation.id == activeId);
      _active = index == -1 ? null : stored[index];
    }
    notifyListeners();
  }

  /// Starts an empty conversation. It is saved once the first exchange lands.
  void newConversation() {
    final now = DateTime.now();
    _active = Conversation(
      id: 'c${now.microsecondsSinceEpoch}',
      title: '',
      createdAt: now,
      updatedAt: now,
      messages: const <ChatMessage>[],
    );
    notifyListeners();
  }

  /// Resumes a saved conversation.
  Future<void> loadConversation(String id) async {
    await _ensureHistoryLoaded();
    final index = _conversations.indexWhere((conversation) => conversation.id == id);
    if (index == -1) return;
    _active = _conversations[index];
    notifyListeners();
  }

  /// Removes a saved conversation from local storage.
  Future<void> deleteConversation(String id) async {
    await _ensureHistoryLoaded();
    _conversations =
        _conversations.where((conversation) => conversation.id != id).toList(growable: false);
    if (_active?.id == id) _active = null;
    await _history.write(_conversations);
    notifyListeners();
  }

  Future<void> _ensureHistoryLoaded() async {
    if (!_historyLoaded) await loadHistory();
  }

  /// Appends one user/assistant exchange to the active conversation and saves it.
  Future<void> _recordExchange({
    required String userText,
    required String assistantText,
  }) async {
    final user = userText.trim();
    final assistant = assistantText.trim();
    if (user.isEmpty && assistant.isEmpty) return;
    await _ensureHistoryLoaded();
    final now = DateTime.now();
    final base = _active ??
        Conversation(
          id: 'c${now.microsecondsSinceEpoch}',
          title: '',
          createdAt: now,
          updatedAt: now,
          messages: const <ChatMessage>[],
        );
    final messages = <ChatMessage>[
      ...base.messages,
      if (user.isNotEmpty) ChatMessage(role: ChatMessage.userRole, text: user, at: now),
      if (assistant.isNotEmpty)
        ChatMessage(role: ChatMessage.assistantRole, text: assistant, at: now),
    ];
    final capped = messages.length > ChatHistoryStore.maxMessagesPerConversation
        ? messages.sublist(messages.length - ChatHistoryStore.maxMessagesPerConversation)
        : messages;
    final title = base.title.trim().isNotEmpty ? base.title : Conversation.titleFrom(capped);
    final updated = base.copyWith(
      title: title,
      updatedAt: now,
      messages: List.unmodifiable(capped),
    );
    _conversations = <Conversation>[
      updated,
      ..._conversations.where((conversation) => conversation.id != updated.id),
    ];
    _active = updated;
    await _history.write(_conversations);
    notifyListeners();
  }

  String _planMessage(AiPlan plan) {
    final buffer = StringBuffer(plan.summary);
    for (var index = 0; index < plan.steps.length; index++) {
      buffer.write('\n${index + 1}. ${plan.steps[index]}');
    }
    if (plan.revisionTip.trim().isNotEmpty) {
      buffer.write('\n\n${plan.revisionTip}');
    }
    return buffer.toString();
  }

  StudyContext buildContext(String request) {
    final now = DateTime.now();
    final due = _scheduler.dailyQueue(
      study.memorizedVerses,
      now: now,
      intervals: study.settings.revisionIntervalDays,
    );
    final weakRules = study.tajweedProgress.entries
        .where((entry) => entry.value.accuracy < 0.8)
        .map((entry) => entry.key)
        .toList()
      ..sort();
    final recent = <int>{
      if (study.lastRead != null) study.lastRead!.surahNumber,
      ...study.bookmarks.map((b) => b.surahNumber),
      ...study.hifzPlans.map((p) => p.surahNumber),
    }.toList()
      ..sort();

    return StudyContext(
      uid: study.uid,
      request: request,
      memorizedVerseCount: study.memorizedVerses.length,
      dueRevisionCount: due.length,
      streakDays: _scheduler.streak(study.revisionLogs, now),
      weakRuleIds: weakRules.take(6).toList(),
      recentSurahNumbers: recent.take(8).toList(),
      activePlanCount: study.hifzPlans.length,
      availableMinutes: 20,
      generatedAt: now,
    );
  }

  Future<void> generatePlan(String request) async {
    final safety = checkStudyRequest(request);
    if (safety.blocked) {
      _notice = safety.reason;
      notifyListeners();
      if (request.trim().isNotEmpty) {
        await _recordExchange(userText: request, assistantText: safety.reason);
      }
      return;
    }
    _busy = true;
    _notice = null;
    notifyListeners();
    try {
      final plan = await repository.generatePlan(buildContext(request));
      _plans = await repository.cachedPlans(study.uid);
      if (!_plans.any((p) => p.id == plan.id)) {
        _plans = <AiPlan>[plan, ..._plans];
      }
      _selected = plan;
      _notice = plan.source == 'llm'
          ? 'Generated from your current progress.'
          : 'Offline plan generated from your current progress.';
      await _recordExchange(userText: request, assistantText: _planMessage(plan));
    } on Object catch (error) {
      final message = 'Could not generate a plan: $error';
      _notice = message;
      await _recordExchange(userText: request, assistantText: message);
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> generateQuiz(TajweedRule rule) async {
    _busy = true;
    notifyListeners();
    try {
      _quiz = await repository.generateQuiz(rule: rule, context: buildContext(''));
      _notice = 'Quiz ready — vetted seed questions were used when offline.';
    } on Object catch (error) {
      _notice = 'Could not prepare a quiz: $error';
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  void selectPlan(AiPlan plan) {
    _selected = plan;
    notifyListeners();
  }

  void clearQuiz() {
    _quiz = null;
    notifyListeners();
  }
}
