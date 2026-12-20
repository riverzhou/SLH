import 'dart:convert';
import 'dart:math' as math;

import 'package:path/path.dart' as p;

const int _maxIstanbulFiles = 5000;

final class IstanbulCoverageFile {
  const IstanbulCoverageFile({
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

final class IstanbulCoverageSummary {
  const IstanbulCoverageSummary({
    required this.files,
    required this.linesFound,
    required this.linesHit,
    required this.branchesFound,
    required this.branchesHit,
  });

  final List<IstanbulCoverageFile> files;
  final int linesFound;
  final int linesHit;
  final int branchesFound;
  final int branchesHit;
}

/// True for the per-file Istanbul map shape (`coverage-final.json`). Callers
/// have already JSON-decoded the report.
bool looksLikeIstanbulCoverageJson(Object? decoded) {
  if (decoded is! Map || decoded.isEmpty || decoded['files'] is Map) {
    return false;
  }
  for (final value in decoded.values) {
    if (value is Map &&
        (value.containsKey('statementMap') ||
            value.containsKey('branchMap') ||
            value.containsKey('s') ||
            value.containsKey('b'))) {
      return true;
    }
  }
  return false;
}

/// Parses bounded Istanbul `coverage-final.json` data. File paths are display
/// labels only; this never opens referenced source files or runs a toolchain.
IstanbulCoverageSummary parseIstanbulCoverageJson(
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
  if (decoded.isEmpty) {
    throw const FormatException('contains no files.');
  }
  if (decoded.length > _maxIstanbulFiles) {
    throw const FormatException('contains more than 5000 file records.');
  }
  final files = <IstanbulCoverageFile>[];
  for (final entry in decoded.entries) {
    final key = entry.key;
    if (key is! String || key.trim().isEmpty) {
      throw const FormatException('file path key is invalid.');
    }
    final raw = entry.value;
    if (raw is! Map) {
      throw FormatException('file "$key" is not an object.');
    }
    final statementMapRaw = raw['statementMap'];
    final sRaw = raw['s'];
    if (statementMapRaw is! Map) {
      throw FormatException('file "$key" statementMap is not an object.');
    }
    if (sRaw is! Map) {
      throw FormatException('file "$key" s is not an object.');
    }
    final allIntervals = <(int, int)>[];
    final hitIntervals = <(int, int)>[];
    for (final statement in statementMapRaw.entries) {
      final id = statement.key;
      if (id is! String) {
        throw FormatException('file "$key" statement id is invalid.');
      }
      final range = statement.value;
      if (range is! Map) {
        throw FormatException(
          'file "$key" statement $id range is not an object.',
        );
      }
      final start = range['start'];
      final end = range['end'];
      if (start is! Map || end is! Map) {
        throw FormatException(
          'file "$key" statement $id start/end must be objects.',
        );
      }
      final startLine = start['line'];
      final endLine = end['line'];
      if (startLine is! int ||
          startLine < 1 ||
          endLine is! int ||
          endLine < startLine) {
        throw FormatException(
          'file "$key" statement $id has invalid line bounds.',
        );
      }
      final count = sRaw[id];
      if (count is! int || count < 0) {
        throw FormatException(
          'file "$key" statement $id has an invalid hit count.',
        );
      }
      allIntervals.add((startLine, endLine));
      if (count > 0) hitIntervals.add((startLine, endLine));
    }
    final branchMapRaw = raw['branchMap'];
    final bRaw = raw['b'];
    if ((branchMapRaw == null) != (bRaw == null)) {
      throw FormatException(
        'file "$key" must provide branchMap and b together.',
      );
    }
    if (branchMapRaw != null && branchMapRaw is! Map) {
      throw FormatException('file "$key" branchMap is not an object.');
    }
    if (bRaw != null && bRaw is! Map) {
      throw FormatException('file "$key" b is not an object.');
    }
    var branchesFound = 0;
    var branchesHit = 0;
    if (branchMapRaw is Map && bRaw is Map) {
      for (final branch in branchMapRaw.entries) {
        final id = branch.key;
        if (id is! String || branch.value is! Map) {
          throw FormatException('file "$key" branchMap entry is invalid.');
        }
        final counts = bRaw[id];
        if (counts is! List) {
          throw FormatException(
            'file "$key" branch $id counts are missing/not a list.',
          );
        }
        for (final count in counts) {
          if (count is! int || count < 0) {
            throw FormatException(
              'file "$key" branch $id has an invalid hit count.',
            );
          }
          branchesFound++;
          if (count > 0) branchesHit++;
        }
      }
      // Also reject malformed arrays that are present for unknown ids.
      for (final branch in bRaw.entries) {
        if (branch.key is! String || branch.value is! List) {
          throw FormatException('file "$key" b entry is invalid.');
        }
        for (final count in branch.value as List) {
          if (count is! int || count < 0) {
            throw FormatException(
              'file "$key" b entry has an invalid hit count.',
            );
          }
        }
      }
    }
    final allMerged = _mergeIntervals(allIntervals);
    final hitMerged = _mergeIntervals(hitIntervals);
    final linesFound = allMerged.fold(
      0,
      (total, range) => total + range.$2 - range.$1 + 1,
    );
    final linesHit = hitMerged.fold(
      0,
      (total, range) => total + range.$2 - range.$1 + 1,
    );
    files.add(
      IstanbulCoverageFile(
        path: _displayIstanbulSource(key, workspaceRoot),
        linesFound: linesFound,
        linesHit: linesHit,
        branchesFound: branchesFound,
        branchesHit: branchesHit,
        uncoveredLines: List.unmodifiable(
          _uncoveredLineSample(allMerged, hitMerged, 12),
        ),
      ),
    );
  }
  return IstanbulCoverageSummary(
    files: List.unmodifiable(files),
    linesFound: files.fold(0, (total, file) => total + file.linesFound),
    linesHit: files.fold(0, (total, file) => total + file.linesHit),
    branchesFound: files.fold(0, (total, file) => total + file.branchesFound),
    branchesHit: files.fold(0, (total, file) => total + file.branchesHit),
  );
}

List<(int, int)> _mergeIntervals(List<(int, int)> intervals) {
  if (intervals.isEmpty) return const [];
  final sorted = [...intervals]
    ..sort((a, b) {
      final start = a.$1.compareTo(b.$1);
      return start != 0 ? start : a.$2.compareTo(b.$2);
    });
  final merged = <(int, int)>[];
  for (final range in sorted) {
    if (merged.isEmpty) {
      merged.add(range);
      continue;
    }
    final last = merged.last;
    if (range.$1 <= last.$2 + 1) {
      if (range.$2 > last.$2) merged[merged.length - 1] = (last.$1, range.$2);
    } else {
      merged.add(range);
    }
  }
  return merged;
}

List<int> _uncoveredLineSample(
  List<(int, int)> all,
  List<(int, int)> hit,
  int limit,
) {
  final sample = <int>[];
  var hitIndex = 0;
  for (final allRange in all) {
    var cursor = allRange.$1;
    while (hitIndex < hit.length && hit[hitIndex].$2 < cursor) {
      hitIndex++;
    }
    var j = hitIndex;
    while (cursor <= allRange.$2 && sample.length < limit) {
      if (j >= hit.length || hit[j].$1 > allRange.$2) {
        _appendMissing(cursor, allRange.$2, sample, limit);
        break;
      }
      if (hit[j].$1 > cursor) {
        _appendMissing(
          cursor,
          math.min(allRange.$2, hit[j].$1 - 1),
          sample,
          limit,
        );
      }
      cursor = math.max(cursor, hit[j].$2 + 1);
      j++;
    }
    hitIndex = j;
  }
  return sample;
}

void _appendMissing(int start, int end, List<int> sample, int limit) {
  for (var line = start; line <= end && sample.length < limit; line++) {
    sample.add(line);
  }
}

String _displayIstanbulSource(String raw, String workspaceRoot) {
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
