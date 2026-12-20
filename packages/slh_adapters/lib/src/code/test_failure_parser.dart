/// Best-effort structured summaries from built-in test runner output.
///
/// This is deliberately parser-only: callers still retain the raw logs and
/// generic failure hints. A null summary means no trustworthy structure was
/// recognized, not that the check passed.
final class TestFailureSummary {
  const TestFailureSummary({
    required this.framework,
    required this.failedTests,
    required this.failedCount,
    required this.passedCount,
    required this.skippedCount,
  });

  final String framework;
  final List<String> failedTests;
  final int? failedCount;
  final int? passedCount;
  final int? skippedCount;

  Map<String, Object?> toJson() => {
    'framework': framework,
    'failed_tests': failedTests,
    'failed': failedCount,
    'passed': passedCount,
    'skipped': skippedCount,
  };
}

final _ansiEscape = RegExp(r'\x1B\[[0-?]*[ -/]*[@-~]');

String _stripAnsi(String text) => text.replaceAll(_ansiEscape, '');

String _cleanTestName(String raw) {
  final cleaned = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
  return cleaned.length <= 240 ? cleaned : '${cleaned.substring(0, 240)}…';
}

List<String> _uniqueClipped(Iterable<String> names) {
  final out = <String>[];
  final seen = <String>{};
  for (final raw in names) {
    final cleaned = _cleanTestName(raw);
    if (cleaned.isEmpty || !seen.add(cleaned)) continue;
    out.add(cleaned);
    if (out.length >= 20) break;
  }
  return out;
}

/// Parses failures/summary lines only for the built-in test check ids.
///
/// Unknown scripts (for example arbitrary Node test commands) return null and
/// continue to rely on the existing generic failure hints.
TestFailureSummary? parseTestFailureSummary({
  required String checkId,
  required String checkKind,
  required String output,
}) {
  if (checkKind != 'test') return null;
  final text = _stripAnsi(output);
  return switch (checkId) {
    'dart-test' => _parseDartTest(text),
    'python-pytest' => _parsePytest(text),
    'go-test' => _parseGoTest(text),
    'rust-test' => _parseCargoTest(text),
    _ => null,
  };
}

TestFailureSummary? _parseDartTest(String text) {
  final failed = <String>[];
  int? passed;
  int? failedCount;
  int? skipped;
  final progress = RegExp(
    r'^\d+:\d+ \+(\d+)(?: ~(\d+))?(?: -(\d+))?: (.*)$',
    multiLine: true,
  );
  for (final match in progress.allMatches(text)) {
    passed = int.tryParse(match.group(1)!);
    if (match.group(2) != null) skipped = int.tryParse(match.group(2)!);
    if (match.group(3) != null) {
      failedCount = int.tryParse(match.group(3)!);
    }
    final line = (match.group(4) ?? '').trim();
    if (line.endsWith('[E]')) {
      failed.add(line.substring(0, line.length - 3));
    }
  }
  final failures = _uniqueClipped(failed);
  if (passed == null && failedCount == null && failures.isEmpty) return null;
  failedCount ??= failures.length;
  return TestFailureSummary(
    framework: 'dart-test',
    failedTests: failures,
    failedCount: failedCount,
    passedCount: passed,
    skippedCount: skipped,
  );
}

TestFailureSummary? _parsePytest(String text) {
  final failed = <String>[];
  for (final line in text.split(RegExp(r'\r?\n'))) {
    final match = RegExp(r'^(?:FAILED|ERROR)\s+(.+)$').firstMatch(line.trim());
    if (match != null) failed.add(match.group(1)!);
  }
  int? failedCount;
  int? passed;
  int? skipped;
  int? errors;
  var parsedSummary = false;
  final counts = RegExp(r'(\d+)\s+(failed|passed|skipped|error|errors)\b');
  final lines = text.split(RegExp(r'\r?\n'));
  for (final line in lines.reversed) {
    final trimmed = line.trim();
    if (trimmed.startsWith('FAILED') || trimmed.startsWith('ERROR')) continue;
    final matches = counts.allMatches(trimmed).toList(growable: false);
    if (matches.isEmpty) continue;
    if (!trimmed.contains(' in ')) continue;
    parsedSummary = true;
    for (final match in matches) {
      final count = int.tryParse(match.group(1)!);
      switch (match.group(2)) {
        case 'failed':
          failedCount = count;
        case 'passed':
          passed = count;
        case 'skipped':
          skipped = count;
        case 'error' || 'errors':
          errors = count;
      }
    }
    break;
  }
  final failures = _uniqueClipped(failed);
  if (failures.isEmpty && failedCount == null && passed == null) return null;
  if (parsedSummary) skipped ??= 0;
  failedCount = (failedCount ?? 0) + (errors ?? 0);
  return TestFailureSummary(
    framework: 'pytest',
    failedTests: failures,
    failedCount: failedCount,
    passedCount: passed,
    skippedCount: skipped,
  );
}

TestFailureSummary? _parseGoTest(String text) {
  final failed = <String>[];
  for (final line in text.split(RegExp(r'\r?\n'))) {
    final match = RegExp(r'^--- FAIL:\s+(\S+)').firstMatch(line.trim());
    if (match != null) failed.add(match.group(1)!);
  }
  final failures = _uniqueClipped(failed);
  if (failures.isEmpty) return null;
  return TestFailureSummary(
    framework: 'go-test',
    failedTests: failures,
    failedCount: failures.length,
    passedCount: null,
    skippedCount: null,
  );
}

TestFailureSummary? _parseCargoTest(String text) {
  final failed = <String>[];
  for (final line in text.split(RegExp(r'\r?\n'))) {
    final trimmed = line.trim();
    var match = RegExp(r'^(.+?)\s+--- FAILED\s*$').firstMatch(trimmed);
    match ??= RegExp(r'^test\s+(.+?)\s+\.\.\.\s+FAILED\s*$')
        .firstMatch(trimmed);
    if (match != null) failed.add(match.group(1)!);
  }
  final failures = _uniqueClipped(failed);
  int? failedCount;
  int? passed;
  int? skipped;
  final summary = RegExp(
    r'^test result: (?:ok|FAILED)\.\s+(\d+) passed;\s+(\d+) failed;\s+'
    r'(\d+) ignored;',
    multiLine: true,
  );
  for (final match in summary.allMatches(text)) {
    passed = (passed ?? 0) + (int.tryParse(match.group(1)!) ?? 0);
    failedCount = (failedCount ?? 0) + (int.tryParse(match.group(2)!) ?? 0);
    skipped = (skipped ?? 0) + (int.tryParse(match.group(3)!) ?? 0);
  }
  if (failures.isEmpty && failedCount == null) return null;
  failedCount ??= failures.length;
  return TestFailureSummary(
    framework: 'cargo-test',
    failedTests: failures,
    failedCount: failedCount,
    passedCount: passed,
    skippedCount: skipped,
  );
}
