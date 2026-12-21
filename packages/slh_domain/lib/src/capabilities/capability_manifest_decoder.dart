import 'dart:convert';

import 'capability_skeleton.dart';

/// Strictly decodes an already-parsed, untrusted capability manifest map.
///
/// This is intentionally map-only: it performs no JSON parsing, I/O, plugin
/// loading, installation or execution. Unknown fields are rejected rather than
/// silently ignored. Callers must still impose byte/parse limits before
/// producing a map (the future JSON reader owns that boundary).
/// Decodes a bounded JSON manifest string, rejecting duplicate keys before
/// `jsonDecode` can silently collapse them. No I/O, install or execution occurs.
CapabilityManifest decodeCapabilityManifestJson(String source) {
  if (source.length > 65536) {
    throw const FormatException('manifest JSON exceeds the 64 KiB bound.');
  }
  if (utf8.encode(source).length > 65536) {
    throw const FormatException('manifest JSON exceeds the 64 KiB bound.');
  }
  _ManifestJsonShape(source).validate();
  try {
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('manifest JSON must be an object.');
    }
    return decodeCapabilityManifestMap(decoded.cast<String, Object?>());
  } on FormatException {
    rethrow;
  } on Object {
    // Never include raw input or decoder details in a manifest error.
    throw const FormatException('manifest JSON is invalid or out of bounds.');
  }
}

CapabilityManifest decodeCapabilityManifestMap(Map<String, Object?> document) {
  _rejectUnknown(document, _manifestFields, 'manifest');
  final id = _requiredString(document, 'id', maxLength: 64);
  final displayName = _requiredString(document, 'display_name', maxLength: 120);
  final description = _requiredString(document, 'description', maxLength: 2000);
  final version = _requiredInt(document, 'version', min: 1, max: 1000000000);
  final kindName = _requiredString(document, 'kind', maxLength: 32);
  CapabilityKind? kind;
  for (final candidate in CapabilityKind.values) {
    if (candidate.name == kindName) kind = candidate;
  }
  if (kind == null) {
    throw const FormatException(
      'manifest.kind is not a known capability kind.',
    );
  }
  final scopes = _decodeScopes(document);
  final permissions = _decodeStrings(
    document,
    'required_permissions',
    maxItems: 32,
    maxItemLength: 128,
    pattern: RegExp(r'^[a-z][a-z0-9_.:-]{0,127}$'),
    rejectDuplicates: true,
  );
  final limitations = _decodeStrings(
    document,
    'known_limitations',
    maxItems: 20,
    maxItemLength: 500,
  );
  final qualityEvidence = _optionalString(
    document,
    'quality_evidence',
    maxLength: 4000,
  );
  final fragments = _decodeFragments(document);
  try {
    return CapabilityManifest(
      id: id,
      displayName: displayName,
      version: version,
      kind: kind,
      description: description,
      allowedScopes: scopes,
      requiredPermissions: permissions,
      maxPromptTokens: _optionalInt(
        document,
        'max_prompt_tokens',
        defaultValue: 0,
        max: 10000000,
      ),
      maxToolSchemaTokens: _optionalInt(
        document,
        'max_tool_schema_tokens',
        defaultValue: 0,
        max: 10000000,
      ),
      maxPerTurnCalls: _optionalInt(
        document,
        'max_per_turn_calls',
        defaultValue: 0,
        max: 10000,
      ),
      maxConcurrentCalls: _optionalInt(
        document,
        'max_concurrent_calls',
        defaultValue: 0,
        max: 100,
      ),
      maxOutputTokens: _optionalInt(
        document,
        'max_output_tokens',
        defaultValue: 0,
        max: 10000000,
      ),
      promptFragments: fragments,
      qualityEvidence: qualityEvidence,
      knownLimitations: limitations,
    );
  } on ArgumentError catch (error) {
    // Constructor messages are project-authored and never include input values.
    throw FormatException(
      'manifest violates capability invariants: ${error.message}',
    );
  }
}

const Set<String> _manifestFields = {
  'id',
  'display_name',
  'version',
  'kind',
  'description',
  'allowed_scopes',
  'required_permissions',
  'max_prompt_tokens',
  'max_tool_schema_tokens',
  'max_per_turn_calls',
  'max_concurrent_calls',
  'max_output_tokens',
  'prompt_fragments',
  'quality_evidence',
  'known_limitations',
};

const Set<String> _fragmentFields = {'id', 'version', 'content', 'token_cost'};

void _rejectUnknown(
  Map<String, Object?> map,
  Set<String> allowed,
  String label,
) {
  for (final key in map.keys) {
    if (!allowed.contains(key)) {
      throw FormatException('$label has an unknown field.');
    }
  }
}

String _requiredString(
  Map<String, Object?> map,
  String key, {
  required int maxLength,
}) {
  final value = map[key];
  if (value is! String ||
      value.trim().isEmpty ||
      value.length > maxLength ||
      _hasUnpairedSurrogate(value)) {
    throw FormatException(
      '$key must be a non-empty valid string within its bound.',
    );
  }
  return value;
}

String _optionalString(
  Map<String, Object?> map,
  String key, {
  required int maxLength,
}) {
  final value = map[key];
  if (value == null) return '';
  if (value is! String ||
      value.length > maxLength ||
      _hasUnpairedSurrogate(value)) {
    throw FormatException('$key must be a bounded valid string.');
  }
  return value;
}

int _requiredInt(
  Map<String, Object?> map,
  String key, {
  required int min,
  required int max,
}) {
  final value = map[key];
  if (value is! int || value < min || value > max) {
    throw FormatException('$key must be an integer within its bound.');
  }
  return value;
}

int _optionalInt(
  Map<String, Object?> map,
  String key, {
  required int defaultValue,
  required int max,
}) {
  if (!map.containsKey(key)) return defaultValue;
  final value = map[key];
  if (value is! int || value < 0 || value > max) {
    throw FormatException('$key must be a bounded non-negative integer.');
  }
  return value;
}

List<CapabilityScope> _decodeScopes(Map<String, Object?> document) {
  final raw = document['allowed_scopes'];
  if (raw is! List ||
      raw.isEmpty ||
      raw.length > CapabilityScope.values.length) {
    throw const FormatException(
      'allowed_scopes must be a bounded non-empty list.',
    );
  }
  final result = <CapabilityScope>{};
  for (final item in raw) {
    if (item is! String) {
      throw const FormatException('allowed_scopes entries must be strings.');
    }
    CapabilityScope? scope;
    for (final candidate in CapabilityScope.values) {
      if (candidate.name == item) scope = candidate;
    }
    if (scope == null || !result.add(scope)) {
      throw const FormatException(
        'allowed_scopes has an unknown or duplicate entry.',
      );
    }
  }
  return result.toList(growable: false);
}

List<String> _decodeStrings(
  Map<String, Object?> document,
  String key, {
  required int maxItems,
  required int maxItemLength,
  RegExp? pattern,
  bool rejectDuplicates = false,
}) {
  final raw = document[key];
  if (raw == null) return const [];
  if (raw is! List || raw.length > maxItems) {
    throw FormatException('$key must be a bounded list.');
  }
  final seen = <String>{};
  final result = <String>[];
  for (final item in raw) {
    if (item is! String ||
        item.isEmpty ||
        item.length > maxItemLength ||
        _hasUnpairedSurrogate(item) ||
        (pattern != null && !pattern.hasMatch(item)) ||
        (rejectDuplicates && !seen.add(item))) {
      throw FormatException('$key has an invalid or duplicate entry.');
    }
    result.add(item);
  }
  return result;
}

List<CapabilityPromptFragment> _decodeFragments(Map<String, Object?> document) {
  final raw = document['prompt_fragments'];
  if (raw == null) return const [];
  if (raw is! List || raw.length > 32) {
    throw const FormatException('prompt_fragments must be a bounded list.');
  }
  final result = <CapabilityPromptFragment>[];
  for (final item in raw) {
    if (item is! Map<String, Object?>) {
      throw const FormatException('prompt_fragments entries must be maps.');
    }
    _rejectUnknown(item, _fragmentFields, 'prompt_fragment');
    result.add(
      CapabilityPromptFragment(
        id: _requiredString(item, 'id', maxLength: 64),
        version: _requiredInt(item, 'version', min: 1, max: 1000000000),
        content: _requiredString(item, 'content', maxLength: 8000),
        tokenCost: _requiredInt(item, 'token_cost', min: 1, max: 10000000),
      ),
    );
  }
  return result;
}

bool _hasUnpairedSurrogate(String value) {
  for (var i = 0; i < value.length; i++) {
    final unit = value.codeUnitAt(i);
    if (unit >= 0xD800 && unit <= 0xDBFF) {
      if (i + 1 >= value.length) return true;
      final next = value.codeUnitAt(i + 1);
      if (next < 0xDC00 || next > 0xDFFF) return true;
      i++;
    } else if (unit >= 0xDC00 && unit <= 0xDFFF) {
      return true;
    }
  }
  return false;
}

final class _ManifestJsonShape {
  _ManifestJsonShape(this.source);
  final String source;
  int index = 0;
  int nodes = 0;

  void validate() {
    _skipWhitespace();
    _value(1);
    _skipWhitespace();
    if (index != source.length) {
      throw const FormatException('manifest JSON has trailing content.');
    }
  }

  void _value(int depth) {
    if (depth > 16) {
      throw const FormatException('manifest JSON exceeds the depth bound.');
    }
    if (++nodes > 2000) {
      throw const FormatException('manifest JSON exceeds the node bound.');
    }
    _skipWhitespace();
    if (index >= source.length) {
      throw const FormatException('manifest JSON is truncated.');
    }
    final unit = source.codeUnitAt(index);
    if (unit == 0x7B) {
      _object(depth);
    } else if (unit == 0x5B) {
      _array(depth);
    } else if (unit == 0x22) {
      _stringToken();
    } else {
      _primitiveToken();
    }
  }

  void _object(int depth) {
    index++;
    _skipWhitespace();
    if (_take(0x7D)) return;
    final keys = <String>{};
    while (true) {
      _skipWhitespace();
      if (index >= source.length || source.codeUnitAt(index) != 0x22) {
        throw const FormatException('manifest JSON object key is invalid.');
      }
      final rawKey = _stringToken();
      String decodedKey;
      try {
        final decoded = jsonDecode(rawKey);
        if (decoded is! String) throw const FormatException('bad key');
        decodedKey = decoded;
      } on Object {
        throw const FormatException('manifest JSON object key is invalid.');
      }
      if (!keys.add(decodedKey)) {
        throw const FormatException('manifest JSON has a duplicate key.');
      }
      _skipWhitespace();
      if (!_take(0x3A)) {
        throw const FormatException('manifest JSON object is missing a colon.');
      }
      _value(depth + 1);
      _skipWhitespace();
      if (_take(0x7D)) return;
      if (!_take(0x2C)) {
        throw const FormatException(
          'manifest JSON object separator is invalid.',
        );
      }
      _skipWhitespace();
    }
  }

  void _array(int depth) {
    index++;
    _skipWhitespace();
    if (_take(0x5D)) return;
    while (true) {
      _value(depth + 1);
      _skipWhitespace();
      if (_take(0x5D)) return;
      if (!_take(0x2C)) {
        throw const FormatException(
          'manifest JSON array separator is invalid.',
        );
      }
      _skipWhitespace();
    }
  }

  String _stringToken() {
    final start = index;
    index++;
    while (index < source.length) {
      final unit = source.codeUnitAt(index);
      if (unit == 0x22) {
        index++;
        return source.substring(start, index);
      }
      if (unit == 0x5C) {
        index++;
        if (index >= source.length) {
          throw const FormatException(
            'manifest JSON string escape is truncated.',
          );
        }
        final escaped = source.codeUnitAt(index);
        if (escaped == 0x75) {
          if (index + 4 >= source.length) {
            throw const FormatException(
              'manifest JSON unicode escape is truncated.',
            );
          }
          for (var j = 1; j <= 4; j++) {
            final digit = source.codeUnitAt(index + j);
            final valid =
                (digit >= 0x30 && digit <= 0x39) ||
                (digit >= 0x61 && digit <= 0x66) ||
                (digit >= 0x41 && digit <= 0x46);
            if (!valid) {
              throw const FormatException(
                'manifest JSON unicode escape is invalid.',
              );
            }
          }
          index += 4;
        } else if (!const [
          0x22,
          0x5C,
          0x2F,
          0x62,
          0x66,
          0x6E,
          0x72,
          0x74,
        ].contains(escaped)) {
          throw const FormatException(
            'manifest JSON string escape is invalid.',
          );
        }
        index++;
        continue;
      }
      if (unit < 0x20) {
        throw const FormatException('manifest JSON string control is invalid.');
      }
      index++;
    }
    throw const FormatException('manifest JSON string is unterminated.');
  }

  void _primitiveToken() {
    final start = index;
    while (index < source.length) {
      final unit = source.codeUnitAt(index);
      if (unit == 0x2C || unit == 0x5D || unit == 0x7D || _isWhitespace(unit)) {
        break;
      }
      index++;
    }
    if (index == start) {
      throw const FormatException('manifest JSON value is invalid.');
    }
  }

  void _skipWhitespace() {
    while (index < source.length && _isWhitespace(source.codeUnitAt(index))) {
      index++;
    }
  }

  bool _take(int expected) {
    if (index < source.length && source.codeUnitAt(index) == expected) {
      index++;
      return true;
    }
    return false;
  }

  static bool _isWhitespace(int unit) =>
      unit == 0x20 || unit == 0x09 || unit == 0x0A || unit == 0x0D;
}
