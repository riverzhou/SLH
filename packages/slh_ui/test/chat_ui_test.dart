import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slh_contracts/slh_contracts.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:slh_ui/slh_ui.dart';

import 'support/chat_fakes.dart';

Future<ProviderContainer> _pumpChat(
  WidgetTester tester, {
  required ControllableGateway gateway,
  bool subagentsEnabled = true,
  bool thinkingEnabled = false,
  bool visionEnabled = false,
  ChatImagePicker? imagePicker,
  ContextStrategyConfig strategyConfig = const ContextStrategyConfig(),
  void Function(ContextStrategyConfig config)? applyStrategyConfig,
  ContextManager Function(ContextStrategyConfig config)? contextManagerFactory,
  DateTime Function()? now,
  Size size = const Size(1600, 1000),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final container = ProviderContainer(
    overrides: [
      chatConnectionProvider.overrideWithValue(
        testConnection(
          gateway,
          subagentsEnabled: subagentsEnabled,
          thinkingEnabled: thinkingEnabled,
          visionEnabled: visionEnabled,
          strategyConfig: strategyConfig,
          applyStrategyConfig: applyStrategyConfig,
          contextManagerFactory: contextManagerFactory,
        ),
      ),
      if (now != null) clockProvider.overrideWithValue(now),
      if (imagePicker != null)
        chatImagePickerProvider.overrideWithValue(imagePicker),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const SlhApp()),
  );
  await tester.pumpAndSettle();
  return container;
}

void main() {
  testWidgets('attaches, previews, sends and reuses images in chat history', (
    tester,
  ) async {
    final image = MessageImage.fromBytes(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAEklEQVR4nGO8o6bGwMDAxAAGAA7AASzRwFDwAAAAAElFTkSuQmCC',
      ),
      name: 'screen.png',
    );
    final gateway = ControllableGateway();
    addTearDown(gateway.closeAll);
    final container = await _pumpChat(
      tester,
      gateway: gateway,
      visionEnabled: true,
      imagePicker: () async => [image],
    );
    expect(find.byKey(const Key('composer-attach-image')), findsOneWidget);

    await tester.tap(find.byKey(const Key('composer-attach-image')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('composer-image-0')), findsOneWidget);
    expect(find.byKey(const Key('composer-attach-image')), findsOneWidget);

    await tester.tap(find.byKey(const Key('composer-send')));
    await tester.pump();
    expect(gateway.prompts, hasLength(1));
    expect(gateway.prompts.single.messages.single.content, '');
    expect(gateway.prompts.single.messages.single.images, [image]);
    expect(find.byKey(const ValueKey('entry-image-u-1-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('composer-image-0')), findsNothing);
    expect(container.read(chatControllerProvider).entries.first.images, [
      image,
    ]);

    gateway.latest.add(ModelTextDelta('I see the screenshot.'));
    gateway.latest.add(
      ModelCompleted(finishReason: FinishReason.stop, usage: reportedUsage()),
    );
    await gateway.latest.close();
    await tester.pumpAndSettle();
    expect(find.textContaining('I see the screenshot.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('composer-input')),
      'What should I do next?',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('composer-send')));
    await tester.pump();
    expect(gateway.prompts, hasLength(2));
    expect(gateway.prompts.last.messages.first.images, [image]);
    expect(
      gateway.prompts.last.messages.last.content,
      'What should I do next?',
    );
    gateway.latest.add(ModelCompleted(finishReason: FinishReason.stop));
    await gateway.latest.close();
    await tester.pumpAndSettle();
  });

  testWidgets('removes pending images and hides attach for non-vision models', (
    tester,
  ) async {
    final image = MessageImage.fromBytes(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAEklEQVR4nGO8o6bGwMDAxAAGAA7AASzRwFDwAAAAAElFTkSuQmCC',
      ),
      name: 'screen.png',
    );
    final gateway = ControllableGateway();
    addTearDown(gateway.closeAll);
    await _pumpChat(
      tester,
      gateway: gateway,
      visionEnabled: true,
      imagePicker: () async => [image],
    );
    await tester.tap(find.byKey(const Key('composer-attach-image')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('composer-image-0')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('composer-remove-image-0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('composer-image-0')), findsNothing);
    expect(gateway.prompts, isEmpty);

    final plainGateway = ControllableGateway();
    addTearDown(plainGateway.closeAll);
    await _pumpChat(tester, gateway: plainGateway);
    expect(find.byKey(const Key('composer-attach-image')), findsNothing);
  });

  testWidgets('shows local timestamps on user and assistant entries', (
    tester,
  ) async {
    final gateway = ControllableGateway();
    addTearDown(gateway.closeAll);
    final container = await _pumpChat(
      tester,
      gateway: gateway,
      now: () => DateTime(2026, 12, 20, 6, 35),
    );
    await tester.enterText(find.byKey(const Key('composer-input')), '你好');
    await tester.pump();
    await tester.tap(find.byKey(const Key('composer-send')));
    await tester.pump();
    gateway.latest.add(ModelTextDelta('你好。'));
    gateway.latest.add(
      ModelCompleted(
        finishReason: FinishReason.stop,
        usage: reportedUsage(prompt: 8, completion: 2),
      ),
    );
    await gateway.latest.close();
    await tester.pumpAndSettle();
    expect(find.text('06:35'), findsNWidgets(2));
    expect(find.byKey(const ValueKey('entry-time-u-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('entry-time-a-2')), findsOneWidget);
    expect(
      container.read(chatControllerProvider).entries.last.createdAt,
      isNotNull,
    );
  });

  testWidgets('streams a real turn and shows real usage and subagent state', (
    tester,
  ) async {
    final gateway = ControllableGateway();
    addTearDown(gateway.closeAll);
    final container = await _pumpChat(tester, gateway: gateway);

    expect(find.text('上下文，刚刚好。'), findsOneWidget);
    expect(find.textContaining('云端子代理已开启'), findsOneWidget);
    expect(find.textContaining('本地 Strata 为单会话模式'), findsNothing);
    expect(find.byKey(const Key('composer-divider')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('composer-input')),
      '请帮我核对预算规则',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('composer-send')));
    await tester.pump();

    expect(gateway.prompts, hasLength(1));
    expect(gateway.prompts.single.messages.single.content, '请帮我核对预算规则');
    expect(container.read(chatControllerProvider).isStreaming, isTrue);
    expect(find.byKey(const Key('composer-stop')), findsOneWidget);
    expect(find.textContaining('等待模型响应'), findsOneWidget);

    gateway.latest.add(ModelTextDelta('第一段。\n\n第二段。'));
    await tester.pump();
    expect(find.textContaining('第一段。'), findsOneWidget);
    expect(find.textContaining('第二段。'), findsOneWidget);

    gateway.latest.add(
      const ModelSubagentStarted(taskId: 's-1', label: '核对预算规则'),
    );
    gateway.latest.add(
      const ModelSubagentProgress(taskId: 's-1', message: '正在检查上下文上限'),
    );
    gateway.latest.add(
      const ModelSubagentFinished(
        taskId: 's-1',
        failed: false,
        resultSummary: '发现三个事实',
      ),
    );
    await tester.pump();

    expect(find.text('核对预算规则'), findsOneWidget);
    expect(find.textContaining('已完成 · 发现三个事实'), findsOneWidget);
    expect(find.textContaining('本地 Strata 为单会话模式'), findsNothing);

    gateway.latest.add(
      ModelCompleted(
        finishReason: FinishReason.stop,
        usage: reportedUsage(prompt: 512, completion: 64, cached: 100),
      ),
    );
    await gateway.latest.close();
    await tester.pumpAndSettle();

    final state = container.read(chatControllerProvider);
    expect(state.entries, hasLength(2));
    expect(state.entries.last.status, ChatEntryStatus.complete);
    expect(state.entries.last.text, '第一段。\n\n第二段。');
    expect(state.subagents.single.status, ChatSubagentStatus.completed);
    expect(find.byKey(const Key('composer-stop')), findsNothing);
    expect(find.byKey(const Key('composer-send')), findsOneWidget);
    expect(find.text('12.5%'), findsOneWidget);
    expect(find.textContaining('provider-reported · in 512'), findsWidgets);
    expect(find.textContaining('1/1 条已回报'), findsOneWidget);
    expect(find.textContaining('云端子代理已开启'), findsOneWidget);

    const orderedTitles = [
      '上下文预算',
      '推理速度',
      '子代理',
      '会话用量',
      '上下文构成',
      '省 token 策略',
      '后台任务',
    ];
    final titleY = [
      for (final title in orderedTitles) tester.getTopLeft(find.text(title)).dy,
    ];
    for (var index = 0; index < titleY.length - 1; index += 1) {
      expect(
        titleY[index],
        lessThan(titleY[index + 1]),
        reason:
            'right-card order: ${orderedTitles[index]} before ${orderedTitles[index + 1]}',
      );
    }

    final contextPane = find.byKey(const Key('context-pane'));
    final contextScrollable = find.descendant(
      of: contextPane,
      matching: find.byType(Scrollable),
    );
    expect(contextScrollable, findsOneWidget);
    expect(
      find.descendant(of: contextPane, matching: find.byType(Scrollbar)),
      findsOneWidget,
    );
    final contextPosition = tester
        .state<ScrollableState>(contextScrollable)
        .position;
    expect(contextPosition.maxScrollExtent, greaterThan(0));
    contextPosition.jumpTo(contextPosition.maxScrollExtent);
    await tester.pump();
    expect(find.text('上下文'), findsOneWidget);
    expect(find.text('预算、真实用量与会话运行状态'), findsOneWidget);
  });

  testWidgets(
    'stop button cancels, failure is visible, and new session resets',
    (tester) async {
      final gateway = ControllableGateway();
      addTearDown(gateway.closeAll);
      final container = await _pumpChat(
        tester,
        gateway: gateway,
        subagentsEnabled: false,
      );

      expect(find.textContaining('本地 Strata 为单会话模式'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('composer-input')),
        'stop me',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('composer-send')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('composer-stop')));
      await tester.pumpAndSettle();

      expect(
        container.read(chatControllerProvider).entries.last.status,
        ChatEntryStatus.cancelled,
      );
      expect(find.textContaining('已取消 · 未加入后续上下文'), findsOneWidget);
      expect(find.byKey(const Key('composer-stop')), findsNothing);

      await tester.enterText(
        find.byKey(const Key('composer-input')),
        'fail me',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('composer-send')));
      await tester.pump();
      gateway.latest.add(
        ModelFailed(code: 'provider', message: 'upstream exploded'),
      );
      await gateway.latest.close();
      await tester.pumpAndSettle();

      expect(
        container.read(chatControllerProvider).entries.last.status,
        ChatEntryStatus.failed,
      );
      expect(find.textContaining('请求失败'), findsWidgets);
      expect(find.textContaining('upstream exploded'), findsOneWidget);
      expect(find.textContaining('尚无真实用量'), findsOneWidget);

      await tester.tap(find.byKey(const Key('new-session-button')));
      await tester.pumpAndSettle();

      final state = container.read(chatControllerProvider);
      expect(state.entries, isEmpty);
      expect(state.subagents, isEmpty);
      expect(state.isStreaming, isFalse);
      expect(find.text('上下文，刚刚好。'), findsOneWidget);
    },
  );

  testWidgets(
    'shows live estimated speed and cumulative provider-based average',
    (tester) async {
      var now = DateTime(2026, 1, 1, 12);
      final gateway = ControllableGateway();
      addTearDown(gateway.closeAll);
      await _pumpChat(tester, gateway: gateway, now: () => now);

      await tester.enterText(find.byKey(const Key('composer-input')), 'speed');
      await tester.pump();
      await tester.tap(find.byKey(const Key('composer-send')));
      await tester.pump();

      now = now.add(const Duration(seconds: 2));
      gateway.latest.add(ModelTextDelta('abcd'));
      await tester.pump();

      expect(find.text('推理速度'), findsOneWidget);
      expect(find.text('2.0'), findsOneWidget);
      expect(find.textContaining('生成中 · 2.0 tok/s（估算）'), findsOneWidget);
      expect(find.text('实时估算'), findsOneWidget);
      expect(find.text('累计平均'), findsOneWidget);

      now = now.add(const Duration(seconds: 2));
      gateway.latest.add(ModelTextDelta('efgh'));
      await tester.pump();
      expect(find.text('2.0'), findsOneWidget);

      now = now.add(const Duration(seconds: 2));
      gateway.latest.add(
        ModelCompleted(
          finishReason: FinishReason.stop,
          usage: reportedUsage(prompt: 100, completion: 12),
        ),
      );
      await gateway.latest.close();
      await tester.pumpAndSettle();

      expect(find.text('2.0'), findsOneWidget);
      expect(find.text('累计平均'), findsOneWidget);
      expect(find.textContaining('provider tokens ÷ 1 轮耗时'), findsOneWidget);
      expect(find.textContaining('首 token 2.0s'), findsOneWidget);
      expect(find.textContaining('端到端 6.0s'), findsWidgets);
      expect(find.textContaining('平均 2.0 tok/s'), findsOneWidget);
      expect(find.textContaining('tok/s'), findsWidgets);
    },
  );

  testWidgets(
    'collapses thinking and tool calls to one line and expands them on tap',
    (tester) async {
      final gateway = ControllableGateway();
      addTearDown(gateway.closeAll);
      final container = await _pumpChat(
        tester,
        gateway: gateway,
        thinkingEnabled: true,
      );
      expect(find.textContaining('思考已请求'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('composer-input')),
        'inspect',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('composer-send')));
      await tester.pump();
      final entryId = container.read(chatControllerProvider).entries.last.id;

      gateway.latest.add(
        ModelThinkingDelta('Plan the check. Then answer briefly.'),
      );
      await tester.pump();
      expect(find.byKey(Key('thinking-toggle-$entryId')), findsOneWidget);
      expect(find.byKey(Key('thinking-content-$entryId')), findsNothing);
      expect(find.text('思考过程'), findsOneWidget);
      expect(find.textContaining('Plan the check.'), findsOneWidget);

      await tester.tap(find.byKey(Key('thinking-toggle-$entryId')));
      await tester.pump();
      expect(find.byKey(Key('thinking-content-$entryId')), findsOneWidget);
      expect(find.textContaining('Then answer briefly.'), findsOneWidget);
      await tester.tap(find.byKey(Key('thinking-toggle-$entryId')));
      await tester.pump();
      expect(find.byKey(Key('thinking-content-$entryId')), findsNothing);

      gateway.latest.add(
        const ModelToolCallStarted(
          toolCallId: 'call-ui-1',
          name: 'delegate_task',
          label: 'Inspect the budget rule',
          detail: 'Inspect the budget rule and return three facts.',
        ),
      );
      await tester.pump();
      final toolToggle = find.byKey(Key('tool-toggle-$entryId-call-ui-1'));
      final toolContent = find.byKey(Key('tool-content-$entryId-call-ui-1'));
      expect(toolToggle, findsOneWidget);
      expect(toolContent, findsNothing);
      expect(find.text('delegate_task'), findsOneWidget);
      expect(find.textContaining('Inspect the budget rule'), findsOneWidget);
      expect(find.text('工具调用'), findsOneWidget);

      // DSH-style timeline: user, thinking, tool and answer rows share one
      // fixed icon gutter, so every leading icon starts at the same x.
      final thread = find.byKey(const Key('conversation-thread'));
      final iconXs = [
        for (final icon in [
          Icons.person_outline_rounded,
          Icons.psychology_alt_outlined,
          Icons.extension_outlined,
          Icons.auto_awesome_rounded,
        ])
          tester
              .getTopLeft(
                find.descendant(of: thread, matching: find.byIcon(icon)).first,
              )
              .dx,
      ];
      expect(iconXs.toSet(), hasLength(1));

      await tester.tap(toolToggle);
      await tester.pump();
      expect(toolContent, findsOneWidget);
      expect(find.text('输入'), findsOneWidget);
      expect(
        find.text('Inspect the budget rule and return three facts.'),
        findsOneWidget,
      );
      expect(find.text('等待结果…'), findsOneWidget);

      gateway.latest.add(
        const ModelToolCallFinished(
          toolCallId: 'call-ui-1',
          failed: false,
          output: 'Three facts.',
        ),
      );
      await tester.pump();
      expect(toolContent, findsOneWidget);
      expect(find.text('Three facts.'), findsOneWidget);

      gateway.latest.add(ModelTextDelta('Visible final answer.'));
      gateway.latest.add(
        ModelCompleted(
          finishReason: FinishReason.stop,
          usage: reportedUsage(prompt: 100, completion: 20),
        ),
      );
      await gateway.latest.close();
      await tester.pumpAndSettle();
      expect(find.text('Visible final answer.'), findsOneWidget);
    },
  );

  testWidgets(
    'renders validated tool-returned images in the expanded tool result',
    (tester) async {
      final image = MessageImage.fromBytes(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAEklEQVR4nGO8o6bGwMDAxAAGAA7AASzRwFDwAAAAAElFTkSuQmCC',
        ),
        name: 'interact_test.png',
      );
      final gateway = ControllableGateway();
      addTearDown(gateway.closeAll);
      final container = await _pumpChat(tester, gateway: gateway);
      await tester.enterText(
        find.byKey(const Key('composer-input')),
        'take a screenshot',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('composer-send')));
      await tester.pump();
      final entryId = container.read(chatControllerProvider).entries.last.id;
      gateway.latest.add(
        const ModelToolCallStarted(
          toolCallId: 'call-shot',
          name: 'browser_interact',
          label: '受控浏览器输入',
          detail: '{"screenshot":true}',
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(Key('tool-toggle-$entryId-call-shot')));
      await tester.pump();
      gateway.latest.add(
        ModelToolCallFinished(
          toolCallId: 'call-shot',
          failed: false,
          output: 'screenshot: /tmp/interact_test.png',
          images: [image],
        ),
      );
      await tester.pump();
      final preview = find.byKey(
        ValueKey('entry-image-tool-$entryId-call-shot-0'),
      );
      expect(preview, findsOneWidget);
      expect(find.text('工具截图'), findsOneWidget);
      expect(find.text('工具实际返回 1 张图像'), findsOneWidget);
      expect(find.byTooltip('interact_test.png'), findsOneWidget);
      await tester.tap(find.byKey(Key('tool-toggle-$entryId-call-shot')));
      await tester.pump();
      expect(preview, findsNothing);
      await gateway.latest.close();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'renders fenced code with multiple syntax colors alongside Markdown',
    (tester) async {
      final gateway = ControllableGateway();
      addTearDown(gateway.closeAll);
      await _pumpChat(tester, gateway: gateway);
      await tester.enterText(find.byKey(const Key('composer-input')), 'code');
      await tester.pump();
      await tester.tap(find.byKey(const Key('composer-send')));
      await tester.pump();

      gateway.latest.add(
        ModelTextDelta(
          '# 标题\n\n```dart\nvoid main() {\n  final answer = 42; // note\n  print("hi");\n}\n```\n\n继续。',
        ),
      );
      gateway.latest.add(
        ModelCompleted(
          finishReason: FinishReason.stop,
          usage: reportedUsage(prompt: 80, completion: 20),
        ),
      );
      await gateway.latest.close();
      await tester.pumpAndSettle();

      expect(find.text('标题'), findsOneWidget);
      expect(find.textContaining('继续。'), findsOneWidget);
      final richTexts = tester
          .widgetList<RichText>(find.byType(RichText))
          .where((rich) => rich.text.toPlainText().contains('void main'))
          .toList();
      expect(richTexts, isNotEmpty);
      final colors = <Color>{};
      for (final rich in richTexts) {
        rich.text.visitChildren((span) {
          if (span is TextSpan &&
              span.text != null &&
              span.style?.color != null) {
            colors.add(span.style!.color!);
          }
          return true;
        });
      }
      expect(colors.length, greaterThanOrEqualTo(4));
      expect(find.text('dart'), findsOneWidget);
    },
  );

  testWidgets(
    'strategy switches, dialog thresholds and composition estimates are wired',
    (tester) async {
      final gateway = ControllableGateway();
      addTearDown(gateway.closeAll);
      final applied = <ContextStrategyConfig>[];
      final container = await _pumpChat(
        tester,
        gateway: gateway,
        applyStrategyConfig: applied.add,
      );
      expect(
        container.read(chatControllerProvider).strategyConfig,
        const ContextStrategyConfig(),
      );

      final summaryToggle = find.byKey(const Key('summary-toggle'));
      await tester.ensureVisible(summaryToggle);
      await tester.pumpAndSettle();
      await tester.tap(summaryToggle);
      await tester.pump();
      expect(
        container
            .read(chatControllerProvider)
            .strategyConfig
            .rollingSummaryEnabled,
        isTrue,
      );
      expect(applied.last.rollingSummaryEnabled, isTrue);
      expect(find.textContaining('阈值 100.0%'), findsWidgets);
      final inlineSlider = tester.widget<Slider>(
        find.byKey(const Key('summary-threshold-inline-slider')),
      );
      inlineSlider.onChanged!(0.72);
      await tester.pump();
      expect(
        container
            .read(chatControllerProvider)
            .strategyConfig
            .summaryThresholdRatio,
        closeTo(0.72, 0.0001),
      );
      expect(applied.last.summaryThresholdRatio, closeTo(0.72, 0.0001));
      expect(find.textContaining('约 '), findsWidgets);

      final toolToggle = find.byKey(const Key('tool-trunc-toggle'));
      await tester.ensureVisible(toolToggle);
      await tester.pumpAndSettle();
      await tester.tap(toolToggle);
      await tester.pump();
      expect(
        container
            .read(chatControllerProvider)
            .strategyConfig
            .toolOutputTruncation
            .enabled,
        isTrue,
      );

      final settingsButton = find.byKey(const Key('strategy-settings-button'));
      await tester.ensureVisible(settingsButton);
      await tester.pumpAndSettle();
      await tester.tap(settingsButton);
      await tester.pumpAndSettle();
      final slider = tester.widget<Slider>(
        find.byKey(const Key('summary-threshold-slider')),
      );
      slider.onChanged!(0.7);
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('summary-keep-plus')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('summary-keep-plus')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('strategy-dialog-apply')));
      await tester.pumpAndSettle();
      final tuned = container.read(chatControllerProvider).strategyConfig;
      expect(tuned.summaryThresholdRatio, closeTo(0.7, 0.0001));
      expect(tuned.keepRecentMessages, 7);
      expect(tuned.toolOutputTruncation.enabled, isTrue);
      expect(applied.last, tuned);

      await tester.enterText(find.byKey(const Key('composer-input')), '看看本轮构成');
      await tester.pump();
      await tester.tap(find.byKey(const Key('composer-send')));
      await tester.pump();
      gateway.latest.add(ModelTextDelta('short answer'));
      gateway.latest.add(
        ModelCompleted(
          finishReason: FinishReason.stop,
          usage: reportedUsage(prompt: 100, completion: 12),
        ),
      );
      await gateway.latest.close();
      await tester.pumpAndSettle();
      expect(find.textContaining('合计 '), findsOneWidget);
      expect(find.textContaining('本地估算'), findsWidgets);
      expect(find.textContaining('0 tok · 未生成'), findsOneWidget);
    },
  );

  testWidgets(
    'shows one-use input approval panel and sends approve/deny decisions',
    (tester) async {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final broker = SlhInputApprovalBroker();
      final gateway = ApprovalGateway(broker);
      final container = ProviderContainer(
        overrides: [
          chatConnectionProvider.overrideWithValue(
            testConnection(gateway, inputApprovalBroker: broker),
          ),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(container: container, child: const SlhApp()),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('composer-input')),
        'click it',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('composer-send')));
      for (var attempt = 0; attempt < 50; attempt++) {
        await tester.pump(const Duration(milliseconds: 5));
        if (find
            .byKey(const Key('input-approval-panel'))
            .evaluate()
            .isNotEmpty) {
          break;
        }
      }
      expect(find.byKey(const Key('input-approval-panel')), findsOneWidget);
      expect(find.textContaining('browser_interact'), findsOneWidget);
      expect(find.textContaining('http://127.0.0.1/test'), findsOneWidget);
      expect(find.textContaining('click selector="#go"'), findsOneWidget);
      expect(find.byKey(const Key('input-approval-approve')), findsOneWidget);
      expect(find.byKey(const Key('input-approval-deny')), findsOneWidget);
      expect(gateway.decisions, isEmpty);

      await tester.tap(find.byKey(const Key('input-approval-approve')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('input-approval-panel')), findsNothing);
      expect(gateway.decisions.single.approved, isTrue);
      expect(find.textContaining('approved done'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('composer-input')), 'again');
      await tester.pump();
      await tester.tap(find.byKey(const Key('composer-send')));
      for (var attempt = 0; attempt < 50; attempt++) {
        await tester.pump(const Duration(milliseconds: 5));
        if (find
            .byKey(const Key('input-approval-panel'))
            .evaluate()
            .isNotEmpty) {
          break;
        }
      }
      expect(find.byKey(const Key('input-approval-panel')), findsOneWidget);
      await tester.tap(find.byKey(const Key('input-approval-deny')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('input-approval-panel')), findsNothing);
      expect(gateway.decisions, hasLength(2));
      expect(gateway.decisions.last.approved, isFalse);
      expect(gateway.decisions.last.reason, 'denied by user');
      expect(find.textContaining('denied done'), findsOneWidget);
    },
  );
}
