import 'package:material_ui/material_ui.dart';
import 'package:slh_domain/slh_domain.dart';

import '../theme/slh_theme.dart';

/// Read-only presentation of already-validated, metadata-only trace totals.
///
/// This widget performs no IO and does not parse files. The composition root
/// supplies a bounded [summary] from [summarizeTraceMetadata]; an optional
/// [timelineText] must come from the domain replay renderer. All values describe
/// only the loaded records and are not a claim of a complete session.
class TraceMetadataSummaryPanel extends StatelessWidget {
  const TraceMetadataSummaryPanel({
    super.key,
    required this.summary,
    this.timelineText,
  });

  final TraceReplaySummary summary;

  /// Optional already-rendered, untrusted timeline text. Treated as plain text.
  final String? timelineText;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final timeline = timelineText;
    return Semantics(
      container: true,
      label: '只读 trace 元数据摘要',
      child: Container(
        key: const Key('trace-summary-panel'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colors.paper,
          border: Border.all(color: colors.cardBorder),
          borderRadius: BorderRadius.circular(14),
        ),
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
                    'Trace 元数据摘要',
                    style: textTheme.titleMedium?.copyWith(
                      color: colors.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '只读 · 仅元数据 · 不可信输入 · 不代表完整会话',
              key: const Key('trace-summary-readonly-note'),
              style: textTheme.bodySmall?.copyWith(color: colors.inkMuted),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 18,
              runSpacing: 12,
              children: [
                _Metric(
                  label: '加载记录',
                  value: summary.recordCount,
                  valueKey: const Key('trace-summary-record-count'),
                ),
                _Metric(
                  label: '模型请求',
                  value: summary.modelRequestCount,
                  valueKey: const Key('trace-summary-model-requests'),
                ),
                _Metric(
                  label: '模型用量记录',
                  value: summary.modelUsageCount,
                  valueKey: const Key('trace-summary-model-usage'),
                ),
                _Metric(
                  label: '工具开始',
                  value: summary.toolStartedCount,
                  valueKey: const Key('trace-summary-tools-started'),
                ),
                _Metric(
                  label: '工具成功',
                  value: summary.toolFinishedSuccessCount,
                  valueKey: const Key('trace-summary-tools-ok'),
                ),
                _Metric(
                  label: '工具失败',
                  value: summary.toolFinishedFailureCount,
                  valueKey: const Key('trace-summary-tools-failed'),
                ),
                _Metric(
                  label: '压缩决策',
                  value: summary.compressionDecisionCount,
                  valueKey: const Key('trace-summary-compression-decisions'),
                ),
                _Metric(
                  label: '会话关闭',
                  value: summary.sessionClosedCount,
                  valueKey: const Key('trace-summary-sessions-closed'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _TokenBlock(
              label: 'provider_reported tokens',
              detail:
                  'input ${summary.providerReportedInputTokens} · '
                  'output ${summary.providerReportedOutputTokens}',
              valueKey: const Key('trace-summary-provider-tokens'),
            ),
            const SizedBox(height: 8),
            _TokenBlock(
              label: 'local_estimate tokens',
              detail:
                  'input ${summary.localEstimateInputTokens} · '
                  'output ${summary.localEstimateOutputTokens}',
              valueKey: const Key('trace-summary-local-tokens'),
            ),
            const SizedBox(height: 8),
            _TokenBlock(
              label: 'compression 记录值',
              detail:
                  'before ${summary.compressionBeforeTokens} · '
                  'after ${summary.compressionAfterTokens} · '
                  'retained ${summary.compressionRetainedMessages} · '
                  'dropped ${summary.compressionDroppedMessages}',
              valueKey: const Key('trace-summary-compression-values'),
            ),
            const SizedBox(height: 8),
            Text(
              '仅汇总已加载记录中实际记录的值；provider 与本地估算分列，压缩记录值不等于节省声明。',
              style: textTheme.bodySmall?.copyWith(color: colors.inkMuted),
            ),
            if (timeline != null && timeline.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                '只读时间线（已清洗文本；不执行 Markdown/HTML）',
                style: textTheme.labelLarge?.copyWith(
                  color: colors.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxHeight: 220),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colors.canvas,
                  border: Border.all(color: colors.line),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    timeline,
                    key: const Key('trace-summary-timeline'),
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: 12,
                      color: colors.ink,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.valueKey,
  });

  final String label;
  final int value;
  final Key valueKey;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 72),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: textTheme.bodySmall?.copyWith(color: colors.inkMuted),
          ),
          const SizedBox(height: 2),
          Text(
            '$value',
            key: valueKey,
            style: textTheme.titleMedium?.copyWith(
              color: colors.ink,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _TokenBlock extends StatelessWidget {
  const _TokenBlock({
    required this.label,
    required this.detail,
    required this.valueKey,
  });

  final String label;
  final String detail;
  final Key valueKey;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: textTheme.bodySmall?.copyWith(
            color: colors.inkMuted,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          detail,
          key: valueKey,
          style: textTheme.bodyMedium?.copyWith(
            color: colors.ink,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
