import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../settings/app_settings.dart';

typedef WorkspaceFolderCreator = Future<void> Function(String path);

/// App composition-root hook for actually creating a new empty workspace
/// folder. Null in tests/legacy mode hides the create button.
final workspaceFolderCreatorProvider = Provider<WorkspaceFolderCreator?>(
  (ref) => null,
);

/// Last path segment for a Windows or POSIX workspace path.
String workspaceDisplayLabel(String root) {
  final value = root.trim();
  if (value.isEmpty) return '未打开工作区';
  final parts = value
      .split(RegExp(r'[\\/]+'))
      .where((part) => part.isNotEmpty)
      .toList(growable: false);
  return parts.isEmpty ? value : parts.last;
}

Future<void> showWorkspaceSwitcherDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const WorkspaceSwitcherDialog(),
  );
}

/// Explicit local workspace picker. Paths are entered/pasted because the
/// current app has no third-party native picker dependency; switching rebuilds
/// the real connection and the app remembers recent roots locally.
class WorkspaceSwitcherDialog extends ConsumerStatefulWidget {
  const WorkspaceSwitcherDialog({super.key});

  @override
  ConsumerState<WorkspaceSwitcherDialog> createState() =>
      _WorkspaceSwitcherDialogState();
}

class _WorkspaceSwitcherDialogState
    extends ConsumerState<WorkspaceSwitcherDialog> {
  late final TextEditingController _pathController;
  bool _busy = false;
  String? _localError;

  @override
  void initState() {
    super.initState();
    _pathController = TextEditingController(
      text: ref.read(appSettingsProvider).workspaceRoot,
    );
  }

  @override
  void dispose() {
    _pathController.dispose();
    super.dispose();
  }

  Future<void> _apply(String rawPath) async {
    final path = rawPath.trim();
    if (path.isEmpty) {
      setState(() => _localError = '请输入工作区绝对路径。');
      return;
    }
    setState(() {
      _busy = true;
      _localError = null;
    });
    await ref.read(appSettingsProvider.notifier).saveWorkspaceRoot(path);
    if (!mounted) return;
    final next = ref.read(appSettingsProvider);
    if (next.workspaceRoot == path) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _busy = false;
      _localError = next.errorMessage ?? '无法打开这个工作区。';
    });
  }

  Future<void> _clear() async {
    setState(() => _busy = true);
    await ref.read(appSettingsProvider.notifier).saveWorkspaceRoot('');
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _createAndOpen() async {
    final path = _pathController.text.trim();
    if (path.isEmpty) {
      setState(() => _localError = '请输入工作区绝对路径。');
      return;
    }
    final creator = ref.read(workspaceFolderCreatorProvider);
    if (creator == null) {
      setState(() => _localError = '当前启动模式不支持新建目录。');
      return;
    }
    setState(() => _busy = true);
    try {
      await creator(path);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _localError = '无法新建文件夹：$error';
      });
      return;
    }
    if (!mounted) return;
    await _apply(path);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final settings = ref.watch(appSettingsProvider);
    final canCreateFolder = ref.watch(workspaceFolderCreatorProvider) != null;
    final error = _localError ?? settings.errorMessage;
    return Dialog(
      key: const Key('workspace-switcher-dialog'),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '工作区',
                style: TextStyle(
                  color: colors.onSurface,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '当前：${settings.workspaceRoot.isEmpty ? '未打开（纯聊天）' : settings.workspaceRoot}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontSize: 11.5,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                key: const Key('workspace-switcher-input'),
                controller: _pathController,
                enabled: !_busy,
                decoration: const InputDecoration(
                  labelText: '工作区绝对路径',
                  hintText: r'例如 D:\GitHub\my-project',
                  isDense: true,
                ),
                onSubmitted: _busy ? null : (value) => _apply(value),
              ),
              const SizedBox(height: 8),
              Text(
                '输入或粘贴本机文件夹的绝对路径，或新建一个空工作区文件夹；切换后会重建真实连接。工作区外的目录不会被打开。',
                style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11),
              ),
              if (settings.recentWorkspaces.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  '最近工作区',
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                for (var i = 0; i < settings.recentWorkspaces.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: OutlinedButton(
                      key: Key('workspace-recent-$i'),
                      onPressed: _busy
                          ? null
                          : () => _apply(settings.recentWorkspaces[i]),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              workspaceDisplayLabel(
                                settings.recentWorkspaces[i],
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              settings.recentWorkspaces[i],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colors.onSurfaceVariant,
                                fontSize: 10.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(
                  error,
                  key: const Key('workspace-switcher-error'),
                  style: TextStyle(color: colors.error, fontSize: 11.5),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  TextButton(
                    key: const Key('workspace-switcher-close'),
                    onPressed: _busy ? null : () => Navigator.of(context).pop(),
                    child: const Text('取消'),
                  ),
                  const Spacer(),
                  if (settings.workspaceRoot.isNotEmpty)
                    TextButton(
                      key: const Key('workspace-switcher-clear'),
                      onPressed: _busy ? null : _clear,
                      child: const Text('关闭工作区'),
                    ),
                  const SizedBox(width: 8),
                  if (canCreateFolder)
                    OutlinedButton(
                      key: const Key('workspace-switcher-create'),
                      onPressed: _busy ? null : _createAndOpen,
                      child: const Text('新建文件夹并打开'),
                    ),
                  if (canCreateFolder) const SizedBox(width: 8),
                  FilledButton(
                    key: const Key('workspace-switcher-apply'),
                    onPressed: _busy
                        ? null
                        : () => _apply(_pathController.text),
                    child: const Text('打开并切换'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
