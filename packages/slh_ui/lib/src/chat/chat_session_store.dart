import 'package:flutter_riverpod/flutter_riverpod.dart';

/// One persisted chat entry. This mirrors the display-only fields that can be
/// restored honestly; provider usage, latency measured in this run, images and
/// other live-only measurements are intentionally not persisted.
final class PersistedChatEntry {
  const PersistedChatEntry({
    required this.id,
    required this.role,
    required this.text,
    required this.status,
    this.createdAt,
    this.thinking = '',
    this.errorCode,
    this.errorMessage,
    this.toolCalls = const [],
  });

  final String id;
  final String role;
  final String text;
  final String status;
  final DateTime? createdAt;
  final String thinking;
  final String? errorCode;
  final String? errorMessage;
  final List<PersistedChatToolCall> toolCalls;

  Map<String, Object?> toJson() => {
    'id': id,
    'role': role,
    'text': text,
    'status': status,
    if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
    if (thinking.isNotEmpty) 'thinking': thinking,
    if (errorCode != null) 'error_code': errorCode,
    if (errorMessage != null) 'error_message': errorMessage,
    if (toolCalls.isNotEmpty)
      'tool_calls': [for (final call in toolCalls) call.toJson()],
  };

  static PersistedChatEntry fromJson(Map<String, Object?> json) {
    final rawCalls = json['tool_calls'];
    return PersistedChatEntry(
      id: json['id'] is String ? json['id']! as String : '',
      role: json['role'] is String ? json['role']! as String : 'user',
      text: json['text'] is String ? json['text']! as String : '',
      status: json['status'] is String ? json['status']! as String : 'complete',
      createdAt: json['created_at'] is String
          ? DateTime.tryParse(json['created_at']! as String)
          : null,
      thinking: json['thinking'] is String ? json['thinking']! as String : '',
      errorCode: json['error_code'] is String
          ? json['error_code']! as String
          : null,
      errorMessage: json['error_message'] is String
          ? json['error_message']! as String
          : null,
      toolCalls: [
        if (rawCalls is List)
          for (final call in rawCalls)
            if (call is Map<String, Object?>)
              PersistedChatToolCall.fromJson(call),
      ],
    );
  }
}

final class PersistedChatToolCall {
  const PersistedChatToolCall({
    required this.id,
    required this.name,
    required this.label,
    required this.status,
    this.detail,
    this.output,
  });

  final String id;
  final String name;
  final String label;
  final String status;
  final String? detail;
  final String? output;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'label': label,
    'status': status,
    if (detail != null) 'detail': detail,
    if (output != null) 'output': output,
  };

  static PersistedChatToolCall fromJson(Map<String, Object?> json) =>
      PersistedChatToolCall(
        id: json['id'] is String ? json['id']! as String : '',
        name: json['name'] is String ? json['name']! as String : '',
        label: json['label'] is String ? json['label']! as String : '',
        status: json['status'] is String
            ? json['status']! as String
            : 'completed',
        detail: json['detail'] is String ? json['detail']! as String : null,
        output: json['output'] is String ? json['output']! as String : null,
      );
}

/// One completed message kept in the model-facing conversation history.
final class PersistedChatMessage {
  const PersistedChatMessage({
    required this.id,
    required this.role,
    required this.content,
  });

  final String id;
  final String role;
  final String content;

  Map<String, Object?> toJson() => {'id': id, 'role': role, 'content': content};

  static PersistedChatMessage fromJson(Map<String, Object?> json) =>
      PersistedChatMessage(
        id: json['id'] is String ? json['id']! as String : '',
        role: json['role'] is String ? json['role']! as String : 'user',
        content: json['content'] is String ? json['content']! as String : '',
      );
}

final class PersistedChatSession {
  const PersistedChatSession({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    this.entries = const [],
    this.history = const [],
  });

  final String id;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<PersistedChatEntry> entries;
  final List<PersistedChatMessage> history;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
    'entries': [for (final entry in entries) entry.toJson()],
    'history': [for (final message in history) message.toJson()],
  };

  static PersistedChatSession fromJson(Map<String, Object?> json) {
    final now = DateTime.fromMillisecondsSinceEpoch(0);
    DateTime readTime(Object? value) =>
        value is String ? DateTime.tryParse(value) ?? now : now;
    final rawEntries = json['entries'];
    final rawHistory = json['history'];
    return PersistedChatSession(
      id: json['id'] is String ? json['id']! as String : '',
      title: json['title'] is String ? json['title']! as String : '新会话',
      createdAt: readTime(json['created_at']),
      updatedAt: readTime(json['updated_at']),
      entries: [
        if (rawEntries is List)
          for (final entry in rawEntries)
            if (entry is Map<String, Object?>)
              PersistedChatEntry.fromJson(entry),
      ],
      history: [
        if (rawHistory is List)
          for (final message in rawHistory)
            if (message is Map<String, Object?>)
              PersistedChatMessage.fromJson(message),
      ],
    );
  }
}

final class PersistedChatWorkspace {
  const PersistedChatWorkspace({
    required this.activeSessionId,
    this.sessions = const [],
  });

  final String? activeSessionId;
  final List<PersistedChatSession> sessions;

  Map<String, Object?> toJson() => {
    'version': 1,
    'active_session_id': activeSessionId,
    'sessions': [for (final session in sessions) session.toJson()],
  };

  static PersistedChatWorkspace fromJson(Map<String, Object?> json) {
    final rawSessions = json['sessions'];
    return PersistedChatWorkspace(
      activeSessionId: json['active_session_id'] is String
          ? json['active_session_id']! as String
          : null,
      sessions: [
        if (rawSessions is List)
          for (final session in rawSessions)
            if (session is Map<String, Object?>)
              PersistedChatSession.fromJson(session),
      ],
    );
  }
}

/// A short list-row projection of a persisted session.
final class ChatSessionSummary {
  const ChatSessionSummary({
    required this.id,
    required this.title,
    required this.updatedAt,
    required this.turnCount,
  });

  final String id;
  final String title;
  final DateTime updatedAt;
  final int turnCount;
}

/// UI-only persistence seam, implemented by the app composition root.
///
/// The UI never touches files directly. `null` keeps the legacy in-memory
/// behaviour used by existing focused widget tests.
abstract interface class ChatSessionStore {
  Future<PersistedChatWorkspace?> loadWorkspace(String workspaceRoot);
  Future<void> saveWorkspace(
    String workspaceRoot,
    PersistedChatWorkspace workspace,
  );
}

final chatSessionStoreProvider = Provider<ChatSessionStore?>((ref) => null);
