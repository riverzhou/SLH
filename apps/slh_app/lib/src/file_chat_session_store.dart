import 'dart:convert';
import 'dart:io';

import 'package:slh_app/src/local_settings_store.dart';
import 'package:slh_ui/slh_ui.dart';

/// App-owned local JSON store for conversation sessions.
///
/// The file lives under the same per-user application data directory as
/// settings, never under the workspace or repository. It only stores chat
/// content and display state; credentials stay in the Windows DPAPI vault.
final class FileChatSessionStore implements ChatSessionStore {
  FileChatSessionStore(this.file);

  final File file;
  late final LocalSettingsStore _atomic = LocalSettingsStore(file);

  Map<String, Object?> _readRoot() {
    if (!file.existsSync()) {
      return <String, Object?>{'version': 1, 'workspaces': <String, Object?>{}};
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(file.readAsStringSync());
    } on Object catch (error) {
      throw FormatException('会话文件无法解析：$error');
    }
    if (decoded is! Map) {
      throw const FormatException('会话文件根节点必须是 JSON 对象。');
    }
    final root = <String, Object?>{
      for (final entry in decoded.entries)
        if (entry.key is String) entry.key as String: entry.value,
    };
    final workspaces = root['workspaces'];
    if (workspaces is! Map) {
      throw const FormatException('会话文件缺少 workspaces 对象。');
    }
    return root;
  }

  @override
  Future<PersistedChatWorkspace?> loadWorkspace(String workspaceRoot) async {
    final root = _readRoot();
    final workspaces = root['workspaces'];
    if (workspaces is! Map) return null;
    final raw = workspaces[workspaceRoot];
    if (raw is! Map) return null;
    return PersistedChatWorkspace.fromJson(<String, Object?>{
      for (final entry in raw.entries)
        if (entry.key is String) entry.key as String: entry.value,
    });
  }

  @override
  Future<void> saveWorkspace(
    String workspaceRoot,
    PersistedChatWorkspace workspace,
  ) async {
    final root = _readRoot();
    final workspaces = root['workspaces'];
    if (workspaces is! Map) {
      throw const FormatException('会话文件缺少 workspaces 对象。');
    }
    final nextWorkspaces = <String, Object?>{
      for (final entry in workspaces.entries)
        if (entry.key is String) entry.key as String: entry.value,
    };
    nextWorkspaces[workspaceRoot] = workspace.toJson();
    root['version'] = 1;
    root['workspaces'] = nextWorkspaces;
    _atomic.save(root);
  }
}
