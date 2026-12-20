import 'dart:convert';

import 'package:path/path.dart' as p;

const int _maxPythonCoverageFiles = 5000;

final class PythonCoverageFile {
  const PythonCoverageFile({
    required this.path,
    required this.statementsFound,
    required this.statementsHit,
    required this.branchesFound,
    required this.branchesHit,
    required this.uncoveredLines,
  });

  final String path;
  final int statementsFound;
  final int statementsHit;
  final int branchesFound;
  final int branchesHit;
  final List<int> uncoveredLines;
}

final class PythonCoverageSummary {
  const PythonCoverageSummary({
    required this.files,
    required this.statementsFound,
    required this.statementsHit,
    required this.branchesFound,
    required this.branchesHit,
  });

  final List<PythonCoverageFile> files;
  final int statementsFound;
  final int statementsHit;
  final int branchesFound;
  final int branchesHit;
}

/// Parses a bounded coverage.py JSON report (`coverage json`). File names are
/// display labels only; no referenced source file is opened or executed.
PythonCoverageSummary parsePythonCoverageJson(
  String text, {
  required String workspaceRoot,
}) {
  final Object? decoded;
  try {
    decoded = jsonDecode(text);
  } on FormatException catch (e) {
    throw FormatException('not valid JSON: ${e.message}');
  }
  if (decoded is! Map) {
    throw const FormatException('top-level JSON value is not an object.');
  }
  final filesRaw = decoded['files'];
  if (filesRaw is! Map) {
    throw const FormatException('missing files object.');
  }
  if (filesRaw.isEmpty) {
    throw const FormatException('contains no files.');
  }
  if (filesRaw.length > _maxPythonCoverageFiles) {
    throw const FormatException('contains more than 5000 file records.');
  }
  final files = <PythonCoverageFile>[];
  for (final entry in filesRaw.entries) {
    final key = entry.key;
    if (key is! String || key.trim().isEmpty) {
      throw const FormatException('file path key is invalid.');
    }
    final raw = entry.value;
    if (raw is! Map) {
      throw FormatException('file "$key" is not an object.');
    }
    final summary = raw['summary'];
    if (summary is! Map) {
      throw FormatException('file "$key" is missing a summary object.');
    }
    int count(String name) {
      final value = summary[name];
      if (value is! int || value < 0) {
        throw FormatException('file "$key" summary.$name is invalid.');
      }
      return value;
    }

    final statementsFound = count('num_statements');
    final statementsHit = count('covered_lines');
    if (statementsHit > statementsFound) {
      throw FormatException(
        'file "$key" covered_lines exceeds num_statements.',
      );
    }
    final branchesFound = summary['num_branches'] == null
        ? 0
        : count('num_branches');
    final branchesHit = summary['covered_branches'] == null
        ? 0
        : count('covered_branches');
    if (branchesHit > branchesFound) {
      throw FormatException(
        'file "$key" covered_branches exceeds num_branches.',
      );
    }
    final missingRaw = raw['missing_lines'];
    final missing = <int>{};
    if (missingRaw != null) {
      if (missingRaw is! List) {
        throw FormatException('file "$key" missing_lines is not a list.');
      }
      for (final value in missingRaw) {
        if (value is! int || value < 1) {
          throw FormatException(
            'file "$key" missing_lines contains an invalid line number.',
          );
        }
        missing.add(value);
      }
    }
    files.add(
      PythonCoverageFile(
        path: _displayPythonSource(key, workspaceRoot),
        statementsFound: statementsFound,
        statementsHit: statementsHit,
        branchesFound: branchesFound,
        branchesHit: branchesHit,
        uncoveredLines: List.unmodifiable(missing.toList()..sort()),
      ),
    );
  }
  return PythonCoverageSummary(
    files: List.unmodifiable(files),
    statementsFound: files.fold(
      0,
      (total, file) => total + file.statementsFound,
    ),
    statementsHit: files.fold(0, (total, file) => total + file.statementsHit),
    branchesFound: files.fold(0, (total, file) => total + file.branchesFound),
    branchesHit: files.fold(0, (total, file) => total + file.branchesHit),
  );
}

String _displayPythonSource(String raw, String workspaceRoot) {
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
