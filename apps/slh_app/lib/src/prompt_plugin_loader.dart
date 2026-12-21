import 'dart:convert';
import 'dart:io';

import 'package:slh_ui/slh_ui.dart';

const _maxPromptPluginFiles = 32;
const _maxPromptPluginBytes = 64 * 1024;
const _maxPromptPluginChars = 6000;
final _promptPluginId = RegExp(r'^[a-z][a-z0-9_.-]{1,63}$');

String _basename(File file) => file.path.replaceAll(r'\', '/').split('/').last;

/// Strictly load workflow prompt packs from a local directory.
///
/// Every `.json` file is an independent `slh.skill.v1` object. Invalid files
/// are skipped with a short diagnostic; no plugin code is loaded or executed.
PromptPluginCatalog loadPromptPlugins(Directory directory) {
  final sourceLabel = directory.path;
  if (!directory.existsSync()) {
    return PromptPluginCatalog(sourceLabel: sourceLabel);
  }
  final entries = <File>[];
  try {
    for (final entity in directory.listSync(followLinks: false)) {
      if (entity is File && entity.path.toLowerCase().endsWith('.json')) {
        entries.add(entity);
      }
    }
  } on FileSystemException {
    return PromptPluginCatalog(
      errors: const ['无法读取插件目录'],
      sourceLabel: sourceLabel,
    );
  }
  entries.sort((a, b) => a.path.compareTo(b.path));
  final errors = <String>[];
  if (entries.length > _maxPromptPluginFiles) {
    errors.add('插件文件超过 $_maxPromptPluginFiles 个，后面的已忽略');
  }
  final plugins = <PromptPlugin>[];
  final ids = <String>{};
  for (final file in entries.take(_maxPromptPluginFiles)) {
    final name = _basename(file);
    try {
      if (file.lengthSync() > _maxPromptPluginBytes) {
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
        for (final item in decoded.entries)
          if (item.key is String) item.key as String: item.value,
      };
      const allowed = {'schema', 'id', 'name', 'description', 'prompt'};
      final extras = json.keys.where((key) => !allowed.contains(key));
      if (extras.isNotEmpty) {
        throw FormatException('未知字段：${extras.join(', ')}');
      }
      if (json['schema'] != 'slh.skill.v1') {
        throw const FormatException('schema 必须是 slh.skill.v1');
      }
      final id = json['id'];
      final displayName = json['name'];
      final description = json['description'];
      final prompt = json['prompt'];
      if (id is! String || !_promptPluginId.hasMatch(id)) {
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
      if (prompt is! String ||
          prompt.trim().isEmpty ||
          prompt.trim().length > _maxPromptPluginChars) {
        throw const FormatException('prompt 必须为 1..6000 字符');
      }
      if (!ids.add(id)) {
        throw const FormatException('重复插件 id');
      }
      plugins.add(
        PromptPlugin(
          id: id,
          name: displayName.trim(),
          description: description.trim(),
          prompt: prompt.trim(),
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
  return PromptPluginCatalog(
    plugins: List.unmodifiable(plugins),
    errors: List.unmodifiable(errors),
    sourceLabel: sourceLabel,
  );
}
