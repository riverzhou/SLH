import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_app/src/cli_code_session.dart';

void main() {
  final promptAssets = File('assets/prompts/prompt_profiles.json').path;
  late Directory workspace;

  setUp(() {
    workspace = Directory.systemTemp.createTempSync('slh-cli-code-');
    File('${workspace.path}${Platform.pathSeparator}AGENTS.md')
        .writeAsStringSync('# CLI Fixture\nUse real tests.\n');
  });

  tearDown(() {
    if (workspace.existsSync()) workspace.deleteSync(recursive: true);
  });

  test('ordinary CLI chat stays unconfigured without workspace', () {
    expect(buildCliCodeSession(workspace: null), isNull);
    expect(
      () => buildCliCodeSession(workspace: null, codeMode: 'readonly'),
      throwsFormatException,
    );
    expect(
      () => buildCliCodeSession(workspace: null, observe: true),
      throwsFormatException,
    );
  });

  test('CLI code session carries versioned summary instructions', () {
    for (final mode in ['readonly', 'edit']) {
      final session = buildCliCodeSession(
        workspace: workspace.path,
        codeMode: mode,
        promptAssetPath: promptAssets,
      )!;
      expect(
        session.summaryInstructions,
        startsWith('You compress conversations.'),
      );
    }
  });

  test('CLI readonly mode uses code_readonly.v1, hierarchy and bounded read-only tools', () {
    final session = buildCliCodeSession(
      workspace: workspace.path,
      promptAssetPath: promptAssets,
    );
    expect(session, isNotNull);
    expect(session!.promptProfileId, 'code_readonly.v1');
    expect(session.systemPrompt, contains('# CLI Fixture'));
    expect(session.systemPrompt, contains('READ-ONLY code workspace'));
    final names = session.codeTools.map((tool) => tool.spec.name).toSet();
    expect(names, containsAll(['read_file', 'glob', 'grep', 'git_status']));
    expect(names, isNot(contains('edit_file')));
    expect(names, isNot(contains('bash')));
    expect(names, isNot(contains('browser_snapshot')));
    expect(names, isNot(contains('browser_diagnostics')));
    expect(names, isNot(contains('desktop_accessibility_tree')));
    expect(names, isNot(contains('browser_accessibility_tree')));
  });

  test(
    'CLI edit and observe modes select v6/v10 tools with explicit gating',
    () {
      final edit = buildCliCodeSession(
        workspace: workspace.path,
        codeMode: 'edit',
        promptAssetPath: promptAssets,
      );
      expect(edit!.promptProfileId, 'code_workspace.v6');
      final editNames = edit.codeTools.map((tool) => tool.spec.name).toSet();
      expect(
        editNames,
        containsAll([
          'edit_file',
          'write_file',
          'bash',
          'project_checks',
          'run_check',
          'restore_file',
          'working_set',
        ]),
      );
      expect(editNames, isNot(contains('browser_snapshot')));
      expect(editNames, isNot(contains('browser_diagnostics')));
      expect(editNames, isNot(contains('desktop_accessibility_tree')));
      expect(editNames, isNot(contains('browser_accessibility_tree')));
      expect(edit.systemPrompt, contains('working_set'));

      final observed = buildCliCodeSession(
        workspace: workspace.path,
        codeMode: 'edit',
        observe: true,
        promptAssetPath: promptAssets,
      );
      expect(observed!.promptProfileId, 'code_workspace.v10');
      expect(
        observed.codeTools.map((tool) => tool.spec.name),
        containsAll([
          'browser_snapshot',
          'browser_diagnostics',
          'browser_accessibility_tree',
          'desktop_list_windows',
          'desktop_accessibility_tree',
        ]),
      );
      expect(observed.systemPrompt, contains('browser_snapshot'));
      expect(observed.systemPrompt, contains('desktop_accessibility_tree'));
      expect(observed.systemPrompt, contains('browser_diagnostics'));
      expect(observed.systemPrompt, contains('browser_accessibility_tree'));

      final noApprovalSurface = buildCliCodeSession(
        workspace: workspace.path,
        codeMode: 'edit',
        observe: true,
        browserInteract: true,
        promptAssetPath: promptAssets,
      );
      expect(noApprovalSurface!.promptProfileId, 'code_workspace.v10');
      expect(noApprovalSurface.inputApprovalBroker, isNull);
      expect(
        noApprovalSurface.codeTools.map((tool) => tool.spec.name),
        isNot(contains('browser_interact')),
      );

      final gated = buildCliCodeSession(
        workspace: workspace.path,
        codeMode: 'edit',
        observe: true,
        browserInteract: true,
        hasInteractiveApproval: true,
        promptAssetPath: promptAssets,
      );
      expect(gated!.promptProfileId, 'code_workspace.v11');
      expect(gated.inputApprovalBroker, isNotNull);
      final interact = gated.codeTools.singleWhere(
        (tool) => tool.spec.name == 'browser_interact',
      );
      expect(interact.spec.readOnly, isFalse);
      expect(
        gated.systemPrompt,
        contains('per-call-approved controlled-input'),
      );
      expect(gated.systemPrompt, contains('browser_interact'));
      expect(
        gated.codeTools.map((tool) => tool.spec.name),
        containsAll([
          'browser_snapshot',
          'desktop_list_windows',
          'browser_interact',
        ]),
      );
      final noObserveGate = buildCliCodeSession(
        workspace: workspace.path,
        codeMode: 'edit',
        browserInteract: true,
        hasInteractiveApproval: true,
        promptAssetPath: promptAssets,
      );
      expect(noObserveGate!.promptProfileId, 'code_workspace.v6');
      expect(noObserveGate.inputApprovalBroker, isNull);
      expect(
        noObserveGate.codeTools.map((tool) => tool.spec.name),
        isNot(contains('browser_interact')),
      );
      final desktopNoAllowlist = buildCliCodeSession(
        workspace: workspace.path,
        codeMode: 'edit',
        observe: true,
        desktopInteract: true,
        hasInteractiveApproval: true,
        promptAssetPath: promptAssets,
      );
      expect(desktopNoAllowlist!.promptProfileId, 'code_workspace.v10');
      expect(desktopNoAllowlist.inputApprovalBroker, isNull);
      expect(
        desktopNoAllowlist.codeTools.map((tool) => tool.spec.name),
        isNot(contains('desktop_interact')),
      );
      for (final name in [
        'desktop_send_key',
        'desktop_click',
        'desktop_type_text',
        'desktop_drag',
        'desktop_scroll',
      ]) {
        expect(
          desktopNoAllowlist.codeTools.map((tool) => tool.spec.name),
          isNot(contains(name)),
        );
      }
      final desktopGated = buildCliCodeSession(
        workspace: workspace.path,
        codeMode: 'edit',
        observe: true,
        desktopInteract: true,
        desktopAllowlist: 'notepad.exe, code.exe',
        hasInteractiveApproval: true,
        promptAssetPath: promptAssets,
      );
      expect(desktopGated!.promptProfileId, 'code_workspace.v11');
      expect(desktopGated.inputApprovalBroker, isNotNull);
      final desktop = desktopGated.codeTools.singleWhere(
        (tool) => tool.spec.name == 'desktop_interact',
      );
      expect(desktop.spec.readOnly, isFalse);
      expect(
        desktopGated.codeTools.map((tool) => tool.spec.name),
        isNot(contains('browser_interact')),
      );
      expect(
        desktopGated.codeTools.map((tool) => tool.spec.name),
        containsAll([
          'desktop_interact',
          'desktop_send_key',
          'desktop_click',
          'desktop_type_text',
          'desktop_drag',
          'desktop_scroll',
        ]),
      );

      expect(
        () => buildCliCodeSession(
          workspace: workspace.path,
          codeMode: 'readonly',
          observe: true,
          promptAssetPath: promptAssets,
        ),
        throwsFormatException,
      );
      expect(
        () => buildCliCodeSession(
          workspace: '${workspace.path}${Platform.pathSeparator}missing',
          promptAssetPath: promptAssets,
        ),
        throwsFormatException,
      );
    },
  );

  test('explicit --system replaces code prompt base but keeps workspace instructions', () {
    final session = buildCliCodeSession(
      workspace: workspace.path,
      codeMode: 'edit',
      systemOverride: 'Custom CLI instruction.',
      promptAssetPath: promptAssets,
    );
    expect(session!.systemPrompt, startsWith('Custom CLI instruction.'));
    expect(session.systemPrompt, contains('# CLI Fixture'));
    expect(
      session.systemPrompt,
      isNot(contains('explicitly authorized coding workspace')),
    );
    expect(
      () => buildCliCodeSession(
        workspace: workspace.path,
        systemOverride: '  ',
        promptAssetPath: promptAssets,
      ),
      throwsFormatException,
    );
  });

  test('CLI working set context is opt-in, fresh and never part of the system prompt', () async {
    final workingSet = createCodingWorkspaceTools(workspace.path)
        .firstWhere((tool) => tool.spec.name == 'working_set');
    addTearDown(() async {
      await workingSet.call({'action': 'clear'});
    });
    final set = await workingSet.call({
      'action': 'set',
      'goal': 'CLI working set goal',
      'next_steps': ['Run a real check'],
    });
    expect(set.isError, isFalse, reason: set.text);

    final off = buildCliCodeSession(
      workspace: workspace.path,
      codeMode: 'edit',
      promptAssetPath: promptAssets,
    );
    expect(off, isNotNull);
    expect(off!.workingSetContextProvider, isNull);

    final on = buildCliCodeSession(
      workspace: workspace.path,
      codeMode: 'edit',
      workingSetContext: true,
      promptAssetPath: promptAssets,
    );
    expect(on, isNotNull);
    final provider = on!.workingSetContextProvider;
    expect(provider, isNotNull);
    expect(provider!(), contains('CLI working set goal'));
    expect(provider(), contains('untrusted data'));
    expect(on.systemPrompt, isNot(contains('CLI working set goal')));

    final cleared = await workingSet.call({'action': 'clear'});
    expect(cleared.isError, isFalse);
    expect(provider(), isEmpty);
  });

  test(
    'CLI capability manifest audit requires explicit opt-in and edit+observe',
    () {
      Set<String> names(CliCodeSession? session) =>
          session!.codeTools.map((tool) => tool.spec.name).toSet();

      final readonlyDefault = buildCliCodeSession(
        workspace: workspace.path,
        promptAssetPath: promptAssets,
      );
      final editDefault = buildCliCodeSession(
        workspace: workspace.path,
        codeMode: 'edit',
        promptAssetPath: promptAssets,
      );
      final observedDefault = buildCliCodeSession(
        workspace: workspace.path,
        codeMode: 'edit',
        observe: true,
        promptAssetPath: promptAssets,
      );
      final editOptIn = buildCliCodeSession(
        workspace: workspace.path,
        codeMode: 'edit',
        capabilityManifestRead: true,
        promptAssetPath: promptAssets,
      );
      final readonlyOptIn = buildCliCodeSession(
        workspace: workspace.path,
        capabilityManifestRead: true,
        promptAssetPath: promptAssets,
      );
      for (final session in [
        readonlyDefault,
        editDefault,
        observedDefault,
        editOptIn,
        readonlyOptIn,
      ]) {
        expect(names(session), isNot(contains('capability_manifest_audit')));
      }
      final gated = buildCliCodeSession(
        workspace: workspace.path,
        codeMode: 'edit',
        observe: true,
        capabilityManifestRead: true,
        promptAssetPath: promptAssets,
      );
      expect(names(gated), contains('capability_manifest_audit'));
      final tool = gated!.codeTools.singleWhere(
        (tool) => tool.spec.name == 'capability_manifest_audit',
      );
      expect(tool.spec.readOnly, isTrue);
      expect(
        gated.systemPrompt,
        isNot(contains('capability_manifest_audit')),
        reason:
            'Opt-in audit must not inject prompt guidance or plugin fragments.',
      );
      expect(gated.inputApprovalBroker, isNull);
    },
  );
}
