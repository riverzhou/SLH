import 'dart:convert';

import 'package:path/path.dart' as p;

const int _maxGoCoverageFiles = 5000;

final class GoCoverageFile {
  const GoCoverageFile({
    required this.path,
    required this.statementsFound,
    required this.statementsHit,
    required this.uncoveredBlocks,
  });

  final String path;
  final int statementsFound;
  final int statementsHit;
  final List<String> uncoveredBlocks;
}

final class GoCoverageSummary {
  const GoCoverageSummary({
    required this.mode,
    required this.files,
    required this.statementsFound,
    required this.statementsHit,
  });

  final String mode;
  final List<GoCoverageFile> files;
  final int statementsFound;
  final int statementsHit;
}

final class _GoCoverageFileAccumulator {
  _GoCoverageFileAccumulator(this.path);

  final String path;
  final List<String> uncoveredBlocks = [];
  int statementsFound = 0;
  int statementsHit = 0;
  final Set<String> _seenBlocks = {};

  void addBlock({
    required String range,
    required int statements,
    required int count,
  }) {
    if (!_seenBlocks.add(range)) {
      // Go cover profiles normally contain one block per unique range. If a
      // report repeats an identical block, do not double count it.
      return;
    }
    statementsFound += statements;
    if (count > 0) {
      statementsHit += statements;
    } else {
      uncoveredBlocks.add(range);
    }
  }

  GoCoverageFile finish() => GoCoverageFile(
    path: path,
    statementsFound: statementsFound,
    statementsHit: statementsHit,
    uncoveredBlocks: List.unmodifiable(uncoveredBlocks),
  );
}

/// Parses bounded Go `go test -coverprofile` text. The file paths in the
/// profile are display labels only; this never opens referenced source files
/// and never runs the Go toolchain.
GoCoverageSummary parseGoCoverprofile(
  String text, {
  required String workspaceRoot,
}) {
  if (text.isEmpty) {
    throw const FormatException('Go coverage profile is empty.');
  }
  final lines = const LineSplitter().convert(text);
  var first = 0;
  if (lines.isNotEmpty && lines.first.startsWith('\ufeff')) {
    lines[0] = lines.first.substring(1);
  }
  while (first < lines.length && lines[first].trim().isEmpty) {
    first++;
  }
  if (first >= lines.length) {
    throw const FormatException('Go coverage profile is empty.');
  }
  final modeLine = lines[first].trim();
  final modeMatch = RegExp(r'^mode: (set|count|atomic)$').firstMatch(modeLine);
  if (modeMatch == null) {
    throw const FormatException(
      'Go coverage profile must start with "mode: set", "mode: count" or '
      '"mode: atomic".',
    );
  }
  final mode = modeMatch.group(1)!;
  final accumulators = <String, _GoCoverageFileAccumulator>{};
  final blockPattern = RegExp(r'^(.+):(\d+)\.(\d+),(\d+)\.(\d+) (\d+) (\d+)$');
  for (var index = first + 1; index < lines.length; index++) {
    final line = lines[index].trim();
    if (line.isEmpty) continue;
    final match = blockPattern.firstMatch(line);
    if (match == null) {
      throw FormatException(
        'Go coverage block is malformed at line ${index + 1}.',
      );
    }
    final source = match.group(1)!;
    final startLine = int.tryParse(match.group(2)!);
    final startColumn = int.tryParse(match.group(3)!);
    final endLine = int.tryParse(match.group(4)!);
    final endColumn = int.tryParse(match.group(5)!);
    final statements = int.tryParse(match.group(6)!);
    final count = int.tryParse(match.group(7)!);
    if (startLine == null ||
        startLine < 1 ||
        startColumn == null ||
        startColumn < 1 ||
        endLine == null ||
        endLine < startLine ||
        (endLine == startLine &&
            (endColumn == null || endColumn < startColumn)) ||
        endColumn == null ||
        endColumn < 1 ||
        statements == null ||
        statements < 1 ||
        count == null ||
        count < 0) {
      throw FormatException(
        'Go coverage block has invalid bounds/statements/count at line '
        '${index + 1}.',
      );
    }
    final display = _displayGoSource(source, workspaceRoot);
    if (!accumulators.containsKey(display) &&
        accumulators.length >= _maxGoCoverageFiles) {
      throw const FormatException(
        'Go coverage profile contains more than 5000 file records.',
      );
    }
    final accumulator = accumulators.putIfAbsent(
      display,
      () => _GoCoverageFileAccumulator(display),
    );
    accumulator.addBlock(
      range:
          '${match.group(2)}.${match.group(3)}-'
          '${match.group(4)}.${match.group(5)}',
      statements: statements,
      count: count,
    );
  }
  if (accumulators.isEmpty) {
    throw const FormatException('Go coverage profile contains no blocks.');
  }
  final files = [for (final file in accumulators.values) file.finish()];
  return GoCoverageSummary(
    mode: mode,
    files: List.unmodifiable(files),
    statementsFound: files.fold(
      0,
      (total, file) => total + file.statementsFound,
    ),
    statementsHit: files.fold(0, (total, file) => total + file.statementsHit),
  );
}

String _displayGoSource(String raw, String workspaceRoot) {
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
