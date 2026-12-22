import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../chat/chat_connection.dart';
import '../chat/chat_controller.dart';
import '../settings/app_settings.dart';
import '../theme/slh_theme.dart';
import '../theme/theme_toggle_button.dart';
import 'workspace_switcher_dialog.dart';
import 'workspace_primitives.dart';

/// Dense session rail: brand, new-session control, workspace switcher, local
/// session list, and the real connection that powers it.
class SessionPane extends ConsumerWidget {
  const SessionPane({super.key, this.showThemeToggle = false});

  /// Compact panes have no persistent header outside themselves.
  final bool showThemeToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = SlhColors.of(context);
    final state = ref.watch(chatControllerProvider);
    final connection = ref.watch(chatConnectionProvider);
    final settings = ref.watch(appSettingsProvider);

    return DecoratedBox(
      key: const Key('sessions-pane'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colors.rail, colors.railDeep],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -220,
            right: -170,
            child: SlhRadialGlow(
              size: 360,
              colors: [
                colors.railGlowWarm.withValues(
                  alpha: colors.isDark ? 0.10 : 0.28,
                ),
                colors.railGlowWarm.withValues(alpha: 0),
              ],
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              const padding = EdgeInsets.fromLTRB(14, 14, 14, 12);
              final minHeight = (constraints.maxHeight - padding.vertical)
                  .clamp(0.0, double.infinity)
                  .toDouble();
              return SingleChildScrollView(
                padding: padding,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: minHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _BrandBlock(showThemeToggle: showThemeToggle),
                        const SizedBox(height: 16),
                        _NewSessionButton(
                          onPressed: () => ref
                              .read(chatControllerProvider.notifier)
                              .startNewSession(),
                        ),
                        const SizedBox(height: 18),
                        _SectionHeading(
                          icon: Icons.folder_open_rounded,
                          label: '工作区',
                          trailing: settings.workspaceRoot.isEmpty
                              ? 'LOCAL'
                              : 'OPEN',
                        ),
                        const SizedBox(height: 7),
                        _WorkspaceCard(workspaceRoot: settings.workspaceRoot),
                        const SizedBox(height: 9),
                        if (state.sessionPersistenceAttached) ...[
                          _SectionHeading(
                            icon: Icons.history_rounded,
                            label: '会话',
                            trailing: state.sessionHistoryLoading
                                ? 'LOADING'
                                : '${state.sessions.length}',
                          ),
                          const SizedBox(height: 5),
                          const _SessionList(),
                        ] else ...[
                          _ActiveSession(state: state, connection: connection),
                          const SizedBox(height: 9),
                          const _HistoryNote(),
                        ],
                        const Spacer(),
                        const SizedBox(height: 20),
                        _ConnectionCard(connection: connection),
                        const SizedBox(height: 13),
                        const _RailFooter(),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _WorkspaceCard extends StatelessWidget {
  const _WorkspaceCard({required this.workspaceRoot});

  final String workspaceRoot;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    return Container(
      key: const Key('workspace-card'),
      padding: const EdgeInsets.fromLTRB(10, 7, 4, 7),
      decoration: BoxDecoration(
        color: colors.railCard,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: colors.railBorder),
      ),
      child: Row(
        children: [
          Icon(Icons.folder_outlined, size: 16, color: colors.accent),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  workspaceDisplayLabel(workspaceRoot),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.ink,
                    fontSize: 11.8,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  workspaceRoot.isEmpty ? '未打开工作区' : workspaceRoot,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: colors.railMuted, fontSize: 9.5),
                ),
              ],
            ),
          ),
          TextButton(
            key: const Key('open-workspace-button'),
            onPressed: () => showWorkspaceSwitcherDialog(context),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              minimumSize: const Size(0, 34),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text('打开/切换', style: TextStyle(fontSize: 10.5)),
          ),
        ],
      ),
    );
  }
}

class _SessionList extends ConsumerWidget {
  const _SessionList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = SlhColors.of(context);
    final state = ref.watch(chatControllerProvider);
    if (state.sessionHistoryLoading) {
      return Text(
        '正在恢复会话…',
        key: const Key('session-history-loading'),
        style: TextStyle(color: colors.railMuted, fontSize: 10.4),
      );
    }
    return Column(
      key: const Key('session-list'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (state.sessions.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Text(
              '尚无历史会话',
              style: TextStyle(color: colors.railMuted, fontSize: 10.4),
            ),
          ),
        for (final session in state.sessions)
          Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Material(
              color: session.id == state.activeSessionId
                  ? colors.railIndicator.withValues(
                      alpha: colors.isDark ? 0.76 : 0.68,
                    )
                  : colors.railCard,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                key: Key('session-row-${session.id}'),
                borderRadius: BorderRadius.circular(10),
                onTap: state.isStreaming
                    ? null
                    : () => ref
                          .read(chatControllerProvider.notifier)
                          .openSession(session.id),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(9, 7, 3, 7),
                  child: Row(
                    children: [
                      Icon(
                        session.id == state.activeSessionId
                            ? Icons.chat_bubble_rounded
                            : Icons.chat_bubble_outline_rounded,
                        size: 14,
                        color: colors.accent,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              session.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colors.ink,
                                fontSize: 11.4,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${session.turnCount} 轮 · 本机保存',
                              style: TextStyle(
                                color: colors.railMuted,
                                fontSize: 9.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        key: Key('session-delete-${session.id}'),
                        tooltip: '删除会话',
                        iconSize: 15,
                        visualDensity: VisualDensity.compact,
                        onPressed: state.isStreaming
                            ? null
                            : () => ref
                                  .read(chatControllerProvider.notifier)
                                  .deleteSession(session.id),
                        icon: const Icon(Icons.delete_outline_rounded),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (state.sessionError != null)
          Padding(
            padding: const EdgeInsets.only(top: 3, bottom: 4),
            child: Text(
              state.sessionError!,
              key: const Key('session-store-error'),
              style: TextStyle(color: colors.warm, fontSize: 10.2),
            ),
          )
        else
          Text(
            '会话已保存到本机 · 可切换或删除',
            style: TextStyle(color: colors.railMuted, fontSize: 9.8),
          ),
      ],
    );
  }
}

class _BrandBlock extends StatelessWidget {
  const _BrandBlock({required this.showThemeToggle});

  final bool showThemeToggle;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    return Row(
      children: [
        const SlhBrandMark(size: 32),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Super Light',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.ink,
                  fontSize: 16.2,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  height: 1.08,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'HARNESS · SLH',
                style: TextStyle(
                  color: colors.accent,
                  fontSize: 8.8,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.45,
                  height: 1.08,
                ),
              ),
            ],
          ),
        ),
        if (showThemeToggle) const SlhThemeToggleButton(),
      ],
    );
  }
}

class _NewSessionButton extends StatelessWidget {
  const _NewSessionButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final fill = colors.isDark ? colors.accentDeep : colors.accent;
    final foreground = colors.isDark ? colors.canvas : colors.onBudget;

    return Material(
      color: fill,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        key: const Key('new-session-button'),
        onTap: onPressed,
        borderRadius: BorderRadius.circular(11),
        child: SizedBox(
          width: double.infinity,
          height: 38,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add_rounded, size: 17, color: foreground),
              const SizedBox(width: 5),
              Text(
                '新会话',
                style: TextStyle(
                  color: foreground,
                  fontSize: 12.4,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.1,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.icon,
    required this.label,
    required this.trailing,
  });

  final IconData icon;
  final String label;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        children: [
          Icon(icon, size: 13, color: colors.accent),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: colors.inkMuted,
              fontSize: 11.2,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
              height: 1.15,
            ),
          ),
          const Spacer(),
          Text(
            trailing,
            style: TextStyle(
              color: colors.railMuted,
              fontSize: 8.8,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActiveSession extends StatelessWidget {
  const _ActiveSession({required this.state, required this.connection});

  final ChatState state;
  final ChatConnection? connection;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final title = chatSessionTitle(state.entries);
    final subtitle = connection == null
        ? '未配置模型'
        : '${state.turnCount} 轮 · ${connection!.modelName}';
    return Container(
      key: const Key('active-session'),
      padding: const EdgeInsets.fromLTRB(10, 9, 9, 9),
      decoration: BoxDecoration(
        color: colors.railIndicator.withValues(
          alpha: colors.isDark ? 0.76 : 0.68,
        ),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: colors.railBorder),
      ),
      child: Row(
        children: [
          Icon(
            Icons.chat_bubble_outline_rounded,
            size: 15,
            color: colors.accent,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.ink,
                    fontSize: 12.4,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.1,
                    height: 1.22,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.inkMuted,
                    fontSize: 10.2,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
          if (state.isStreaming)
            Container(
              width: 6,
              height: 6,
              margin: const EdgeInsets.only(left: 6),
              decoration: BoxDecoration(
                color: colors.accent,
                shape: BoxShape.circle,
              ),
            ),
        ],
      ),
    );
  }
}

class _HistoryNote extends StatelessWidget {
  const _HistoryNote();

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    return Row(
      children: [
        Icon(Icons.history_rounded, size: 13, color: colors.railMuted),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            '历史记录未接入 · 当前会话只在内存',
            style: TextStyle(
              color: colors.railMuted,
              fontSize: 10.2,
              height: 1.25,
            ),
          ),
        ),
      ],
    );
  }
}

class _ConnectionCard extends StatelessWidget {
  const _ConnectionCard({required this.connection});

  final ChatConnection? connection;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final isConnected = connection != null;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(11, 10, 11, 10),
      decoration: BoxDecoration(
        color: colors.railCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.railBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.mintWash,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: colors.mintLine),
            ),
            child: Icon(
              isConnected ? Icons.cloud_outlined : Icons.link_off_rounded,
              size: 14,
              color: isConnected ? colors.accent : colors.inkMuted,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  connection?.providerLabel ?? '模型尚未配置',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.ink,
                    fontSize: 11.4,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  connection == null
                      ? '用 SLH_PROVIDER / SLH_MODEL 启动 app'
                      : connection!.modelName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.inkMuted,
                    fontSize: 10.2,
                    fontWeight: FontWeight.w500,
                    height: 1.25,
                  ),
                ),
                if (connection != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    '${connection!.destinationLabel} · '
                    '${connection!.subagentsEnabled ? '子代理开启' : '单会话'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.railMuted,
                      fontSize: 9.6,
                      height: 1.2,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RailFooter extends StatelessWidget {
  const _RailFooter();

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    return Row(
      children: [
        Container(
          width: 4,
          height: 4,
          decoration: BoxDecoration(
            color: colors.accent.withValues(alpha: 0.85),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            'LOCAL-FIRST  ·  FOUNDATION 0.1',
            style: TextStyle(
              color: colors.railMuted,
              fontSize: 8.4,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.15,
              height: 1.1,
            ),
          ),
        ),
      ],
    );
  }
}
