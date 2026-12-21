import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:slh_ui/slh_ui.dart';

final class _FakeSettingsBackend implements AppSettingsBackend {
  _FakeSettingsBackend()
    : _state = const AppSettingsState(
        profiles: [
          AppProfileView(
            id: 'cloud-profile',
            displayName: '云端 DeepSeek',
            modelName: 'deepseek-v4.1-flash',
            gatewayLabel: 'OpenAI · Responses',
            endpoint: '',
            hasCredential: false,
            credentialLabel: '尚未配置密钥',
          ),
          AppProfileView(
            id: 'local-profile',
            displayName: '本地 Qwen',
            modelName: 'qwen4-35b-a3b-ud-iq4_xs',
            gatewayLabel: 'Strata · Responses',
            endpoint: 'http://192.168.10.20:8080/v1',
            hasCredential: true,
            credentialLabel: '密钥已保存到测试安全存储',
          ),
        ],
      );

  AppSettingsState _state;

  String? savedEndpoint;
  String? savedApiKey;
  int themeSaves = 0;

  @override
  AppSettingsState get initialState => _state;

  @override
  Future<AppSettingsState> setThemeMode(ThemeMode mode) async {
    themeSaves++;
    _state = _state.copyWith(themeMode: mode);
    return _state;
  }

  @override
  Future<AppSettingsState> saveStrategy(ContextStrategyConfig config) async {
    _state = _state.copyWith(strategyConfig: config);
    return _state;
  }

  @override
  Future<AppSettingsState> selectProfile(String profileId) async {
    _state = _state.copyWith(selectedProfileId: profileId, clearError: true);
    return _state;
  }

  @override
  Future<AppSettingsState> saveProfileConnection(
    String profileId, {
    String? endpoint,
    String? apiKey,
    bool clearStoredCredential = false,
  }) async {
    savedEndpoint = endpoint;
    savedApiKey = apiKey;
    final updated = [
      for (final profile in _state.profiles)
        if (profile.id == profileId)
          AppProfileView(
            id: profile.id,
            displayName: profile.displayName,
            modelName: profile.modelName,
            gatewayLabel: profile.gatewayLabel,
            endpoint: endpoint ?? profile.endpoint,
            hasCredential: apiKey != null || profile.hasCredential,
            credentialLabel: apiKey != null
                ? '密钥已保存到测试安全存储'
                : profile.credentialLabel,
          )
        else
          profile,
    ];
    _state = _state.copyWith(
      profiles: updated,
      selectedProfileId: profileId,
      clearError: true,
      persistenceNote: 'settings.json · Windows DPAPI（测试）',
    );
    return _state;
  }

  @override
  Future<AppSettingsState> saveWorkspaceRoot(String root) async {
    _state = _state.copyWith(workspaceRoot: root.trim(), clearError: true);
    return _state;
  }

  @override
  Future<AppSettingsState> saveCodeToolSettings({
    required bool editEnabled,
    required bool observeEnabled,
  }) async {
    _state = _state.copyWith(
      codeEditEnabled: editEnabled,
      codeObserveEnabled: editEnabled && observeEnabled,
    );
    return _state;
  }
}

void main() {
  testWidgets(
    'settings dialog selects profile and saves endpoint/key write-only',
    (tester) async {
      final backend = _FakeSettingsBackend();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appSettingsBackendProvider.overrideWithValue(backend),
            traceMetadataLoaderProvider.overrideWithValue(null),
          ],
          child: const SlhApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('app-settings-button')));
      await tester.pumpAndSettle();
      expect(find.text('模型与本地设置'), findsOneWidget);
      expect(
        find.byKey(const Key('profile-chip-cloud-profile')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('profile-chip-local-profile')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('profile-chip-cloud-profile')));
      await tester.pumpAndSettle();
      expect(backend.initialState.selectedProfileId, 'cloud-profile');

      await tester.enterText(
        find.byKey(const Key('settings-endpoint-input')),
        'https://example.invalid/v1',
      );
      await tester.enterText(
        find.byKey(const Key('settings-api-key-input')),
        'test-only-ui-key',
      );
      await tester.ensureVisible(
        find.byKey(const Key('profile-chip-local-profile')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile-chip-local-profile')));
      await tester.pumpAndSettle();
      expect(backend.initialState.selectedProfileId, 'local-profile');
      expect(find.text('密钥已保存到测试安全存储'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('settings-endpoint-input')),
        'http://192.168.10.21:8080/v1',
      );
      await tester.enterText(
        find.byKey(const Key('settings-api-key-input')),
        'test-only-new-key',
      );
      await tester.ensureVisible(
        find.byKey(const Key('settings-save-connection')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings-save-connection')));
      await tester.pumpAndSettle();
      expect(backend.savedEndpoint, 'http://192.168.10.21:8080/v1');
      expect(backend.savedApiKey, 'test-only-new-key');
      // The entered key is cleared after save and never rendered as text.
      expect(find.text('test-only-new-key'), findsNothing);
      expect(find.textContaining('Windows DPAPI（测试）'), findsWidgets);

      final before = backend.themeSaves;
      await tester.ensureVisible(find.byKey(const Key('settings-dark-mode')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings-dark-mode')));
      await tester.pumpAndSettle();
      expect(backend.themeSaves, before + 1);
      expect(backend.initialState.themeMode, ThemeMode.dark);

      await tester.ensureVisible(
        find.byKey(const Key('settings-workspace-input')),
      );
      await tester.enterText(
        find.byKey(const Key('settings-workspace-input')),
        r'D:\GitHub\slh',
      );
      await tester.ensureVisible(
        find.byKey(const Key('settings-save-workspace')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings-save-workspace')));
      await tester.pumpAndSettle();
      expect(backend.initialState.workspaceRoot, r'D:\GitHub\slh');

      await tester.ensureVisible(find.byKey(const Key('settings-code-edit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings-code-edit')));
      await tester.pumpAndSettle();
      expect(backend.initialState.codeEditEnabled, isTrue);
      await tester.ensureVisible(
        find.byKey(const Key('settings-code-observe')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings-code-observe')));
      await tester.pumpAndSettle();
      expect(backend.initialState.codeObserveEnabled, isTrue);
      // Turning edit off also turns observation off; no hidden write consent.
      await tester.ensureVisible(find.byKey(const Key('settings-code-edit')));
      await tester.tap(find.byKey(const Key('settings-code-edit')));
      await tester.pumpAndSettle();
      expect(backend.initialState.codeEditEnabled, isFalse);
      expect(backend.initialState.codeObserveEnabled, isFalse);
    },
  );

  testWidgets(
    'settings dialog exposes trace viewer only with an injected loader',
    (tester) async {
      final backend = _FakeSettingsBackend();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appSettingsBackendProvider.overrideWithValue(backend),
            traceMetadataLoaderProvider.overrideWithValue(null),
          ],
          child: const SlhApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('app-settings-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('trace-viewer-button')), findsNothing);
      await tester.tap(find.byKey(const Key('settings-close')));
      await tester.pumpAndSettle();

      final requested = <String>[];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appSettingsBackendProvider.overrideWithValue(backend),
            traceMetadataLoaderProvider.overrideWithValue((
              path, {
              onlyKinds,
            }) async {
              requested.add(path);
              return TraceMetadataViewData(
                summary: summarizeTraceMetadata(const []),
                timelineText: 'timeline:\nempty',
              );
            }),
          ],
          child: const SlhApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('app-settings-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('trace-viewer-button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('trace-viewer-button')));
      await tester.pumpAndSettle();
      expect(find.text('只读 Trace 查看器'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('trace-viewer-path-field')),
        'C:\\traces\\settings.slh-trace',
      );
      await tester.tap(find.byKey(const Key('trace-viewer-load-button')));
      await tester.pumpAndSettle();
      expect(requested, ['C:\\traces\\settings.slh-trace']);
      expect(find.byKey(const Key('trace-summary-panel')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'settings dialog exposes capability declarations only with an injected loader',
    (tester) async {
      final backend = _FakeSettingsBackend();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appSettingsBackendProvider.overrideWithValue(backend),
            capabilityDeclarationLoaderProvider.overrideWithValue(null),
          ],
          child: const SlhApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('app-settings-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('capability-viewer-button')), findsNothing);
      await tester.tap(find.byKey(const Key('settings-close')));
      await tester.pumpAndSettle();

      final requested = <String>[];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appSettingsBackendProvider.overrideWithValue(backend),
            capabilityDeclarationLoaderProvider.overrideWithValue((path) async {
              requested.add(path);
              return const [
                CapabilityDeclarationSummary(
                  id: 'settings.plugin.sample',
                  version: 2,
                  kind: 'custom',
                  sha256Hex: 'abc123',
                  storedFileName: 'abc123.json',
                ),
              ];
            }),
          ],
          child: const SlhApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('app-settings-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('capability-viewer-button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('capability-viewer-button')));
      await tester.pumpAndSettle();
      expect(find.text('只读能力声明'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('capability-viewer-path-field')),
        'C:\\local\\capabilities',
      );
      await tester.tap(find.byKey(const Key('capability-viewer-load-button')));
      await tester.pumpAndSettle();
      expect(requested, ['C:\\local\\capabilities']);
      expect(
        find.byKey(const Key('capability-row-settings.plugin.sample')),
        findsOneWidget,
      );
      expect(find.textContaining('enabled=false'), findsOneWidget);
      expect(find.textContaining('executed=false'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
