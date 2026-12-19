import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slh_domain/slh_domain.dart';

import '../chat/chat_connection.dart';
import '../chat/chat_controller.dart';
import '../theme/slh_theme.dart';
import '../theme/theme_toggle_button.dart';
import 'metrics_format.dart';
import 'workspace_primitives.dart';

/// Dense context ledger. Budget and usage use real completed-request values;
/// unimplemented capabilities stay explicitly unavailable instead of becoming
/// decorative switches or demo data.
class ContextPane extends ConsumerStatefulWidget {
  const ContextPane({super.key, this.showThemeToggle = false});

  /// Compact panes have no persistent header outside themselves.
  final bool showThemeToggle;

  @override
  ConsumerState<ContextPane> createState() => _ContextPaneState();
}

class _ContextPaneState extends ConsumerState<ContextPane> {
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final state = ref.watch(chatControllerProvider);
    final connection = ref.watch(chatConnectionProvider);

    return DecoratedBox(
      key: const Key('context-pane'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [colors.contextStart, colors.canvas],
        ),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: _ContextHeader(showThemeToggle: widget.showThemeToggle),
          ),
          Expanded(
            child: Scrollbar(
              controller: _scrollController,
              thumbVisibility: true,
              interactive: true,
              thickness: 5,
              radius: const Radius.circular(99),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  const padding = EdgeInsets.fromLTRB(14, 0, 14, 12);
                  final minHeight = (constraints.maxHeight - padding.vertical)
                      .clamp(0.0, double.infinity)
                      .toDouble();
                  return SingleChildScrollView(
                    controller: _scrollController,
                    padding: padding,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: minHeight),
                      child: IntrinsicHeight(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _BudgetCard(state: state, connection: connection),
                            const SizedBox(height: 9),
                            _SpeedCard(state: state),
                            const SizedBox(height: 9),
                            _SubagentCard(state: state, connection: connection),
                            const SizedBox(height: 9),
                            _UsageCard(state: state),
                            const SizedBox(height: 9),
                            _CompositionCard(state: state),
                            const SizedBox(height: 9),
                            _StrategyCard(connection: connection),
                            const SizedBox(height: 9),
                            const _BackgroundTaskCard(),
                            const Spacer(),
                            const SizedBox(height: 11),
                            const _ContextFootnote(),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ContextHeader extends StatelessWidget {
  const _ContextHeader({required this.showThemeToggle});

  final bool showThemeToggle;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    '上下文',
                    style: TextStyle(
                      color: colors.ink,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: colors.accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '预算、真实用量与会话运行状态',
                style: TextStyle(
                  color: colors.inkMuted,
                  fontSize: 10.8,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
        if (showThemeToggle) ...[
          const SlhThemeToggleButton(),
          const SizedBox(width: 2),
        ],
        const Padding(
          padding: EdgeInsets.only(top: 2),
          child: SlhBadge(label: '本会话', compact: true),
        ),
      ],
    );
  }
}

class _BudgetCard extends StatelessWidget {
  const _BudgetCard({required this.state, required this.connection});

  final ChatState state;
  final ChatConnection? connection;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final usage = state.lastUsage;
    final estimate = state.lastPromptEstimate;
    final used = usage?.promptTokens ?? estimate;
    final budget = connection?.budget;
    final ratio = used != null && budget != null && budget.contextWindow > 0
        ? used.value / budget.contextWindow
        : null;
    final sourceLabel = used == null ? '尚未估算' : tokenSourceLabel(used.source);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colors.budgetStart, colors.budgetEnd],
        ),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: colors.budgetBorder),
        boxShadow: [
          BoxShadow(
            color: colors.budgetShadow,
            blurRadius: 20,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '上下文预算',
                  style: TextStyle(
                    color: colors.onBudget,
                    fontSize: 12.8,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.1,
                    height: 1.25,
                  ),
                ),
              ),
              SlhBadge(
                label: sourceLabel,
                dotColor: colors.accentBright,
                onDark: true,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _BudgetGauge(size: 64, ratio: ratio),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            used == null ? '—' : formatInteger(used.value),
                            style: TextStyle(
                              color: colors.onBudget,
                              fontSize: 23,
                              fontWeight: FontWeight.w700,
                              height: 1.05,
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: Text(
                              budget == null
                                  ? 'tokens'
                                  : '/ ${formatInteger(budget.contextWindow)} tokens',
                              style: TextStyle(
                                color: colors.instrumentMuted,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w500,
                                height: 1.1,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      used == null
                          ? '等待第一轮真实请求'
                          : '本轮 prompt · ${tokenSourceLabel(used.source)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.instrumentMuted,
                        fontSize: 10.3,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _OnBudgetMetric(
                          label: '输出',
                          value: usage?.completionTokens == null
                              ? '—'
                              : formatInteger(usage!.completionTokens.value),
                        ),
                        const SizedBox(width: 13),
                        _OnBudgetMetric(
                          label: '缓存',
                          value: usage?.cachedPromptTokens == null
                              ? '未知'
                              : formatInteger(usage!.cachedPromptTokens!.value),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (budget != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: colors.onBudget.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Text(
                '本地预算 ${formatInteger(budget.contextWindow)} · '
                'prompt 可用 ${formatInteger(budget.availablePromptTokens)} · '
                '输出预留 ${formatInteger(budget.maxOutputTokens)}',
                maxLines: 2,
                style: TextStyle(
                  color: colors.instrumentMuted,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w500,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OnBudgetMetric extends StatelessWidget {
  const _OnBudgetMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            color: colors.instrumentMuted,
            fontSize: 9.6,
            height: 1.15,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          value,
          style: TextStyle(
            color: colors.onBudget,
            fontSize: 10.8,
            fontWeight: FontWeight.w700,
            height: 1.15,
          ),
        ),
      ],
    );
  }
}

class _BudgetGauge extends StatelessWidget {
  const _BudgetGauge({required this.size, required this.ratio});

  final double size;
  final double? ratio;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final label = ratio == null ? '—' : formatPercent(ratio!);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _BudgetGaugePainter(colors, ratio: ratio),
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(size * 0.2),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  color: colors.onBudget,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  height: 1,
                  letterSpacing: -0.25,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BudgetGaugePainter extends CustomPainter {
  const _BudgetGaugePainter(this.colors, {required this.ratio});

  final SlhColors colors;
  final double? ratio;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2;
    final ringRadius = radius * 0.80;
    final ringRect = Rect.fromCircle(center: center, radius: ringRadius);

    canvas.drawCircle(
      center,
      ringRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.5
        ..color = colors.onBudget.withValues(alpha: 0.13),
    );

    final value = ratio;
    if (value != null && value > 0) {
      final progress = value.clamp(0.0, 1.0).toDouble();
      final ringPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 5.2
        ..shader = SweepGradient(
          startAngle: -math.pi / 2,
          endAngle: 3 * math.pi / 2,
          colors: [
            colors.accentBright,
            colors.gaugeSecondary,
            colors.gaugeTertiary,
            colors.gaugeQuartary,
          ],
          stops: const [0, 0.36, 0.7, 1],
        ).createShader(ringRect);
      canvas.drawArc(
        ringRect,
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        ringPaint,
      );
    }

    final tickPaint = Paint()..color = colors.onBudget.withValues(alpha: 0.20);
    final tickRadius = radius * 0.61;
    for (var index = 0; index < 18; index += 1) {
      final angle = -math.pi / 2 + index * 2 * math.pi / 18;
      canvas.drawCircle(
        center + Offset(math.cos(angle), math.sin(angle)) * tickRadius,
        radius * 0.012,
        tickPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BudgetGaugePainter oldDelegate) {
    return oldDelegate.colors != colors || oldDelegate.ratio != ratio;
  }
}

class _SpeedCard extends StatelessWidget {
  const _SpeedCard({required this.state});

  final ChatState state;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final live = state.isStreaming ? state.liveOutputTokensPerSecond : null;
    final average = state.averageOutputTokensPerSecond;
    final last = state.lastCompletedAssistant;
    var timedCount = 0;
    for (final entry in state.entries) {
      if (entry.isAssistant &&
          entry.status == ChatEntryStatus.complete &&
          entry.elapsed != null &&
          entry.usage?.completionTokens.isProviderReported == true) {
        timedCount += 1;
      }
    }

    return _InspectorCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardHeader(
            title: '推理速度',
            trailing: state.isStreaming ? '流式计时' : '端到端统计',
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _SpeedStat(
                  label: '实时估算',
                  value: live,
                  caption: state.isStreaming
                      ? (live == null ? '等待文本增量' : '本地估算 · 可见输出')
                      : '仅生成中显示',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _SpeedStat(
                  label: '累计平均',
                  value: average,
                  caption: average == null
                      ? '等待真实计时'
                      : 'provider tokens ÷ $timedCount 轮耗时',
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            last != null && last.elapsed != null
                ? '最近 · 首 token ${formatDurationCompact(last.timeToFirstToken)}'
                      ' · 总耗时 ${formatDurationCompact(last.elapsed)}'
                : state.isStreaming
                ? '生成中：实时估算会随文本增量更新。'
                : '完成后显示首 token 等待与端到端耗时。',
            style: TextStyle(
              color: colors.inkMuted,
              fontSize: 9.8,
              fontWeight: FontWeight.w600,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            '速度含首 token 等待与网络耗时，不是纯 decode；实时用本地估算，累计用 provider-reported 输出 tokens。',
            style: TextStyle(
              color: colors.inkMuted,
              fontSize: 9.1,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _SpeedStat extends StatelessWidget {
  const _SpeedStat({
    required this.label,
    required this.value,
    required this.caption,
  });

  final String label;
  final double? value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: colors.inkMuted,
            fontSize: 9.2,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.35,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                formatSpeed(value),
                style: TextStyle(
                  color: colors.ink,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  height: 1.05,
                ),
              ),
              const SizedBox(width: 3),
              Text(
                'tok/s',
                style: TextStyle(
                  color: colors.inkMuted,
                  fontSize: 9.4,
                  fontWeight: FontWeight.w600,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          caption,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: colors.inkMuted, fontSize: 9, height: 1.25),
        ),
      ],
    );
  }
}

class _UsageCard extends StatelessWidget {
  const _UsageCard({required this.state});

  final ChatState state;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final completed = state.entries
        .where(
          (entry) =>
              entry.isAssistant && entry.status == ChatEntryStatus.complete,
        )
        .toList(growable: false);
    final reported = completed
        .where((entry) => entry.usage != null)
        .toList(growable: false);
    final missing = completed.length - reported.length;
    var promptTotal = 0;
    var completionTotal = 0;
    for (final entry in reported) {
      promptTotal += entry.usage!.promptTokens.value;
      completionTotal += entry.usage!.completionTokens.value;
    }

    return _InspectorCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardHeader(
            title: '会话用量',
            trailing: reported.isEmpty
                ? '尚无真实用量'
                : '${reported.length}/${completed.length} 条已回报',
          ),
          const SizedBox(height: 9),
          if (reported.isEmpty)
            Text(
              completed.isEmpty
                  ? '完成一轮请求后显示 provider-reported 真实用量；未知不按 0 计。'
                  : '本轮尚未返回 usage。未知不按 0 计，下一轮继续观察。',
              style: TextStyle(
                color: colors.inkMuted,
                fontSize: 10.6,
                height: 1.45,
              ),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: _Stat(
                    label: 'PROMPT',
                    value: formatInteger(promptTotal),
                  ),
                ),
                Expanded(
                  child: _Stat(
                    label: 'COMPLETION',
                    value: formatInteger(completionTotal),
                  ),
                ),
                Expanded(
                  child: _Stat(
                    label: '消息',
                    value: formatInteger(state.entries.length),
                  ),
                ),
              ],
            ),
            if (missing > 0) ...[
              const SizedBox(height: 7),
              Text(
                '$missing 条已完成响应没有 usage；上方为已报告部分的合计。',
                style: TextStyle(
                  color: colors.warm,
                  fontSize: 9.8,
                  height: 1.35,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          style: TextStyle(
            color: colors.inkMuted,
            fontSize: 8.4,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              color: colors.ink,
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              height: 1.05,
              letterSpacing: -0.2,
            ),
          ),
        ),
      ],
    );
  }
}

class _CompositionCard extends StatelessWidget {
  const _CompositionCard({required this.state});

  final ChatState state;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final composition = state.lastComposition;
    String tokens(int? value) => composition == null || value == null
        ? '—'
        : '${formatInteger(value)} tok';
    return _InspectorCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardHeader(
            title: '上下文构成',
            trailing: composition == null ? '尚无本轮' : '本地估算',
          ),
          const SizedBox(height: 9),
          _CompositionRow(
            color: colors.accent,
            label: '稳定前缀',
            value: tokens(composition?.stablePrefixTokens),
          ),
          const SizedBox(height: 7),
          _CompositionRow(
            color: colors.slate,
            label: '对话历史',
            value: tokens(composition?.historyTokens),
          ),
          const SizedBox(height: 7),
          _CompositionRow(
            color: colors.warm,
            label: '滚动摘要',
            value: composition == null
                ? '—'
                : '${formatInteger(composition.summaryTokens)} tok'
                      '${composition.summaryTokens == 0 ? ' · 未生成' : ''}',
          ),
          const SizedBox(height: 7),
          _CompositionRow(
            color: colors.inkMuted,
            label: '工具输出',
            value: tokens(composition?.toolOutputTokens),
          ),
          if (composition != null) ...[
            const SizedBox(height: 8),
            Text(
              '合计 ${formatInteger(composition.totalTokens)} tok · '
              '历史含消息开销；均为本地估算。',
              style: TextStyle(
                color: colors.inkMuted,
                fontSize: 9.3,
                height: 1.35,
              ),
            ),
          ] else ...[
            const SizedBox(height: 8),
            Text(
              '发送消息后显示本轮真实分项。',
              style: TextStyle(
                color: colors.inkMuted,
                fontSize: 9.5,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CompositionRow extends StatelessWidget {
  const _CompositionRow({
    required this.color,
    required this.label,
    required this.value,
  });

  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    return Row(
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: colors.ink,
              fontSize: 11.2,
              fontWeight: FontWeight.w500,
              height: 1.2,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: colors.inkMuted,
              fontSize: 10.4,
              fontWeight: FontWeight.w600,
              height: 1.2,
            ),
          ),
        ),
      ],
    );
  }
}

class _SubagentCard extends StatelessWidget {
  const _SubagentCard({required this.state, required this.connection});

  final ChatState state;
  final ChatConnection? connection;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final enabled = connection?.subagentsEnabled ?? false;
    final tasks = state.subagents;
    final String trailing;
    if (connection == null) {
      trailing = '未配置';
    } else if (!enabled) {
      trailing = '本地关闭';
    } else if (tasks.isEmpty) {
      trailing = '已开启 · 尚未委派';
    } else {
      trailing = '${tasks.length} 个 · 运行中 ${state.runningSubagentCount}';
    }

    return _InspectorCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CardHeader(title: '子代理', trailing: trailing),
          if (!enabled || tasks.isEmpty) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.mintWash,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.hub_outlined,
                    size: 14,
                    color: enabled ? colors.accent : colors.inkMuted,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    connection == null
                        ? '接入云端模型后显示真实子代理任务。'
                        : !enabled
                        ? '本地 Strata 为单会话模式，不启用子代理；云端连接才允许 delegate_task。'
                        : '云端模型可按需调用 delegate_task；任务启动后会在这里显示状态、进度与结果。',
                    style: TextStyle(
                      color: colors.inkMuted,
                      fontSize: 10.4,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ] else ...[
            const SizedBox(height: 5),
            for (final task in tasks.reversed.take(4)) ...[
              const SizedBox(height: 6),
              _SubagentRow(task: task),
            ],
            if (tasks.length > 4) ...[
              const SizedBox(height: 6),
              Text(
                '另有 ${tasks.length - 4} 个较早的子代理任务',
                style: TextStyle(
                  color: colors.inkMuted,
                  fontSize: 9.7,
                  height: 1.3,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _SubagentRow extends StatelessWidget {
  const _SubagentRow({required this.task});

  final ChatSubagent task;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final (statusText, statusColor) = switch (task.status) {
      ChatSubagentStatus.running => (
        task.progress ?? '运行中 · 等待子代理返回…',
        colors.accent,
      ),
      ChatSubagentStatus.completed => (
        task.summary == null ? '已完成' : '已完成 · ${task.summary}',
        colors.accent,
      ),
      ChatSubagentStatus.failed => (
        task.summary == null ? '失败' : '失败 · ${task.summary}',
        colors.warm,
      ),
      ChatSubagentStatus.cancelled => ('已取消 · 未完成', colors.inkMuted),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(8, 7, 8, 7),
      decoration: BoxDecoration(
        color: colors.lineSoft,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              task.status == ChatSubagentStatus.running
                  ? Icons.hourglass_top_rounded
                  : task.status == ChatSubagentStatus.completed
                  ? Icons.check_circle_outline_rounded
                  : Icons.error_outline_rounded,
              size: 13,
              color: statusColor,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.ink,
                    fontSize: 10.8,
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  statusText,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 9.8,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BackgroundTaskCard extends StatelessWidget {
  const _BackgroundTaskCard();

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    return _InspectorCard(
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
            ),
            child: Icon(
              Icons.pending_actions_rounded,
              size: 14,
              color: colors.accent,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _CardHeader(title: '后台任务', trailing: '尚无任务'),
                const SizedBox(height: 4),
                Text(
                  '还没有后台任务',
                  style: TextStyle(
                    color: colors.ink,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '长任务接入后在这里显示进度、结果与取消入口。',
                  style: TextStyle(
                    color: colors.inkMuted,
                    fontSize: 10.2,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          const SlhBadge(label: '待接入', compact: true),
        ],
      ),
    );
  }
}

class _StrategyCard extends ConsumerWidget {
  const _StrategyCard({required this.connection});

  final ChatConnection? connection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = SlhColors.of(context);
    final state = ref.watch(chatControllerProvider);
    final config = state.strategyConfig;
    final notifier = ref.read(chatControllerProvider.notifier);
    final connected = connection != null;
    final editable = connected && !state.isStreaming;
    final compression = state.lastCompression;
    final savings = compression == null
        ? null
        : compression.tokenDelta >= 0
        ? '省 ${formatInteger(compression.tokenDelta)} tok'
        : '增加 ${formatInteger(-compression.tokenDelta)} tok';

    return _InspectorCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _CardHeader(title: '省 token 策略', trailing: '真实状态'),
          const SizedBox(height: 7),
          _StrategyRow(
            icon: Icons.layers_outlined,
            title: '稳定前缀',
            description: 'system 前缀逐字节固定，R3 契约始终保留',
            stateText: connected ? '固定启用' : '待接入',
            active: connected,
          ),
          const SizedBox(height: 5),
          _StrategyRow(
            icon: Icons.notes_rounded,
            title: '滚动摘要',
            description:
                '阈值 ${formatPercent(config.summaryThresholdRatio)} · '
                '保留 ${config.keepRecentMessages} 条最近消息',
            stateText: '',
            active: connected && config.rollingSummaryEnabled,
            trailing: Switch.adaptive(
              key: const Key('summary-toggle'),
              value: connected && config.rollingSummaryEnabled,
              onChanged: editable
                  ? (value) => notifier.updateStrategyConfig(
                      config.copyWith(rollingSummaryEnabled: value),
                    )
                  : null,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
          if (connected && config.rollingSummaryEnabled) ...[
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.only(left: 34),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '会话长度触发压缩',
                          style: TextStyle(
                            color: colors.inkMuted,
                            fontSize: 9.7,
                            fontWeight: FontWeight.w600,
                            height: 1.25,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${formatPercent(config.summaryThresholdRatio)} · '
                        '约 ${formatInteger((config.summaryThresholdRatio * (connection?.budget.availablePromptTokens ?? 0)).round())} tok',
                        key: const Key('summary-threshold-inline-label'),
                        style: TextStyle(
                          color: colors.accentDeep,
                          fontSize: 9.3,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 3,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 5,
                      ),
                      overlayShape: const RoundSliderOverlayShape(
                        overlayRadius: 10,
                      ),
                      activeTrackColor: colors.accent,
                      inactiveTrackColor: colors.line,
                      thumbColor: colors.accent,
                      disabledActiveTrackColor: colors.line,
                      disabledInactiveTrackColor: colors.lineSoft,
                      disabledThumbColor: colors.inkMuted,
                    ),
                    child: Slider(
                      key: const Key('summary-threshold-inline-slider'),
                      value: config.summaryThresholdRatio.clamp(0.5, 1.0),
                      min: 0.5,
                      max: 1.0,
                      divisions: 50,
                      label: formatPercent(config.summaryThresholdRatio),
                      onChanged: editable
                          ? (value) => notifier.updateStrategyConfig(
                              config.copyWith(summaryThresholdRatio: value),
                            )
                          : null,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 5),
          _StrategyRow(
            icon: Icons.content_cut_rounded,
            title: '工具输出截断',
            description:
                '头尾保留 · 上限 ${formatInteger(config.toolOutputTruncation.maxCharacters)} 字符',
            stateText: '',
            active: connected && config.toolOutputTruncation.enabled,
            trailing: Switch.adaptive(
              key: const Key('tool-trunc-toggle'),
              value: connected && config.toolOutputTruncation.enabled,
              onChanged: editable
                  ? (value) => notifier.updateStrategyConfig(
                      config.copyWith(
                        toolOutputTruncation: config.toolOutputTruncation
                            .copyWith(enabled: value),
                      ),
                    )
                  : null,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            key: const Key('compression-outcome'),
            compression == null
                ? (connected && config.rollingSummaryEnabled
                      ? '发送消息后按阈值判断本轮是否压缩。'
                      : '滚动摘要关闭时不调用 ContextManager。')
                : compression.wasCompressed
                ? '最近压缩 ${formatInteger(compression.beforeTokens.value)} → '
                      '${formatInteger(compression.afterTokens.value)} tok · '
                      '$savings（本地估算）'
                : '最近请求未触发压缩（阈值 '
                      '${formatPercent(config.summaryThresholdRatio)}）。',
            style: TextStyle(
              color: compression?.wasCompressed == true
                  ? colors.accentDeep
                  : colors.inkMuted,
              fontSize: 9.5,
              height: 1.35,
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              key: const Key('strategy-settings-button'),
              onPressed: editable
                  ? () => _openStrategySettings(context, ref)
                  : null,
              icon: const Icon(Icons.tune_rounded, size: 14),
              label: const Text('调整阈值'),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                minimumSize: const Size(0, 28),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openStrategySettings(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final initial = ref.read(chatControllerProvider).strategyConfig;
    final applied = await showDialog<ContextStrategyConfig>(
      context: context,
      builder: (context) => _StrategySettingsDialog(initial: initial),
    );
    if (applied != null && context.mounted) {
      ref.read(chatControllerProvider.notifier).updateStrategyConfig(applied);
    }
  }
}

class _StrategyRow extends StatelessWidget {
  const _StrategyRow({
    required this.icon,
    required this.title,
    required this.description,
    required this.stateText,
    this.active = false,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String description;
  final String stateText;
  final bool active;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? colors.mintWash : colors.lineSoft,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            size: 14,
            color: active ? colors.accent : colors.inkMuted,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: colors.ink,
                  fontSize: 11.1,
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                description,
                style: TextStyle(
                  color: colors.inkMuted,
                  fontSize: 9.9,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 4),
          trailing!,
        ] else ...[
          const SizedBox(width: 6),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              stateText,
              style: TextStyle(
                color: active ? colors.accent : colors.inkMuted,
                fontSize: 9.9,
                fontWeight: FontWeight.w700,
                height: 1.1,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _StrategySettingsDialog extends StatefulWidget {
  const _StrategySettingsDialog({required this.initial});

  final ContextStrategyConfig initial;

  @override
  State<_StrategySettingsDialog> createState() =>
      _StrategySettingsDialogState();
}

class _StrategySettingsDialogState extends State<_StrategySettingsDialog> {
  late ContextStrategyConfig _config = widget.initial;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final summary = _config.rollingSummaryEnabled;
    final truncation = _config.toolOutputTruncation;
    return AlertDialog(
      title: const Text('省 token 策略'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '稳定前缀由 R3 契约始终保留，不能关闭。以下两项默认关闭；'
                '只有你开启后才参与下一轮请求。',
                style: TextStyle(
                  color: colors.inkMuted,
                  fontSize: 11.5,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      '滚动摘要',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Switch.adaptive(
                    key: const Key('dialog-summary-toggle'),
                    value: summary,
                    onChanged: (value) => setState(
                      () => _config = _config.copyWith(
                        rollingSummaryEnabled: value,
                      ),
                    ),
                  ),
                ],
              ),
              if (summary) ...[
                Text(
                  '触发阈值 ${formatPercent(_config.summaryThresholdRatio)} · '
                  '保留 ${_config.keepRecentMessages} 条',
                  style: TextStyle(color: colors.inkMuted, fontSize: 10.5),
                ),
                Slider(
                  key: const Key('summary-threshold-slider'),
                  value: _config.summaryThresholdRatio.clamp(0.5, 1.0),
                  min: 0.5,
                  max: 1.0,
                  divisions: 10,
                  label: formatPercent(_config.summaryThresholdRatio),
                  onChanged: (value) => setState(
                    () => _config = _config.copyWith(
                      summaryThresholdRatio: value,
                    ),
                  ),
                ),
                Row(
                  children: [
                    const Expanded(child: Text('保留最近消息数')),
                    IconButton(
                      key: const Key('summary-keep-minus'),
                      icon: const Icon(Icons.remove_rounded, size: 17),
                      onPressed: _config.keepRecentMessages > 2
                          ? () => setState(
                              () => _config = _config.copyWith(
                                keepRecentMessages:
                                    _config.keepRecentMessages - 1,
                              ),
                            )
                          : null,
                    ),
                    Text(
                      '${_config.keepRecentMessages} 条',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    IconButton(
                      key: const Key('summary-keep-plus'),
                      icon: const Icon(Icons.add_rounded, size: 17),
                      onPressed: _config.keepRecentMessages < 20
                          ? () => setState(
                              () => _config = _config.copyWith(
                                keepRecentMessages:
                                    _config.keepRecentMessages + 1,
                              ),
                            )
                          : null,
                    ),
                  ],
                ),
              ],
              const Divider(height: 20),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      '工具输出截断',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Switch.adaptive(
                    key: const Key('dialog-tool-toggle'),
                    value: truncation.enabled,
                    onChanged: (value) => setState(
                      () => _config = _config.copyWith(
                        toolOutputTruncation: truncation.copyWith(
                          enabled: value,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (truncation.enabled) ...[
                Text(
                  '上限 ${formatInteger(truncation.maxCharacters)} 字符 · '
                  '保留头部与尾部并标记省略',
                  style: TextStyle(color: colors.inkMuted, fontSize: 10.5),
                ),
                Slider(
                  key: const Key('tool-max-chars-slider'),
                  value: (truncation.maxCharacters / 1000).clamp(1, 24),
                  min: 1,
                  max: 24,
                  divisions: 23,
                  label: '${(truncation.maxCharacters / 1000).round()}k 字符',
                  onChanged: (value) => setState(
                    () => _config = _config.copyWith(
                      toolOutputTruncation: truncation.copyWith(
                        maxCharacters: (value * 1000).round(),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          key: const Key('strategy-dialog-apply'),
          onPressed: () => Navigator.of(context).pop(_config),
          child: const Text('应用'),
        ),
      ],
    );
  }
}

class _CardHeader extends StatelessWidget {
  const _CardHeader({required this.title, required this.trailing});

  final String title;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: colors.ink,
              fontSize: 12.7,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.1,
              height: 1.25,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            trailing,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: colors.inkMuted,
              fontSize: 9.7,
              fontWeight: FontWeight.w600,
              height: 1.2,
            ),
          ),
        ),
      ],
    );
  }
}

class _InspectorCard extends StatelessWidget {
  const _InspectorCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
      decoration: BoxDecoration(
        color: colors.paper,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: colors.line),
        boxShadow: [
          BoxShadow(
            color: colors.inspectorShadow,
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _ContextFootnote extends StatelessWidget {
  const _ContextFootnote();

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(
            Icons.info_outline_rounded,
            size: 12,
            color: colors.inkMuted,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            '数字来自真实用量；本地估算与后端 usage 明确区分，未知不显示为 0。',
            style: TextStyle(
              color: colors.inkMuted,
              fontSize: 9.8,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}
