import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// One turn in a companion conversation.
class ChatMessage {
  const ChatMessage({required this.role, required this.text, required this.at});

  static const String userRole = 'user';
  static const String assistantRole = 'assistant';

  final String role;
  final String text;
  final DateTime at;

  bool get isUser => role == userRole;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'role': role,
        'text': text,
        'at': at.toUtc().toIso8601String(),
      };

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      role: json['role'] as String? ?? assistantRole,
      text: json['text'] as String? ?? '',
      at: DateTime.tryParse(json['at'] as String? ?? '')?.toLocal() ?? DateTime.now(),
    );
  }
}

/// A saved companion conversation, persisted as JSON in SharedPreferences.
class Conversation {
  const Conversation({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    required this.messages,
  });

  final String id;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<ChatMessage> messages;

  bool get isEmpty => messages.isEmpty;

  Conversation copyWith({
    String? title,
    DateTime? updatedAt,
    List<ChatMessage>? messages,
  }) {
    return Conversation(
      id: id,
      title: title ?? this.title,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      messages: messages ?? this.messages,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'messages': messages.map((message) => message.toJson()).toList(growable: false),
      };

  factory Conversation.fromJson(Map<String, dynamic> json) {
    final createdAt = DateTime.tryParse(json['createdAt'] as String? ?? '')?.toLocal();
    final updatedAt = DateTime.tryParse(json['updatedAt'] as String? ?? '')?.toLocal();
    final rawMessages = json['messages'];
    final messages = rawMessages is List
        ? rawMessages
            .whereType<Map>()
            .map((entry) => ChatMessage.fromJson(Map<String, dynamic>.from(entry)))
            .where((message) => message.text.trim().isNotEmpty)
            .toList(growable: false)
        : const <ChatMessage>[];
    return Conversation(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      createdAt: createdAt ?? updatedAt ?? DateTime.now(),
      updatedAt: updatedAt ?? createdAt ?? DateTime.now(),
      messages: messages,
    );
  }

  /// Title taken from the first user message, trimmed to [maxLength].
  static String titleFrom(List<ChatMessage> messages, {int maxLength = 48}) {
    for (final message in messages) {
      final text = message.text.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (!message.isUser || text.isEmpty) continue;
      return text.length <= maxLength ? text : '${text.substring(0, maxLength).trimRight()}…';
    }
    return '';
  }
}

/// SharedPreferences-backed store for companion conversations.
///
/// The newest conversations are kept first and the list is capped so local
/// storage never grows without bound. Writes are serialised through a future
/// chain so two concurrent saves cannot lose each other's changes.
class ChatHistoryStore {
  ChatHistoryStore({this.preferences, this.maxConversations = 20});

  static const String storageKey = 'noor_ai_chat_history_v1';
  static const int maxMessagesPerConversation = 40;

  final SharedPreferences? preferences;
  final int maxConversations;

  SharedPreferences? _resolved;
  Future<void> _tail = Future<void>.value();

  Future<SharedPreferences> _prefs() async {
    final existing = preferences ?? _resolved;
    if (existing != null) return existing;
    return _resolved = await SharedPreferences.getInstance();
  }

  Future<T> _locked<T>(Future<T> Function(SharedPreferences prefs) action) {
    final result = _tail.then((_) async => action(await _prefs()));
    _tail = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {},
    );
    return result;
  }

  /// Saved conversations, newest first.
  Future<List<Conversation>> read() {
    return _locked((prefs) async {
      final raw = prefs.getString(storageKey);
      if (raw == null || raw.isEmpty) return const <Conversation>[];
      try {
        final decoded = jsonDecode(raw);
        if (decoded is! List) return const <Conversation>[];
        final conversations = decoded
            .whereType<Map>()
            .map((entry) => Conversation.fromJson(Map<String, dynamic>.from(entry)))
            .where((conversation) => conversation.id.isNotEmpty && !conversation.isEmpty)
            .toList();
        conversations.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
        return conversations.take(maxConversations).toList(growable: false);
      } on FormatException {
        return const <Conversation>[];
      }
    });
  }

  Future<void> write(List<Conversation> conversations) {
    return _locked((prefs) async {
      final sorted = conversations.where((conversation) => !conversation.isEmpty).toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      final encoded = sorted
          .take(maxConversations)
          .map((conversation) => conversation.toJson())
          .toList(growable: false);
      await prefs.setString(storageKey, jsonEncode(encoded));
    });
  }

  Future<void> clear() {
    return _locked((prefs) async {
      await prefs.remove(storageKey);
    });
  }
}
