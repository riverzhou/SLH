import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:slh_ui/slh_ui.dart';

const _summary = TraceReplaySummary(
  recordCount: 2,
  modelRequestCount: 1,
  modelUsageCount: 1,
  toolStartedCount: 0,
  toolFinishedSuccessCount: 0,
  toolFinishedFailureCount: 0,
  compressionDecisionCount: 0,
  sessionClosedCount: 0,
  providerReportedInputTokens: 11,
  providerReportedOutputTokens: 4,
  localEstimateInputTokens: 0,
  localEstimateOutputTokens: 0,
  compressionBeforeTokens: 0,
  compressionAfterTokens: 0,
  compressionRetainedMessages: 0,
  compressionDroppedMessages: 0,
);

Widget _host({TraceMetadataLoader? loader}) {
  return ProviderScope(
    overrides: [
      if (loader != null) traceMetadataLoaderProvider.overrideWithValue(loader),
    ],
    child: MaterialApp(
      theme: SlhTheme.light(),
      home: const Scaffold(body: Center(child: SlhTraceViewerButton())),
    ),
  );
}

void main() {
  testWidgets('trace viewer entry is hidden without a composition loader', (
    tester,
  ) async {
    await tester.pumpWidget(_host());
    expect(find.byKey(const Key('trace-viewer-button')), findsNothing);
  });

  testWidgets(
    'trace viewer loads an explicit path and shows readonly metadata',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final requested = <String>[];
      final requestedKinds = <Set<TraceEventKind>?>[];
      await tester.pumpWidget(
        _host(
          loader: (path, {onlyKinds}) async {
            requested.add(path);
            requestedKinds.add(onlyKinds);
            return const TraceMetadataViewData(
              summary: _summary,
              timelineText: 'timeline:\n<readonly>',
            );
          },
        ),
      );
      await tester.tap(find.byKey(const Key('trace-viewer-button')));
      await tester.pumpAndSettle();
      expect(find.text('只读 Trace 查看器'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('trace-viewer-path-field')),
        'C:\\traces\\demo.slh-trace',
      );
      await tester.tap(find.byKey(const Key('trace-filter-model_usage')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('trace-viewer-load-button')));
      await tester.pumpAndSettle();
      expect(requested, ['C:\\traces\\demo.slh-trace']);
      expect(requestedKinds, [
        {TraceEventKind.modelUsage},
      ]);
      expect(find.byKey(const Key('trace-summary-panel')), findsOneWidget);
      expect(find.text('timeline:\n<readonly>'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'trace viewer refuses blank path and suppresses loader error text',
    (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        _host(
          loader: (path, {onlyKinds}) async {
            calls++;
            throw const FormatException('RAW_TRACE_SENTINEL_NOT_ECHOED');
          },
        ),
      );
      await tester.tap(find.byKey(const Key('trace-viewer-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('trace-viewer-load-button')));
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(find.text('请输入本地 trace 文件路径。'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('trace-viewer-path-field')),
        'missing.slh-trace',
      );
      await tester.tap(find.byKey(const Key('trace-viewer-load-button')));
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(find.byKey(const Key('trace-summary-panel')), findsNothing);
      expect(find.byKey(const Key('trace-viewer-error')), findsOneWidget);
      expect(
        find.textContaining('RAW_TRACE_SENTINEL_NOT_ECHOED'),
        findsNothing,
      );
    },
  );
}
