import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slh_app/src/app_settings_backend.dart';
import 'package:slh_app/src/local_settings_store.dart';
import 'package:slh_app/src/model_profiles.dart';
import 'package:slh_app/src/prompt_assets.dart';
import 'package:slh_app/src/secret_vault.dart';
import 'package:slh_domain/slh_domain.dart';

final class _MemoryVault implements SecretVault {
  final values = <String, String>{};

  @override
  bool get persistent => true;

  @override
  String get storageLabel => 'test memory vault';

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String secret) async {
    values[key] = secret;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'local settings store round-trips atomically and tolerates corrupt JSON',
    () {
      final dir = Directory.systemTemp.createTempSync('slh-settings-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final store = LocalSettingsStore(File('${dir.path}/settings.json'));
      expect(store.load(), isEmpty);
      store.save({
        'version': 1,
        'theme': 'dark',
        'selectedProfileId': 'p1',
        'endpoints': {'p1': 'https://example.invalid/v1'},
      });
      expect(store.load()['theme'], 'dark');
      expect(store.load()['selectedProfileId'], 'p1');
      File('${dir.path}/settings.json').writeAsStringSync('{not valid json');
      expect(store.load(), isEmpty);
    },
  );

  test(
    'Windows DPAPI vault is persistent and never stores plaintext',
    () async {
      if (!Platform.isWindows) {
        return;
      }
      final dir = Directory.systemTemp.createTempSync('slh-vault-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}/secrets.vault');
      final vault = WindowsDpapiSecretVault(file);
      await vault.write('local-qwen', 'test-only-secret-value');
      expect(await vault.read('local-qwen'), 'test-only-secret-value');
      expect(
        file.readAsStringSync(),
        isNot(contains('test-only-secret-value')),
      );
      final reopened = WindowsDpapiSecretVault(file);
      expect(await reopened.read('local-qwen'), 'test-only-secret-value');
      await reopened.delete('local-qwen');
      expect(await reopened.read('local-qwen'), isNull);
      expect(file.existsSync(), isFalse);
    },
  );

  test(
    'persistent backend remembers recent workspaces across restart',
    () async {
      final dir = Directory.systemTemp.createTempSync('slh-recent-workspaces-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final configFile = File('${dir.path}/settings.json');
      final backend = await PersistentAppSettingsBackend.load(
        store: LocalSettingsStore(configFile),
        vault: _MemoryVault(),
        environment: const {},
      );
      await backend.saveWorkspaceRoot(r'D:\repo-a');
      await backend.saveWorkspaceRoot(r'D:\repo-b');
      await backend.saveWorkspaceRoot(r'D:\repo-a');
      expect(backend.initialState.workspaceRoot, r'D:\repo-a');
      expect(backend.initialState.recentWorkspaces, [
        r'D:\repo-a',
        r'D:\repo-b',
      ]);
      await backend.dispose();

      final reopened = await PersistentAppSettingsBackend.load(
        store: LocalSettingsStore(configFile),
        vault: _MemoryVault(),
        environment: const {},
      );
      addTearDown(reopened.dispose);
      expect(reopened.initialState.workspaceRoot, r'D:\repo-a');
      expect(reopened.initialState.recentWorkspaces, [
        r'D:\repo-a',
        r'D:\repo-b',
      ]);
      expect(configFile.readAsStringSync(), isNot(contains('secret')));
    },
  );

  test(
    'persistent backend restores theme, profile, endpoint, strategy and key',
    () async {
      final profiles = ModelProfileRegistry.parse(
        await rootBundle.loadString('assets/model_profiles.json'),
      );
      final prompts = PromptAssetRegistry.parse(
        await rootBundle.loadString('assets/prompts/prompt_profiles.json'),
      );
      final dir = Directory.systemTemp.createTempSync('slh-backend-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final store = LocalSettingsStore(File('${dir.path}/settings.json'));
      final vault = _MemoryVault();

      final backend = await PersistentAppSettingsBackend.load(
        store: store,
        vault: vault,
        profiles: profiles,
        promptAssets: prompts,
        environment: const {},
      );
      expect(backend.initialState.profiles, hasLength(2));
      await backend.setThemeMode(ThemeMode.dark);
      await backend.saveStrategy(
        const ContextStrategyConfig(
          rollingSummaryEnabled: false,
          summaryThresholdRatio: 0.72,
          keepRecentMessages: 4,
          toolOutputTruncation: ToolOutputTruncationPolicy(
            enabled: false,
            maxCharacters: 2048,
          ),
        ),
      );
      final selected = await backend.selectProfile(
        'local-qwen4-35b-a3b-strata',
      );
      expect(selected.selectedProfileId, 'local-qwen4-35b-a3b-strata');
      expect(selected.connection, isNull);
      expect(selected.errorMessage, isNotNull);

      final saved = await backend.saveProfileConnection(
        'local-qwen4-35b-a3b-strata',
        endpoint: 'http://192.168.10.20:8080/v1',
        apiKey: 'test-only-secret-key',
      );
      expect(saved.errorMessage, isNull);
      expect(saved.connection, isNotNull);
      expect(saved.connection!.profileId, 'local-qwen4-35b-a3b-strata');
      expect(saved.connection!.strategyConfig.rollingSummaryEnabled, isFalse);
      final withWorkspace = await backend.saveWorkspaceRoot(dir.path);
      expect(withWorkspace.errorMessage, isNull);
      expect(withWorkspace.workspaceRoot, dir.path);
      expect(withWorkspace.connection!.codeReadOnlyEnabled, isTrue);
      final withCodeTools = await backend.saveCodeToolSettings(
        editEnabled: true,
        observeEnabled: true,
      );
      expect(withCodeTools.errorMessage, isNull);
      expect(withCodeTools.codeEditEnabled, isTrue);
      expect(withCodeTools.codeObserveEnabled, isTrue);
      expect(withCodeTools.connection!.codeEditEnabled, isTrue);
      expect(withCodeTools.connection!.promptProfileId, 'code_workspace.v10');
      final serialized = jsonEncode(store.load());
      expect(serialized, isNot(contains('test-only-secret-key')));
      expect(
        vault.values['local-qwen4-35b-a3b-strata'],
        'test-only-secret-key',
      );

      // Simulate an app restart with a fresh backend over the same files/vault.
      final reopened = await PersistentAppSettingsBackend.load(
        store: LocalSettingsStore(File('${dir.path}/settings.json')),
        vault: vault,
        profiles: profiles,
        promptAssets: prompts,
        environment: const {},
      );
      addTearDown(reopened.dispose);
      expect(reopened.initialState.themeMode, ThemeMode.dark);
      expect(
        reopened.initialState.selectedProfileId,
        'local-qwen4-35b-a3b-strata',
      );
      expect(reopened.initialState.connection, isNotNull);
      expect(reopened.initialState.workspaceRoot, dir.path);
      expect(reopened.initialState.connection!.codeReadOnlyEnabled, isFalse);
      expect(reopened.initialState.codeEditEnabled, isTrue);
      expect(reopened.initialState.codeObserveEnabled, isTrue);
      expect(reopened.initialState.connection!.codeEditEnabled, isTrue);
      expect(reopened.initialState.strategyConfig.summaryThresholdRatio, 0.72);
      expect(reopened.initialState.strategyConfig.keepRecentMessages, 4);
      expect(
        reopened.initialState.strategyConfig.toolOutputTruncation.enabled,
        isFalse,
      );
      expect(
        reopened.initialState.profiles
            .firstWhere((p) => p.id == 'local-qwen4-35b-a3b-strata')
            .endpoint,
        'http://192.168.10.20:8080/v1',
      );
      await backend.dispose();

      // Environment credentials remain a fallback for a profile when no UI key
      // was saved; they are never copied into settings.json.
      final cloudEnvDir = Directory.systemTemp.createTempSync('slh-cloud-env-');
      addTearDown(() => cloudEnvDir.deleteSync(recursive: true));
      final cloud = await PersistentAppSettingsBackend.load(
        store: LocalSettingsStore(File('${cloudEnvDir.path}/settings.json')),
        vault: _MemoryVault(),
        profiles: profiles,
        promptAssets: prompts,
        environment: const {
          'SLH_CLOUD_BASE_URL': 'https://api.example.invalid/v1',
          'SLH_API_KEY': 'test-only-env-key',
        },
      );
      final cloudState = await cloud.selectProfile('cloud-deepseek-v4.1-flash');
      expect(cloudState.connection, isNotNull);
      expect(cloudState.connection!.profileId, 'cloud-deepseek-v4.1-flash');
      await cloud.dispose();
    },
  );
}
