import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/slh_theme.dart';
import 'capability_declaration_loader.dart';

/// Settings-dialog entry for the read-only installed declaration list.
class SlhCapabilityDeclarationsButton extends ConsumerWidget {
  const SlhCapabilityDeclarationsButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loader = ref.watch(capabilityDeclarationLoaderProvider);
    if (loader == null) return const SizedBox.shrink();
    final colors = SlhColors.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: OutlinedButton.icon(
        key: const Key('capability-viewer-button'),
        onPressed: () => showDialog<void>(
          context: context,
          builder: (_) => SlhCapabilityDeclarationsDialog(loader: loader),
        ),
        icon: const Icon(Icons.extension_outlined, size: 16),
        label: const Text('查看能力声明'),
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.accent,
          side: BorderSide(color: colors.line),
        ),
      ),
    );
  }
}

/// Read-only list of installed declaration metadata for an explicit store path.
class SlhCapabilityDeclarationsDialog extends StatefulWidget {
  const SlhCapabilityDeclarationsDialog({super.key, required this.loader});

  final CapabilityDeclarationLoader loader;

  @override
  State<SlhCapabilityDeclarationsDialog> createState() =>
      _SlhCapabilityDeclarationsDialogState();
}

class _SlhCapabilityDeclarationsDialogState
    extends State<SlhCapabilityDeclarationsDialog> {
  final _pathController = TextEditingController();
  bool _loading = false;
  String? _error;
  List<CapabilityDeclarationSummary>? _records;

  @override
  void dispose() {
    _pathController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading) return;
    final path = _pathController.text.trim();
    if (path.isEmpty) {
      setState(() {
        _records = null;
        _error = '请输入能力声明 store 目录路径。';
      });
      return;
    }
    setState(() {
      _loading = true;
      _records = null;
      _error = null;
    });
    try {
      final records = await widget.loader(path);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _records = List.unmodifiable(records);
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _records = null;
        _error = '无法读取能力声明 store：目录不存在、内容无效或不可读取。';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final records = _records;
    return Dialog(
      backgroundColor: colors.paper,
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 720),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.extension_outlined,
                    size: 18,
                    color: colors.accent,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '只读能力声明',
                      style: TextStyle(
                        color: colors.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('capability-viewer-close'),
                    tooltip: '关闭',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '输入本地声明 store 目录查看已安装元数据。这里只读列出：不启用、'
                '不执行、不注入 prompt/tool，也不安装、升级或卸载。',
                style: TextStyle(
                  color: colors.inkMuted,
                  fontSize: 11.6,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('capability-viewer-path-field'),
                controller: _pathController,
                enabled: !_loading,
                onSubmitted: (_) => _load(),
                decoration: const InputDecoration(
                  labelText: '能力声明 store 目录',
                  hintText: '例如 C:\\local\\slh-capabilities',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  FilledButton.icon(
                    key: const Key('capability-viewer-load-button'),
                    onPressed: _loading ? null : _load,
                    icon: _loading
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.folder_open_outlined, size: 16),
                    label: Text(_loading ? '读取中…' : '只读列出'),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '仅显式目录 · 不写盘',
                    style: TextStyle(color: colors.inkMuted, fontSize: 11.2),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  key: const Key('capability-viewer-error'),
                  style: TextStyle(color: colors.warm, fontSize: 12),
                ),
              ],
              if (records != null) ...[
                const SizedBox(height: 12),
                Text(
                  '已安装声明 ${records.length} 项（全部禁用；不执行）',
                  key: const Key('capability-viewer-count'),
                  style: TextStyle(
                    color: colors.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (records.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      '没有已安装的能力声明。',
                      style: TextStyle(color: colors.inkMuted, fontSize: 12),
                    ),
                  )
                else
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final record in records)
                            Container(
                              key: Key('capability-row-${record.id}'),
                              width: double.infinity,
                              margin: const EdgeInsets.only(top: 8),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: colors.canvas,
                                border: Border.all(color: colors.line),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${record.id} · v${record.version} · '
                                    '${record.kind}',
                                    style: TextStyle(
                                      color: colors.ink,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'sha256: ${record.sha256Hex}',
                                    style: TextStyle(
                                      color: colors.inkMuted,
                                      fontFamily: 'JetBrainsMono',
                                      fontSize: 11.5,
                                    ),
                                  ),
                                  Text(
                                    'stored: ${record.storedFileName} · '
                                    'enabled=${record.enabled} · '
                                    'executed=${record.executed}',
                                    style: TextStyle(
                                      color: colors.inkMuted,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
