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

String _clipUtf16Head(String text, int maxChars) {
  if (text.length <= maxChars) return text;
  if (maxChars <= 0) return '';
  var end = maxChars;
  final lastUnit = text.codeUnitAt(end - 1);
  if (lastUnit >= 0xD800 && lastUnit <= 0xDBFF) end--;
  return text.substring(0, end);
}

String _cleanTestName(String raw) {
  final cleaned = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
  return cleaned.length <= 240 ? cleaned : '${_clipUtf16Head(cleaned, 240)}…';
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
  final nodeTestCheck =
      checkId.startsWith('node-') && checkKind.contains('test');
  if (checkKind != 'test' && !nodeTestCheck) return null;
  final text = _stripAnsi(output);
  if (nodeTestCheck) return _parseNodeTest(text);
  return switch (checkId) {
    'dart-test' => _parseDartTest(text),
    'python-pytest' => _parsePytest(text),
    'go-test' => _parseGoTest(text),
    'rust-test' => _parseCargoTest(text),
    'dotnet-test' => _parseDotnetTest(text),
    'maven-test' => _parseMavenTest(text),
    'gradle-test' => _parseGradleTest(text),
    'ctest-test' => _parseCTest(text),
    _ => null,
  };
}

const int maxJUnitXmlReportBytes = 1024 * 1024;

/// Parses a bounded JUnit XML report without executing it or expanding DTDs.
///
/// Counts are derived from actual `testcase` elements (not trust in aggregate
/// suite attributes): a testcase with `failure` or `error` is failed, one with
/// `skipped` is skipped, and the rest are passed. Returns null when no testcase
/// can be recognized. DOCTYPE/ENTITY declarations are rejected.
TestFailureSummary? parseJUnitXmlSummary(String xml) {
  final input = xml.startsWith('\ufeff') ? xml.substring(1) : xml;
  if (!input.trimLeft().startsWith('<')) return null;
  if (RegExp(
    r'<!\s*(DOCTYPE|ENTITY)\b',
    caseSensitive: false,
  ).hasMatch(input)) {
    throw const FormatException(
      'JUnit XML with DOCTYPE or ENTITY declarations is not supported.',
    );
  }
  final withoutComments = input.replaceAll(RegExp(r'<!--[\s\S]*?-->'), '');
  final testcases = RegExp(
    r'''<testcase\b([^>]*?)(?:/>|>([\s\S]*?)</testcase\s*>)''',
    caseSensitive: false,
  ).allMatches(withoutComments).toList(growable: false);
  final declaredCount = RegExp(
    r'<testcase\b',
    caseSensitive: false,
  ).allMatches(withoutComments).length;
  if (testcases.length != declaredCount) {
    throw const FormatException('JUnit XML has malformed testcase elements.');
  }
  if (testcases.isEmpty) return null;
  final failedNames = <String>[];
  var failed = 0;
  var skipped = 0;
  for (final match in testcases) {
    final attributes = _junitAttributes(match.group(1) ?? '');
    final body = (match.group(2) ?? '').replaceAll(
      RegExp(r'<!\[CDATA\[[\s\S]*?\]\]>'),
      '',
    );
    final isFailed = RegExp(
      r'<(failure|error)\b',
      caseSensitive: false,
    ).hasMatch(body);
    final isSkipped = RegExp(
      r'<skipped\b',
      caseSensitive: false,
    ).hasMatch(body);
    if (isFailed) {
      failed++;
      final className = _decodeJUnitAttribute(attributes['classname'] ?? '');
      final name = _decodeJUnitAttribute(attributes['name'] ?? '');
      final display = [
        className.trim(),
        name.trim(),
      ].where((part) => part.isNotEmpty).join('::');
      failedNames.add(display.isEmpty ? '(unnamed testcase)' : display);
    } else if (isSkipped) {
      skipped++;
    }
  }
  return TestFailureSummary(
    framework: 'junit-xml',
    failedTests: _uniqueClipped(failedNames),
    failedCount: failed,
    passedCount: testcases.length - failed - skipped,
    skippedCount: skipped,
  );
}

Map<String, String> _junitAttributes(String raw) {
  final attributes = <String, String>{};
  for (final match in RegExp(
    r'''([A-Za-z_:][A-Za-z0-9_.:-]*)\s*=\s*(?:"([^"]*)"|'([^']*)')''',
  ).allMatches(raw)) {
    attributes[match.group(1)!] = match.group(2) ?? match.group(3) ?? '';
  }
  return attributes;
}

String _decodeJUnitAttribute(String raw) {
  return raw.replaceAllMapped(
    RegExp(r'&(#x[0-9a-fA-F]+|#[0-9]+|amp|lt|gt|quot|apos);'),
    (match) {
      final entity = match.group(1)!;
      switch (entity) {
        case 'amp':
          return '&';
        case 'lt':
          return '<';
        case 'gt':
          return '>';
        case 'quot':
          return '"';
        case 'apos':
          return "'";
      }
      final radix = entity.startsWith('#x') ? 16 : 10;
      final digits = entity.startsWith('#x')
          ? entity.substring(2)
          : entity.substring(1);
      final code = int.tryParse(digits, radix: radix);
      if (code == null ||
          code < 0 ||
          code > 0x10FFFF ||
          (code >= 0xD800 && code <= 0xDFFF)) {
        return '\uFFFD';
      }
      return String.fromCharCode(code);
    },
  );
}

TestFailureSummary? _parseNodeTest(String text) {
  final jestSummary = RegExp(r'^Tests:\s+(.+)$', multiLine: true);
  final jestFailed = <String>[];
  for (final line in text.split(RegExp(r'\r?\n'))) {
    final match = RegExp(r'^\s*●\s+(.+?)\s*$').firstMatch(line);
    if (match != null && !match.group(1)!.startsWith('Console')) {
      jestFailed.add(match.group(1)!);
    }
  }
  final jestMatches = jestSummary.allMatches(text).toList(growable: false);
  if (jestMatches.isNotEmpty) {
    final body = jestMatches.last.group(1)!;
    int? failed;
    int? passed;
    int? skipped;
    var anyCount = false;
    for (final match in RegExp(
      r'(\d+)\s+(failed|passed|skipped|todo|total)',
    ).allMatches(body)) {
      anyCount = true;
      final count = int.tryParse(match.group(1)!);
      switch (match.group(2)) {
        case 'failed':
          failed = count;
        case 'passed':
          passed = count;
        case 'skipped' || 'todo':
          skipped = (skipped ?? 0) + (count ?? 0);
      }
    }
    if (anyCount) {
      final failures = _uniqueClipped(jestFailed);
      return TestFailureSummary(
        framework: 'jest',
        failedTests: failures,
        failedCount: failed ?? failures.length,
        passedCount: passed,
        skippedCount: skipped ?? 0,
      );
    }
  }

  final vitestSummary = RegExp(r'^\s*Tests\s+(.+)$', multiLine: true);
  final vitestFailed = <String>[];
  for (final line in text.split(RegExp(r'\r?\n'))) {
    final match = RegExp(r'^\s*FAIL\s+(.+?)\s*$').firstMatch(line);
    if (match != null) vitestFailed.add(match.group(1)!);
  }
  final vitestMatches = vitestSummary.allMatches(text).toList(growable: false);
  if (vitestMatches.isNotEmpty) {
    final body = vitestMatches.last.group(1)!;
    int? failed;
    int? passed;
    int? skipped;
    var anyCount = false;
    for (final match in RegExp(
      r'(\d+)\s+(failed|passed|skipped|todo)',
    ).allMatches(body)) {
      anyCount = true;
      final count = int.tryParse(match.group(1)!);
      switch (match.group(2)) {
        case 'failed':
          failed = count;
        case 'passed':
          passed = count;
        case 'skipped' || 'todo':
          skipped = (skipped ?? 0) + (count ?? 0);
      }
    }
    if (anyCount) {
      final failures = _uniqueClipped(vitestFailed);
      return TestFailureSummary(
        framework: 'vitest',
        failedTests: failures,
        failedCount: failed ?? failures.length,
        passedCount: passed,
        skippedCount: skipped ?? 0,
      );
    }
  }

  final nodeCounts = RegExp(
    r'^\s*(?:ℹ|#)\s+(tests|pass|fail|skipped)\s+(\d+)\s*$',
    multiLine: true,
  );
  int? passed;
  int? failed;
  int? skipped;
  var anyNodeCount = false;
  for (final match in nodeCounts.allMatches(text)) {
    anyNodeCount = true;
    final count = int.tryParse(match.group(2)!);
    switch (match.group(1)) {
      case 'tests':
        break;
      case 'pass':
        passed = count;
      case 'fail':
        failed = count;
      case 'skipped':
        skipped = count;
    }
  }
  final nodeFailed = <String>[];
  for (final line in text.split(RegExp(r'\r?\n'))) {
    final spec = RegExp(r'^\s*✖\s+(.+?)\s+\([\d.]+(?:ms|s)\)\s*$')
        .firstMatch(line);
    if (spec != null) {
      nodeFailed.add(spec.group(1)!);
      continue;
    }
    final tap = RegExp(r'^not ok\s+\d+\s+-\s+(.+?)\s*$').firstMatch(line);
    if (tap != null) nodeFailed.add(tap.group(1)!);
  }
  final failures = _uniqueClipped(nodeFailed);
  if (!anyNodeCount && failures.isEmpty) return null;
  failed ??= failures.length;
  return TestFailureSummary(
    framework: 'node-test',
    failedTests: failures,
    failedCount: failed,
    passedCount: passed,
    skippedCount: anyNodeCount ? (skipped ?? 0) : skipped,
  );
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
  if (parsedSummary) {
    passed ??= 0;
    skipped ??= 0;
  }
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

TestFailureSummary? _parseDotnetTest(String text) {
  final failed = <String>[];
  final failedLine = RegExp(
    r'^\s*(?:Failed|失败)\s+(.+?)\s+\[\d+\s*ms\]\s*$',
    multiLine: true,
  );
  for (final match in failedLine.allMatches(text)) {
    failed.add(match.group(1)!);
  }
  final xunitFailure = RegExp(
    r'^\s*\[xUnit\.net [^\]]*\]\s+(.+?)\s+\[FAIL\]\s*$',
    multiLine: true,
  );
  for (final match in xunitFailure.allMatches(text)) {
    failed.add(match.group(1)!);
  }

  int? failedCount;
  int? passed;
  int? skipped;
  var parsedSummary = false;
  final englishCounts = RegExp(r'\b(Failed|Passed|Skipped)\s*:\s*(\d+)');
  final chineseCounts = RegExp(r'(失败|通过|已跳过)\s*[:：]\s*(\d+)');
  for (final line in text.split(RegExp(r'\r?\n')).reversed) {
    final english = englishCounts.allMatches(line).toList(growable: false);
    final chinese = chineseCounts.allMatches(line).toList(growable: false);
    final matches = english.length >= chinese.length ? english : chinese;
    if (matches.length < 2) continue;
    parsedSummary = true;
    for (final match in matches) {
      final count = int.tryParse(match.group(2)!);
      switch (match.group(1)) {
        case 'Failed' || '失败':
          failedCount = count;
        case 'Passed' || '通过':
          passed = count;
        case 'Skipped' || '已跳过':
          skipped = count;
      }
    }
    break;
  }
  final failures = _uniqueClipped(failed);
  if (!parsedSummary && failures.isEmpty) return null;
  failedCount ??= failures.length;
  return TestFailureSummary(
    framework: 'dotnet-test',
    failedTests: failures,
    failedCount: failedCount,
    passedCount: passed,
    skippedCount: skipped,
  );
}

TestFailureSummary? _parseMavenTest(String text) {
  final failed = <String>[];
  final methodFailure = RegExp(
    r'^(?:\[(?:ERROR|WARNING)\]\s+)?(.+?)\s+--\s+Time elapsed:.*<<<\s+(?:FAILURE|ERROR)!\s*$',
    multiLine: true,
  );
  for (final match in methodFailure.allMatches(text)) {
    failed.add(match.group(1)!);
  }
  if (failed.isEmpty) {
    final summaryFailure = RegExp(
      r'^\[(?:ERROR|WARNING)\]\s{2,}([^\s:]+):\d+\s+',
      multiLine: true,
    );
    for (final match in summaryFailure.allMatches(text)) {
      failed.add(match.group(1)!);
    }
  }
  int? total;
  int? failures;
  int? errors;
  int? skipped;
  final countLine = RegExp(
    r'Tests run:\s*(\d+),\s*Failures:\s*(\d+),\s*Errors:\s*(\d+),\s*Skipped:\s*(\d+)',
  );
  for (final match in countLine.allMatches(text)) {
    total = int.tryParse(match.group(1)!);
    failures = int.tryParse(match.group(2)!);
    errors = int.tryParse(match.group(3)!);
    skipped = int.tryParse(match.group(4)!);
  }
  final names = _uniqueClipped(failed);
  final parsedSummary = total != null;
  if (!parsedSummary && names.isEmpty) return null;
  final failedCount = parsedSummary
      ? (failures ?? 0) + (errors ?? 0)
      : names.length;
  int? passed;
  if (total != null) {
    final remaining = total - failedCount - (skipped ?? 0);
    passed = remaining < 0 ? 0 : remaining;
  }
  return TestFailureSummary(
    framework: 'maven-test',
    failedTests: names,
    failedCount: failedCount,
    passedCount: passed,
    skippedCount: parsedSummary ? skipped : null,
  );
}

TestFailureSummary? _parseGradleTest(String text) {
  final failed = <String>[];
  final failureLine = RegExp(
    r'^[ \t]*(\S[^\r\n]*?)[ \t]+>[ \t]+(.+?)[ \t]+FAILED[ \t]*\r?$',
    multiLine: true,
  );
  for (final match in failureLine.allMatches(text)) {
    final suite = match.group(1)!.trim();
    final test = match.group(2)!.trim().replaceFirst(RegExp(r'\(\)$'), '');
    failed.add('$suite.$test');
  }
  int? total;
  int? failedCount;
  int? skipped;
  var parsedSummary = false;
  for (final line in text.split(RegExp(r'\r?\n')).reversed) {
    final totalMatch = RegExp(
      r'(\d+)\s+tests?\s+completed',
      caseSensitive: false,
    ).firstMatch(line);
    if (totalMatch == null) continue;
    total = int.tryParse(totalMatch.group(1)!);
    final failedMatch = RegExp(
      r'(\d+)\s+failed',
      caseSensitive: false,
    ).firstMatch(line);
    final skippedMatch = RegExp(
      r'(\d+)\s+skipped',
      caseSensitive: false,
    ).firstMatch(line);
    failedCount = int.tryParse(failedMatch?.group(1) ?? '') ?? 0;
    skipped = int.tryParse(skippedMatch?.group(1) ?? '') ?? 0;
    parsedSummary = true;
    break;
  }
  final names = _uniqueClipped(failed);
  if (!parsedSummary && names.isEmpty) return null;
  failedCount ??= names.length;
  int? passed;
  if (total != null) {
    final remaining = total - failedCount - (skipped ?? 0);
    passed = remaining < 0 ? 0 : remaining;
  }
  return TestFailureSummary(
    framework: 'gradle-test',
    failedTests: names,
    failedCount: failedCount,
    passedCount: passed,
    skippedCount: parsedSummary ? skipped : null,
  );
}

TestFailureSummary? _parseCTest(String text) {
  final failed = <String>[];
  final failedHeader = RegExp(
    r'^The following tests FAILED:\s*$',
    multiLine: true,
  ).firstMatch(text);
  if (failedHeader != null) {
    for (final line
        in text.substring(failedHeader.end).split(RegExp(r'\r?\n'))) {
      if (line.trim().isEmpty) {
        if (failed.isNotEmpty) break;
        continue;
      }
      final match = RegExp(r'^\s*\d+\s+-\s+(.+?)\s+\(.*\)\s*$')
          .firstMatch(line);
      if (match != null) {
        failed.add(match.group(1)!);
      } else if (failed.isNotEmpty) {
        break;
      }
    }
  }
  if (failed.isEmpty) {
    final statusFailure = RegExp(
      r'^\s*\d+/\d+\s+Test\s+#\d+:\s+(.+?)\s+\.+\s*\*\*\*(?:Failed|Not Run)(?:\s|$)',
      multiLine: true,
    );
    for (final match in statusFailure.allMatches(text)) {
      failed.add(match.group(1)!);
    }
  }

  int? total;
  int? failedCount;
  final summary = RegExp(
    r'(\d+)% tests passed,\s*(\d+)\s+tests?\s+failed out of (\d+)',
    caseSensitive: false,
  );
  for (final match in summary.allMatches(text)) {
    failedCount = int.tryParse(match.group(2)!);
    total = int.tryParse(match.group(3)!);
  }
  var passedByStatus = 0;
  var failedByStatus = 0;
  var skipped = 0;
  final status = RegExp(
    r'^\s*\d+/\d+\s+Test\s+#\d+:\s+(.+?)\s+\.+\s*(Passed|\*\*\*Failed|\*\*\*Not Run|\*\*\*Skipped)(?:\s|$)',
    multiLine: true,
  );
  for (final match in status.allMatches(text)) {
    switch (match.group(2)) {
      case 'Passed':
        passedByStatus++;
      case '***Skipped':
        skipped++;
      default:
        failedByStatus++;
    }
  }
  if (total == null && failedByStatus + passedByStatus + skipped > 0) {
    total = failedByStatus + passedByStatus + skipped;
    failedCount = failedByStatus;
  }
  final names = _uniqueClipped(failed);
  if (total == null && names.isEmpty) return null;
  failedCount ??= names.length;
  int? passed;
  if (total != null) {
    final remaining = total - failedCount - skipped;
    passed = remaining < 0 ? 0 : remaining;
  }
  return TestFailureSummary(
    framework: 'ctest-test',
    failedTests: names,
    failedCount: failedCount,
    passedCount: passed,
    skippedCount: total == null ? null : skipped,
  );
}
