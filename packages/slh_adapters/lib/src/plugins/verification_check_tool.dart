import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:slh_domain/slh_domain.dart';

import '../code/slh_agent_tool.dart';

/// One explicitly installed local project verification command. It has no
/// model-controlled arguments: the command and argv are fixed in the config.
final class VerificationCheckConfig {
  const VerificationCheckConfig({
    required this.id,
    required this.name,
    required this.description,
    required this.command,
    this.args = const [],
    this.enabled = false,
    this.timeoutSeconds = 60,
  });

  final String id;
  final String name;
  final String description;
  final String command;
  final List<String> args;
  final bool enabled;
  final int timeoutSeconds;
}

String _checkToolName(String id) {
  final safe = id.replaceAll(RegExp(r'[^a-z0-9_-]+'), '_');
  final raw = 'verify_$safe';
  return raw.length <= 64 ? raw : raw.substring(0, 64);
}

String _single(String value) => value.replaceAll(RegExp(r'\s+'), ' ').trim();

String _clip(String value, int max) =>
    value.length <= max ? value : '${value.substring(0, max)}…（已截断）';

Map<String, String> _sanitizedEnv() {
  const allowed = {
    'PATH',
    'PATHEXT',
    'SYSTEMROOT',
    'WINDIR',
    'TEMP',
    'TMP',
    'USERPROFILE',
    'HOME',
    'LOCALAPPDATA',
    'APPDATA',
    'PROGRAMFILES',
    'PROGRAMFILES(X86)',
    'SYSTEMDRIVE',
  };
  return {
    for (final entry in Platform.environment.entries)
      if (allowed.contains(entry.key.toUpperCase())) entry.key: entry.value,
  };
}

String _workingDirectory(String? Function()? workspaceRootProvider) {
  final root = workspaceRootProvider?.call()?.trim() ?? '';
  if (root.isNotEmpty && Directory(root).existsSync()) return root;
  return Directory.current.path;
}

Future<_CapturedOutput> _capture(
  Stream<List<int>> stream, {
  required int limit,
}) async {
  final buffer = StringBuffer();
  var truncated = false;
  await for (final text in stream.transform(
    const Utf8Decoder(allowMalformed: true),
  )) {
    final remaining = limit - buffer.length;
    if (remaining <= 0) {
      truncated = true;
      continue;
    }
    if (text.length > remaining) {
      buffer.write(text.substring(0, remaining));
      truncated = true;
    } else {
      buffer.write(text);
    }
  }
  return _CapturedOutput(buffer.toString(), truncated);
}

final class _CapturedOutput {
  const _CapturedOutput(this.text, this.truncated);
  final String text;
  final bool truncated;
}

final class VerificationCheckTool implements SlhAgentTool {
  VerificationCheckTool({
    required this.config,
    required this.approvalBroker,
    this.workspaceRootProvider,
  }) : spec = SlhToolSpec(
         name: _checkToolName(config.id),
         description:
             '[验证插件 · ${config.name}] ${config.description} '
             '固定命令由本地配置提供，模型不能修改参数。每次调用需用户批准。',
         inputSchema: const {
           'type': 'object',
           'properties': <String, Object?>{},
         },
         readOnly: false,
       );

  final VerificationCheckConfig config;
  final SlhInputApprovalBroker? approvalBroker;
  final String? Function()? workspaceRootProvider;
  @override
  final SlhToolSpec spec;

  @override
  Future<SlhToolResult> call(Map<String, Object?> input) async {
    final broker = approvalBroker;
    if (broker == null) {
      return const SlhToolResult.error('验证检查需要审批 surface；未启动命令。');
    }
    final commandLine = _clip(
      _single('${config.command} ${config.args.join(' ')}'),
      1000,
    );
    final decision = await broker.request(
      SlhInputApprovalRequest(
        toolName: 'plugin_check',
        target: _clip(_single('${config.name} (${config.id})'), 300),
        actions: [
          '在本地工作区执行固定验证命令（不经过 shell）：$commandLine',
          '超时 ${config.timeoutSeconds}s；输出上限 24000 字符；退出码原样返回',
        ],
      ),
    );
    if (!decision.approved) {
      return SlhToolResult.error(
        '验证检查未获批准（${_single(decision.reason ?? 'denied')}）；未执行命令。',
      );
    }
    Process process;
    try {
      process = await Process.start(
        config.command,
        config.args,
        workingDirectory: _workingDirectory(workspaceRootProvider),
        runInShell: false,
        includeParentEnvironment: false,
        environment: _sanitizedEnv(),
      );
      try {
        await process.stdin.close();
      } on Object {
        // Some commands do not read stdin; closing is best effort.
      }
    } on Object catch (error) {
      return SlhToolResult.error('无法启动验证检查：${error.runtimeType}');
    }
    final stdoutFuture = _capture(process.stdout, limit: 24000);
    final stderrFuture = _capture(process.stderr, limit: 6000);
    final int exitCode;
    try {
      exitCode = await process.exitCode.timeout(
        Duration(seconds: config.timeoutSeconds),
      );
    } on TimeoutException {
      try {
        process.kill();
      } on Object {
        // Already gone.
      }
      try {
        await process.exitCode.timeout(const Duration(seconds: 2));
      } on Object {
        // The direct process may be gone; child cleanup is not guaranteed.
      }
      return SlhToolResult.error(
        '验证检查超时（${config.timeoutSeconds}s）；已尝试终止本次直接进程。'
        '子进程/外部副作用不保证清理。',
      );
    }
    final out = await stdoutFuture;
    final err = await stderrFuture;
    final buffer = StringBuffer()
      ..writeln('验证插件：${config.name}（${config.id}）')
      ..writeln(
        '退出码：$exitCode${out.truncated || err.truncated ? '（输出已截断）' : ''}',
      );
    if (out.text.trim().isNotEmpty) {
      buffer.writeln('stdout:\n${out.text.trimRight()}');
    }
    if (err.text.trim().isNotEmpty) {
      buffer.writeln('stderr:\n${err.text.trimRight()}');
    }
    final text = _clip(buffer.toString().trimRight(), 24000);
    return exitCode == 0
        ? SlhToolResult(text: text)
        : SlhToolResult.error(text);
  }
}

List<SlhAgentTool> createVerificationCheckTools(
  Iterable<VerificationCheckConfig> configs, {
  required SlhInputApprovalBroker? approvalBroker,
  String? Function()? workspaceRootProvider,
}) => [
  for (final config in configs)
    if (config.enabled)
      VerificationCheckTool(
        config: config,
        approvalBroker: approvalBroker,
        workspaceRootProvider: workspaceRootProvider,
      ),
];
