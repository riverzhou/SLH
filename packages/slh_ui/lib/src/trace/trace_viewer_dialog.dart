import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slh_domain/slh_domain.dart';

import '../theme/slh_theme.dart';
import 'trace_metadata_loader.dart';
import 'trace_metadata_summary_panel.dart';

/// Settings-dialog entry for the opt-in read-only trace viewer.
///
/// Renders nothing when no composition-root loader is installed.
class SlhTraceViewerButton extends ConsumerWidget {
  const SlhTraceViewerButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loader = ref.watch(traceMetadataLoaderProvider);
    if (loader == null) return const SizedBox.shrink();
    final colors = SlhColors.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: OutlinedButton.icon(
        key: const Key('trace-viewer-button'),
        onPressed: () => showDialog<void>(
          context: context,
          builder: (_) => SlhTraceViewerDialog(loader: loader),
        ),
        icon: const Icon(Icons.history_edu, size: 16),
        label: const Text('查看 Trace 元数据'),
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.accent,
          side: BorderSide(color: colors.line),
        ),
      ),
    );
  }
}

/// Explicit-path, read-only trace metadata dialog.
///
/// It has no file access and never executes, replays, restores, uploads, or
/// automatically watches anything. The supplied [loader] performs all reading.
class SlhTraceViewerDialog extends StatefulWidget {
  const SlhTraceViewerDialog({super.key, required this.loader});

  final TraceMetadataLoader loader;

  @override
  State<SlhTraceViewerDialog> createState() => _SlhTraceViewerDialogState();
}

class _SlhTraceViewerDialogState extends State<SlhTraceViewerDialog> {
  final _pathController = TextEditingController();
  final Set<TraceEventKind> _onlyKinds = {};
  bool _loading = false;
  TraceMetadataViewData? _result;
  String? _error;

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
        _result = null;
        _error = '请输入本地 trace 文件路径。';
      });
      return;
    }
    setState(() {
      _loading = true;
      _result = null;
      _error = null;
    });
    try {
      final selected = _onlyKinds.isEmpty
          ? null
          : Set<TraceEventKind>.unmodifiable(_onlyKinds);
      final result = await widget.loader(path, onlyKinds: selected);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _result = result;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _result = null;
        _error = '无法加载 trace：路径不存在、超出大小或格式限制，或文件不可读取。';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final result = _result;
    return Dialog(
      backgroundColor: colors.paper,
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780, maxHeight: 760),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(Icons.history_edu, size: 18, color: colors.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '只读 Trace 查看器',
                      style: TextStyle(
                        color: colors.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('trace-viewer-close'),
                    tooltip: '关闭',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '输入本地 trace JSONL 文件路径；只读取并显示元数据摘要与已清洗时间线。'
                '不执行、不恢复会话、不上传，也不自动扫描。',
                style: TextStyle(
                  color: colors.inkMuted,
                  fontSize: 11.6,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('trace-viewer-path-field'),
                controller: _pathController,
                enabled: !_loading,
                onSubmitted: (_) => _load(),
                decoration: const InputDecoration(
                  labelText: '本地 trace 文件路径',
                  hintText: '例如 C:\\local\\session.slh-trace',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '时间线事件筛选（可选；留空显示全部，摘要始终覆盖全部加载记录）',
                style: TextStyle(color: colors.inkMuted, fontSize: 11.2),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final entry in _traceKindOptions.entries)
                    FilterChip(
                      key: Key('trace-filter-${entry.value}'),
                      label: Text(entry.value),
                      selected: _onlyKinds.contains(entry.key),
                      onSelected: _loading
                          ? null
                          : (selected) {
                              setState(() {
                                if (selected) {
                                  _onlyKinds.add(entry.key);
                                } else {
                                  _onlyKinds.remove(entry.key);
                                }
                                _result = null;
                              });
                            },
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  FilledButton.icon(
                    key: const Key('trace-viewer-load-button'),
                    onPressed: _loading ? null : _load,
                    icon: _loading
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.folder_open_outlined, size: 16),
                    label: Text(_loading ? '读取中…' : '只读加载'),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '仅显式文件 · 不写盘',
                    style: TextStyle(color: colors.inkMuted, fontSize: 11.2),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  key: const Key('trace-viewer-error'),
                  style: TextStyle(color: colors.warm, fontSize: 12),
                ),
              ],
              if (result != null) ...[
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    child: TraceMetadataSummaryPanel(
                      summary: result.summary,
                      timelineText: result.timelineText,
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

const Map<TraceEventKind, String> _traceKindOptions = {
  TraceEventKind.modelRequest: 'model_request',
  TraceEventKind.modelUsage: 'model_usage',
  TraceEventKind.toolStarted: 'tool_started',
  TraceEventKind.toolFinished: 'tool_finished',
  TraceEventKind.compressionDecision: 'compression_decision',
  TraceEventKind.sessionClosed: 'session_closed',
};
