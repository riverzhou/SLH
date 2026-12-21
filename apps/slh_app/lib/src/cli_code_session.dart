import 'dart:io';

import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_domain/slh_domain.dart';

import 'prompt_assets.dart';

/// Pure-Dart code-mode composition for `bin/slh_chat.dart`.
///
/// The Flutter app builds its own connection through `chatConnectionFromEnvironment`;
/// this helper gives the CLI the same tool set, prompt asset ids, workspace
/// instructions and explicit opt-in rules without importing Flutter libraries.
final class CliCodeSession {
  const CliCodeSession({
    required this.workspaceRoot,
    required this.promptProfileId,
    required this.summaryInstructions,
    required this.systemPrompt,
    required this.codeTools,
    this.workingSetContextProvider,
    this.inputApprovalBroker,
  });

  final String workspaceRoot;
  final String promptProfileId;
  final String summaryInstructions;
  final String systemPrompt;
  final List<SlhAgentTool> codeTools;
  final String Function()? workingSetContextProvider;
  final SlhInputApprovalBroker? inputApprovalBroker;
}

/// Returns null for ordinary chat (no workspace/code flags).
///
/// Throws [FormatException] for invalid combinations or missing assets.
CliCodeSession? buildCliCodeSession({
  required String? workspace,
  String? codeMode,
  bool observe = false,
  bool capabilityManifestRead = false,
  bool workingSetContext = false,
  String? bashPath,
  String? browserPath,
  bool browserInteract = false,
  bool desktopInteract = false,
  String? desktopAllowlist,
  bool hasInteractiveApproval = false,
  String? systemOverride,
  String? promptAssetPath,
}) {
  final workspacePath = workspace?.trim();
  final mode = (codeMode ?? '').trim().toLowerCase();
  if (workspacePath == null || workspacePath.isEmpty) {
    if (mode.isNotEmpty || observe) {
      throw const FormatException(
        '--code-mode and --observe require --workspace (or SLH_WORKSPACE).',
      );
    }
    return null;
  }
  if (!Directory(workspacePath).existsSync()) {
    throw FormatException('Workspace does not exist: $workspacePath');
  }
  final effectiveMode = mode.isEmpty ? 'readonly' : mode;
  if (effectiveMode != 'readonly' && effectiveMode != 'edit') {
    throw FormatException(
      '--code-mode must be "readonly" or "edit" (got "$effectiveMode").',
    );
  }
  if (observe && effectiveMode != 'edit') {
    throw const FormatException('--observe requires --code-mode edit.');
  }
  final browserGate = observe && effectiveMode == 'edit' && browserInteract;
  final desktopProcessAllowlist = parseDesktopInputAllowlist(desktopAllowlist);
  final desktopGate =
      observe &&
      effectiveMode == 'edit' &&
      desktopInteract &&
      desktopProcessAllowlist.isNotEmpty;
  final SlhInputApprovalBroker? broker =
      (browserGate || desktopGate) && hasInteractiveApproval
      ? SlhInputApprovalBroker()
      : null;
  final promptId = broker != null
      ? 'code_workspace.v11'
      : effectiveMode == 'readonly'
      ? 'code_readonly.v1'
      : (observe ? 'code_workspace.v10' : 'code_workspace.v6');
  final registry = PromptAssetRegistry.parse(
    _resolvePromptFile(promptAssetPath).readAsStringSync(),
  );
  final prompt = registry.byId(promptId);
  if (prompt == null) {
    throw FormatException('Prompt asset registry does not contain $promptId.');
  }
  final override = systemOverride?.trim();
  if (systemOverride != null && (override == null || override.isEmpty)) {
    throw const FormatException('--system cannot be empty.');
  }
  final base = override ?? prompt.stableInstructions;
  final instructions = WorkspaceInstructionsLoader(workspacePath).load();
  final systemPrompt = instructions.text.isEmpty
      ? base
      : '$base\n\n${instructions.text}';
  final List<SlhAgentTool> tools;
  if (effectiveMode == 'readonly') {
    tools = createReadOnlyWorkspaceTools(workspacePath);
  } else {
    tools = [
      ...createCodingWorkspaceTools(
        workspacePath,
        bashPath: bashPath,
        capabilityManifestRead:
            observe && effectiveMode == 'edit' && capabilityManifestRead,
      ),
      if (observe)
        ...createObservationTools(workspacePath, browserPath: browserPath),
      if (broker != null)
        ...createControlledInputTools(
          workspacePath,
          approvalBroker: broker,
          browserPath: browserPath,
          browserInteract: browserGate,
          desktopInteract: desktopGate,
          desktopProcessAllowlist: desktopProcessAllowlist,
          desktopRawKeys: desktopGate,
          desktopRawMouse: desktopGate,
          desktopRawText: desktopGate,
        ),
    ];
  }
  final String Function()? workingSetContextProvider = workingSetContext
      ? () => workingSetDynamicContext(workspacePath)
      : null;
  return CliCodeSession(
    workspaceRoot: workspacePath,
    promptProfileId: promptId,
    summaryInstructions: prompt.summaryInstructions,
    systemPrompt: systemPrompt,
    codeTools: tools,
    workingSetContextProvider: workingSetContextProvider,
    inputApprovalBroker: broker,
  );
}

File _resolvePromptFile(String? explicit) {
  if (explicit != null && explicit.trim().isNotEmpty) {
    final file = File(explicit.trim());
    if (!file.existsSync()) {
      throw FormatException('Prompt asset file does not exist: ${file.path}');
    }
    return file;
  }
  final envPath = Platform.environment['SLH_PROMPT_ASSETS']?.trim();
  if (envPath != null && envPath.isNotEmpty) {
    final file = File(envPath);
    if (!file.existsSync()) {
      throw FormatException('SLH_PROMPT_ASSETS does not exist: ${file.path}');
    }
    return file;
  }
  final candidates = <File>[
    File(
      '${Directory.current.path}${Platform.pathSeparator}apps'
      '${Platform.pathSeparator}slh_app${Platform.pathSeparator}assets'
      '${Platform.pathSeparator}prompts${Platform.pathSeparator}prompt_profiles.json',
    ),
    File(
      '${Directory.current.path}${Platform.pathSeparator}assets'
      '${Platform.pathSeparator}prompts${Platform.pathSeparator}prompt_profiles.json',
    ),
  ];
  try {
    final script = File.fromUri(Platform.script);
    final appRoot = script.parent.parent.path;
    candidates.add(
      File(
        '$appRoot${Platform.pathSeparator}assets${Platform.pathSeparator}'
        'prompts${Platform.pathSeparator}prompt_profiles.json',
      ),
    );
  } on Object {
    // Platform.script can be a non-file URI (for example in an embedding).
  }
  for (final candidate in candidates) {
    if (candidate.existsSync()) return candidate;
  }
  throw const FormatException(
    'Prompt asset registry not found; set SLH_PROMPT_ASSETS or pass '
    '--prompt-assets pointing at apps/slh_app/assets/prompts/prompt_profiles.json.',
  );
}

/// Public CLI asset locator shared with profile support in `bin/slh_chat.dart`.
File resolveCliPromptRegistryFile(String? explicit) =>
    _resolvePromptFile(explicit);
