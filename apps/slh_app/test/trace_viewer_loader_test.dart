import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:slh_app/src/trace_viewer_loader.dart';
import 'package:slh_domain/slh_domain.dart';

void main() {
  test(
    'app trace viewer loader reads bounded trace into summary and timeline',
    () async {
      final root = Directory.systemTemp.createTempSync(
        'slh-trace-view-loader-',
      );
      addTearDown(() => root.deleteSync(recursive: true));
      final path = '${root.path}${Platform.pathSeparator}sample.slh-trace';
      final records = [
        TraceRecord.modelRequest(
          index: 1,
          profileId: 'profile-for-test',
          promptProfileId: 'prompt-for-test',
        ),
        TraceRecord.modelUsage(
          index: 2,
          inputTokens: 11,
          outputTokens: 4,
          source: TraceTokenSource.providerReported,
        ),
      ];
      File(path).writeAsStringSync(
        '${records.map(encodeTraceRecordJsonLine).join('\n')}\n',
        encoding: utf8,
      );
      final data = await loadLocalTraceMetadataView(path);
      expect(data.summary.recordCount, 2);
      expect(data.summary.modelRequestCount, 1);
      expect(data.summary.modelUsageCount, 1);
      expect(data.summary.providerReportedInputTokens, 11);
      expect(data.summary.providerReportedOutputTokens, 4);
      expect(data.timelineText, contains('model_request'));
      expect(data.timelineText, contains('model_usage'));
      final filtered = await loadLocalTraceMetadataView(
        path,
        onlyKinds: {TraceEventKind.modelUsage},
      );
      expect(filtered.summary.recordCount, 2);
      expect(
        filtered.timelineText,
        contains('timeline_filter: kinds=model_usage'),
      );
      expect(filtered.timelineText, contains('model_usage'));
      expect(
        filtered.timelineText,
        isNot(contains('profile=profile-for-test')),
      );
      expect(
        () => loadLocalTraceMetadataView('${root.path}\\missing.slh-trace'),
        throwsA(isA<FileSystemException>()),
      );
    },
  );
}
