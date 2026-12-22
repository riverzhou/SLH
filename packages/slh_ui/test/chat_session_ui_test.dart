import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:slh_ui/slh_ui.dart';

import 'support/chat_fakes.dart';

final class _Store implements ChatSessionStore {
  final Map<String, PersistedChatWorkspace> data = {};

  @override
  Future<PersistedChatWorkspace?> loadWorkspace(String root) async =>
      data[root];

  @override
  Future<void> saveWorkspace(
    String root,
    PersistedChatWorkspace workspace,
  ) async {
    data[root] = workspace;
  }
}

final class _Settings implements AppSettingsBackend {
  _Settings(this._state);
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
  Future<AppSettingsState> saveCodeToolSettings({
    required bool editEnabled,
    required bool observeEnabled,
  }) async {
    _state = _state.copyWith(
      codeEditEnabled: editEnabled,
      codeObserveEnabled: observeEnabled,
    );
    return _state;
  }

  @override
  Future<AppSettingsState> saveWorkspaceRoot(String root) async {
    final next = root.trim();
    _state = _state.copyWith(
      workspaceRoot: next,
      recentWorkspaces: next.isEmpty
          ? _state.recentWorkspaces
          : [
              next,
              for (final item in _state.recentWorkspaces)
                if (item != next) item,
            ],
    );
    return _state;
  }
}

PersistedChatSession _session(String id, String title, String text) {
  return PersistedChatSession(
    id: id,
    title: title,
    createdAt: DateTime.utc(2026, 12, 22, 8),
    updatedAt: DateTime.utc(2026, 12, 22, 8, 1),
    entries: [
      PersistedChatEntry(
        id: '$id-u',
        role: 'user',
        text: text,
        status: 'complete',
      ),
    ],
    history: [PersistedChatMessage(id: '$id-u', role: 'user', content: text)],
  );
}

void main() {
  testWidgets('workspace switcher and persisted session list work in UI', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const workspaceA = r'D:\repo-a';
    const workspaceB = r'D:\repo-b';
    final store = _Store();
    store.data[workspaceA] = PersistedChatWorkspace(
      activeSessionId: 'a-old',
      sessions: [
        _session('a-old', '旧会话', 'old question'),
        _session('a-other', '另一个会话', 'other question'),
      ],
    );
    store.data[workspaceB] = PersistedChatWorkspace(
      activeSessionId: 'b-1',
      sessions: [_session('b-1', 'B 工作区会话', 'b question')],
    );
    final settings = _Settings(
      const AppSettingsState(
        workspaceRoot: workspaceA,
        recentWorkspaces: [workspaceA],
      ),
    );
    final gateway = ScriptedGateway([]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appSettingsBackendProvider.overrideWithValue(settings),
          chatConnectionProvider.overrideWithValue(testConnection(gateway)),
          chatSessionStoreProvider.overrideWithValue(store),
          promptPluginCatalogProvider.overrideWithValue(
            const PromptPluginCatalog(
              plugins: [
                PromptPlugin(
                  id: 'review',
                  name: '代码审查',
                  description: '只读审查这个仓库',
                  prompt: '请做一次只读代码审查，不要修改文件。',
                ),
              ],
            ),
          ),
          workspaceFolderCreatorProvider.overrideWithValue((path) async {}),
        ],
        child: const SlhApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('session-row-a-old')), findsOneWidget);
    expect(find.text('旧会话'), findsOneWidget);
    await tester.tap(find.byKey(const Key('session-row-a-other')));
    await tester.pumpAndSettle();
    var container = ProviderScope.containerOf(
      tester.element(find.byType(SlhWorkspaceShell)),
    );
    expect(container.read(chatControllerProvider).activeSessionId, 'a-other');
    expect(
      container.read(chatControllerProvider).entries.single.text,
      'other question',
    );

    await tester.tap(find.byKey(const Key('open-workspace-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('workspace-switcher-dialog')), findsOneWidget);
    expect(find.byKey(const Key('workspace-switcher-create')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('workspace-switcher-input')),
      workspaceB,
    );
    await tester.tap(find.byKey(const Key('workspace-switcher-apply')));
    await tester.pumpAndSettle();
    expect(settings.initialState.workspaceRoot, workspaceB);
    expect(settings.initialState.recentWorkspaces.first, workspaceB);
    container = ProviderScope.containerOf(
      tester.element(find.byType(SlhWorkspaceShell)),
    );
    expect(container.read(chatControllerProvider).activeSessionId, 'b-1');
    expect(
      container.read(chatControllerProvider).entries.single.text,
      'b question',
    );
    expect(find.byKey(const Key('session-row-b-1')), findsOneWidget);
    expect(find.byKey(const Key('conversation-access-bar')), findsOneWidget);
    expect(find.byKey(const Key('composer-workspace-button')), findsOneWidget);
    await tester.tap(find.byKey(const Key('composer-permission-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('允许编辑与 bash（显式同意）'));
    await tester.pumpAndSettle();
    expect(settings.initialState.codeEditEnabled, true);
    expect(find.text('编辑 + bash'), findsOneWidget);

    await tester.tap(find.byKey(const Key('new-session-button')));
    await tester.pumpAndSettle();
    container = ProviderScope.containerOf(
      tester.element(find.byType(SlhWorkspaceShell)),
    );
    expect(container.read(chatControllerProvider).sessions, hasLength(2));
    expect(
      container.read(chatControllerProvider).activeSessionId,
      isNot('b-1'),
    );
    expect(store.data[workspaceB]!.sessions, hasLength(2));

    await tester.tap(find.byKey(const Key('session-delete-b-1')));
    await tester.pumpAndSettle();
    expect(container.read(chatControllerProvider).sessions, hasLength(1));
    expect(store.data[workspaceB]!.sessions, hasLength(1));

    await tester.tap(find.byKey(const Key('composer-plugin-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('代码审查'));
    await tester.pumpAndSettle();
    final composer = tester.widget<TextField>(
      find.byKey(const Key('composer-input')),
    );
    expect(composer.controller!.text, '请做一次只读代码审查，不要修改文件。');
    expect(gateway.prompts, isEmpty);
  });
}
