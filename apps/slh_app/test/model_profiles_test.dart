import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_app/src/chat_bootstrap.dart';
import 'package:slh_app/src/model_profiles.dart';
import 'package:slh_app/src/prompt_assets.dart';

Future<ModelProfileRegistry> _loadRegistry() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  return ModelProfileRegistry.parse(
    await rootBundle.loadString('assets/model_profiles.json'),
  );
}

Future<(ModelProfileRegistry, PromptAssetRegistry)> _loadRegistries() async {
  final profiles = await _loadRegistry();
  final prompts = PromptAssetRegistry.parse(
    await rootBundle.loadString('assets/prompts/prompt_profiles.json'),
  );
  return (profiles, prompts);
}

void main() {
  test(
    'model profile registry covers cloud and local approved defaults',
    () async {
      final registry = await _loadRegistry();
      expect(
        registry.profiles.keys,
        containsAll([
          'cloud-deepseek-v4.1-flash',
          'local-qwen4-35b-a3b-strata',
        ]),
      );
      final cloud = registry.byId('cloud-deepseek-v4.1-flash')!;
      expect(cloud.gateway, 'openai');
      expect(cloud.baseUrlEnv, 'SLH_CLOUD_BASE_URL');
      expect(cloud.credentialEnv, 'SLH_API_KEY');
      expect(cloud.contextWindow, 1000000);
      expect(cloud.maxOutputTokens, 1024);
      expect(cloud.thinkingEnabled, isTrue);
      expect(cloud.supportsImages, isFalse);
      expect(cloud.subagentsEnabled, isTrue);
      expect(cloud.allowPrivateHttp, isFalse);
      expect(cloud.strategyDefaults.rollingSummaryEnabled, isTrue);

      final local = registry.byId('local-qwen4-35b-a3b-strata')!;
      expect(local.model, 'qwen4-35b-a3b-ud-iq4_xs');
      expect(local.baseUrlEnv, 'SLH_STRATA_BASE_URL');
      expect(local.credentialEnv, 'STRATA_API_KEY');
      expect(local.contextWindow, 262144);
      expect(local.reasoningEffort, 'xhigh');
      expect(local.thinkingEnabled, isTrue);
      expect(local.supportsImages, isTrue);
      expect(local.subagentsEnabled, isFalse);
      expect(local.allowPrivateHttp, isTrue);
      // User approved B default-on after the cloud_strong transfer gate met.
      expect(local.strategyDefaults.rollingSummaryEnabled, isTrue);
      expect(local.strategyDefaults.toolOutputTruncation.enabled, isTrue);
      expect(local.promptProfile, 'cloud_strong.v1');
    },
  );

  test('SLH_PROFILE resolves local profile and explicit env overrides', () async {
    final (registry, promptAssets) = await _loadRegistries();
    final env = <String, String>{
      'SLH_PROFILE': 'local-qwen4-35b-a3b-strata',
      'SLH_STRATA_BASE_URL': 'http://192.168.10.20:8080/v1',
      'STRATA_API_KEY': 'test-only-key',
    };
    final connection = chatConnectionFromEnvironment(
      env,
      profiles: registry,
      promptAssets: promptAssets,
    );
    expect(connection, isNotNull);
    addTearDown(connection!.close);
    expect(connection.profileId, 'local-qwen4-35b-a3b-strata');
    expect(connection.promptProfileId, 'cloud_strong.v1');
    expect(promptAssets.byId('cloud_strong.v1')!.version, 1);
    expect(
      (connection.promptAssembler as HarnessPromptAssembler).stableInstructions,
      promptAssets.byId('cloud_strong.v1')!.stableInstructions,
    );
    expect(connection.modelName, 'qwen4-35b-a3b-ud-iq4_xs');
    expect(connection.budget.contextWindow, 262144);
    expect(connection.budget.maxOutputTokens, 1024);
    expect(connection.thinkingEnabled, isTrue);
    expect(connection.visionEnabled, isTrue);
    expect(connection.subagentsEnabled, isFalse);
    expect(connection.providerLabel, 'Strata · Responses');
    expect(connection.strategyConfig.rollingSummaryEnabled, isTrue);
    expect(connection.strategyConfig.toolOutputTruncation.enabled, isTrue);

    // Explicit env always wins over profile defaults.
    final overridden = chatConnectionFromEnvironment(
      {
        ...env,
        'SLH_SUMMARY': '0',
        'SLH_THINKING': '0',
        'SLH_VISION': '0',
        'SLH_MAX_OUTPUT_TOKENS': '2048',
        'SLH_MODEL': 'override-model',
      },
      profiles: registry,
      promptAssets: promptAssets,
    );
    expect(overridden, isNotNull);
    addTearDown(overridden!.close);
    expect(overridden.modelName, 'override-model');
    expect(overridden.budget.maxOutputTokens, 2048);
    expect(overridden.thinkingEnabled, isFalse);
    expect(overridden.visionEnabled, isFalse);
    expect(overridden.strategyConfig.rollingSummaryEnabled, isFalse);

    // No silent fallback to an official URL when a profile endpoint is absent.
    expect(
      chatConnectionFromEnvironment(
        {'SLH_PROFILE': 'local-qwen4-35b-a3b-strata'},
        profiles: registry,
        promptAssets: promptAssets,
      ),
      isNull,
    );
    expect(
      chatConnectionFromEnvironment(
        {...env, 'SLH_PROFILE': 'unknown-profile'},
        profiles: registry,
        promptAssets: promptAssets,
      ),
      isNull,
    );
  });

  test('cloud profile keeps private HTTP off and cloud subagents on', () async {
    final (registry, promptAssets) = await _loadRegistries();
    final cloud = chatConnectionFromEnvironment(
      {
        'SLH_PROFILE': 'cloud-deepseek-v4.1-flash',
        'SLH_CLOUD_BASE_URL': 'https://api.example.invalid/v1',
        'SLH_API_KEY': 'test-only-key',
      },
      profiles: registry,
      promptAssets: promptAssets,
    );
    expect(cloud, isNotNull);
    addTearDown(cloud!.close);
    expect(cloud.profileId, 'cloud-deepseek-v4.1-flash');
    expect(cloud.modelName, 'deepseek-v4.1-flash');
    expect(cloud.providerLabel, 'OpenAI · Responses');
    expect(cloud.subagentsEnabled, isTrue);
    expect(cloud.thinkingEnabled, isTrue);
    expect(cloud.visionEnabled, isFalse);
    expect(cloud.budget.contextWindow, 1000000);

    // A cloud profile cannot be pointed at plain private LAN HTTP by a stray
    // base-url env without explicit opt-in.
    expect(
      chatConnectionFromEnvironment(
        {
          'SLH_PROFILE': 'cloud-deepseek-v4.1-flash',
          'SLH_CLOUD_BASE_URL': 'http://192.168.10.20:8080/v1',
          'SLH_API_KEY': 'test-only-key',
        },
        profiles: registry,
        promptAssets: promptAssets,
      ),
      isNull,
    );
  });

  test(
    'legacy SLH_VISION explicitly enables image attachment capability',
    () async {
      final base = <String, String>{
        'SLH_PROVIDER': 'openai',
        'SLH_MODEL': 'vision-test-model',
        'SLH_BASE_URL': 'https://api.example.invalid/v1',
        'SLH_API_KEY': 'test-only-key',
      };
      final plain = chatConnectionFromEnvironment(base);
      expect(plain, isNotNull);
      addTearDown(plain!.close);
      expect(plain.visionEnabled, isFalse);

      final vision = chatConnectionFromEnvironment({
        ...base,
        'SLH_VISION': '1',
      });
      expect(vision, isNotNull);
      addTearDown(vision!.close);
      expect(vision.visionEnabled, isTrue);
    },
  );

  test('profile registry rejects unknown versions and duplicate ids', () async {
    expect(
      () => ModelProfileRegistry.parse('{"schemaVersion":2,"profiles":[]}'),
      throwsFormatException,
    );
    final raw = await rootBundle.loadString('assets/model_profiles.json');
    final decoded = jsonDecode(raw) as Map<String, Object?>;
    final list = (decoded['profiles']! as List<Object?>)
        .cast<Map<String, Object?>>();
    decoded['profiles'] = [...list, list.first];
    expect(
      () => ModelProfileRegistry.parse(jsonEncode(decoded)),
      throwsFormatException,
    );
  });
}
