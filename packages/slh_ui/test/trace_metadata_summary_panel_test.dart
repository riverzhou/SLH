import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:slh_ui/slh_ui.dart';

const _summary = TraceReplaySummary(
  recordCount: 11,
  modelRequestCount: 3,
  modelUsageCount: 2,
  toolStartedCount: 4,
  toolFinishedSuccessCount: 2,
  toolFinishedFailureCount: 1,
  compressionDecisionCount: 1,
  sessionClosedCount: 1,
  providerReportedInputTokens: 120,
  providerReportedOutputTokens: 45,
  localEstimateInputTokens: 1000,
  localEstimateOutputTokens: 300,
  compressionBeforeTokens: 5000,
  compressionAfterTokens: 2100,
  compressionRetainedMessages: 3,
  compressionDroppedMessages: 4,
);

Widget _panel({
  required ThemeData theme,
  String? timeline,
  TraceReplaySummary summary = _summary,
}) {
  return MaterialApp(
    theme: theme,
    home: Scaffold(
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: TraceMetadataSummaryPanel(
            summary: summary,
            timelineText: timeline,
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('trace summary panel renders only recorded metadata totals', (
    tester,
  ) async {
    await tester.pumpWidget(
      _panel(
        theme: SlhTheme.light(),
        timeline: 'timeline:\n[1] untrusted <b>not markdown</b>',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('trace-summary-panel')), findsOneWidget);
    expect(find.text('只读 · 仅元数据 · 不可信输入 · 不代表完整会话'), findsOneWidget);
    String valueOf(String key) =>
        tester.widget<Text>(find.byKey(Key(key))).data!;
    expect(valueOf('trace-summary-record-count'), '11');
    expect(valueOf('trace-summary-model-requests'), '3');
    expect(valueOf('trace-summary-model-usage'), '2');
    expect(valueOf('trace-summary-tools-started'), '4');
    expect(valueOf('trace-summary-tools-ok'), '2');
    expect(valueOf('trace-summary-tools-failed'), '1');
    expect(valueOf('trace-summary-compression-decisions'), '1');
    expect(valueOf('trace-summary-sessions-closed'), '1');
    expect(valueOf('trace-summary-provider-tokens'), 'input 120 · output 45');
    expect(valueOf('trace-summary-local-tokens'), 'input 1000 · output 300');
    expect(
      valueOf('trace-summary-compression-values'),
      'before 5000 · after 2100 · retained 3 · dropped 4',
    );
    expect(
      find.text('timeline:\n[1] untrusted <b>not markdown</b>'),
      findsOneWidget,
    );
  });

  testWidgets(
    'trace summary panel omits absent timeline and renders dark theme',
    (tester) async {
      await tester.pumpWidget(_panel(theme: SlhTheme.dark()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('trace-summary-panel')), findsOneWidget);
      expect(find.byKey(const Key('trace-summary-timeline')), findsNothing);
      expect(
        find.byKey(const Key('trace-summary-readonly-note')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
