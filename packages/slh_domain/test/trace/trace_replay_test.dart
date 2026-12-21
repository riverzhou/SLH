import 'dart:convert';

import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

List<TraceRecord> _sample() => [
  TraceRecord.modelRequest(
    index: 0,
    profileId: 'cloud-profile',
    promptProfileId: 'code_workspace.v11',
    timestamp: DateTime.utc(2026, 12, 21, 12, 34, 56, 789),
  ),
  TraceRecord.modelUsage(
    index: 1,
    inputTokens: 11,
    outputTokens: 4,
    source: TraceTokenSource.providerReported,
  ),
  TraceRecord.modelUsage(
    index: 2,
    inputTokens: 7,
    outputTokens: 3,
    source: TraceTokenSource.localEstimate,
    durationMs: 25,
  ),
  TraceRecord.toolStarted(index: 3, toolName: 'read_file'),
  TraceRecord.toolFinished(
    index: 4,
    toolName: 'read_file',
    success: true,
    durationMs: 3,
  ),
  TraceRecord.toolFinished(
    index: 5,
    toolName: 'bash',
    success: false,
    durationMs: 50,
  ),
  TraceRecord.compressionDecision(
    index: 6,
    beforeTokens: 100,
    afterTokens: 60,
    retainedMessages: 3,
    droppedMessages: 2,
  ),
  TraceRecord.sessionClosed(index: 7, durationMs: 80),
];

void main() {
  test('summarizes recorded metadata without collapsing token sources', () {
    final summary = summarizeTraceMetadata(_sample());

    expect(summary.recordCount, 8);
    expect(summary.modelRequestCount, 1);
    expect(summary.modelUsageCount, 2);
    expect(summary.toolStartedCount, 1);
    expect(summary.toolFinishedSuccessCount, 1);
    expect(summary.toolFinishedFailureCount, 1);
    expect(summary.compressionDecisionCount, 1);
    expect(summary.sessionClosedCount, 1);
    expect(summary.providerReportedInputTokens, 11);
    expect(summary.providerReportedOutputTokens, 4);
    expect(summary.localEstimateInputTokens, 7);
    expect(summary.localEstimateOutputTokens, 3);
    expect(summary.compressionBeforeTokens, 100);
    expect(summary.compressionAfterTokens, 60);
    expect(summary.compressionRetainedMessages, 3);
    expect(summary.compressionDroppedMessages, 2);
  });

  test('renders plain-text metadata timeline and preserves unknown fields', () {
    final rendered = renderTraceMetadataReplay(_sample());

    expect(rendered, contains('records: 8'));
    expect(
      rendered,
      contains(
        'counts: model_request=1 model_usage=2 tool_started=1 '
        'tool_finished_ok=1 tool_finished_failed=1 '
        'compression_decision=1 session_closed=1',
      ),
    );
    expect(
      rendered,
      contains(
        'tokens: provider_reported input=11 output=4; '
        'local_estimate input=7 output=3 (recorded usage sums only)',
      ),
    );
    expect(
      rendered,
      contains(
        'compression: before_tokens=100 after_tokens=60 '
        'retained_messages=3 dropped_messages=2 '
        '(recorded decisions only; not a savings claim)',
      ),
    );
    expect(
      rendered,
      contains(
        '[0] timestamp=2026-12-21T12:34:56.789Z model_request '
        'profile=cloud-profile prompt_profile=code_workspace.v11',
      ),
    );
    expect(
      rendered,
      contains(
        '[1] timestamp=unknown model_usage input_tokens=11 '
        'output_tokens=4 source=provider_reported duration_ms=unknown',
      ),
    );
    expect(
      rendered,
      contains(
        '[2] timestamp=unknown model_usage input_tokens=7 '
        'output_tokens=3 source=local_estimate duration_ms=25',
      ),
    );
    expect(
      rendered,
      contains('[3] timestamp=unknown tool_started tool=read_file'),
    );
    expect(
      rendered,
      contains(
        '[5] timestamp=unknown tool_finished tool=bash '
        'success=false duration_ms=50',
      ),
    );
    expect(
      rendered,
      contains(
        '[6] timestamp=unknown compression_decision before_tokens=100 '
        'after_tokens=60 retained_messages=3 dropped_messages=2 '
        'source=local_estimate',
      ),
    );
    expect(
      rendered,
      contains('[7] timestamp=unknown session_closed duration_ms=80'),
    );
    expect(rendered, isNot(contains('<')));
    expect(rendered, isNot(contains('|')));
  });

  test(
    'empty metadata is explicit and never described as a complete session',
    () {
      final rendered = renderTraceMetadataReplay(const []);
      expect(rendered, contains('records: 0'));
      expect(rendered, contains('partial traces are not complete sessions'));
      expect(
        rendered,
        contains('timeline_empty: true (no metadata records in this file)'),
      );
      expect(rendered, isNot(contains('timeline_truncated')));
      expect(summarizeTraceMetadata(const []).recordCount, 0);
    },
  );

  test('rejects oversized or non-increasing sequences before output', () {
    final tooMany = [
      for (var i = 0; i <= maxTraceRecordCount; i++)
        TraceRecord.sessionClosed(index: i),
    ];
    expect(
      () => summarizeTraceMetadata(tooMany),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('record count bound'),
        ),
      ),
    );
    expect(() => renderTraceMetadataReplay(tooMany), throwsFormatException);
    final repeated = [
      TraceRecord.sessionClosed(index: 2),
      TraceRecord.sessionClosed(index: 2),
    ];
    expect(
      () => renderTraceMetadataReplay(repeated),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('strictly increasing'),
        ),
      ),
    );
  });

  test(
    'bounds large replay output with explicit truncation and full summary',
    () {
      final records = [
        for (var i = 0; i < maxTraceRecordCount; i++)
          TraceRecord.modelRequest(
            index: i,
            profileId: 'p' * 128,
            promptProfileId: 'q' * 128,
          ),
      ];
      final rendered = renderTraceMetadataReplay(records);
      expect(rendered.length, lessThanOrEqualTo(maxTraceMetadataReplayChars));
      expect(rendered, contains('records: 2000'));
      expect(rendered, contains('model_request=2000'));
      expect(rendered, contains('timeline_truncated: true'));
      final marker = RegExp(
        r'timeline_truncated: true shown=(\d+) total=2000 omitted=(\d+)',
      ).firstMatch(rendered);
      expect(marker, isNotNull);
      final shown = int.parse(marker!.group(1)!);
      final omitted = int.parse(marker.group(2)!);
      expect(shown, greaterThan(0));
      expect(shown, lessThan(2000));
      expect(shown + omitted, 2000);
      expect(
        RegExp(r'^\[[0-9]+\] ', multiLine: true).allMatches(rendered).length,
        shown,
      );
      expect(rendered, endsWith('(summary counts cover all loaded records)\n'));
    },
  );

  test('summary-only keeps complete counts but omits timeline records', () {
    final rendered = renderTraceMetadataReplay(_sample(), summaryOnly: true);
    expect(rendered, contains('records: 8'));
    expect(
      rendered,
      contains(
        'counts: model_request=1 model_usage=2 tool_started=1 '
        'tool_finished_ok=1 tool_finished_failed=1 compression_decision=1 '
        'session_closed=1',
      ),
    );
    expect(
      rendered,
      contains(
        'tokens: provider_reported input=11 output=4; '
        'local_estimate input=7 output=3',
      ),
    );
    expect(
      rendered,
      contains(
        'compression: before_tokens=100 after_tokens=60 '
        'retained_messages=3 dropped_messages=2',
      ),
    );
    expect(rendered, contains('timeline_omitted: true'));
    expect(rendered, isNot(contains('timeline:')));
    expect(rendered, isNot(contains('[0] ')));
    expect(rendered.length, lessThan(maxTraceMetadataReplayChars));
  });

  test('kind filter limits only timeline while summary covers all records', () {
    final rendered = renderTraceMetadataReplay(
      _sample(),
      onlyKinds: {TraceEventKind.modelUsage, TraceEventKind.toolFinished},
    );
    expect(rendered, contains('records: 8'));
    expect(
      rendered,
      contains(
        'timeline_filter: kinds=model_usage,tool_finished '
        '(summary counts still cover all 8 loaded records)',
      ),
    );
    final shown = RegExp(
      r'^\[(\d+)\] ',
      multiLine: true,
    ).allMatches(rendered).map((match) => match.group(1)).toList();
    expect(shown, ['1', '2', '4', '5']);
    expect(rendered, isNot(contains('profile=cloud-profile')));

    final none = renderTraceMetadataReplay(
      _sample().take(6),
      onlyKinds: {TraceEventKind.sessionClosed},
    );
    expect(none, contains('records: 6'));
    expect(none, contains('tool_finished_ok=1 tool_finished_failed=1'));
    expect(
      none,
      contains(
        'timeline_empty_filtered: true (0 matching of 6 loaded metadata records)',
      ),
    );
    expect(RegExp(r'^\[[0-9]+\] ', multiLine: true).hasMatch(none), isFalse);
    expect(
      () => renderTraceMetadataReplay(
        _sample(),
        summaryOnly: true,
        onlyKinds: {TraceEventKind.modelUsage},
      ),
      throwsArgumentError,
    );
    expect(
      () => renderTraceMetadataReplay(_sample(), onlyKinds: <TraceEventKind>{}),
      throwsArgumentError,
    );
  });

  test(
    'JSON summary is stable, aggregate-only and keeps token sources apart',
    () {
      final decoded = jsonDecode(
        renderTraceMetadataSummaryJson(_sample()),
      ) as Map<String, Object?>;
      expect(decoded['schema'], 'slh.trace.metadata_summary.v1');
      expect(decoded['scope'], 'loaded_records');
      expect(decoded['record_count'], 8);
      expect(decoded['counts'], {
        'model_request': 1,
        'model_usage': 2,
        'tool_started': 1,
        'tool_finished_ok': 1,
        'tool_finished_failed': 1,
        'compression_decision': 1,
        'session_closed': 1,
      });
      expect(decoded['tokens'], {
        'provider_reported': {'input': 11, 'output': 4},
        'local_estimate': {'input': 7, 'output': 3},
      });
      expect(decoded['compression'], {
        'before_tokens': 100,
        'after_tokens': 60,
        'retained_messages': 3,
        'dropped_messages': 2,
      });
      final rendered = renderTraceMetadataSummaryJson(_sample());
      expect(rendered, isNot(contains('cloud-profile')));
      expect(rendered, isNot(contains('read_file')));
      expect(rendered, isNot(contains('timestamp')));
      expect(rendered, isNot(contains('timeline')));
      expect(rendered.endsWith('\n'), isTrue);
    },
  );
}
