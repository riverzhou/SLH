import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../chat/chat_connection.dart';
import '../chat/chat_controller.dart';
import '../theme/slh_theme.dart';
import '../theme/theme_toggle_button.dart';
import 'conversation_message.dart';
import 'metrics_format.dart';
import 'settings_dialog.dart';
import 'workspace_primitives.dart';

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
    if (text.isEmpty) {
      return;
    }
    final connection = ref.read(chatConnectionProvider);
    if (connection == null || ref.read(chatControllerProvider).isStreaming) {
      return;
    }
    _followOutput = true;
    _inputController.clear();
    _inputFocus.requestFocus();
    unawaited(ref.read(chatControllerProvider.notifier).send(text));
  }

  void _cancel() {
    ref.read(chatControllerProvider.notifier).cancelActive();
  }

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final state = ref.watch(chatControllerProvider);
    final connection = ref.watch(chatConnectionProvider);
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
              _ConversationComposer(
                connection: connection,
                isStreaming: state.isStreaming,
                liveTokensPerSecond: state.liveOutputTokensPerSecond,
                canSend:
                    connection != null &&
                    !state.isStreaming &&
                    _inputController.text.trim().isNotEmpty,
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
    required this.inputController,
    required this.inputFocus,
    required this.onSend,
    required this.onCancel,
  });

  final ChatConnection? connection;
  final bool isStreaming;
  final double? liveTokensPerSecond;
  final bool canSend;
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
