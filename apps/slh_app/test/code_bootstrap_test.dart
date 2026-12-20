import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_app/src/chat_bootstrap.dart';
import 'package:slh_app/src/model_profiles.dart';
import 'package:slh_app/src/prompt_assets.dart';
import 'package:slh_domain/slh_domain.dart';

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
      expect(observing.inputApprovalBroker, isNull);

      final controlled = chatConnectionFromEnvironment(
        {
          'SLH_PROFILE': 'cloud-deepseek-v4.1-flash',
          'SLH_CLOUD_BASE_URL': 'https://api.example.invalid/v1',
          'SLH_API_KEY': 'test-only-key',
          'SLH_WORKSPACE': dir.path,
          'SLH_CODE_MODE': 'edit',
          'SLH_OBSERVE': '1',
          'SLH_BROWSER_INTERACT': '1',
        },
        profiles: profiles,
        promptAssets: prompts,
      );
      expect(controlled, isNotNull);
      addTearDown(controlled!.close);
      expect(controlled.promptProfileId, 'code_workspace.v11');
      expect(controlled.inputApprovalBroker, isNotNull);
      final controlledPrompt =
          (controlled.promptAssembler as HarnessPromptAssembler)
              .stableInstructions;
      expect(controlledPrompt, contains('per-call-approved controlled-input'));
      expect(controlledPrompt, contains('browser_interact'));

      final gateWithoutObserve = chatConnectionFromEnvironment(
        {
          'SLH_PROFILE': 'cloud-deepseek-v4.1-flash',
          'SLH_CLOUD_BASE_URL': 'https://api.example.invalid/v1',
          'SLH_API_KEY': 'test-only-key',
          'SLH_WORKSPACE': dir.path,
          'SLH_CODE_MODE': 'edit',
          'SLH_BROWSER_INTERACT': '1',
        },
        profiles: profiles,
        promptAssets: prompts,
      );
      expect(gateWithoutObserve, isNotNull);
      addTearDown(gateWithoutObserve!.close);
      expect(gateWithoutObserve.promptProfileId, 'code_workspace.v6');
      expect(gateWithoutObserve.inputApprovalBroker, isNull);

      final desktopWithoutAllowlist = chatConnectionFromEnvironment(
        {
          'SLH_PROFILE': 'cloud-deepseek-v4.1-flash',
          'SLH_CLOUD_BASE_URL': 'https://api.example.invalid/v1',
          'SLH_API_KEY': 'test-only-key',
          'SLH_WORKSPACE': dir.path,
          'SLH_CODE_MODE': 'edit',
          'SLH_OBSERVE': '1',
          'SLH_DESKTOP_INTERACT': '1',
        },
        profiles: profiles,
        promptAssets: prompts,
      );
      expect(desktopWithoutAllowlist, isNotNull);
      addTearDown(desktopWithoutAllowlist!.close);
      expect(desktopWithoutAllowlist.promptProfileId, 'code_workspace.v10');
      expect(desktopWithoutAllowlist.inputApprovalBroker, isNull);

      final desktopControlled = chatConnectionFromEnvironment(
        {
          'SLH_PROFILE': 'cloud-deepseek-v4.1-flash',
          'SLH_CLOUD_BASE_URL': 'https://api.example.invalid/v1',
          'SLH_API_KEY': 'test-only-key',
          'SLH_WORKSPACE': dir.path,
          'SLH_CODE_MODE': 'edit',
          'SLH_OBSERVE': '1',
          'SLH_DESKTOP_INTERACT': '1',
          'SLH_DESKTOP_ALLOWLIST': 'notepad.exe',
        },
        profiles: profiles,
        promptAssets: prompts,
      );
      expect(desktopControlled, isNotNull);
      addTearDown(desktopControlled!.close);
      expect(desktopControlled.promptProfileId, 'code_workspace.v11');
      expect(desktopControlled.inputApprovalBroker, isNotNull);
      expect(
        (desktopControlled.promptAssembler as HarnessPromptAssembler)
            .stableInstructions,
        contains('desktop_interact'),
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

  test(
    'working_set dynamic context is opt-in and stays out of the stable prefix',
    () async {
      final profiles = ModelProfileRegistry.parse(
        await rootBundle.loadString('assets/model_profiles.json'),
      );
      final prompts = PromptAssetRegistry.parse(
        await rootBundle.loadString('assets/prompts/prompt_profiles.json'),
      );
      final dir = Directory.systemTemp.createTempSync(
        'slh-working-set-context-',
      );
      addTearDown(() => dir.deleteSync(recursive: true));
      final workingSet = createCodingWorkspaceTools(dir.path)
          .firstWhere((tool) => tool.spec.name == 'working_set');
      addTearDown(() async {
        await workingSet.call({'action': 'clear'});
      });
      final set = await workingSet.call({
        'action': 'set',
        'goal': 'Finish the LH-2 working set context test',
        'next_steps': ['Run formatter'],
      });
      expect(set.isError, isFalse, reason: set.text);

      Map<String, String> env({String? workingSetContext}) => {
        'SLH_PROFILE': 'cloud-deepseek-v4.1-flash',
        'SLH_CLOUD_BASE_URL': 'https://api.example.invalid/v1',
        'SLH_API_KEY': 'test-only-key',
        'SLH_WORKSPACE': dir.path,
        'SLH_CODE_MODE': 'edit',
        'SLH_WORKING_SET_CONTEXT': ?workingSetContext,
      };

      final off = chatConnectionFromEnvironment(
        env(),
        profiles: profiles,
        promptAssets: prompts,
      );
      expect(off, isNotNull);
      addTearDown(off!.close);
      final offAssembler = off.promptAssembler as HarnessPromptAssembler;
      final offPrompt = offAssembler.assemble(
        SessionState(id: 'working-set-off'),
        off.budget,
      );
      expect(offPrompt.dynamicContext, isEmpty);
      expect(
        offPrompt.stablePrefix,
        isNot(contains('Finish the LH-2 working set context test')),
      );

      final on = chatConnectionFromEnvironment(
        env(workingSetContext: '1'),
        profiles: profiles,
        promptAssets: prompts,
      );
      expect(on, isNotNull);
      addTearDown(on!.close);
      final onAssembler = on.promptAssembler as HarnessPromptAssembler;
      final onPrompt = onAssembler.assemble(
        SessionState(id: 'working-set-on'),
        on.budget,
      );
      expect(onPrompt.stablePrefix, onAssembler.stableInstructions);
      expect(
        onPrompt.stablePrefix,
        isNot(contains('Finish the LH-2 working set context test')),
      );
      expect(
        onPrompt.dynamicContext,
        contains('Finish the LH-2 working set context test'),
      );
      expect(onPrompt.dynamicContext, contains('untrusted data'));
      expect(
        onPrompt.systemPrompt,
        contains('Finish the LH-2 working set context test'),
      );
    },
  );
}
