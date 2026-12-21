import 'dart:convert';
import 'dart:io';

import 'package:slh_adapters/slh_adapters.dart';

const _maxMcpPluginFiles = 16;
const _maxMcpPluginBytes = 64 * 1024;
final _mcpPluginId = RegExp(r'^[a-z][a-z0-9_.-]{1,63}$');

/// Local trusted MCP stdio configurations. A file is not started unless it
/// explicitly sets `enabled: true`; there is no network/OAuth/install path.
final class McpPluginCatalog {
  const McpPluginCatalog({
    this.configs = const [],
    this.errors = const [],
    this.sourceLabel = '',
  });

  final List<McpStdioPluginConfig> configs;
  final List<String> errors;
  final String sourceLabel;
}

String _basename(File file) => file.path.replaceAll(r'\', '/').split('/').last;

McpPluginCatalog loadMcpPlugins(Directory directory) {
  final sourceLabel = directory.path;
  if (!directory.existsSync()) {
    return McpPluginCatalog(sourceLabel: sourceLabel);
  }
  final files = <File>[];
  try {
    for (final entity in directory.listSync(followLinks: false)) {
      if (entity is File && entity.path.toLowerCase().endsWith('.json')) {
        files.add(entity);
      }
    }
  } on FileSystemException {
    return McpPluginCatalog(
      errors: const ['无法读取 MCP 插件目录'],
      sourceLabel: sourceLabel,
    );
  }
  files.sort((a, b) => a.path.compareTo(b.path));
  final errors = <String>[];
  if (files.length > _maxMcpPluginFiles) {
    errors.add('MCP 配置文件超过 $_maxMcpPluginFiles 个，后面的已忽略');
  }
  final configs = <McpStdioPluginConfig>[];
  final ids = <String>{};
  for (final file in files.take(_maxMcpPluginFiles)) {
    final name = _basename(file);
    try {
      if (file.lengthSync() > _maxMcpPluginBytes) {
        throw const FormatException('文件超过 64 KiB');
      }
      final Object? decoded;
      try {
        decoded = jsonDecode(file.readAsStringSync());
      } on Object catch (error) {
        throw FormatException('JSON 无法解析：$error');
      }
      if (decoded is! Map) throw const FormatException('根节点必须是对象');
      final json = <String, Object?>{
        for (final entry in decoded.entries)
          if (entry.key is String) entry.key as String: entry.value,
      };
      const allowed = {
        'schema',
        'id',
        'name',
        'description',
        'command',
        'args',
        'enabled',
        'timeout_seconds',
        'max_tools',
      };
      final extras = json.keys.where((key) => !allowed.contains(key));
      if (extras.isNotEmpty) throw FormatException('未知字段：${extras.join(', ')}');
      if (json['schema'] != 'slh.mcp.v1') {
        throw const FormatException('schema 必须是 slh.mcp.v1');
      }
      final id = json['id'];
      final displayName = json['name'];
      final description = json['description'];
      final command = json['command'];
      if (id is! String || !_mcpPluginId.hasMatch(id)) {
        throw const FormatException('id 必须是 slug');
      }
      if (displayName is! String ||
          displayName.trim().isEmpty ||
          displayName.trim().length > 80) {
        throw const FormatException('name 必须为 1..80 字符');
      }
      if (description is! String ||
          description.trim().isEmpty ||
          description.trim().length > 200) {
        throw const FormatException('description 必须为 1..200 字符');
      }
      if (command is! String ||
          command.trim().isEmpty ||
          command.length > 1024 ||
          RegExp(r'[\x00-\x1f]').hasMatch(command)) {
        throw const FormatException('command 必须是单行非空命令');
      }
      final rawArgs = json['args'] ?? const <Object?>[];
      if (rawArgs is! List || rawArgs.length > 32) {
        throw const FormatException('args 最多 32 个');
      }
      final args = <String>[];
      for (final arg in rawArgs) {
        if (arg is! String || arg.length > 1024 || arg.contains('\u0000')) {
          throw const FormatException('args 必须是字符串');
        }
        args.add(arg);
      }
      final enabled = json['enabled'] ?? false;
      if (enabled is! bool) {
        throw const FormatException('enabled 必须是布尔值，默认 false');
      }
      final rawTimeout = json['timeout_seconds'] ?? 20;
      if (rawTimeout is! int || rawTimeout < 1 || rawTimeout > 60) {
        throw const FormatException('timeout_seconds 必须为 1..60');
      }
      final rawTools = json['max_tools'] ?? 32;
      if (rawTools is! int || rawTools < 1 || rawTools > 64) {
        throw const FormatException('max_tools 必须为 1..64');
      }
      if (!ids.add(id)) throw const FormatException('重复插件 id');
      configs.add(
        McpStdioPluginConfig(
          id: id,
          name: displayName.trim(),
          description: description.trim(),
          command: command.trim(),
          args: List.unmodifiable(args),
          enabled: enabled,
          timeoutSeconds: rawTimeout,
          maxTools: rawTools,
        ),
      );
    } on FormatException catch (error) {
      errors.add('忽略 $name：${error.message}');
    } on FileSystemException {
      errors.add('忽略 $name：读取失败');
    } on Object {
      errors.add('忽略 $name：格式无效');
    }
  }
  return McpPluginCatalog(
    configs: List.unmodifiable(configs),
    errors: List.unmodifiable(errors),
    sourceLabel: sourceLabel,
  );
}
