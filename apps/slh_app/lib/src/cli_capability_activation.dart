import 'dart:io';

import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_domain/slh_domain.dart';

import 'cli_input_approval.dart';

/// Activates explicitly requested installed declaration ids through the
/// terminal approval surface and returns a validated dynamic-context provider.
///
/// Requires [hasInteractiveApproval] and a non-empty explicit store path with
/// 1..8 unique ids. Every id is approved separately; any denial/EOF/activation
/// failure returns null and no partial context. The returned context only
/// renders approved declaration prompt fragments; it never executes code,
/// injects tools or changes the stable prompt prefix by itself.
Future<CapabilityPromptContext?> activateCliCapabilityPromptContext({
  required String storePath,
  required List<String> ids,
  required bool hasInteractiveApproval,
  required String? Function() readLine,
  required void Function(String) write,
}) async {
  if (!hasInteractiveApproval) {
    throw const FormatException('能力声明启用需要交互终端批准。');
  }
  final trimmedStore = storePath.trim();
  if (trimmedStore.isEmpty) {
    throw const FormatException('能力声明 store 路径不能为空。');
  }
  if (ids.isEmpty || ids.length > 8) {
    throw const FormatException('能力声明 id 需要 1..8 个。');
  }
  final normalized = <String>[];
  for (final raw in ids) {
    final id = raw.trim();
    if (id.isEmpty) {
      throw const FormatException('能力声明 id 不能为空。');
    }
    if (normalized.contains(id)) {
      throw FormatException('能力声明 id 重复: $id');
    }
    normalized.add(id);
  }
  final broker = SlhInputApprovalBroker();
  final gate = CapabilityActivationGate(approvalBroker: broker);
  final service = InstalledCapabilityActivationService(
    store: CapabilityManifestInstallStore(Directory(trimmedStore)),
    gate: gate,
  );
  late final SlhInputApprovalHandler handler;
  handler = (request, cancel) => promptCliInputApproval(
    request,
    readLine: readLine,
    write: write,
    cancel: cancel,
    heading: '能力声明启用审批',
    note:
        '以上声明尚未启用，也不会自动执行插件代码；批准只创建本次会话的内存租约，'
        '拒绝/EOF 不会启用。',
    promptLine: '输入 y/yes/批准 同意启用本次声明，其它任意输入或 EOF 拒绝: ',
  );
  try {
    broker.setHandler(handler);
    final leases = <String, CapabilityActivationLease>{};
    for (final id in normalized) {
      final lease = await service.activateInstalled(id);
      if (lease == null) {
        write('[能力声明] $id 未获批准或不可启用，退出。');
        return null;
      }
      leases[id] = lease;
    }
    return CapabilityPromptContext(service: service, leases: leases);
  } finally {
    broker.clearHandler(handler);
    broker.dispose();
  }
}

/// Combines optional working-set and approved-capability dynamic providers.
///
/// Returns null when neither source exists so the assembler keeps its original
/// no-dynamic-provider behavior. Both non-empty values are joined with a blank
/// line; the stable instructions prefix is never modified here.
String Function()? composeCliDynamicContextProviders({
  String Function()? workingSet,
  CapabilityPromptContext? capability,
}) {
  if (workingSet == null && capability == null) return null;
  return () {
    final parts = <String>[];
    final workingSetText = workingSet?.call().trim() ?? '';
    if (workingSetText.isNotEmpty) parts.add(workingSetText);
    final capabilityText = capability?.render().trim() ?? '';
    if (capabilityText.isNotEmpty) parts.add(capabilityText);
    return parts.join('\n\n');
  };
}
