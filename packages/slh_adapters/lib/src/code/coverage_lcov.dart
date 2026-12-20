import 'dart:convert';

import 'package:path/path.dart' as p;

/// Hard cap for one coverage report read by the read-only coverage tool.
const int maxCoverageReportBytes = 8 * 1024 * 1024;

const int _maxLcovFiles = 5000;

final class LcovFileCoverage {
  const LcovFileCoverage({
    required this.path,
    required this.linesFound,
    required this.linesHit,
    required this.branchesFound,
    required this.branchesHit,
    required this.uncoveredLines,
  });

  final String path;
  final int linesFound;
  final int linesHit;
  final int branchesFound;
  final int branchesHit;
  final List<int> uncoveredLines;
}

final class LcovCoverageSummary {
  const LcovCoverageSummary({
    required this.files,
    required this.linesFound,
    required this.linesHit,
    required this.branchesFound,
    required this.branchesHit,
  });

  final List<LcovFileCoverage> files;
  final int linesFound;
  final int linesHit;
  final int branchesFound;
  final int branchesHit;
}

final class _LcovFileAccumulator {
  _LcovFileAccumulator(this.path);

  final String path;
  final Map<int, int> lineHits = {};
  final Map<String, int> branchHits = {};

  void addLine(int line, int hits) {
    final previous = lineHits[line];
    if (previous == null || hits > previous) lineHits[line] = hits;
  }

  void addBranch(String key, int taken) {
    final previous = branchHits[key];
    if (previous == null || taken > previous) branchHits[key] = taken;
  }

  LcovFileCoverage finish() {
    final uncovered =
        lineHits.entries
            .where((entry) => entry.value == 0)
            .map((entry) => entry.key)
            .toList()
          ..sort();
    return LcovFileCoverage(
      path: path,
      linesFound: lineHits.length,
      linesHit: lineHits.values.where((hits) => hits > 0).length,
      branchesFound: branchHits.length,
      branchesHit: branchHits.values.where((hits) => hits > 0).length,
      uncoveredLines: List.unmodifiable(uncovered),
    );
  }
}

/// Parses bounded LCOV line/branch records. This never opens any `SF` path and
/// never runs a coverage tool; paths are display labels only.
LcovCoverageSummary parseLcovCoverage(
  String text, {
  required String workspaceRoot,
}) {
  if (text.isEmpty) {
    throw const FormatException('LCOV report is empty.');
  }
  final accumulators = <String, _LcovFileAccumulator>{};
  _LcovFileAccumulator? current;
  final rawLines = const LineSplitter().convert(text);
  for (var index = 0; index < rawLines.length; index++) {
    var line = rawLines[index];
    if (index == 0 && line.startsWith('\ufeff')) {
      line = line.substring(1);
    }
    final trimmed = line.trim();
    if (trimmed.isEmpty) continue;
    if (trimmed.startsWith('SF:')) {
      final source = trimmed.substring(3).trim();
      if (source.isEmpty) {
        throw FormatException(
          'LCOV SF record is missing a source path at line ${index + 1}.',
        );
      }
      final display = _displayLcovSource(source, workspaceRoot);
      if (!accumulators.containsKey(display) &&
          accumulators.length >= _maxLcovFiles) {
        throw const FormatException(
          'LCOV report contains more than 5000 file records.',
        );
      }
      current = accumulators.putIfAbsent(
        display,
        () => _LcovFileAccumulator(display),
      );
      continue;
    }
    if (trimmed == 'end_of_record') {
      current = null;
      continue;
    }
    if (trimmed.startsWith('DA:')) {
      if (current == null) {
        throw FormatException(
          'LCOV DA record appears before any SF record at line ${index + 1}.',
        );
      }
      final fields = trimmed.substring(3).split(',');
      if (fields.length < 2) {
        throw FormatException(
          'LCOV DA record is malformed at line ${index + 1}.',
        );
      }
      final lineNumber = int.tryParse(fields[0].trim());
      final hits = int.tryParse(fields[1].trim());
      if (lineNumber == null || lineNumber < 1 || hits == null || hits < 0) {
        throw FormatException(
          'LCOV DA record has invalid line/hits at line ${index + 1}.',
        );
      }
      current.addLine(lineNumber, hits);
      continue;
    }
    if (trimmed.startsWith('BRDA:')) {
      if (current == null) {
        throw FormatException(
          'LCOV BRDA record appears before any SF record at line ${index + 1}.',
        );
      }
      final fields = trimmed.substring(5).split(',');
      if (fields.length != 4) {
        throw FormatException(
          'LCOV BRDA record is malformed at line ${index + 1}.',
        );
      }
      final lineNumber = int.tryParse(fields[0].trim());
      final block = fields[1].trim();
      final branch = fields[2].trim();
      if (lineNumber == null ||
          lineNumber < 1 ||
          block.isEmpty ||
          branch.isEmpty) {
        throw FormatException(
          'LCOV BRDA record has invalid line/block/branch at line '
          '${index + 1}.',
        );
      }
      final takenRaw = fields[3].trim();
      final int taken;
      if (takenRaw == '-') {
        taken = -1;
      } else {
        final parsed = int.tryParse(takenRaw);
        if (parsed == null || parsed < 0) {
          throw FormatException(
            'LCOV BRDA record has invalid taken count at line ${index + 1}.',
          );
        }
        taken = parsed;
      }
      current.addBranch('$lineNumber|$block|$branch', taken);
    }
  }
  if (accumulators.isEmpty) {
    throw const FormatException('LCOV report contains no SF file records.');
  }
  final files = [
    for (final accumulator in accumulators.values) accumulator.finish(),
  ];
  return LcovCoverageSummary(
    files: List.unmodifiable(files),
    linesFound: files.fold(0, (total, file) => total + file.linesFound),
    linesHit: files.fold(0, (total, file) => total + file.linesHit),
    branchesFound: files.fold(0, (total, file) => total + file.branchesFound),
    branchesHit: files.fold(0, (total, file) => total + file.branchesHit),
  );
}

String _displayLcovSource(String raw, String workspaceRoot) {
  final normalized = raw.replaceAll('\\', '/');
  final isAbsolute =
      normalized.startsWith('/') || RegExp(r'^[A-Za-z]:/').hasMatch(normalized);
  if (isAbsolute) {
    final native = p.normalize(raw);
    if (p.isWithin(workspaceRoot, native)) {
      return p.relative(native, from: workspaceRoot).replaceAll('\\', '/');
    }
    return '${p.basename(native)} [outside workspace]';
  }
  final relative = p.posix.normalize(normalized);
  if (relative == '..' || relative.startsWith('../')) {
    return '${p.posix.basename(relative)} [outside workspace]';
  }
  return relative;
}
