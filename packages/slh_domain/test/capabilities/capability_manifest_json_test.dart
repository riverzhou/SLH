import 'dart:convert';

import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

Map<String, Object?> _valid() => {
  'id': 'json.sample',
  'display_name': 'JSON sample',
  'version': 1,
  'kind': 'custom',
  'description': 'JSON decoder fixture; no plugin is loaded.',
  'allowed_scopes': ['session'],
  'required_permissions': ['read:fixture'],
  'max_prompt_tokens': 20,
  'max_tool_schema_tokens': 10,
  'max_per_turn_calls': 1,
  'max_concurrent_calls': 1,
  'prompt_fragments': [
    {
      'id': 'json.fragment',
      'version': 1,
      'content': 'bounded',
      'token_cost': 5,
    },
  ],
};

void main() {
  test('bounded JSON decoder accepts a complete manifest object', () {
    final manifest = decodeCapabilityManifestJson(jsonEncode(_valid()));
    expect(manifest.id, 'json.sample');
    expect(manifest.kind, CapabilityKind.custom);
    expect(manifest.allowedScopes, {CapabilityScope.session});
    expect(manifest.promptFragments.single.id, 'json.fragment');
    expect(manifest.defaultEnabled, isFalse);
  });

  test('rejects duplicate top and nested keys including escaped aliases', () {
    final valid = jsonEncode(_valid());
    expect(
      () => decodeCapabilityManifestJson(
        '${valid.substring(0, valid.length - 1)}, "id": "second"}',
      ),
      throwsA(isA<FormatException>()),
    );
    final alias = valid.replaceFirst(
      '"display_name"',
      '"display_name": "JSON sample", "display_n\\u0061me"',
    );
    expect(
      () => decodeCapabilityManifestJson(alias),
      throwsA(isA<FormatException>()),
    );
    final nested = jsonEncode(_valid());
    final fragmentAlias = nested.replaceFirst(
      '"content":"bounded"',
      '"content":"bounded","version":1',
    );
    expect(
      () => decodeCapabilityManifestJson(fragmentAlias),
      throwsA(isA<FormatException>()),
    );
  });

  test('enforces JSON byte depth and node bounds', () {
    expect(
      () => decodeCapabilityManifestJson(' ' * 65537),
      throwsA(isA<FormatException>()),
    );
    final tall =
        '${List<String>.filled(17, '[').join()}0${List<String>.filled(17, ']').join()}';
    expect(
      () => decodeCapabilityManifestJson('{"extra":$tall}'),
      throwsA(isA<FormatException>()),
    );
    final wide = '[${List.filled(2000, '0').join(',')}]';
    expect(
      () => decodeCapabilityManifestJson('{"extra":$wide}'),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects malformed JSON wrong roots and trailing content', () {
    for (final raw in [
      '',
      '{',
      '[]',
      'null',
      '"x"',
      '{"id":}',
      '{} trailing',
    ]) {
      expect(
        () => decodeCapabilityManifestJson(raw),
        throwsA(isA<FormatException>()),
        reason: raw,
      );
    }
  });

  test('rejects unpaired surrogates in decoded JSON and maps', () {
    final json = jsonEncode(_valid())
        .replaceFirst('"JSON sample"', '"JSON sample\\uD800"');
    expect(
      () => decodeCapabilityManifestJson(json),
      throwsA(isA<FormatException>()),
    );
    final map = _valid()..['display_name'] = 'JSON sample\uD800';
    expect(
      () => decodeCapabilityManifestMap(map),
      throwsA(isA<FormatException>()),
    );
  });

  test('JSON numbers and booleans still obey strict map types', () {
    final floating = _valid()..['version'] = 1.5;
    final boolean = _valid()..['max_per_turn_calls'] = true;
    for (final map in [floating, boolean]) {
      expect(
        () => decodeCapabilityManifestJson(jsonEncode(map)),
        throwsA(isA<FormatException>()),
      );
    }
  });
}
