import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slh_domain/slh_domain.dart';

import '../chat/chat_connection.dart';
import '../chat/chat_controller.dart';
import '../chat/chat_image_picker.dart';
import '../plugins/prompt_plugins.dart';
import '../settings/app_settings.dart';
import '../theme/slh_theme.dart';
import '../theme/theme_toggle_button.dart';
import 'conversation_message.dart';
import 'metrics_format.dart';
import 'settings_dialog.dart';
import 'workspace_primitives.dart';
import 'workspace_switcher_dialog.dart';

const _conversationMaxWidth = 1080.0;

/// Lightfield conversation surface: compact session header, real streaming
/// thread, and a functional composer docked at the bottom.
class ConversationPane extends ConsumerStatefulWidget {
  const ConversationPane({super.key, this.showHeaderBrand = false});

  /// Compact layouts have no session rail, so the header carries the mark.
  final bool showHeaderBrand;

  @override
  ConsumerState<ConversationPane> createState() => _ConversationPaneState();
}

class _ConversationPaneState extends ConsumerState<ConversationPane> {
  final _scrollController = ScrollController();
  final _inputController = TextEditingController();
  final _inputFocus = FocusNode();
  bool _followOutput = true;
  List<MessageImage> _pendingImages = const [];
  String? _imageError;
  bool _pickingImages = false;

  @override
  void initState() {
    super.initState();
    _inputController.addListener(_onInputChanged);
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _jumpToBottom();
      }
    });
  }

  @override
  void dispose() {
    _inputController.removeListener(_onInputChanged);
    _inputController.dispose();
    _inputFocus.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onInputChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) {
      return;
    }
    final position = _scrollController.position;
    _followOutput = position.maxScrollExtent - position.pixels < 96;
  }

  void _jumpToBottom() {
    if (!_scrollController.hasClients) {
      return;
    }
    final position = _scrollController.position;
    if (position.hasContentDimensions) {
      _scrollController.jumpTo(position.maxScrollExtent);
    }
  }

  void _onChatStateChanged(ChatState? previous, ChatState next) {
    if (!_followOutput) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _jumpToBottom();
      }
    });
  }

  void _send() {
    final text = _inputController.text.trim();
    if (text.isEmpty && _pendingImages.isEmpty) {
      return;
    }
    final connection = ref.read(chatConnectionProvider);
    if (connection == null || ref.read(chatControllerProvider).isStreaming) {
      return;
    }
    _followOutput = true;
    final images = List<MessageImage>.of(_pendingImages);
    _inputController.clear();
    setState(() {
      _pendingImages = const [];
      _imageError = null;
    });
    _inputFocus.requestFocus();
    unawaited(
      ref.read(chatControllerProvider.notifier).send(text, images: images),
    );
  }

  void _insertPromptPlugin(PromptPlugin plugin) {
    final current = _inputController.text.trim();
    final next = current.isEmpty
        ? plugin.prompt
        : '${plugin.prompt}\n\n$current';
    _inputController.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    _inputFocus.requestFocus();
  }

  Future<void> _pickImages() async {
    final connection = ref.read(chatConnectionProvider);
    final picker = ref.read(chatImagePickerProvider);
    final chat = ref.read(chatControllerProvider);
    if (picker == null ||
        connection == null ||
        !connection.visionEnabled ||
        chat.isStreaming ||
        _pickingImages) {
      return;
    }
    final remaining = MessageImage.maxImagesPerMessage - _pendingImages.length;
    if (remaining <= 0) {
      setState(() {
        _imageError = '最多附加 ${MessageImage.maxImagesPerMessage} 张图片';
      });
      return;
    }
    setState(() {
      _pickingImages = true;
      _imageError = null;
    });
    try {
      final picked = await picker();
      if (!mounted) return;
      if (picked.isEmpty) return;
      if (picked.length > remaining) {
        setState(() {
          _imageError =
              '当前还可添加 $remaining 张图片（每条消息最多 '
              '${MessageImage.maxImagesPerMessage} 张）';
        });
        return;
      }
      setState(() {
        _pendingImages = List.unmodifiable([..._pendingImages, ...picked]);
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _imageError = error is FormatException
            ? error.message.toString()
            : '无法添加图片：$error';
      });
    } finally {
      if (mounted) {
        setState(() {
          _pickingImages = false;
        });
      }
    }
  }

  void _removePendingImage(int index) {
    if (index < 0 || index >= _pendingImages.length) return;
    setState(() {
      _pendingImages = List.unmodifiable([..._pendingImages]..removeAt(index));
      _imageError = null;
    });
  }

  void _cancel() {
    ref.read(chatControllerProvider.notifier).cancelActive();
  }

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final state = ref.watch(chatControllerProvider);
    final connection = ref.watch(chatConnectionProvider);
    final picker = ref.watch(chatImagePickerProvider);
    ref.listen<ChatState>(chatControllerProvider, _onChatStateChanged);
    final title = chatSessionTitle(state.entries);

    return DecoratedBox(
      key: const Key('conversation-pane'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colors.conversationStart, colors.canvasDeep],
        ),
      ),
      child: Stack(
        children: [
          const Positioned.fill(child: _AmbientBackdrop()),
          Column(
            children: [
              _ConversationHeader(
                showBrand: widget.showHeaderBrand,
                title: title,
                state: state,
                connection: connection,
              ),
              Divider(height: 1, color: colors.line),
              Expanded(
                child: state.hasEntries
                    ? _Thread(state: state, scrollController: _scrollController)
                    : _EmptyThread(
                        connection: connection,
                        scrollController: _scrollController,
                      ),
              ),
              if (state.pendingInputApproval != null)
                _InputApprovalPanel(
                  request: state.pendingInputApproval!,
                  onApprove: () => ref
                      .read(chatControllerProvider.notifier)
                      .respondInputApproval(true),
                  onApproveForSession: () => ref
                      .read(chatControllerProvider.notifier)
                      .respondInputApproval(true, rememberForSession: true),
                  onApproveForServer: () => ref
                      .read(chatControllerProvider.notifier)
                      .respondInputApproval(true, rememberMcpServer: true),
                  onDeny: () => ref
                      .read(chatControllerProvider.notifier)
                      .respondInputApproval(false),
                ),
              _ConversationAccessBar(
                isStreaming: state.isStreaming,
                onPickPrompt: _insertPromptPlugin,
              ),
              _ConversationComposer(
                connection: connection,
                isStreaming: state.isStreaming,
                liveTokensPerSecond: state.liveOutputTokensPerSecond,
                canSend:
                    connection != null &&
                    !state.isStreaming &&
                    (_inputController.text.trim().isNotEmpty ||
                        _pendingImages.isNotEmpty),
                pendingImages: _pendingImages,
                pickingImages: _pickingImages,
                imageError: _imageError,
                canAttach:
                    connection?.visionEnabled == true &&
                    picker != null &&
                    !state.isStreaming &&
                    !_pickingImages &&
                    _pendingImages.length < MessageImage.maxImagesPerMessage,
                onAttach: () => unawaited(_pickImages()),
                onRemoveImage: _removePendingImage,
                inputController: _inputController,
                inputFocus: _inputFocus,
                onSend: _send,
                onCancel: _cancel,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Composer-adjacent workspace and access controls. The app settings state is
/// the single source of truth; changing either entry rebuilds the real
/// connection through [AppSettingsBackend] and never fabricates capability.
class _ConversationAccessBar extends ConsumerWidget {
  const _ConversationAccessBar({
    required this.isStreaming,
    required this.onPickPrompt,
  });

  final bool isStreaming;
  final ValueChanged<PromptPlugin> onPickPrompt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = SlhColors.of(context);
    final settings = ref.watch(appSettingsProvider);
    final plugins = ref.watch(promptPluginCatalogProvider);
    final pluginToolNames =
        ref.watch(chatConnectionProvider)?.pluginToolNames ?? const <String>[];
    final mcpToolCount = pluginToolNames
        .where((name) => name.startsWith('mcp_'))
        .length;
    final checkToolCount = pluginToolNames
        .where((name) => name.startsWith('verify_'))
        .length;
    final accessLabel = settings.codeEditEnabled ? '编辑 + bash' : '只读分析';
    final workspaceLabel = workspaceDisplayLabel(settings.workspaceRoot);
    return Container(
      key: const Key('conversation-access-bar'),
      alignment: Alignment.center,
      padding: const EdgeInsets.fromLTRB(18, 5, 18, 2),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _conversationMaxWidth),
        child: Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const Key('composer-workspace-button'),
                  onPressed: isStreaming
                      ? null
                      : () => showWorkspaceSwitcherDialog(context),
                  icon: const Icon(Icons.folder_outlined, size: 16),
                  label: Text(
                    settings.workspaceRoot.isEmpty
                        ? '打开工作区'
                        : '工作区：$workspaceLabel',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
            PopupMenuButton<String>(
              key: const Key('composer-plugin-menu'),
              enabled: !isStreaming && plugins.plugins.isNotEmpty,
              tooltip: '工作流插件',
              onSelected: (id) {
                for (final plugin in plugins.plugins) {
                  if (plugin.id == id) {
                    onPickPrompt(plugin);
                    return;
                  }
                }
              },
              itemBuilder: (context) => [
                if (plugins.plugins.isEmpty)
                  const PopupMenuItem(enabled: false, child: Text('尚无工作流插件'))
                else
                  for (final plugin in plugins.plugins)
                    PopupMenuItem(
                      value: plugin.id,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(plugin.name),
                          Text(
                            plugin.description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                if (plugins.errors.isNotEmpty)
                  PopupMenuItem(
                    enabled: false,
                    child: Text('${plugins.errors.length} 个插件文件已忽略'),
                  ),
                if (mcpToolCount > 0)
                  PopupMenuItem(
                    enabled: false,
                    child: Text('MCP 工具：$mcpToolCount 个已加载（调用时逐次审批）'),
                  ),
                if (checkToolCount > 0)
                  PopupMenuItem(
                    enabled: false,
                    child: Text('验证检查：$checkToolCount 个已加载（调用时逐次审批）'),
                  ),
                if (plugins.sourceLabel.isNotEmpty)
                  PopupMenuItem(
                    enabled: false,
                    child: Text(
                      '技能目录：${plugins.sourceLabel}',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 10.5),
                    ),
                  ),
              ],
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: colors.canvas,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: colors.line),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.extension_outlined,
                      size: 15,
                      color: colors.accent,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '插件${plugins.plugins.isEmpty ? '' : ' ${plugins.plugins.length}'}',
                      style: TextStyle(
                        color: colors.ink,
                        fontSize: 11.2,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.expand_more_rounded,
                      size: 16,
                      color: colors.inkMuted,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 4),
            PopupMenuButton<String>(
              key: const Key('composer-permission-menu'),
              enabled: !isStreaming,
              tooltip: '切换当前工作区权限',
              onSelected: (value) async {
                final notifier = ref.read(appSettingsProvider.notifier);
                if (value == 'read') {
                  await notifier.saveCodeToolSettings(
                    editEnabled: false,
                    observeEnabled: false,
                  );
                } else {
                  await notifier.saveCodeToolSettings(
                    editEnabled: true,
                    observeEnabled: settings.codeObserveEnabled,
                  );
                }
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'read', child: Text('只读分析（不能写/执行）')),
                PopupMenuItem(value: 'edit', child: Text('允许编辑与 bash（显式同意）')),
              ],
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: colors.canvas,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: colors.line),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      settings.codeEditEnabled
                          ? Icons.shield_outlined
                          : Icons.visibility_outlined,
                      size: 15,
                      color: settings.codeEditEnabled
                          ? colors.warm
                          : colors.inkMuted,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      accessLabel,
                      style: TextStyle(
                        color: colors.ink,
                        fontSize: 11.2,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.expand_more_rounded,
                      size: 16,
                      color: colors.inkMuted,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InputApprovalPanel extends StatelessWidget {
  const _InputApprovalPanel({
    required this.request,
    required this.onApprove,
    required this.onApproveForSession,
    required this.onApproveForServer,
    required this.onDeny,
  });

  final SlhInputApprovalRequest request;
  final VoidCallback onApprove;
  final VoidCallback onApproveForSession;
  final VoidCallback onApproveForServer;
  final VoidCallback onDeny;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    return Container(
      key: const Key('input-approval-panel'),
      width: double.infinity,
      alignment: Alignment.center,
      color: colors.warmWash,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _conversationMaxWidth),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.shield_outlined, size: 16, color: colors.warm),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    '输入需要你的明确批准 · ${request.toolName}',
                    style: TextStyle(
                      color: colors.ink,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              request.target,
              style: TextStyle(color: colors.inkMuted, fontSize: 11),
            ),
            const SizedBox(height: 4),
            for (final action in request.actions)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  '• $action',
                  style: TextStyle(color: colors.ink, fontSize: 11),
                ),
              ),
            const SizedBox(height: 4),
            Text(
              '批准只授权本次调用；本会话允许仅保存在内存，换会话/工作区或重启即失效。拒绝或取消不会执行。',
              style: TextStyle(color: colors.inkMuted, fontSize: 10.5),
            ),
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 4,
              children: [
                OutlinedButton(
                  key: const Key('input-approval-deny'),
                  onPressed: onDeny,
                  child: const Text('拒绝'),
                ),
                FilledButton(
                  key: const Key('input-approval-approve'),
                  onPressed: onApprove,
                  child: const Text('批准本次调用'),
                ),
                if (request.toolName == 'mcp_call' ||
                    request.toolName == 'plugin_check')
                  OutlinedButton(
                    key: const Key('input-approval-approve-session'),
                    onPressed: onApproveForSession,
                    child: const Text('本会话允许此工具'),
                  ),
                if (request.toolName == 'mcp_call' &&
                    request.target.contains(' / '))
                  OutlinedButton(
                    key: const Key('input-approval-approve-server'),
                    onPressed: onApproveForServer,
                    child: const Text('本会话允许此 MCP server'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AmbientBackdrop extends StatelessWidget {
  const _AmbientBackdrop();

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            top: -310,
            right: -230,
            child: SlhRadialGlow(
              size: 600,
              colors: [
                colors.conversationGlowWarm,
                colors.conversationGlowWarm.withValues(alpha: 0),
              ],
            ),
          ),
          Positioned(
            bottom: -330,
            left: -250,
            child: SlhRadialGlow(
              size: 560,
              colors: [
                colors.conversationGlowCool,
                colors.conversationGlowCool.withValues(alpha: 0),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ConversationHeader extends StatelessWidget {
  const _ConversationHeader({
    required this.showBrand,
    required this.title,
    required this.state,
    required this.connection,
  });

  final bool showBrand;
  final String title;
  final ChatState state;
  final ChatConnection? connection;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final subtitle = connection == null
        ? '未配置模型 · 设置 SLH_PROVIDER / SLH_MODEL 后开始对话'
        : connection!.routeLabel;

    return Padding(
      padding: EdgeInsets.fromLTRB(showBrand ? 14 : 24, 10, 12, 9),
      child: Row(
        children: [
          if (showBrand) ...[
            const SlhBrandMark(size: 28),
            const SizedBox(width: 9),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 15,
                      color: colors.accent,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.ink,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.25,
                          height: 1.16,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.inkMuted,
                    fontSize: 11.2,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.05,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _ConnectionBadge(state: state, connection: connection),
          const SizedBox(width: 4),
          const SlhAppSettingsButton(),
          const SizedBox(width: 4),
          const SlhThemeToggleButton(),
        ],
      ),
    );
  }
}

class _ConnectionBadge extends StatelessWidget {
  const _ConnectionBadge({required this.state, required this.connection});

  final ChatState state;
  final ChatConnection? connection;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final last = state.lastEntry;
    final (label, color) = switch ((
      connection,
      state.isStreaming,
      last?.status,
    )) {
      (null, _, _) => ('未配置', colors.inkMuted),
      (_, true, _) => ('生成中', colors.accent),
      (_, _, ChatEntryStatus.failed) => ('请求失败', colors.warm),
      (_, _, ChatEntryStatus.cancelled) => ('已取消', colors.inkMuted),
      (_, _, _) when state.completedResponseCount > 0 => ('已回复', colors.accent),
      _ => ('就绪', colors.accent),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: colors.mintWash,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colors.mintLine),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: colors.inkMuted,
              fontSize: 10.2,
              fontWeight: FontWeight.w700,
              height: 1.05,
            ),
          ),
        ],
      ),
    );
  }
}

class _Thread extends StatelessWidget {
  const _Thread({required this.state, required this.scrollController});

  final ChatState state;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context) {
    final entries = state.entries;
    return Scrollbar(
      controller: scrollController,
      thumbVisibility: true,
      thickness: 5,
      radius: const Radius.circular(99),
      child: ListView.builder(
        key: const Key('conversation-thread'),
        controller: scrollController,
        padding: const EdgeInsets.fromLTRB(24, 18, 22, 10),
        itemCount: entries.length,
        itemBuilder: (context, index) {
          final entry = entries[index];
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: _conversationMaxWidth,
              ),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: ConversationMessageTile(
                  key: ValueKey('message-${entry.id}'),
                  entry: entry,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _EmptyThread extends StatelessWidget {
  const _EmptyThread({
    required this.connection,
    required this.scrollController,
  });

  final ChatConnection? connection;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    return SingleChildScrollView(
      key: const Key('conversation-empty-scroll'),
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(26, 24, 26, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: _EntranceReveal(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const _LightOrb(size: 82),
                const SizedBox(height: 14),
                Text(
                  '上下文，刚刚好。',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.ink,
                    fontSize: 27,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1.0,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 9),
                Text(
                  connection == null
                      ? '当前没有注入模型连接。\n通过环境变量 SLH_PROVIDER、SLH_MODEL、SLH_BASE_URL 与密钥启动 app，即可在这里真实对话。'
                      : '在下方输入消息，与 ${connection!.modelName} 开始真实流式对话。\n稳定前缀、预算检查与 provider-reported usage 都按真实值显示。',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.inkMuted,
                    fontSize: 12.8,
                    height: 1.65,
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 7,
                  children: const [
                    _FeaturePill(icon: Icons.layers_outlined, label: '稳定前缀'),
                    _FeaturePill(icon: Icons.speed_rounded, label: '预算前置'),
                    _FeaturePill(
                      icon: Icons.straighten_rounded,
                      label: '真实 usage',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EntranceReveal extends StatelessWidget {
  const _EntranceReveal({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      builder: (context, progress, child) {
        return Opacity(
          opacity: progress,
          child: Transform.translate(
            offset: Offset(0, 12 * (1 - progress)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

class _FeaturePill extends StatelessWidget {
  const _FeaturePill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: colors.paper.withValues(alpha: colors.isDark ? 0.9 : 0.76),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: colors.accent),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: colors.ink,
              fontSize: 11.2,
              fontWeight: FontWeight.w600,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

class _LightOrb extends StatelessWidget {
  const _LightOrb({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _LightOrbPainter(colors)),
            ),
            Container(
              width: size * 0.36,
              height: size * 0.36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [colors.orbCoreStart, colors.orbCoreEnd],
                ),
                border: Border.all(color: colors.orbBorder, width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: colors.orbShadow,
                    blurRadius: size * 0.17,
                    offset: Offset(0, size * 0.05),
                  ),
                ],
              ),
              child: Icon(
                Icons.auto_awesome_rounded,
                size: size * 0.18,
                color: colors.accent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LightOrbPainter extends CustomPainter {
  const _LightOrbPainter(this.colors);

  final SlhColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2;
    final orbitRadius = radius * 0.82;

    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          colors.accentBright.withValues(alpha: 0.24),
          colors.accentBright.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, glowPaint);

    final orbitRect = Rect.fromCircle(center: center, radius: orbitRadius);
    canvas.drawCircle(
      center,
      orbitRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = colors.accent.withValues(alpha: 0.18),
    );
    canvas.drawArc(
      orbitRect,
      -0.95,
      2.15,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2.3
        ..color = colors.accent.withValues(alpha: 0.72),
    );
    canvas.drawArc(
      orbitRect,
      1.72,
      0.62,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2.0
        ..color = colors.warm.withValues(alpha: 0.72),
    );

    final dotPaint = Paint()..color = colors.accent.withValues(alpha: 0.20);
    final innerRadius = radius * 0.59;
    for (var index = 0; index < 28; index += 1) {
      final angle = index * 2 * math.pi / 28;
      canvas.drawCircle(
        center + Offset(math.cos(angle), math.sin(angle)) * innerRadius,
        radius * 0.011,
        dotPaint,
      );
    }

    _drawSatellite(canvas, center, orbitRadius, radius, -0.95, colors.accent);
    _drawSatellite(canvas, center, orbitRadius, radius, 2.34, colors.warm);
  }

  void _drawSatellite(
    Canvas canvas,
    Offset center,
    double orbitRadius,
    double radius,
    double angle,
    Color color,
  ) {
    final position =
        center + Offset(math.cos(angle), math.sin(angle)) * orbitRadius;
    canvas.drawCircle(
      position,
      radius * 0.062,
      Paint()..color = color.withValues(alpha: 0.18),
    );
    canvas.drawCircle(
      position,
      radius * 0.034,
      Paint()..color = colors.onBudget,
    );
    canvas.drawCircle(position, radius * 0.019, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _LightOrbPainter oldDelegate) {
    return oldDelegate.colors != colors;
  }
}

class _ConversationComposer extends StatelessWidget {
  const _ConversationComposer({
    required this.connection,
    required this.isStreaming,
    required this.liveTokensPerSecond,
    required this.canSend,
    required this.pendingImages,
    required this.pickingImages,
    required this.imageError,
    required this.canAttach,
    required this.onAttach,
    required this.onRemoveImage,
    required this.inputController,
    required this.inputFocus,
    required this.onSend,
    required this.onCancel,
  });

  final ChatConnection? connection;
  final bool isStreaming;
  final double? liveTokensPerSecond;
  final bool canSend;
  final List<MessageImage> pendingImages;
  final bool pickingImages;
  final String? imageError;
  final bool canAttach;
  final VoidCallback onAttach;
  final void Function(int index) onRemoveImage;
  final TextEditingController inputController;
  final FocusNode inputFocus;
  final VoidCallback onSend;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final enabled = connection != null && !isStreaming;
    final hint = connection == null
        ? '尚未配置模型'
        : isStreaming
        ? '正在生成回复…'
        : '给 ${connection!.modelName} 发消息…';

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _conversationMaxWidth),
          child: CallbackShortcuts(
            bindings: {
              SingleActivator(
                LogicalKeyboardKey.enter,
                control: Theme.of(context).platform != TargetPlatform.macOS,
                meta: Theme.of(context).platform == TargetPlatform.macOS,
              ): () {
                if (canSend) {
                  onSend();
                }
              },
            },
            child: Container(
              decoration: BoxDecoration(
                color: colors.paper.withValues(
                  alpha: colors.isDark ? 0.96 : 0.95,
                ),
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: colors.line),
                boxShadow: [
                  BoxShadow(
                    color: colors.composerShadowStrong,
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                  BoxShadow(
                    color: colors.composerShadowSoft,
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 8, 8, 0),
                    child: TextField(
                      key: const Key('composer-input'),
                      controller: inputController,
                      focusNode: inputFocus,
                      enabled: enabled,
                      minLines: 1,
                      maxLines: 6,
                      style: TextStyle(
                        color: colors.ink,
                        fontSize: 13.6,
                        height: 1.5,
                      ),
                      cursorColor: colors.accent,
                      decoration: InputDecoration(
                        hintText: hint,
                        hintStyle: TextStyle(
                          color: colors.inkMuted,
                          fontSize: 13.3,
                          height: 1.5,
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 7),
                      ),
                    ),
                  ),
                  if (pendingImages.isNotEmpty || pickingImages)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 6, 10, 0),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Wrap(
                          spacing: 7,
                          runSpacing: 7,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            for (
                              var index = 0;
                              index < pendingImages.length;
                              index += 1
                            )
                              _PendingImagePreview(
                                key: ValueKey('composer-image-$index'),
                                index: index,
                                image: pendingImages[index],
                                enabled: enabled,
                                onRemove: () => onRemoveImage(index),
                              ),
                            if (pickingImages)
                              SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: colors.accent,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  if (imageError != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 5, 10, 0),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          imageError!,
                          key: const Key('composer-image-error'),
                          style: TextStyle(
                            color: colors.warm,
                            fontSize: 10.5,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(13, 4, 13, 0),
                    child: Container(
                      key: const Key('composer-divider'),
                      height: 1,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            colors.inkMuted.withValues(alpha: 0),
                            colors.inkMuted.withValues(
                              alpha: colors.isDark ? 0.46 : 0.4,
                            ),
                            colors.inkMuted.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 4, 9, 8),
                    child: Row(
                      children: [
                        Icon(
                          connection == null
                              ? Icons.link_off_rounded
                              : isStreaming
                              ? Icons.sync_rounded
                              : Icons.arrow_outward_rounded,
                          size: 14,
                          color: colors.inkMuted,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            connection == null
                                ? '未配置模型'
                                : '${connection!.modelName}'
                                      '${connection!.codeReadOnlyEnabled ? ' · 代码只读' : ''}'
                                      '${connection!.codeEditEnabled ? ' · 代码编辑' : ''}'
                                      '${connection!.visionEnabled ? ' · 视觉' : ''}'
                                      '${connection!.subagentsEnabled ? ' · 云端子代理已开启' : ''}'
                                      '${connection!.thinkingEnabled ? ' · 思考已请求' : ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors.inkMuted,
                              fontSize: 10.3,
                              fontWeight: FontWeight.w600,
                              height: 1.1,
                            ),
                          ),
                        ),
                        if (connection != null)
                          Padding(
                            padding: const EdgeInsets.only(right: 7),
                            child: Text(
                              isStreaming
                                  ? liveTokensPerSecond == null
                                        ? '正在生成'
                                        : '生成中 · ${formatSpeed(liveTokensPerSecond)} tok/s（估算）'
                                  : 'Ctrl+Enter 发送',
                              style: TextStyle(
                                color: colors.inkMuted,
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                                height: 1.1,
                              ),
                            ),
                          ),
                        if (connection?.visionEnabled == true)
                          Padding(
                            padding: const EdgeInsets.only(right: 3),
                            child: IconButton(
                              key: const Key('composer-attach-image'),
                              tooltip: canAttach
                                  ? '添加图片（最多 ${MessageImage.maxImagesPerMessage} 张）'
                                  : '无法继续添加图片',
                              onPressed: canAttach ? onAttach : null,
                              icon: const Icon(
                                Icons.add_photo_alternate_outlined,
                                size: 18,
                              ),
                              style: IconButton.styleFrom(
                                foregroundColor: colors.inkMuted,
                                disabledForegroundColor: colors.inkMuted
                                    .withValues(alpha: 0.35),
                                minimumSize: const Size(32, 32),
                                maximumSize: const Size(32, 32),
                                padding: EdgeInsets.zero,
                              ),
                            ),
                          ),
                        _ComposerButton(
                          isStreaming: isStreaming,
                          canSend: canSend,
                          onSend: onSend,
                          onCancel: onCancel,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PendingImagePreview extends StatelessWidget {
  const _PendingImagePreview({
    super.key,
    required this.index,
    required this.image,
    required this.enabled,
    required this.onRemove,
  });

  final int index;
  final MessageImage image;
  final bool enabled;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    return SizedBox(
      width: 92,
      height: 70,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: Image.memory(
              image.bytes,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (context, error, stackTrace) => ColoredBox(
                color: colors.paper,
                child: Icon(
                  Icons.broken_image_outlined,
                  size: 20,
                  color: colors.inkMuted,
                ),
              ),
            ),
          ),
          Positioned(
            top: 2,
            right: 2,
            child: IconButton(
              key: ValueKey('composer-remove-image-$index'),
              tooltip: '移除图片',
              onPressed: enabled ? onRemove : null,
              icon: const Icon(Icons.close_rounded, size: 13),
              style: IconButton.styleFrom(
                backgroundColor: Colors.black54,
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.black26,
                minimumSize: const Size(24, 24),
                maximumSize: const Size(24, 24),
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ComposerButton extends StatelessWidget {
  const _ComposerButton({
    required this.isStreaming,
    required this.canSend,
    required this.onSend,
    required this.onCancel,
  });

  final bool isStreaming;
  final bool canSend;
  final VoidCallback onSend;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final fill = colors.isDark ? colors.accentDeep : colors.accent;
    final onFill = colors.isDark ? colors.canvas : colors.onBudget;
    if (isStreaming) {
      return IconButton(
        key: const Key('composer-stop'),
        tooltip: '取消当前生成',
        onPressed: onCancel,
        icon: const Icon(Icons.stop_rounded, size: 18),
        style: IconButton.styleFrom(
          backgroundColor: fill,
          foregroundColor: onFill,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
          ),
          minimumSize: const Size(38, 38),
          maximumSize: const Size(38, 38),
          padding: EdgeInsets.zero,
        ),
      );
    }
    return IconButton(
      key: const Key('composer-send'),
      tooltip: '发送消息',
      onPressed: canSend ? onSend : null,
      icon: const Icon(Icons.arrow_upward_rounded, size: 18),
      style: IconButton.styleFrom(
        backgroundColor: canSend ? fill : colors.controlFill,
        foregroundColor: canSend ? onFill : colors.controlIcon,
        disabledBackgroundColor: colors.controlFill,
        disabledForegroundColor: colors.controlIcon,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
        minimumSize: const Size(38, 38),
        maximumSize: const Size(38, 38),
        padding: EdgeInsets.zero,
      ),
    );
  }
}
