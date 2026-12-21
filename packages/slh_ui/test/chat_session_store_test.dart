import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:slh_ui/slh_ui.dart';

import 'support/chat_fakes.dart';

final class _MemorySessionStore implements ChatSessionStore {
  final Map<String, PersistedChatWorkspace> workspaces = {};
  int saves = 0;

  @override
  Future<PersistedChatWorkspace?> loadWorkspace(String workspaceRoot) async =>
      workspaces[workspaceRoot];

  @override
  Future<void> saveWorkspace(
    String workspaceRoot,
    PersistedChatWorkspace workspace,
  ) async {
    saves += 1;
    workspaces[workspaceRoot] = workspace;
  }
}

final class _SettingsStub implements AppSettingsBackend {
  _SettingsStub(this._state);

  AppSettingsState _state;

  @override
  AppSettingsState get initialState => _state;

  AppSettingsState _same() => _state;

  @override
  Future<AppSettingsState> setThemeMode(ThemeMode mode) async => _same();

  @override
  Future<AppSettingsState> saveStrategy(ContextStrategyConfig config) async =>
      _same();

  @override
  Future<AppSettingsState> selectProfile(String profileId) async => _same();

  @override
  Future<AppSettingsState> saveProfileConnection(
    String profileId, {
    String? endpoint,
    String? apiKey,
    bool clearStoredCredential = false,
  }) async => _same();

  @override
  Future<AppSettingsState> saveWorkspaceRoot(String root) async {
    _state = _state.copyWith(workspaceRoot: root.trim());
    return _state;
  }

  @override
  Future<AppSettingsState> saveCodeToolSettings({
    required bool editEnabled,
    required bool observeEnabled,
  }) async => _same();
}

ProviderContainer _container({
  required ChatConnection connection,
  required ChatSessionStore store,
  required String workspaceRoot,
}) {
  final container = ProviderContainer(
    overrides: [
      chatConnectionProvider.overrideWithValue(connection),
      chatSessionStoreProvider.overrideWithValue(store),
      appSettingsBackendProvider.overrideWithValue(
        _SettingsStub(AppSettingsState(workspaceRoot: workspaceRoot)),
      ),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

Future<void> _settle() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}

void main() {
  test('persisted session models roundtrip stable JSON without secrets', () {
    final record = PersistedChatSession(
      id: 's-1',
      title: '修复工作区',
      createdAt: DateTime.utc(2026, 12, 22, 8),
      updatedAt: DateTime.utc(2026, 12, 22, 8, 5),
      entries: const [
        PersistedChatEntry(
          id: 'u-1',
          role: 'user',
          text: '请分析 bug',
          status: 'complete',
        ),
        PersistedChatEntry(
          id: 'a-1',
          role: 'assistant',
          text: '已定位',
          status: 'complete',
          thinking: '先读日志',
          toolCalls: [
            PersistedChatToolCall(
              id: 'call-1',
              name: 'read_file',
              label: '读取文件',
              status: 'completed',
              detail: 'lib/main.dart',
              output: 'ok',
            ),
          ],
        ),
      ],
      history: const [
        PersistedChatMessage(id: 'u-1', role: 'user', content: '请分析 bug'),
        PersistedChatMessage(id: 'a-1', role: 'assistant', content: '已定位'),
      ],
    );
    final workspace = PersistedChatWorkspace(
      activeSessionId: record.id,
      sessions: [record],
    );
    final decoded = PersistedChatWorkspace.fromJson(
      workspace.toJson().cast<String, Object?>(),
    );
    expect(decoded.activeSessionId, 's-1');
    expect(decoded.sessions.single.title, '修复工作区');
    expect(decoded.sessions.single.entries.last.toolCalls.single.output, 'ok');
    expect(decoded.sessions.single.history.first.content, '请分析 bug');
    expect(workspace.toJson().toString(), isNot(contains('apiKey')));
  });

  test(
    'saved session restores and continues prompt history after rebuild',
    () async {
      final store = _MemorySessionStore();
      final workspaceRoot = r'D:\repo-a';
      final gateway = ScriptedGateway([
        [
          ModelTextDelta('first answer'),
          ModelCompleted(finishReason: FinishReason.stop),
        ],
        [
          ModelTextDelta('after restore'),
          ModelCompleted(finishReason: FinishReason.stop),
        ],
      ]);
      final assembler = FakePromptAssembler();
      final container = _container(
        connection: testConnection(gateway, assembler: assembler),
        store: store,
        workspaceRoot: workspaceRoot,
      );
      final notifier = container.read(chatControllerProvider.notifier);
      await _settle();
      expect(
        container.read(chatControllerProvider).sessionPersistenceAttached,
        true,
      );
      expect(container.read(chatControllerProvider).sessions, hasLength(1));
      await notifier.send('first question');
      await _settle();
      final saved = store.workspaces[workspaceRoot]!;
      expect(saved.sessions.single.entries.map((entry) => entry.text), [
        'first question',
        'first answer',
      ]);
      expect(saved.sessions.single.history.map((message) => message.content), [
        'first question',
        'first answer',
      ]);
      expect(saved.sessions.single.title, 'first question');

      final restoredContainer = _container(
        connection: testConnection(gateway, assembler: assembler),
        store: store,
        workspaceRoot: workspaceRoot,
      );
      restoredContainer.read(chatControllerProvider);
      await _settle();
      final restored = restoredContainer.read(chatControllerProvider);
      expect(restored.entries.map((entry) => entry.text), [
        'first question',
        'first answer',
      ]);
      expect(restored.entries.last.status, ChatEntryStatus.complete);
      await restoredContainer
          .read(chatControllerProvider.notifier)
          .send('second question');
      await _settle();
      expect(assembler.histories.last.map((message) => message.content), [
        'first question',
        'first answer',
        'second question',
      ]);
      expect(
        store.workspaces[workspaceRoot]!.sessions.single.history,
        hasLength(4),
      );
    },
  );

  test(
    'new/switch/delete sessions and workspace roots stay isolated',
    () async {
      final store = _MemorySessionStore();
      final gateway = ScriptedGateway([
        [
          ModelTextDelta('one'),
          ModelCompleted(finishReason: FinishReason.stop),
        ],
        [
          ModelTextDelta('two'),
          ModelCompleted(finishReason: FinishReason.stop),
        ],
      ]);
      final container = _container(
        connection: testConnection(gateway),
        store: store,
        workspaceRoot: r'D:\repo-a',
      );
      final notifier = container.read(chatControllerProvider.notifier);
      await _settle();
      await notifier.send('question one');
      await _settle();
      final firstId = container.read(chatControllerProvider).activeSessionId!;
      notifier.startNewSession();
      await _settle();
      expect(container.read(chatControllerProvider).sessions, hasLength(2));
      expect(
        container.read(chatControllerProvider).activeSessionId,
        isNot(firstId),
      );
      await notifier.send('question two');
      await _settle();
      expect(store.workspaces[r'D:\repo-a']!.sessions, hasLength(2));

      notifier.openSession(firstId);
      await _settle();
      expect(
        container.read(chatControllerProvider).entries.first.text,
        'question one',
      );
      notifier.deleteSession(firstId);
      await _settle();
      expect(
        container.read(chatControllerProvider).entries.first.text,
        'question two',
      );
      expect(container.read(chatControllerProvider).sessions, hasLength(1));

      final other = _container(
        connection: testConnection(gateway),
        store: store,
        workspaceRoot: r'D:\repo-b',
      );
      other.read(chatControllerProvider);
      await _settle();
      expect(other.read(chatControllerProvider).entries, isEmpty);
      expect(other.read(chatControllerProvider).sessions, hasLength(1));
      expect(store.workspaces.containsKey(r'D:\repo-b'), true);
    },
  );

  test(
    'empty workspace (pure chat) still saves and restores sessions',
    () async {
      final store = _MemorySessionStore();
      final gateway = ScriptedGateway([
        [ModelTextDelta('ok'), ModelCompleted(finishReason: FinishReason.stop)],
      ]);
      final container = _container(
        connection: testConnection(gateway),
        store: store,
        workspaceRoot: '',
      );
      final notifier = container.read(chatControllerProvider.notifier);
      await _settle();
      expect(
        container.read(chatControllerProvider).sessionPersistenceAttached,
        true,
      );
      await notifier.send('pure chat question');
      await _settle();
      final saved = store.workspaces['']!;
      expect(saved.sessions.single.title, 'pure chat question');
      expect(saved.sessions.single.history, hasLength(2));

      final restoredContainer = _container(
        connection: testConnection(gateway),
        store: store,
        workspaceRoot: '',
      );
      restoredContainer.read(chatControllerProvider);
      await _settle();
      expect(
        restoredContainer.read(chatControllerProvider).entries.first.text,
        'pure chat question',
      );
    },
  );
}
