import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_app/src/chat_bootstrap.dart';
import 'package:slh_app/src/model_profiles.dart';
import 'package:slh_app/src/prompt_assets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'workspace environment pins code_readonly prompt and read-only tools',
    () async {
      final profiles = ModelProfileRegistry.parse(
        await rootBundle.loadString('assets/model_profiles.json'),
      );
      final prompts = PromptAssetRegistry.parse(
        await rootBundle.loadString('assets/prompts/prompt_profiles.json'),
      );
      final dir = Directory.systemTemp.createTempSync('slh-code-bootstrap-');
      addTearDown(() => dir.deleteSync(recursive: true));
      File('${dir.path}${Platform.pathSeparator}AGENTS.md')
          .writeAsStringSync('# C1 test rule\nRead before answer.\n');

      final connection = chatConnectionFromEnvironment(
        {
          'SLH_PROFILE': 'cloud-deepseek-v4.1-flash',
          'SLH_CLOUD_BASE_URL': 'https://api.example.invalid/v1',
          'SLH_API_KEY': 'test-only-key',
          'SLH_WORKSPACE': dir.path,
        },
        profiles: profiles,
        promptAssets: prompts,
      );
      expect(connection, isNotNull);
      addTearDown(connection!.close);
      expect(connection.codeReadOnlyEnabled, isTrue);
      expect(connection.promptProfileId, 'code_readonly.v1');
      final instructions =
          (connection.promptAssembler as HarnessPromptAssembler)
              .stableInstructions;
      expect(instructions, contains('<workspace-instructions>'));
      expect(instructions, contains('# C1 test rule'));
      expect(instructions, contains('READ-ONLY code workspace'));

      final disabled = chatConnectionFromEnvironment(
        {
          'SLH_PROFILE': 'cloud-deepseek-v4.1-flash',
          'SLH_CLOUD_BASE_URL': 'https://api.example.invalid/v1',
          'SLH_API_KEY': 'test-only-key',
          'SLH_WORKSPACE': dir.path,
          'SLH_CODE_READONLY': '0',
        },
        profiles: profiles,
        promptAssets: prompts,
      );
      expect(disabled, isNotNull);
      addTearDown(disabled!.close);
      expect(disabled.codeReadOnlyEnabled, isFalse);
      expect(disabled.promptProfileId, 'cloud_strong.v1');

      final editing = chatConnectionFromEnvironment(
        {
          'SLH_PROFILE': 'cloud-deepseek-v4.1-flash',
          'SLH_CLOUD_BASE_URL': 'https://api.example.invalid/v1',
          'SLH_API_KEY': 'test-only-key',
          'SLH_WORKSPACE': dir.path,
          'SLH_CODE_MODE': 'edit',
        },
        profiles: profiles,
        promptAssets: prompts,
      );
      expect(editing, isNotNull);
      addTearDown(editing!.close);
      expect(editing.codeEditEnabled, isTrue);
      expect(editing.codeReadOnlyEnabled, isFalse);
      expect(editing.promptProfileId, 'code_workspace.v6');
      expect(
        (editing.promptAssembler as HarnessPromptAssembler).stableInstructions,
        contains('explicitly authorized coding workspace'),
      );

      final observing = chatConnectionFromEnvironment(
        {
          'SLH_PROFILE': 'cloud-deepseek-v4.1-flash',
          'SLH_CLOUD_BASE_URL': 'https://api.example.invalid/v1',
          'SLH_API_KEY': 'test-only-key',
          'SLH_WORKSPACE': dir.path,
          'SLH_CODE_MODE': 'edit',
          'SLH_OBSERVE': '1',
        },
        profiles: profiles,
        promptAssets: prompts,
      );
      expect(observing, isNotNull);
      addTearDown(observing!.close);
      expect(observing.codeEditEnabled, isTrue);
      expect(observing.promptProfileId, 'code_workspace.v10');
      expect(
        (observing.promptAssembler as HarnessPromptAssembler)
            .stableInstructions,
        allOf(
          contains('browser_snapshot'),
          contains('desktop_accessibility_tree'),
          contains('browser_diagnostics'),
          contains('browser_accessibility_tree'),
        ),
      );

      expect(
        chatConnectionFromEnvironment(
          {
            'SLH_PROFILE': 'cloud-deepseek-v4.1-flash',
            'SLH_CLOUD_BASE_URL': 'https://api.example.invalid/v1',
            'SLH_API_KEY': 'test-only-key',
            'SLH_WORKSPACE': '${dir.path}${Platform.pathSeparator}missing',
          },
          profiles: profiles,
          promptAssets: prompts,
        ),
        isNull,
      );
    },
  );
}
