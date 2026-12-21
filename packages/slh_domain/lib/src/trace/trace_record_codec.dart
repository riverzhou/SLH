import 'dart:convert';

import 'trace_record.dart';

const Set<String> _fields = {
  'version',
  'index',
  'kind',
  'timestamp',
  'duration_ms',
  'profile_id',
  'prompt_profile_id',
  'tool_name',
  'success',
  'input_tokens',
  'output_tokens',
  'token_source',
  'before_tokens',
  'after_tokens',
  'retained_messages',
  'dropped_messages',
};

const Map<String, TraceEventKind> _kinds = {
  'model_request': TraceEventKind.modelRequest,
  'model_usage': TraceEventKind.modelUsage,
  'tool_started': TraceEventKind.toolStarted,
  'tool_finished': TraceEventKind.toolFinished,
  'compression_decision': TraceEventKind.compressionDecision,
  'session_closed': TraceEventKind.sessionClosed,
};

const Map<String, TraceTokenSource> _sources = {
  'local_estimate': TraceTokenSource.localEstimate,
  'provider_reported': TraceTokenSource.providerReported,
};

/// Serializes only the model's bounded metadata fields; absent values are omitted.
Map<String, Object?> traceRecordToJsonMap(TraceRecord record) => {
  'version': record.schemaVersion,
  'index': record.index,
  'kind': _kinds.entries.singleWhere((entry) => entry.value == record.kind).key,
  if (record.timestamp != null)
    'timestamp': record.timestamp!.toUtc().toIso8601String(),
  if (record.durationMs != null) 'duration_ms': record.durationMs,
  if (record.profileId != null) 'profile_id': record.profileId,
  if (record.promptProfileId != null)
    'prompt_profile_id': record.promptProfileId,
  if (record.toolName != null) 'tool_name': record.toolName,
  if (record.success != null) 'success': record.success,
  if (record.inputTokens != null) 'input_tokens': record.inputTokens,
  if (record.outputTokens != null) 'output_tokens': record.outputTokens,
  if (record.tokenSource != null)
    'token_source': _sources.entries
        .singleWhere((entry) => entry.value == record.tokenSource)
        .key,
  if (record.beforeTokens != null) 'before_tokens': record.beforeTokens,
  if (record.afterTokens != null) 'after_tokens': record.afterTokens,
  if (record.retainedMessages != null)
    'retained_messages': record.retainedMessages,
  if (record.droppedMessages != null)
    'dropped_messages': record.droppedMessages,
};

/// Maximum UTF-8 bytes of one metadata-only trace JSON line.
const int maxTraceRecordJsonBytes = 4096;

/// Encodes one trace metadata record as a single JSON line (no newline suffix).
String encodeTraceRecordJsonLine(TraceRecord record) {
  final encoded = jsonEncode(traceRecordToJsonMap(record));
  if (utf8.encode(encoded).length > maxTraceRecordJsonBytes) {
    throw ArgumentError('trace record exceeds the 4 KiB bound.');
  }
  return encoded;
}

/// Strictly decodes one untrusted metadata-only JSON line.
///
/// It performs no file I/O, capture, persistence or replay. Duplicate top-level
/// keys (including Unicode-escaped aliases) are rejected before jsonDecode.
TraceRecord decodeTraceRecordJsonLine(String source) {
  if (source.length > maxTraceRecordJsonBytes ||
      utf8.encode(source).length > maxTraceRecordJsonBytes) {
    throw const FormatException('trace JSON line exceeds the 4 KiB bound.');
  }
  if (source.contains('\n') || source.contains('\r')) {
    throw const FormatException('trace JSON line must contain one record.');
  }
  _rejectDuplicateTopLevelKeys(source);
  try {
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('trace JSON line must be an object.');
    }
    return decodeTraceRecordMap(decoded.cast<String, Object?>());
  } on FormatException {
    rethrow;
  } on Object {
    throw const FormatException('trace JSON line is invalid.');
  }
}

void _rejectDuplicateTopLevelKeys(String source) {
  var i = 0;
  void skipWhitespace() {
    while (i < source.length) {
      final c = source.codeUnitAt(i);
      if (c == 0x20 || c == 0x0A || c == 0x0D || c == 0x09) {
        i++;
      } else {
        break;
      }
    }
  }

  Never reject() {
    throw const FormatException('trace JSON line is invalid.');
  }

  int scanString() {
    final start = i;
    if (i >= source.length || source.codeUnitAt(i) != 0x22) reject();
    i++;
    while (i < source.length) {
      final c = source.codeUnitAt(i);
      if (c == 0x22) {
        i++;
        return start;
      }
      if (c == 0x5C) {
        i++;
        if (i >= source.length) reject();
      } else if (c < 0x20) {
        reject();
      }
      i++;
    }
    reject();
  }

  void skipValue() {
    skipWhitespace();
    if (i >= source.length) reject();
    final c = source.codeUnitAt(i);
    if (c == 0x22) {
      scanString();
      return;
    }
    if (c == 0x7B || c == 0x5B) {
      final stack = <int>[];
      while (i < source.length) {
        final v = source.codeUnitAt(i);
        if (v == 0x22) {
          scanString();
          continue;
        }
        if (v == 0x7B || v == 0x5B) {
          stack.add(v == 0x7B ? 0x7D : 0x5D);
        } else if (v == 0x7D || v == 0x5D) {
          if (stack.isEmpty || stack.removeLast() != v) reject();
          if (stack.isEmpty) {
            i++;
            return;
          }
        }
        i++;
      }
      reject();
    }
    while (i < source.length) {
      final v = source.codeUnitAt(i);
      if (v == 0x2C ||
          v == 0x7D ||
          v == 0x20 ||
          v == 0x0A ||
          v == 0x0D ||
          v == 0x09) {
        return;
      }
      i++;
    }
  }

  skipWhitespace();
  if (i >= source.length || source.codeUnitAt(i) != 0x7B) reject();
  i++;
  skipWhitespace();
  if (i < source.length && source.codeUnitAt(i) == 0x7D) {
    i++;
    skipWhitespace();
    if (i != source.length) reject();
    return;
  }
  final keys = <String>{};
  while (true) {
    skipWhitespace();
    final rawStart = scanString();
    final rawKey = source.substring(rawStart, i);
    String key;
    try {
      final decoded = jsonDecode(rawKey);
      if (decoded is! String) reject();
      key = decoded;
    } on FormatException {
      reject();
    }
    if (!keys.add(key)) {
      throw const FormatException('trace JSON line has a duplicate key.');
    }
    skipWhitespace();
    if (i >= source.length || source.codeUnitAt(i) != 0x3A) reject();
    i++;
    skipValue();
    skipWhitespace();
    if (i >= source.length) reject();
    final sep = source.codeUnitAt(i);
    if (sep == 0x2C) {
      i++;
      continue;
    }
    if (sep == 0x7D) {
      i++;
      skipWhitespace();
      if (i != source.length) reject();
      return;
    }
    reject();
  }
}

/// Maximum metadata records accepted in one in-memory trace batch.
const int maxTraceRecordCount = 2000;

/// Maximum total UTF-8 bytes accepted in one in-memory trace batch.
const int maxTraceRecordTotalBytes = 1048576;

/// Decodes already separated single-line records with bounded count/bytes and
/// strictly increasing event indexes. No file I/O, capture or replay occurs.
List<TraceRecord> decodeTraceRecordJsonLines(Iterable<String> lines) {
  final result = <TraceRecord>[];
  var totalBytes = 0;
  var previousIndex = -1;
  var lineNumber = 0;
  for (final line in lines) {
    lineNumber++;
    if (lineNumber > maxTraceRecordCount) {
      throw const FormatException(
        'trace batch exceeds the record count bound.',
      );
    }
    totalBytes += utf8.encode(line).length;
    if (totalBytes > maxTraceRecordTotalBytes) {
      throw const FormatException('trace batch exceeds the 1 MiB byte bound.');
    }
    TraceRecord record;
    try {
      record = decodeTraceRecordJsonLine(line);
    } on FormatException catch (error) {
      throw FormatException(
        'trace batch record $lineNumber rejected: ${error.message}',
      );
    }
    if (record.index <= previousIndex) {
      throw FormatException(
        'trace batch record $lineNumber has a non-increasing index.',
      );
    }
    previousIndex = record.index;
    result.add(record);
  }
  return List.unmodifiable(result);
}

/// Decodes one already-parsed, untrusted trace map with strict schema checks.
///
/// It performs no JSON parsing, file I/O, capture, persistence or replay.
TraceRecord decodeTraceRecordMap(Map<String, Object?> map) {
  for (final key in map.keys) {
    if (!_fields.contains(key)) {
      throw const FormatException('trace record has an unknown field.');
    }
  }
  if (map['version'] != traceSchemaVersion) {
    throw const FormatException('trace record version is unsupported.');
  }
  final kindKey = map['kind'];
  if (kindKey is! String || kindKey.length > 32) {
    throw const FormatException('trace record kind is missing or invalid.');
  }
  final kind = _kinds[kindKey];
  if (kind == null) {
    throw const FormatException('trace record kind is unsupported.');
  }
  final allowed = _allowedFields[kind]!;
  for (final key in map.keys) {
    if (!allowed.contains(key)) {
      throw const FormatException(
        'trace record field is not allowed for its kind.',
      );
    }
  }
  final index = _requiredInt(map, 'index', min: 0, max: 100000000);
  final timestamp = _timestamp(map);
  final duration = _optionalInt(map, 'duration_ms', max: 3600000);
  final profileId = _optionalString(map, 'profile_id', maxLength: 128);
  final promptProfileId = _optionalString(
    map,
    'prompt_profile_id',
    maxLength: 128,
  );
  final toolName = _optionalString(map, 'tool_name', maxLength: 80);
  final bool? success;
  final rawSuccess = map['success'];
  if (!map.containsKey('success')) {
    success = null;
  } else if (rawSuccess is bool) {
    success = rawSuccess;
  } else {
    throw const FormatException('trace success must be boolean when present.');
  }
  final inputTokens = _optionalInt(map, 'input_tokens', max: 1000000000);
  final outputTokens = _optionalInt(map, 'output_tokens', max: 1000000000);
  final sourceKey = map['token_source'];
  TraceTokenSource? source;
  if (map.containsKey('token_source')) {
    if (sourceKey is! String) {
      throw const FormatException('trace token source is invalid.');
    }
    source = _sources[sourceKey];
    if (source == null) {
      throw const FormatException('trace token source is unsupported.');
    }
  }
  final before = _optionalInt(map, 'before_tokens', max: 1000000000);
  final after = _optionalInt(map, 'after_tokens', max: 1000000000);
  final retained = _optionalInt(map, 'retained_messages', max: 1000000);
  final dropped = _optionalInt(map, 'dropped_messages', max: 1000000);
  if (kind == TraceEventKind.modelUsage && source == null) {
    throw const FormatException('trace modelUsage requires token_source.');
  }
  if (kind == TraceEventKind.toolFinished && success == null) {
    throw const FormatException('trace toolFinished requires success.');
  }
  try {
    return switch (kind) {
      TraceEventKind.modelRequest => TraceRecord.modelRequest(
        index: index,
        profileId: profileId ?? '',
        promptProfileId: promptProfileId ?? '',
        timestamp: timestamp,
      ),
      TraceEventKind.modelUsage => TraceRecord.modelUsage(
        index: index,
        inputTokens: inputTokens ?? -1,
        outputTokens: outputTokens ?? -1,
        source: source ?? TraceTokenSource.localEstimate,
        durationMs: duration,
        timestamp: timestamp,
      ),
      TraceEventKind.toolStarted => TraceRecord.toolStarted(
        index: index,
        toolName: toolName ?? '',
        timestamp: timestamp,
      ),
      TraceEventKind.toolFinished => TraceRecord.toolFinished(
        index: index,
        toolName: toolName ?? '',
        success: success ?? false,
        durationMs: duration,
        timestamp: timestamp,
      ),
      TraceEventKind.compressionDecision => TraceRecord.compressionDecision(
        index: index,
        beforeTokens: before ?? -1,
        afterTokens: after ?? -1,
        retainedMessages: retained ?? -1,
        droppedMessages: dropped ?? -1,
        timestamp: timestamp,
      ),
      TraceEventKind.sessionClosed => TraceRecord.sessionClosed(
        index: index,
        durationMs: duration,
        timestamp: timestamp,
      ),
    };
  } on ArgumentError catch (error) {
    throw FormatException(
      'trace record violates metadata invariants: ${error.message}',
    );
  }
}

int _requiredInt(
  Map<String, Object?> map,
  String key, {
  required int min,
  required int max,
}) {
  final value = map[key];
  if (value is! int || value < min || value > max) {
    throw FormatException('trace $key must be a bounded integer.');
  }
  return value;
}

int? _optionalInt(Map<String, Object?> map, String key, {required int max}) {
  if (!map.containsKey(key)) return null;
  final value = map[key];
  if (value is! int || value < 0 || value > max) {
    throw FormatException('trace $key must be a bounded non-negative integer.');
  }
  return value;
}

String? _optionalString(
  Map<String, Object?> map,
  String key, {
  required int maxLength,
}) {
  if (!map.containsKey(key)) return null;
  final value = map[key];
  if (value is! String || value.length > maxLength) {
    throw FormatException('trace $key must be a bounded string.');
  }
  return value;
}

DateTime? _timestamp(Map<String, Object?> map) {
  if (!map.containsKey('timestamp')) return null;
  final raw = map['timestamp'];
  if (raw is! String || raw.length > 64) {
    throw const FormatException('trace timestamp must be a bounded string.');
  }
  final parsed = DateTime.tryParse(raw);
  if (parsed == null || !parsed.isUtc || !raw.endsWith('Z')) {
    throw const FormatException(
      'trace timestamp must be an ISO-8601 UTC value.',
    );
  }
  return parsed;
}

const Map<TraceEventKind, Set<String>> _allowedFields = {
  TraceEventKind.modelRequest: {
    'version',
    'index',
    'kind',
    'timestamp',
    'profile_id',
    'prompt_profile_id',
  },
  TraceEventKind.modelUsage: {
    'version',
    'index',
    'kind',
    'timestamp',
    'duration_ms',
    'input_tokens',
    'output_tokens',
    'token_source',
  },
  TraceEventKind.toolStarted: {
    'version',
    'index',
    'kind',
    'timestamp',
    'tool_name',
  },
  TraceEventKind.toolFinished: {
    'version',
    'index',
    'kind',
    'timestamp',
    'duration_ms',
    'tool_name',
    'success',
  },
  TraceEventKind.compressionDecision: {
    'version',
    'index',
    'kind',
    'timestamp',
    'before_tokens',
    'after_tokens',
    'retained_messages',
    'dropped_messages',
    'token_source',
  },
  TraceEventKind.sessionClosed: {
    'version',
    'index',
    'kind',
    'timestamp',
    'duration_ms',
  },
};
