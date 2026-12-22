import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:slh_contracts/slh_contracts.dart';
import 'package:slh_domain/slh_domain.dart';

import 'chat_connection.dart';
import '../settings/app_settings.dart';
import 'chat_session_store.dart';

enum ChatEntryStatus { complete, streaming, failed, cancelled }

/// Presentation-layer message row. Domain [Message] stays the compact prompt
/// vocabulary; this row adds only visible request state and reported usage.
final class ChatEntry {
  const ChatEntry({
    required this.id,
    required this.role,
    required this.text,
    required this.status,
    this.images = const [],
    this.usage,
    this.finishReason,
    this.elapsed,
    this.timeToFirstToken,
    this.thinking = '',
    this.toolCalls = const [],
    this.errorCode,
    this.errorMessage,
    this.createdAt,
  });

  final String id;
  final MessageRole role;
  final String text;
  final ChatEntryStatus status;
  final List<MessageImage> images;
  final Usage? usage;
  final FinishReason? finishReason;

  /// Wall time from request start to terminal completion, for completed turns.
  final Duration? elapsed;

  /// Wall time from request start to the first visible text delta.
  final Duration? timeToFirstToken;

  /// Provider-supplied thinking text (visible only as collapsed one-line preview
  /// until the user expands it).
  final String thinking;

  /// Tool calls started during this response, in start order.
  final List<ChatToolCall> toolCalls;
  final String? errorCode;
  final String? errorMessage;

  /// Local wall-clock time when this visible entry was created.
  final DateTime? createdAt;

  bool get isUser => role == MessageRole.user;
  bool get isAssistant => role == MessageRole.assistant;

  /// End-to-end average output speed for this completed turn.
  ///
  /// Uses provider-reported completion tokens over all elapsed time (including
  /// time to first token and any subagent wait), never a pure decode claim.
  double? get outputTokensPerSecond {
    final usage = this.usage;
    final elapsed = this.elapsed;
    if (!isAssistant ||
        usage == null ||
        elapsed == null ||
        !usage.completionTokens.isProviderReported ||
        elapsed.inMicroseconds <= 0) {
      return null;
    }
    return usage.completionTokens.value /
        (elapsed.inMicroseconds / Duration.microsecondsPerSecond);
  }

  ChatEntry copyWith({
    String? text,
    List<MessageImage>? images,
    ChatEntryStatus? status,
    Usage? usage,
    FinishReason? finishReason,
    Duration? elapsed,
    Duration? timeToFirstToken,
    String? thinking,
    List<ChatToolCall>? toolCalls,
    String? errorCode,
    String? errorMessage,
    DateTime? createdAt,
  }) {
    return ChatEntry(
      id: id,
      role: role,
      text: text ?? this.text,
      images: images ?? this.images,
      status: status ?? this.status,
      usage: usage ?? this.usage,
      finishReason: finishReason ?? this.finishReason,
      elapsed: elapsed ?? this.elapsed,
      timeToFirstToken: timeToFirstToken ?? this.timeToFirstToken,
      thinking: thinking ?? this.thinking,
      toolCalls: toolCalls ?? this.toolCalls,
      errorCode: errorCode ?? this.errorCode,
      errorMessage: errorMessage ?? this.errorMessage,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

enum ChatToolCallStatus { running, completed, failed, cancelled }

/// One real tool invocation observed inside a response.
final class ChatToolCall {
  const ChatToolCall({
    required this.id,
    required this.name,
    required this.label,
    required this.status,
    this.detail,
    this.output,
    this.images = const [],
  });

  final String id;
  final String name;
  final String label;
  final ChatToolCallStatus status;
  final String? detail;
  final String? output;
  final List<MessageImage> images;

  ChatToolCall copyWith({
    ChatToolCallStatus? status,
    String? output,
    List<MessageImage>? images,
  }) {
    return ChatToolCall(
      id: id,
      name: name,
      label: label,
      status: status ?? this.status,
      detail: detail,
      output: output ?? this.output,
      images: images ?? this.images,
    );
  }
}

enum ChatSubagentStatus { running, completed, failed, cancelled }

/// One real delegated subagent task observed in the current session.
final class ChatSubagent {
  const ChatSubagent({
    required this.id,
    required this.label,
    required this.status,
    this.progress,
    this.summary,
  });

  final String id;
  final String label;
  final ChatSubagentStatus status;
  final String? progress;
  final String? summary;

  ChatSubagent copyWith({
    ChatSubagentStatus? status,
    String? progress,
    String? summary,
  }) {
    return ChatSubagent(
      id: id,
      label: label,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      summary: summary ?? this.summary,
    );
  }
}

const _notProvided = Object();

/// Real local-estimate breakdown of the prompt sent for the latest request.
/// History includes the per-message framing overhead of SLH's estimator.
final class ChatPromptComposition {
  const ChatPromptComposition({
    required this.stablePrefixTokens,
    required this.dynamicContextTokens,
    required this.historyTokens,
    required this.summaryTokens,
    required this.toolOutputTokens,
    required this.totalTokens,
  });

  final int stablePrefixTokens;
  final int dynamicContextTokens;
  final int historyTokens;
  final int summaryTokens;
  final int toolOutputTokens;
  final int totalTokens;
}

/// Wall-clock source for throughput metrics. Tests can override it with a
/// deterministic advancing clock; production uses [DateTime.now].
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final class ChatState {
  const ChatState({
    this.entries = const [],
    this.isStreaming = false,
    this.lastUsage,
    this.lastPromptEstimate,
    this.subagents = const [],
    this.liveOutputTokensPerSecond,
    this.liveOutputTokenEstimate,
    this.strategyConfig = const ContextStrategyConfig(),
    this.lastCompression,
    this.lastComposition,
    this.pendingInputApproval,
    this.activeSessionId,
    this.sessions = const [],
    this.sessionPersistenceAttached = false,
    this.sessionHistoryLoading = false,
    this.sessionError,
  });

  final List<ChatEntry> entries;
  final bool isStreaming;

  /// Latest completed response usage. Null means the backend did not report it
  /// (or no response has completed yet), never a fabricated zero.
  final Usage? lastUsage;

  /// Local estimate of the prompt used for the most recent request.
  final TokenCount? lastPromptEstimate;

  /// Subagent tasks started by the current cloud conversation, in start order.
  final List<ChatSubagent> subagents;

  /// While streaming: local-estimate output tokens divided by elapsed wall time
  /// since the request started. Null when not streaming or time has not moved.
  final double? liveOutputTokensPerSecond;

  /// While streaming: local estimate of visible output tokens so far.
  final int? liveOutputTokenEstimate;

  /// In-memory strategy choices applied to the next/current request.
  final ContextStrategyConfig strategyConfig;

  /// Most recent real ContextManager decision, or null if the strategy was not
  /// enabled for that request. Unchanged history is not called compression.
  final CompressionResult? lastCompression;

  /// Breakdown of the latest assembled prompt, computed with the same local
  /// estimator as the prompt assembler. Null when no prompt was assembled.
  final ChatPromptComposition? lastComposition;

  /// The exact controlled-input plan awaiting an explicit user decision.
  final SlhInputApprovalRequest? pendingInputApproval;

  /// Persisted conversation identity/list, when the app attached a session
  /// store and a workspace is open. Null/empty keeps the legacy single
  /// in-memory conversation.
  final String? activeSessionId;
  final List<ChatSessionSummary> sessions;
  final bool sessionPersistenceAttached;
  final bool sessionHistoryLoading;
  final String? sessionError;

  bool get hasEntries => entries.isNotEmpty;

  int get turnCount => entries.where((entry) => entry.isUser).length;

  int get completedResponseCount => entries
      .where(
        (entry) =>
            entry.isAssistant && entry.status == ChatEntryStatus.complete,
      )
      .length;

  ChatEntry? get lastEntry => entries.isEmpty ? null : entries.last;

  int get runningSubagentCount => subagents
      .where((task) => task.status == ChatSubagentStatus.running)
      .length;

  ChatEntry? get lastCompletedAssistant {
    for (var index = entries.length - 1; index >= 0; index -= 1) {
      final entry = entries[index];
      if (entry.isAssistant && entry.status == ChatEntryStatus.complete) {
        return entry;
      }
    }
    return null;
  }

  /// Cumulative end-to-end output speed over completed turns that have both
  /// provider-reported completion tokens and real elapsed time.
  ///
  /// It includes time to first token and backend/network waiting, so it is
  /// explicitly not a pure decode-loop rate.
  double? get averageOutputTokensPerSecond {
    var tokens = 0;
    var micros = 0;
    var count = 0;
    for (final entry in entries) {
      final usage = entry.usage;
      final elapsed = entry.elapsed;
      if (!entry.isAssistant ||
          entry.status != ChatEntryStatus.complete ||
          usage == null ||
          elapsed == null ||
          !usage.completionTokens.isProviderReported) {
        continue;
      }
      tokens += usage.completionTokens.value;
      micros += elapsed.inMicroseconds;
      count += 1;
    }
    if (count == 0 || micros <= 0) {
      return null;
    }
    return tokens / (micros / Duration.microsecondsPerSecond);
  }

  ChatState copyWith({
    List<ChatEntry>? entries,
    bool? isStreaming,
    Object? lastUsage = _notProvided,
    Object? lastPromptEstimate = _notProvided,
    List<ChatSubagent>? subagents,
    Object? liveOutputTokensPerSecond = _notProvided,
    Object? liveOutputTokenEstimate = _notProvided,
    ContextStrategyConfig? strategyConfig,
    Object? lastCompression = _notProvided,
    Object? lastComposition = _notProvided,
    Object? pendingInputApproval = _notProvided,
    Object? activeSessionId = _notProvided,
    List<ChatSessionSummary>? sessions,
    bool? sessionPersistenceAttached,
    bool? sessionHistoryLoading,
    Object? sessionError = _notProvided,
  }) {
    return ChatState(
      entries: entries == null ? this.entries : List.unmodifiable(entries),
      isStreaming: isStreaming ?? this.isStreaming,
      lastUsage: identical(lastUsage, _notProvided)
          ? this.lastUsage
          : lastUsage as Usage?,
      lastPromptEstimate: identical(lastPromptEstimate, _notProvided)
          ? this.lastPromptEstimate
          : lastPromptEstimate as TokenCount?,
      subagents: subagents == null
          ? this.subagents
          : List.unmodifiable(subagents),
      liveOutputTokensPerSecond:
          identical(liveOutputTokensPerSecond, _notProvided)
          ? this.liveOutputTokensPerSecond
          : liveOutputTokensPerSecond as double?,
      liveOutputTokenEstimate: identical(liveOutputTokenEstimate, _notProvided)
          ? this.liveOutputTokenEstimate
          : liveOutputTokenEstimate as int?,
      strategyConfig: strategyConfig ?? this.strategyConfig,
      lastCompression: identical(lastCompression, _notProvided)
          ? this.lastCompression
          : lastCompression as CompressionResult?,
      lastComposition: identical(lastComposition, _notProvided)
          ? this.lastComposition
          : lastComposition as ChatPromptComposition?,
      pendingInputApproval: identical(pendingInputApproval, _notProvided)
          ? this.pendingInputApproval
          : pendingInputApproval as SlhInputApprovalRequest?,
      activeSessionId: identical(activeSessionId, _notProvided)
          ? this.activeSessionId
          : activeSessionId as String?,
      sessions: sessions == null ? this.sessions : List.unmodifiable(sessions),
      sessionPersistenceAttached:
          sessionPersistenceAttached ?? this.sessionPersistenceAttached,
      sessionHistoryLoading:
          sessionHistoryLoading ?? this.sessionHistoryLoading,
      sessionError: identical(sessionError, _notProvided)
          ? this.sessionError
          : sessionError as String?,
    );
  }
}

/// Presentation state for the single in-memory conversation.
final chatControllerProvider = NotifierProvider<ChatController, ChatState>(
  ChatController.new,
);

/// Owns the real request lifecycle: assemble → stream → commit/cancel/fail.
///
/// Only a successful turn enters the history sent on the next request. Failed
/// and cancelled rows remain visible for honesty but are not treated as model
/// context. The app may inject a [ChatSessionStore] for local session history;
/// with no store the legacy in-memory-only behaviour is preserved.
class ChatController extends Notifier<ChatState> {
  CancelToken? _activeCancel;
  String? _activeAssistantId;
  int _nextId = 1;
  Completer<SlhInputApprovalDecision>? _pendingApprovalDecision;
  List<Message> _completedHistory = [];
  DateTime? _startedAt;
  DateTime? _firstTokenAt;
  ContextManager? _contextManager;
  ContextStrategyConfig? _contextManagerConfig;
  bool _cancelRequested = false;
  ChatSessionStore? _sessionStore;
  String _sessionWorkspaceRoot = '';
  int _sessionGeneration = 0;
  List<PersistedChatSession> _persistedSessions = [];
  String? _activeSessionId;
  bool _sessionsLoaded = false;
  Future<void> _saveQueue = Future<void>.value();
  final Set<String> _sessionApprovedTools = {};
  final Set<String> _sessionApprovedMcpServers = {};

  void _resetRuntime({bool settleApproval = true}) {
    if (settleApproval) {
      _settlePendingApproval(
        const SlhInputApprovalDecision.denied('new_session'),
      );
    }
    _activeCancel?.cancel();
    _activeCancel = null;
    _activeAssistantId = null;
    _nextId = 1;
    _completedHistory = [];
    _startedAt = null;
    _firstTokenAt = null;
    _contextManager = null;
    _contextManagerConfig = null;
    _cancelRequested = false;
    _sessionApprovedTools.clear();
    _sessionApprovedMcpServers.clear();
  }

  @override
  ChatState build() {
    final connection = ref.watch(chatConnectionProvider);
    final workspaceRoot = ref
        .watch(appSettingsProvider.select((state) => state.workspaceRoot))
        .trim();
    final store = ref.watch(chatSessionStoreProvider);
    _resetRuntime(settleApproval: false);
    _sessionStore = store;
    _sessionWorkspaceRoot = workspaceRoot;
    _sessionGeneration += 1;
    _persistedSessions = [];
    _activeSessionId = null;
    _sessionsLoaded = false;
    _saveQueue = Future<void>.value();
    // Local sessions are useful even when no code workspace is open: the
    // empty workspace root is simply another independent session bucket.
    final persistent = store != null;
    if (persistent) {
      unawaited(_restoreSessions(_sessionGeneration, store, workspaceRoot));
    }
    return ChatState(
      strategyConfig:
          connection?.strategyConfig ?? const ContextStrategyConfig(),
      sessionPersistenceAttached: persistent,
      sessionHistoryLoading: persistent,
    );
  }

  void startNewSession() {
    if (state.sessionPersistenceAttached) {
      if (!_sessionsLoaded) return;
      _resetRuntime();
      _createNewPersistedSession();
      return;
    }
    _resetRuntime();
    state = ChatState(strategyConfig: state.strategyConfig);
  }

  Future<void> _restoreSessions(
    int generation,
    ChatSessionStore store,
    String workspaceRoot,
  ) async {
    PersistedChatWorkspace? snapshot;
    try {
      snapshot = await store.loadWorkspace(workspaceRoot);
    } on Object catch (error) {
      if (generation != _sessionGeneration) return;
      state = state.copyWith(
        sessionHistoryLoading: false,
        sessionError: '会话恢复失败：${_errorMessage(error)}',
      );
      return;
    }
    if (generation != _sessionGeneration || !identical(store, _sessionStore)) {
      return;
    }
    _persistedSessions = [
      for (final session
          in snapshot?.sessions ?? const <PersistedChatSession>[])
        if (session.id.isNotEmpty) session,
    ];
    _sessionsLoaded = true;
    var active = snapshot?.activeSessionId;
    if (active == null ||
        !_persistedSessions.any((session) => session.id == active)) {
      active = _persistedSessions.isEmpty ? null : _persistedSessions.first.id;
    }
    if (active == null) {
      _createNewPersistedSession();
      return;
    }
    _activeSessionId = active;
    _loadSessionIntoState(_persistedSessions.firstWhere((s) => s.id == active));
  }

  void _createNewPersistedSession() {
    final now = ref.read(clockProvider)();
    final base =
        'session-${now.microsecondsSinceEpoch.toRadixString(36)}-${_persistedSessions.length}';
    var id = base;
    var suffix = 1;
    while (_persistedSessions.any((session) => session.id == id)) {
      id = '$base-${suffix++}';
    }
    final record = PersistedChatSession(
      id: id,
      title: '新会话',
      createdAt: now,
      updatedAt: now,
    );
    _persistedSessions.insert(0, record);
    _activeSessionId = id;
    _nextId = 1;
    state = ChatState(
      strategyConfig: state.strategyConfig,
      activeSessionId: id,
      sessions: _sessionSummaries(),
      sessionPersistenceAttached: true,
      sessionHistoryLoading: false,
    );
    _persistWorkspace();
  }

  List<ChatSessionSummary> _sessionSummaries() {
    final sorted = [..._persistedSessions]
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return [
      for (final session in sorted)
        ChatSessionSummary(
          id: session.id,
          title: session.title,
          updatedAt: session.updatedAt,
          turnCount: session.entries
              .where((entry) => entry.role == 'user')
              .length,
        ),
    ];
  }

  void _loadSessionIntoState(PersistedChatSession session) {
    _nextId = session.entries.length + 1;
    _completedHistory = [
      for (final message in session.history)
        Message(
          id: message.id,
          role: message.role == 'assistant'
              ? MessageRole.assistant
              : MessageRole.user,
          content: message.content,
        ),
    ];
    state = ChatState(
      strategyConfig: state.strategyConfig,
      entries: [
        for (final entry in session.entries) _entryFromPersisted(entry),
      ],
      activeSessionId: session.id,
      sessions: _sessionSummaries(),
      sessionPersistenceAttached: true,
      sessionHistoryLoading: false,
    );
  }

  ChatEntry _entryFromPersisted(PersistedChatEntry entry) {
    final role = entry.role == 'assistant'
        ? MessageRole.assistant
        : MessageRole.user;
    final status = switch (entry.status) {
      'complete' => ChatEntryStatus.complete,
      'failed' => ChatEntryStatus.failed,
      'cancelled' => ChatEntryStatus.cancelled,
      _ => ChatEntryStatus.failed,
    };
    return ChatEntry(
      id: entry.id,
      role: role,
      text: entry.text,
      status: status,
      createdAt: entry.createdAt,
      thinking: entry.thinking,
      errorCode: entry.errorCode,
      errorMessage: entry.errorMessage,
      toolCalls: [
        for (final call in entry.toolCalls)
          ChatToolCall(
            id: call.id,
            name: call.name,
            label: call.label,
            status: switch (call.status) {
              'running' => ChatToolCallStatus.running,
              'failed' => ChatToolCallStatus.failed,
              'cancelled' => ChatToolCallStatus.cancelled,
              _ => ChatToolCallStatus.completed,
            },
            detail: call.detail,
            output: call.output,
          ),
      ],
    );
  }

  PersistedChatEntry _persistedEntry(ChatEntry entry) => PersistedChatEntry(
    id: entry.id,
    role: entry.role.name,
    text: entry.text,
    status: entry.status.name,
    createdAt: entry.createdAt,
    thinking: entry.thinking,
    errorCode: entry.errorCode,
    errorMessage: entry.errorMessage,
    toolCalls: [
      for (final call in entry.toolCalls)
        PersistedChatToolCall(
          id: call.id,
          name: call.name,
          label: call.label,
          status: call.status.name,
          detail: call.detail,
          output: call.output,
        ),
    ],
  );

  void _updateActiveRecordFromState() {
    final id = _activeSessionId;
    if (!state.sessionPersistenceAttached || !_sessionsLoaded || id == null) {
      return;
    }
    final index = _persistedSessions.indexWhere((session) => session.id == id);
    if (index < 0) return;
    final now = ref.read(clockProvider)();
    final previous = _persistedSessions[index];
    _persistedSessions[index] = PersistedChatSession(
      id: id,
      title: chatSessionTitle(state.entries),
      createdAt: previous.createdAt,
      updatedAt: now,
      entries: [
        for (final entry in state.entries)
          if (entry.status != ChatEntryStatus.streaming) _persistedEntry(entry),
      ],
      history: [
        for (final message in _completedHistory)
          PersistedChatMessage(
            id: message.id,
            role: message.role.name,
            content: message.content,
          ),
      ],
    );
    state = state.copyWith(sessions: _sessionSummaries(), sessionError: null);
    _persistWorkspace();
  }

  void _persistWorkspace() {
    final store = _sessionStore;
    if (store == null || !_sessionsLoaded) {
      return;
    }
    final generation = _sessionGeneration;
    final snapshot = PersistedChatWorkspace(
      activeSessionId: _activeSessionId,
      sessions: List.unmodifiable(_persistedSessions),
    );
    final workspaceRoot = _sessionWorkspaceRoot;
    _saveQueue = _saveQueue.then((_) async {
      if (generation != _sessionGeneration) return;
      try {
        await store.saveWorkspace(workspaceRoot, snapshot);
      } on Object catch (error) {
        if (generation == _sessionGeneration) {
          state = state.copyWith(
            sessionError: '会话保存失败：${_errorMessage(error)}',
          );
        }
      }
    });
  }

  void openSession(String id) {
    if (!state.sessionPersistenceAttached ||
        !_sessionsLoaded ||
        state.isStreaming ||
        id == _activeSessionId) {
      return;
    }
    final index = _persistedSessions.indexWhere((session) => session.id == id);
    if (index < 0) return;
    _resetRuntime();
    _activeSessionId = id;
    _loadSessionIntoState(_persistedSessions[index]);
    _persistWorkspace();
  }

  void deleteSession(String id) {
    if (!state.sessionPersistenceAttached ||
        !_sessionsLoaded ||
        state.isStreaming) {
      return;
    }
    final index = _persistedSessions.indexWhere((session) => session.id == id);
    if (index < 0) return;
    _persistedSessions.removeAt(index);
    if (id == _activeSessionId) {
      _resetRuntime();
      if (_persistedSessions.isEmpty) {
        _createNewPersistedSession();
        return;
      }
      _activeSessionId = _persistedSessions.first.id;
      _loadSessionIntoState(_persistedSessions.first);
    } else {
      state = state.copyWith(sessions: _sessionSummaries());
    }
    _persistWorkspace();
  }

  void cancelActive() {
    _settlePendingApproval(const SlhInputApprovalDecision.denied('cancelled'));
    _cancelRequested = true;
    _activeCancel?.cancel();
  }

  String _approvalKey(SlhInputApprovalRequest request) =>
      '${request.toolName}|${request.target}';

  String? _mcpServerName(SlhInputApprovalRequest request) {
    if (request.toolName != 'mcp_call') return null;
    final index = request.target.indexOf(' / ');
    if (index <= 0) return null;
    return request.target.substring(0, index);
  }

  bool _isRememberableForSession(SlhInputApprovalRequest request) =>
      request.toolName == 'mcp_call' || request.toolName == 'plugin_check';

  bool _isSessionApproved(SlhInputApprovalRequest request) {
    if (_sessionApprovedTools.contains(_approvalKey(request))) return true;
    final server = _mcpServerName(request);
    return server != null && _sessionApprovedMcpServers.contains(server);
  }

  /// Explicit decision from the UI approval panel for the single pending
  /// controlled-input request. The optional memory-only grants apply only to
  /// plugin tools (mcp_call/plugin_check) and reset with the runtime/session.
  void respondInputApproval(
    bool approved, {
    bool rememberForSession = false,
    bool rememberMcpServer = false,
  }) {
    final request = state.pendingInputApproval;
    if (approved && request != null) {
      if (rememberForSession && _isRememberableForSession(request)) {
        _sessionApprovedTools.add(_approvalKey(request));
      }
      final server = rememberMcpServer ? _mcpServerName(request) : null;
      if (server != null) _sessionApprovedMcpServers.add(server);
    }
    _settlePendingApproval(
      approved
          ? const SlhInputApprovalDecision.approved()
          : const SlhInputApprovalDecision.denied('denied by user'),
    );
  }

  void _settlePendingApproval(SlhInputApprovalDecision decision) {
    final pending = _pendingApprovalDecision;
    if (pending != null && !pending.isCompleted) {
      pending.complete(decision);
    }
    _pendingApprovalDecision = null;
    if (state.pendingInputApproval != null) {
      state = state.copyWith(pendingInputApproval: null);
    }
  }

  /// Validated runtime strategy change. Takes effect on the next request; a
  /// real summary manager is rebuilt lazily with the new policy. Calibration
  /// starts fresh after a policy change, and conversations stay in memory.
  void updateStrategyConfig(ContextStrategyConfig config) {
    if (state.isStreaming) {
      return;
    }
    final connection = ref.read(chatConnectionProvider);
    connection?.applyStrategyConfig?.call(config);
    _contextManager = null;
    _contextManagerConfig = null;
    state = state.copyWith(strategyConfig: config, lastCompression: null);
    unawaited(ref.read(appSettingsProvider.notifier).saveStrategy(config));
  }

  Future<void> send(
    String rawText, {
    List<MessageImage> images = const [],
  }) async {
    await _sendInternal(rawText, images: images);
    if (!state.isStreaming) {
      _updateActiveRecordFromState();
    }
  }

  Future<void> _sendInternal(
    String rawText, {
    List<MessageImage> images = const [],
  }) async {
    final connection = ref.read(chatConnectionProvider);
    final text = rawText.trim();
    if (connection == null ||
        (text.isEmpty && images.isEmpty) ||
        images.length > MessageImage.maxImagesPerMessage ||
        state.isStreaming) {
      return;
    }
    final messageImages = List<MessageImage>.unmodifiable(images);

    final userId = 'u-${_nextId++}';
    final assistantId = 'a-${_nextId++}';
    final entryTime = ref.read(clockProvider)();
    final userMessage = Message(
      id: userId,
      role: MessageRole.user,
      content: text,
      images: messageImages,
    );
    final priorUsage = state.lastUsage;
    state = state.copyWith(
      entries: List.unmodifiable([
        ...state.entries,
        ChatEntry(
          id: userId,
          role: MessageRole.user,
          text: text,
          images: messageImages,
          status: ChatEntryStatus.complete,
          createdAt: entryTime,
        ),
        ChatEntry(
          id: assistantId,
          role: MessageRole.assistant,
          text: '',
          status: ChatEntryStatus.streaming,
          createdAt: entryTime,
        ),
      ]),
      isStreaming: true,
      lastUsage: null,
      lastPromptEstimate: null,
      liveOutputTokensPerSecond: null,
      liveOutputTokenEstimate: null,
      lastCompression: null,
      lastComposition: null,
    );
    _activeAssistantId = assistantId;
    _cancelRequested = false;
    var promptHistory = <Message>[..._completedHistory, userMessage];

    final managerFactory = connection.contextManagerFactory;
    final strategy = state.strategyConfig;
    if (strategy.rollingSummaryEnabled && managerFactory != null) {
      if (_contextManager == null || _contextManagerConfig != strategy) {
        _contextManager = managerFactory(strategy);
        _contextManagerConfig = strategy;
      }
      try {
        final compressed = await _contextManager!.maybeCompress(
          promptHistory,
          priorUsage ??
              Usage(
                promptTokens: TokenCount.zero,
                completionTokens: TokenCount.zero,
              ),
        );
        if (_activeAssistantId != assistantId) {
          return;
        }
        if (_cancelRequested) {
          _finishWithoutSuccess(
            assistantId,
            ChatEntryStatus.cancelled,
            text: '',
          );
          return;
        }
        if (compressed.wasCompressed) {
          promptHistory = List<Message>.of(compressed.messages);
        }
        state = state.copyWith(lastCompression: compressed);
      } catch (error) {
        if (_activeAssistantId == assistantId) {
          _finishWithoutSuccess(
            assistantId,
            ChatEntryStatus.failed,
            text: '',
            errorCode: 'context_error',
            errorMessage: _errorMessage(error),
          );
        }
        return;
      }
    }
    if (_activeAssistantId != assistantId) {
      return;
    }
    if (_cancelRequested) {
      _finishWithoutSuccess(assistantId, ChatEntryStatus.cancelled, text: '');
      return;
    }

    final AssembledPrompt prompt;
    try {
      prompt = connection.promptAssembler.assemble(
        SessionState(id: 'slh-ui-session', history: promptHistory),
        connection.budget,
      );
    } catch (error) {
      if (_activeAssistantId == assistantId) {
        _finishWithoutSuccess(
          assistantId,
          ChatEntryStatus.failed,
          text: '',
          errorCode: 'prompt_error',
          errorMessage: _errorMessage(error),
        );
      }
      return;
    }

    state = state.copyWith(
      lastPromptEstimate: prompt.promptTokens,
      lastComposition: _composePrompt(prompt, connection.gateway),
    );
    final cancel = CancelToken();
    _activeCancel = cancel;
    _activeAssistantId = assistantId;
    _startedAt = ref.read(clockProvider)();
    _firstTokenAt = null;
    final buffer = StringBuffer();
    final thinking = StringBuffer();
    ModelCompleted? completed;
    ModelFailed? failed;
    var cancelled = false;
    final approvalBroker = connection.inputApprovalBroker;
    Future<SlhInputApprovalDecision> approvalHandler(
      SlhInputApprovalRequest request,
      CancelToken? requestCancel,
    ) async {
      if (_isSessionApproved(request)) {
        return const SlhInputApprovalDecision.approved();
      }
      if (_pendingApprovalDecision != null) {
        return const SlhInputApprovalDecision.denied('approval_in_progress');
      }
      final completer = Completer<SlhInputApprovalDecision>();
      _pendingApprovalDecision = completer;
      void onCancel() {
        _settlePendingApproval(
          const SlhInputApprovalDecision.denied('cancelled'),
        );
      }

      requestCancel?.addListener(onCancel);
      state = state.copyWith(pendingInputApproval: request);
      try {
        return await completer.future;
      } finally {
        requestCancel?.removeListener(onCancel);
        if (identical(_pendingApprovalDecision, completer)) {
          _pendingApprovalDecision = null;
        }
        if (identical(state.pendingInputApproval, request)) {
          state = state.copyWith(pendingInputApproval: null);
        }
      }
    }

    approvalBroker?.setHandler(approvalHandler);

    try {
      await for (final event in connection.gateway.stream(prompt, cancel)) {
        if (_activeAssistantId != assistantId) {
          return;
        }
        switch (event) {
          case ModelTextDelta(:final text):
            buffer.write(text);
            final now = ref.read(clockProvider)();
            _firstTokenAt ??= now;
            _updateEntry(
              assistantId,
              (entry) => entry.copyWith(text: buffer.toString()),
            );
            final estimate = connection.gateway
                .countTokens(buffer.toString())
                .value;
            final startedAt = _startedAt;
            final elapsedMicros = startedAt == null
                ? 0
                : now.difference(startedAt).inMicroseconds;
            state = state.copyWith(
              liveOutputTokenEstimate: estimate,
              liveOutputTokensPerSecond: elapsedMicros > 0
                  ? estimate / (elapsedMicros / Duration.microsecondsPerSecond)
                  : null,
            );
          case ModelCompleted():
            completed = event;
          case ModelThinkingDelta(:final text):
            thinking.write(text);
            _updateEntry(
              assistantId,
              (entry) => entry.copyWith(thinking: thinking.toString()),
            );
          case ModelToolCallStarted(
            :final toolCallId,
            :final name,
            :final label,
            :final detail,
          ):
            _updateEntry(
              assistantId,
              (entry) => entry.copyWith(
                toolCalls: [
                  ...entry.toolCalls,
                  ChatToolCall(
                    id: toolCallId,
                    name: name,
                    label: label,
                    detail: detail,
                    status: ChatToolCallStatus.running,
                  ),
                ],
              ),
            );
          case ModelToolCallFinished(
            :final toolCallId,
            :final failed,
            :final output,
            :final images,
          ):
            _updateEntry(
              assistantId,
              (entry) => entry.copyWith(
                toolCalls: [
                  for (final call in entry.toolCalls)
                    if (call.id == toolCallId)
                      call.copyWith(
                        status: failed
                            ? ChatToolCallStatus.failed
                            : ChatToolCallStatus.completed,
                        output: output,
                        images: images,
                      )
                    else
                      call,
                ],
              ),
            );
          case ModelFailed():
            failed = event;
          case ModelCancelled():
            cancelled = true;
          case ModelSubagentStarted(:final taskId, :final label):
            _upsertSubagent(
              ChatSubagent(
                id: taskId,
                label: label,
                status: ChatSubagentStatus.running,
              ),
            );
          case ModelSubagentProgress(:final taskId, :final message):
            _updateSubagent(taskId, (task) => task.copyWith(progress: message));
          case ModelSubagentFinished(
            :final taskId,
            :final failed,
            :final resultSummary,
          ):
            _updateSubagent(
              taskId,
              (task) => task.copyWith(
                status: failed
                    ? ChatSubagentStatus.failed
                    : ChatSubagentStatus.completed,
                summary: resultSummary,
              ),
            );
        }
      }
    } catch (error) {
      if (_activeAssistantId == assistantId) {
        _finishWithoutSuccess(
          assistantId,
          ChatEntryStatus.failed,
          text: buffer.toString(),
          errorCode: 'unexpected_error',
          errorMessage: _errorMessage(error),
        );
      }
      return;
    } finally {
      approvalBroker?.clearHandler(approvalHandler);
      if (_activeAssistantId == assistantId) {
        _settlePendingApproval(
          const SlhInputApprovalDecision.denied('stream_ended'),
        );
      }
    }

    if (_activeAssistantId != assistantId) {
      return;
    }
    _activeCancel = null;
    _activeAssistantId = null;

    if (completed != null) {
      final completedAt = ref.read(clockProvider)();
      final elapsed = _elapsedBetween(_startedAt, completedAt);
      final timeToFirstToken = _elapsedBetween(_startedAt, _firstTokenAt);
      _completedHistory = [
        ...promptHistory,
        Message(
          id: assistantId,
          role: MessageRole.assistant,
          content: buffer.toString(),
        ),
      ];
      _updateEntry(
        assistantId,
        (entry) => entry.copyWith(
          text: buffer.toString(),
          status: ChatEntryStatus.complete,
          usage: completed!.usage,
          finishReason: completed.finishReason,
          elapsed: elapsed,
          timeToFirstToken: timeToFirstToken,
          toolCalls: _settleToolCalls(
            entry.toolCalls,
            ChatToolCallStatus.completed,
          ),
        ),
      );
      state = state.copyWith(
        isStreaming: false,
        lastUsage: completed.usage,
        liveOutputTokensPerSecond: null,
        liveOutputTokenEstimate: null,
      );
      _startedAt = null;
      _firstTokenAt = null;
      _settleRunningSubagents(ChatSubagentStatus.failed);
      return;
    }

    if (failed != null) {
      _finishWithoutSuccess(
        assistantId,
        ChatEntryStatus.failed,
        text: buffer.toString(),
        errorCode: failed.code,
        errorMessage: failed.message,
      );
      return;
    }

    if (cancelled) {
      _settleRunningSubagents(ChatSubagentStatus.cancelled);
      _finishWithoutSuccess(
        assistantId,
        ChatEntryStatus.cancelled,
        text: buffer.toString(),
      );
      return;
    }

    _finishWithoutSuccess(
      assistantId,
      ChatEntryStatus.failed,
      text: buffer.toString(),
      errorCode: 'missing_terminal_event',
      errorMessage: '流在没有终止事件的情况下结束。',
    );
  }

  void _updateEntry(String id, ChatEntry Function(ChatEntry) update) {
    final index = state.entries.indexWhere((entry) => entry.id == id);
    if (index < 0) {
      return;
    }
    final entries = List<ChatEntry>.of(state.entries);
    entries[index] = update(entries[index]);
    state = state.copyWith(entries: entries);
  }

  void _upsertSubagent(ChatSubagent subagent) {
    final index = state.subagents.indexWhere((task) => task.id == subagent.id);
    final tasks = List<ChatSubagent>.of(state.subagents);
    if (index < 0) {
      tasks.add(subagent);
    } else {
      tasks[index] = subagent;
    }
    state = state.copyWith(subagents: tasks);
  }

  void _updateSubagent(String id, ChatSubagent Function(ChatSubagent) update) {
    final index = state.subagents.indexWhere((task) => task.id == id);
    if (index < 0) {
      return;
    }
    final tasks = List<ChatSubagent>.of(state.subagents);
    tasks[index] = update(tasks[index]);
    state = state.copyWith(subagents: tasks);
  }

  void _settleRunningSubagents(ChatSubagentStatus status) {
    if (state.subagents.any(
      (task) => task.status == ChatSubagentStatus.running,
    )) {
      state = state.copyWith(
        subagents: [
          for (final task in state.subagents)
            task.status == ChatSubagentStatus.running
                ? task.copyWith(status: status)
                : task,
        ],
      );
    }
  }

  void _finishWithoutSuccess(
    String assistantId,
    ChatEntryStatus status, {
    required String text,
    String? errorCode,
    String? errorMessage,
  }) {
    if (_activeAssistantId == assistantId) {
      _activeCancel = null;
      _activeAssistantId = null;
    }
    _updateEntry(
      assistantId,
      (entry) => entry.copyWith(
        text: text,
        status: status,
        toolCalls: _settleToolCalls(
          entry.toolCalls,
          status == ChatEntryStatus.cancelled
              ? ChatToolCallStatus.cancelled
              : ChatToolCallStatus.failed,
        ),
        errorCode: errorCode,
        errorMessage: errorMessage,
      ),
    );
    if (status == ChatEntryStatus.failed) {
      _settleRunningSubagents(ChatSubagentStatus.failed);
    } else if (status == ChatEntryStatus.cancelled) {
      _settleRunningSubagents(ChatSubagentStatus.cancelled);
    }
    _startedAt = null;
    _firstTokenAt = null;
    state = state.copyWith(
      isStreaming: false,
      liveOutputTokensPerSecond: null,
      liveOutputTokenEstimate: null,
    );
  }

  static Duration? _elapsedBetween(DateTime? start, DateTime? end) {
    if (start == null || end == null) {
      return null;
    }
    final difference = end.difference(start);
    return difference.isNegative ? Duration.zero : difference;
  }

  static List<ChatToolCall> _settleToolCalls(
    List<ChatToolCall> calls,
    ChatToolCallStatus status,
  ) {
    return [
      for (final call in calls)
        call.status == ChatToolCallStatus.running
            ? call.copyWith(status: status)
            : call,
    ];
  }

  static ChatPromptComposition _composePrompt(
    AssembledPrompt prompt,
    ModelGateway gateway,
  ) {
    final stable = gateway.countTokens(prompt.stablePrefix).value;
    final dynamicContext = gateway.countTokens(prompt.dynamicContext).value;
    var history = 0;
    var summary = 0;
    var toolOutputs = 0;
    for (final message in prompt.messages) {
      final tokens = gateway.countTokens(message.content).value;
      final imageTokens = message.images.length * MessageImage.estimatedTokens;
      if (message.isTool) {
        toolOutputs += tokens;
      } else if (message.isUser &&
          message.content.trimLeft().startsWith(
            '[Summary of the earlier conversation]',
          )) {
        summary += tokens;
      } else {
        history += tokens + imageTokens;
      }
    }
    // The assembler adds a small per-message framing estimate; attribute the
    // difference to the history column so the displayed parts sum to the total.
    final contentTotal =
        stable + dynamicContext + history + summary + toolOutputs;
    final framing = math.max(0, prompt.promptTokens.value - contentTotal);
    return ChatPromptComposition(
      stablePrefixTokens: stable,
      dynamicContextTokens: dynamicContext,
      historyTokens: history + framing,
      summaryTokens: summary,
      toolOutputTokens: toolOutputs,
      totalTokens: prompt.promptTokens.value,
    );
  }

  static String _errorMessage(Object error) {
    if (error is StateError) {
      return error.message.toString();
    }
    return error.toString();
  }
}

/// Title used by the session sidebar and conversation header.
String chatSessionTitle(List<ChatEntry> entries) {
  for (final entry in entries) {
    if (!entry.isUser) {
      continue;
    }
    if (entry.text.trim().isEmpty && entry.images.isNotEmpty) {
      return entry.images.length == 1 ? '图片消息' : '图片消息（${entry.images.length}）';
    }
    final firstLine = entry.text.trim().split('\n').first.trim();
    if (firstLine.isEmpty) {
      continue;
    }
    final compact = firstLine.replaceAll(RegExp(r'\s+'), ' ');
    final runes = compact.runes.toList(growable: false);
    if (runes.length <= 42) {
      return compact;
    }
    return '${String.fromCharCodes(runes.take(42))}…';
  }
  return '新会话';
}
