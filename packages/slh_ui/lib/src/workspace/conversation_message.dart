import 'package:material_ui/material_ui.dart';
import 'package:slh_domain/slh_domain.dart';

import '../chat/chat_controller.dart';
import '../theme/slh_theme.dart';
import 'markdown_content.dart';
import 'metrics_format.dart';

String _entryTimeLabel(DateTime? value) {
  if (value == null) return '';
  return '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';
}

/// One DSH-style conversation timeline entry: every row shares a fixed icon
/// gutter on the left, with its content aligned to the same second column.
class ConversationMessageTile extends StatelessWidget {
  const ConversationMessageTile({super.key, required this.entry});

  final ChatEntry entry;

  @override
  Widget build(BuildContext context) {
    return entry.isUser
        ? _UserMessage(entry: entry)
        : _AssistantMessage(entry: entry);
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    super.key,
    required this.icon,
    required this.child,
    this.iconColor,
  });

  final IconData icon;
  final Widget child;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 22,
          child: Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 15, color: iconColor ?? colors.inkMuted),
          ),
        ),
        const SizedBox(width: 7),
        Expanded(child: child),
      ],
    );
  }
}

class _UserMessage extends StatelessWidget {
  const _UserMessage({required this.entry});

  final ChatEntry entry;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);

    return _TimelineRow(
      key: ValueKey('user-${entry.id}'),
      icon: Icons.person_outline_rounded,
      iconColor: colors.accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '你',
                style: TextStyle(
                  color: colors.accent,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4,
                  height: 1.1,
                ),
              ),
              const Spacer(),
              if (entry.createdAt != null)
                Text(
                  _entryTimeLabel(entry.createdAt),
                  key: ValueKey('entry-time-${entry.id}'),
                  style: TextStyle(
                    color: colors.inkMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    height: 1.1,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 5),
          if (entry.images.isNotEmpty) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var index = 0; index < entry.images.length; index += 1)
                  _EntryImage(
                    entryId: entry.id,
                    index: index,
                    image: entry.images[index],
                  ),
              ],
            ),
            if (entry.text.isNotEmpty) const SizedBox(height: 7),
          ],
          if (entry.text.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(13, 9, 13, 10),
              decoration: BoxDecoration(
                color: colors.mintWash,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: colors.mintLine),
              ),
              child: Text(
                entry.text,
                style: TextStyle(
                  color: colors.ink,
                  fontSize: 13.4,
                  height: 1.55,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _EntryImage extends StatelessWidget {
  const _EntryImage({
    required this.entryId,
    required this.index,
    required this.image,
  });

  final String entryId;
  final int index;
  final MessageImage image;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    return Tooltip(
      message: image.name ?? '图片',
      child: Container(
        key: ValueKey('entry-image-$entryId-$index'),
        width: 200,
        height: 136,
        decoration: BoxDecoration(
          color: colors.paper,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: colors.mintLine),
        ),
        clipBehavior: Clip.antiAlias,
        child: Image.memory(
          image.bytes,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (context, error, stackTrace) => Center(
            child: Icon(
              Icons.broken_image_outlined,
              size: 24,
              color: colors.inkMuted,
            ),
          ),
        ),
      ),
    );
  }
}

class _AssistantMessage extends StatelessWidget {
  const _AssistantMessage({required this.entry});

  final ChatEntry entry;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final status = entry.status;
    final rows = <Widget>[];

    if (entry.thinking.isNotEmpty) {
      rows
        ..add(
          _TimelineRow(
            icon: Icons.psychology_alt_outlined,
            iconColor: colors.accent,
            child: _ThinkingDisclosure(
              entryId: entry.id,
              text: entry.thinking,
              streaming: status == ChatEntryStatus.streaming,
            ),
          ),
        )
        ..add(const SizedBox(height: 7));
    }
    for (var index = 0; index < entry.toolCalls.length; index += 1) {
      if (index > 0) {
        rows.add(const SizedBox(height: 5));
      }
      rows.add(
        _TimelineRow(
          icon: Icons.extension_outlined,
          iconColor: colors.accent,
          child: _ToolCallDisclosure(
            entryId: entry.id,
            call: entry.toolCalls[index],
          ),
        ),
      );
    }
    if (entry.toolCalls.isNotEmpty) {
      rows.add(const SizedBox(height: 8));
    }

    final answer = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Super Light',
              style: TextStyle(
                color: colors.ink,
                fontSize: 11.8,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.1,
                height: 1.1,
              ),
            ),
            const SizedBox(width: 7),
            Text(
              'ASSISTANT',
              style: TextStyle(
                color: colors.inkMuted,
                fontSize: 9.2,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
                height: 1.1,
              ),
            ),
            const Spacer(),
            if (entry.createdAt != null) ...[
              Text(
                _entryTimeLabel(entry.createdAt),
                key: ValueKey('entry-time-${entry.id}'),
                style: TextStyle(
                  color: colors.inkMuted,
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  height: 1.1,
                ),
              ),
              const SizedBox(width: 8),
            ],
            _AssistantStatePill(status: status, entry: entry),
          ],
        ),
        const SizedBox(height: 8),
        if (entry.text.isEmpty && status == ChatEntryStatus.streaming)
          _StreamingPlaceholder(textColor: colors.inkMuted)
        else if (entry.text.isNotEmpty)
          SlhMarkdown(text: entry.text),
        if (status == ChatEntryStatus.streaming && entry.text.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            '▍',
            style: TextStyle(
              color: colors.accent,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              height: 1,
            ),
          ),
        ],
        if (status == ChatEntryStatus.failed) ...[
          const SizedBox(height: 8),
          _FailureNotice(entry: entry),
        ],
        if (status == ChatEntryStatus.cancelled) ...[
          const SizedBox(height: 7),
          _Footnote(text: '已取消 · 未加入后续上下文', color: colors.inkMuted),
        ],
        if (status == ChatEntryStatus.complete) ...[
          const SizedBox(height: 7),
          _UsageFooter(entry: entry),
        ],
      ],
    );
    rows.add(
      _TimelineRow(
        icon: Icons.auto_awesome_rounded,
        iconColor: colors.accent,
        child: answer,
      ),
    );
    return Column(
      key: ValueKey('assistant-${entry.id}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: rows,
    );
  }
}

class _StreamingPlaceholder extends StatelessWidget {
  const _StreamingPlaceholder({required this.textColor});

  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          '等待模型响应…',
          style: TextStyle(color: textColor, fontSize: 12.8, height: 1.4),
        ),
        const SizedBox(width: 6),
        Text(
          '▍',
          style: TextStyle(
            color: SlhColors.of(context).accent,
            fontSize: 13,
            fontWeight: FontWeight.w700,
            height: 1,
          ),
        ),
      ],
    );
  }
}

class _AssistantStatePill extends StatelessWidget {
  const _AssistantStatePill({required this.status, required this.entry});

  final ChatEntryStatus status;
  final ChatEntry entry;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final (label, color) = switch (status) {
      ChatEntryStatus.streaming => ('生成中', colors.accent),
      ChatEntryStatus.failed => ('请求失败', colors.warm),
      ChatEntryStatus.cancelled => ('已取消', colors.inkMuted),
      ChatEntryStatus.complete when entry.finishReason == FinishReason.length =>
        ('达到输出上限', colors.warm),
      ChatEntryStatus.complete
          when entry.finishReason == FinishReason.refusal =>
        ('模型拒绝', colors.warm),
      ChatEntryStatus.complete => (null, colors.inkMuted),
    };
    if (label == null) {
      return const SizedBox.shrink();
    }
    return Text(
      label,
      style: TextStyle(
        color: color,
        fontSize: 10.2,
        fontWeight: FontWeight.w700,
        height: 1.1,
      ),
    );
  }
}

class _UsageFooter extends StatelessWidget {
  const _UsageFooter({required this.entry});

  final ChatEntry entry;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final usage = entry.usage;
    final timing = entry.elapsed == null
        ? ''
        : ' · 端到端 ${formatDurationCompact(entry.elapsed)} · '
              '平均 ${formatSpeed(entry.outputTokensPerSecond)} tok/s';
    final note = usage == null
        ? 'usage 未报告$timing'
        : 'provider-reported · in ${formatInteger(usage.promptTokens.value)} · '
              'out ${formatInteger(usage.completionTokens.value)} · cache '
              '${usage.cachedPromptTokens == null ? '未知' : formatInteger(usage.cachedPromptTokens!.value)}$timing';
    return _Footnote(text: note, color: colors.inkMuted);
  }
}

class _Footnote extends StatelessWidget {
  const _Footnote({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: color,
        fontSize: 9.8,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.35,
        height: 1.25,
      ),
    );
  }
}

class _FailureNotice extends StatelessWidget {
  const _FailureNotice({required this.entry});

  final ChatEntry entry;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final code = entry.errorCode;
    final message = entry.errorMessage;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(11, 9, 11, 10),
      decoration: BoxDecoration(
        color: colors.warmWash,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: colors.warmBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              Icons.error_outline_rounded,
              size: 15,
              color: colors.warm,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  code == null ? '请求失败' : '请求失败 · $code',
                  style: TextStyle(
                    color: colors.ink,
                    fontSize: 11.2,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                  ),
                ),
                if (message != null && message.trim().isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    message,
                    style: TextStyle(
                      color: colors.inkMuted,
                      fontSize: 11.4,
                      height: 1.4,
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

String _oneLinePreview(String value, {int maxRunes = 180}) {
  final compact = value.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (compact.isEmpty) {
    return '无内容';
  }
  final runes = compact.runes.toList(growable: false);
  if (runes.length <= maxRunes) {
    return compact;
  }
  return '${String.fromCharCodes(runes.take(maxRunes))}…';
}

/// Provider thinking, collapsed to one preview line until the reader expands it.
class _ThinkingDisclosure extends StatefulWidget {
  const _ThinkingDisclosure({
    required this.entryId,
    required this.text,
    required this.streaming,
  });

  final String entryId;
  final String text;
  final bool streaming;

  @override
  State<_ThinkingDisclosure> createState() => _ThinkingDisclosureState();
}

class _ThinkingDisclosureState extends State<_ThinkingDisclosure> {
  var _expanded = false;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final preview = _oneLinePreview(widget.text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: Key('thinking-toggle-${widget.entryId}'),
            borderRadius: BorderRadius.circular(7),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Text(
                    '思考过程',
                    style: TextStyle(
                      color: colors.accentDeep,
                      fontSize: 10.6,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      _expanded
                          ? (widget.streaming ? '生成中 · 点击收起' : '点击收起')
                          : preview,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.inkMuted,
                        fontSize: 11,
                        height: 1.35,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    _expanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 17,
                    color: colors.inkMuted,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_expanded)
          Container(
            key: Key('thinking-content-${widget.entryId}'),
            width: double.infinity,
            margin: const EdgeInsets.only(top: 3, bottom: 4),
            padding: const EdgeInsets.fromLTRB(11, 8, 11, 9),
            decoration: BoxDecoration(
              color: colors.lineSoft.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: colors.line),
            ),
            child: SlhMarkdown(text: widget.text),
          ),
      ],
    );
  }
}

/// One real tool invocation, collapsed to a single line until expanded.
class _ToolCallDisclosure extends StatefulWidget {
  const _ToolCallDisclosure({required this.entryId, required this.call});

  final String entryId;
  final ChatToolCall call;

  @override
  State<_ToolCallDisclosure> createState() => _ToolCallDisclosureState();
}

class _ToolCallDisclosureState extends State<_ToolCallDisclosure> {
  var _expanded = false;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final call = widget.call;
    final (statusLabel, statusColor) = switch (call.status) {
      ChatToolCallStatus.running => ('运行中', colors.accent),
      ChatToolCallStatus.completed => ('完成', colors.inkMuted),
      ChatToolCallStatus.failed => ('失败', colors.warm),
      ChatToolCallStatus.cancelled => ('已取消', colors.inkMuted),
    };
    final preview = _oneLinePreview(call.label, maxRunes: 100);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Material(
          color: colors.lineSoft.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            key: Key('tool-toggle-${widget.entryId}-${call.id}'),
            borderRadius: BorderRadius.circular(8),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Container(
              padding: const EdgeInsets.fromLTRB(9, 6, 6, 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: colors.line),
              ),
              child: Row(
                children: [
                  Text(
                    '工具调用',
                    style: TextStyle(
                      color: colors.inkMuted,
                      fontSize: 10.2,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    call.name,
                    style: slhCodeStyle(
                      color: colors.ink,
                      fontSize: 10.6,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    statusLabel,
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      _expanded ? '' : preview,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.inkMuted,
                        fontSize: 10.6,
                        height: 1.2,
                      ),
                    ),
                  ),
                  Icon(
                    _expanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 17,
                    color: colors.inkMuted,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_expanded)
          Container(
            key: Key('tool-content-${widget.entryId}-${call.id}'),
            width: double.infinity,
            margin: const EdgeInsets.only(top: 4, bottom: 2),
            padding: const EdgeInsets.fromLTRB(11, 8, 11, 9),
            decoration: BoxDecoration(
              color: colors.lineSoft.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: colors.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ToolDetailSection(
                  label: '工具',
                  text: call.name,
                  monospace: true,
                ),
                if (call.detail != null && call.detail!.trim().isNotEmpty) ...[
                  const SizedBox(height: 7),
                  _ToolDetailSection(label: '输入', text: call.detail!),
                ],
                const SizedBox(height: 7),
                _ToolDetailSection(
                  label: '结果',
                  text: call.output?.trim().isNotEmpty == true
                      ? call.output!
                      : switch (call.status) {
                          ChatToolCallStatus.running => '等待结果…',
                          ChatToolCallStatus.cancelled => '调用已取消，无结果',
                          ChatToolCallStatus.failed => '调用失败，无结果输出',
                          ChatToolCallStatus.completed => '完成，无文本结果',
                        },
                  color: call.status == ChatToolCallStatus.failed
                      ? colors.warm
                      : null,
                ),
                if (call.images.isNotEmpty) ...[
                  const SizedBox(height: 7),
                  _ToolDetailSection(
                    label: '工具截图',
                    text: '工具实际返回 ${call.images.length} 张图像',
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (var index = 0; index < call.images.length; index++)
                        _EntryImage(
                          entryId: 'tool-${widget.entryId}-${call.id}',
                          index: index,
                          image: call.images[index],
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _ToolDetailSection extends StatelessWidget {
  const _ToolDetailSection({
    required this.label,
    required this.text,
    this.monospace = false,
    this.color,
  });

  final String label;
  final String text;
  final bool monospace;
  final Color? color;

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
            letterSpacing: 0.4,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          text,
          style: TextStyle(
            color: color ?? colors.ink,
            fontFamily: monospace ? 'monospace' : null,
            fontSize: 11.2,
            height: 1.45,
          ),
        ),
      ],
    );
  }
}
