import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../chat/chat_controller.dart';
import '../settings/app_settings.dart';
import '../theme/slh_theme.dart';
import '../trace/trace_metadata_loader.dart';
import '../trace/trace_viewer_dialog.dart';
import '../capabilities/capability_declaration_loader.dart';
import '../capabilities/capability_declaration_dialog.dart';

class SlhAppSettingsButton extends ConsumerWidget {
  const SlhAppSettingsButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = SlhColors.of(context);
    return IconButton(
      key: const Key('app-settings-button'),
      tooltip: '模型与密钥设置',
      onPressed: () => showDialog<void>(
        context: context,
        builder: (_) => const SlhAppSettingsDialog(),
      ),
      icon: const Icon(Icons.tune_rounded, size: 18),
      style: IconButton.styleFrom(
        backgroundColor: colors.mintWash,
        foregroundColor: colors.accent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        minimumSize: const Size(44, 44),
        maximumSize: const Size(44, 44),
        padding: EdgeInsets.zero,
      ),
    );
  }
}

/// Persistent model profile, endpoint, credential and theme editor.
///
/// Credential values are write-only here: the UI shows whether a secret exists
/// and where it is stored, never the stored value itself.
class SlhAppSettingsDialog extends ConsumerStatefulWidget {
  const SlhAppSettingsDialog({super.key});

  @override
  ConsumerState<SlhAppSettingsDialog> createState() =>
      _SlhAppSettingsDialogState();
}

class _SlhAppSettingsDialogState extends ConsumerState<SlhAppSettingsDialog> {
  final _endpointController = TextEditingController();
  final _apiKeyController = TextEditingController();
  final _workspaceController = TextEditingController();
  String? _syncedProfileId;
  bool _syncing = false;
  bool _busy = false;
  bool _clearCredential = false;

  @override
  void initState() {
    super.initState();
    final state = ref.read(appSettingsProvider);
    _syncFromState(state);
    _workspaceController.text = state.workspaceRoot;
  }

  @override
  void dispose() {
    _endpointController.dispose();
    _apiKeyController.dispose();
    _workspaceController.dispose();
    super.dispose();
  }

  void _syncFromState(AppSettingsState state) {
    final id = state.selectedProfileId;
    if (_syncing || id == _syncedProfileId) return;
    _syncing = true;
    final selected = state.profiles.where((profile) => profile.id == id);
    _endpointController.text = selected.isEmpty ? '' : selected.first.endpoint;
    _syncedProfileId = id;
    _syncing = false;
  }

  Future<void> _selectProfile(String id) async {
    if (_busy) return;
    setState(() => _busy = true);
    await ref.read(appSettingsProvider.notifier).selectProfile(id);
    if (!mounted) return;
    final next = ref.read(appSettingsProvider);
    setState(() {
      _busy = false;
      _syncedProfileId = null;
      _clearCredential = false;
      _apiKeyController.clear();
    });
    _syncFromState(next);
  }

  Future<void> _saveConnection(String id) async {
    if (_busy) return;
    setState(() => _busy = true);
    final endpoint = _endpointController.text.trim();
    final apiKey = _apiKeyController.text.trim();
    await ref
        .read(appSettingsProvider.notifier)
        .saveProfileConnection(
          id,
          endpoint: endpoint.isEmpty ? null : endpoint,
          apiKey: apiKey.isEmpty ? null : apiKey,
          clearStoredCredential: _clearCredential,
        );
    if (!mounted) return;
    final next = ref.read(appSettingsProvider);
    setState(() {
      _busy = false;
      _apiKeyController.clear();
      _clearCredential = false;
      _syncedProfileId = null;
    });
    _syncFromState(next);
  }

  Future<void> _saveWorkspace() async {
    if (_busy) return;
    setState(() => _busy = true);
    await ref
        .read(appSettingsProvider.notifier)
        .saveWorkspaceRoot(_workspaceController.text.trim());
    if (!mounted) return;
    final next = ref.read(appSettingsProvider);
    setState(() {
      _busy = false;
      _workspaceController.text = next.workspaceRoot;
    });
  }

  Future<void> _saveCodeTools({
    required bool editEnabled,
    required bool observeEnabled,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    await ref
        .read(appSettingsProvider.notifier)
        .saveCodeToolSettings(
          editEnabled: editEnabled,
          observeEnabled: observeEnabled,
        );
    if (!mounted) return;
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final state = ref.watch(appSettingsProvider);
    final chatState = ref.watch(chatControllerProvider);
    ref.listen<AppSettingsState>(appSettingsProvider, (_, next) {
      _syncFromState(next);
    });
    _syncFromState(state);
    final selectedId = state.selectedProfileId;
    final selected = selectedId == null
        ? null
        : state.profiles
              .where((profile) => profile.id == selectedId)
              .firstOrNull;
    final streaming = chatState.isStreaming;

    return Dialog(
      backgroundColor: colors.paper,
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 760),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(Icons.tune_rounded, size: 18, color: colors.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '模型与本地设置',
                      style: TextStyle(
                        color: colors.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('settings-close'),
                    tooltip: '关闭',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '配置和密钥在本机持久保存；下次启动、切换档案后继续生效。'
                '密钥不会显示在界面、日志或设置文件中。',
                style: TextStyle(
                  color: colors.inkMuted,
                  fontSize: 11.6,
                  height: 1.45,
                ),
              ),
              if (ref.watch(traceMetadataLoaderProvider) != null) ...[
                const SizedBox(height: 10),
                const SlhTraceViewerButton(),
              ],
              if (ref.watch(capabilityDeclarationLoaderProvider) != null) ...[
                const SizedBox(height: 8),
                const SlhCapabilityDeclarationsButton(),
              ],
              const SizedBox(height: 16),
              Text(
                '快速选择模型',
                style: TextStyle(
                  color: colors.ink,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              if (state.profiles.isEmpty)
                Text(
                  '当前没有可用的模型档案注册表。',
                  style: TextStyle(color: colors.inkMuted, fontSize: 11.6),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final profile in state.profiles)
                      ChoiceChip(
                        key: Key('profile-chip-${profile.id}'),
                        label: Text(profile.displayName),
                        selected: profile.id == selectedId,
                        onSelected: streaming || _busy
                            ? null
                            : (_) => _selectProfile(profile.id),
                      ),
                  ],
                ),
              if (streaming) ...[
                const SizedBox(height: 6),
                Text(
                  '正在生成回复，完成后可切换模型。',
                  style: TextStyle(color: colors.inkMuted, fontSize: 11),
                ),
              ],
              if (state.errorMessage != null) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: colors.warmWash,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: colors.warmBorder),
                  ),
                  child: Text(
                    state.errorMessage!,
                    key: const Key('settings-error'),
                    style: TextStyle(color: colors.warm, fontSize: 11.4),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Text(
                '只读代码工作区（Stage C1）',
                style: TextStyle(
                  color: colors.ink,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                key: const Key('settings-workspace-input'),
                controller: _workspaceController,
                enabled: !streaming && !_busy,
                decoration: const InputDecoration(
                  labelText: '工作区绝对路径（留空关闭代码只读模式）',
                  hintText: r'例如 D:\GitHub\slh',
                  isDense: true,
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      state.workspaceRoot.isEmpty
                          ? '未启用：普通聊天与摘要模式。'
                          : '已启用：read/list/glob/grep/git 只读工具（不能写/执行命令）。',
                      style: TextStyle(color: colors.inkMuted, fontSize: 10.6),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    key: const Key('settings-save-workspace'),
                    onPressed: streaming || _busy ? null : _saveWorkspace,
                    child: const Text('保存工作区'),
                  ),
                ],
              ),
              SwitchListTile(
                key: const Key('settings-code-edit'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '允许编辑与 bash（显式同意）',
                  style: TextStyle(
                    color: colors.ink,
                    fontSize: 11.8,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  '仅对当前工作区提供 edit_file/write_file/bash/project_checks/run_check',
                  style: TextStyle(color: colors.inkMuted, fontSize: 10.3),
                ),
                value: state.codeEditEnabled,
                onChanged: streaming || _busy
                    ? null
                    : (value) => _saveCodeTools(
                        editEnabled: value,
                        observeEnabled: value && state.codeObserveEnabled,
                      ),
              ),
              SwitchListTile(
                key: const Key('settings-code-observe'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '只读浏览器/桌面观察（SLH_OBSERVE）',
                  style: TextStyle(
                    color: colors.ink,
                    fontSize: 11.8,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  '显式 URL 的 headless DOM 与 Windows 窗口标题枚举；无点击/键鼠输入',
                  style: TextStyle(color: colors.inkMuted, fontSize: 10.3),
                ),
                value: state.codeObserveEnabled,
                onChanged: (!state.codeEditEnabled || streaming || _busy)
                    ? null
                    : (value) => _saveCodeTools(
                        editEnabled: state.codeEditEnabled,
                        observeEnabled: value,
                      ),
              ),
              const SizedBox(height: 16),
              if (selected != null) ...[
                Text(
                  '${selected.displayName} · ${selected.modelName}',
                  style: TextStyle(
                    color: colors.ink,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  key: const Key('settings-endpoint-input'),
                  controller: _endpointController,
                  enabled: !streaming && !_busy,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'API endpoint（仅保存在本机）',
                    hintText: 'https://…/v1 或局域网地址',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  key: const Key('settings-api-key-input'),
                  controller: _apiKeyController,
                  enabled: !streaming && !_busy,
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: selected.hasCredential
                        ? '更换 API key（留空保持）'
                        : 'API key',
                    hintText: '不会回显已保存的密钥',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  selected.credentialLabel,
                  key: const Key('settings-credential-status'),
                  style: TextStyle(color: colors.inkMuted, fontSize: 10.8),
                ),
                CheckboxListTile(
                  key: const Key('settings-clear-key'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _clearCredential,
                  onChanged: streaming || _busy
                      ? null
                      : (value) =>
                            setState(() => _clearCredential = value ?? false),
                  title: Text(
                    '清除此档案已保存的密钥（环境变量仍可用）',
                    style: TextStyle(color: colors.inkMuted, fontSize: 11),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    key: const Key('settings-save-connection'),
                    onPressed: streaming || _busy
                        ? null
                        : () => _saveConnection(selected.id),
                    icon: const Icon(Icons.save_outlined, size: 16),
                    label: Text(_busy ? '保存中…' : '保存并应用'),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  selected.endpoint.isEmpty
                      ? '此档案尚未配置 endpoint；保存后才会建立真实连接。'
                      : '${selected.gatewayLabel} · 当前 endpoint 已配置',
                  style: TextStyle(color: colors.inkMuted, fontSize: 10.8),
                ),
              ] else ...[
                Text(
                  '请选择一个模型档案；没有档案时可继续使用环境变量启动。',
                  style: TextStyle(color: colors.inkMuted, fontSize: 11.6),
                ),
              ],
              const Divider(height: 24),
              SwitchListTile(
                key: const Key('settings-dark-mode'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                secondary: Icon(
                  state.themeMode == ThemeMode.dark
                      ? Icons.dark_mode_outlined
                      : Icons.light_mode_outlined,
                  size: 18,
                  color: colors.accent,
                ),
                title: Text(
                  state.themeMode == ThemeMode.dark
                      ? 'Midnight Iris 深色'
                      : 'Iris 浅色',
                  style: TextStyle(
                    color: colors.ink,
                    fontSize: 12.2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                value: state.themeMode == ThemeMode.dark,
                onChanged: (_) =>
                    ref.read(appSettingsProvider.notifier).toggleTheme(),
              ),
              Text(
                '滚动摘要 ${state.strategyConfig.rollingSummaryEnabled ? '开启' : '关闭'} · '
                '阈值 ${(state.strategyConfig.summaryThresholdRatio * 100).round()}% · '
                '工具截断 ${state.strategyConfig.toolOutputTruncation.enabled ? '开启' : '关闭'}'
                '（在「上下文」面板调整，即时生效并持久保存）',
                style: TextStyle(color: colors.inkMuted, fontSize: 10.8),
              ),
              if (state.persistenceNote != null) ...[
                const SizedBox(height: 8),
                Text(
                  state.persistenceNote!,
                  key: const Key('settings-persistence-note'),
                  style: TextStyle(color: colors.inkMuted, fontSize: 10.5),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
