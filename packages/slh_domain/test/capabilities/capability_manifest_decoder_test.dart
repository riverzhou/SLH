import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

Map<String, Object?> _valid() => {
  'id': 'sample.plugin',
  'display_name': 'Sample plugin',
  'version': 2,
  'kind': 'mcp',
  'description': 'Manifest-only fixture; never loaded as a plugin.',
  'allowed_scopes': ['session', 'profile'],
  'required_permissions': ['read:tool.output', 'network:disabled'],
  'max_prompt_tokens': 300,
  'max_tool_schema_tokens': 200,
  'max_per_turn_calls': 4,
  'max_concurrent_calls': 1,
  'max_output_tokens': 500,
  'prompt_fragments': [
    {
      'id': 'sample.hint.v1',
      'version': 1,
      'content': 'A bounded test fragment.',
      'token_cost': 40,
    },
  ],
  'quality_evidence': 'Map-only fixture evidence, not a plugin run.',
  'known_limitations': ['No execution or installation.'],
};

void main() {
  test(
    'strict map decoder accepts a complete manifest without executing it',
    () {
      final manifest = decodeCapabilityManifestMap(_valid());
      expect(manifest.id, 'sample.plugin');
      expect(manifest.displayName, 'Sample plugin');
      expect(manifest.version, 2);
      expect(manifest.kind, CapabilityKind.mcp);
      expect(manifest.allowedScopes, {
        CapabilityScope.profile,
        CapabilityScope.session,
      });
      expect(manifest.requiredPermissions, [
        'read:tool.output',
        'network:disabled',
      ]);
      expect(manifest.maxPromptTokens, 300);
      expect(manifest.maxToolSchemaTokens, 200);
      expect(manifest.maxPerTurnCalls, 4);
      expect(manifest.maxConcurrentCalls, 1);
      expect(manifest.maxOutputTokens, 500);
      expect(manifest.promptFragments.single.id, 'sample.hint.v1');
      expect(manifest.promptFragments.single.tokenCost, 40);
      expect(manifest.qualityEvidence, contains('not a plugin run'));
      expect(manifest.knownLimitations, ['No execution or installation.']);
      expect(manifest.defaultEnabled, isFalse);
    },
  );

  test('minimal manifest gets safe optional defaults', () {
    final manifest = decodeCapabilityManifestMap({
      'id': 'minimal.sample',
      'display_name': 'Minimal',
      'version': 1,
      'kind': 'custom',
      'description': 'No optional fields.',
      'allowed_scopes': ['task'],
    });
    expect(manifest.requiredPermissions, isEmpty);
    expect(manifest.promptFragments, isEmpty);
    expect(manifest.qualityEvidence, '');
    expect(manifest.knownLimitations, isEmpty);
    expect(manifest.maxOutputTokens, 0);
    expect(manifest.defaultEnabled, isFalse);
  });

  test('rejects unknown fields at manifest and fragment level', () {
    final top = _valid()..['install_script'] = 'must-not-be-accepted';
    expect(
      () => decodeCapabilityManifestMap(top),
      throwsA(isA<FormatException>()),
    );
    final fragment = _valid();
    ((fragment['prompt_fragments'] as List).single as Map)['command'] = 'x';
    expect(
      () => decodeCapabilityManifestMap(fragment),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects malformed required strings integers kinds and scopes', () {
    for (final patch in <Map<String, Object?>>[
      {'id': ''},
      {'id': 'x' * 65},
      {'display_name': ' '},
      {'version': true},
      {'version': 0},
      {'kind': 'futureMagic'},
      {'allowed_scopes': []},
      {
        'allowed_scopes': ['session', 'session'],
      },
      {
        'allowed_scopes': ['root'],
      },
      {
        'required_permissions': ['Bad Permission'],
      },
      {
        'required_permissions': ['read:x', 'read:x'],
      },
      {
        'known_limitations': ['x' * 501],
      },
    ]) {
      final input = _valid()..addAll(patch);
      expect(
        () => decodeCapabilityManifestMap(input),
        throwsA(isA<FormatException>()),
        reason: '$patch',
      );
    }
  });

  test('rejects invalid budgets and aggregate prompt invariants', () {
    for (final value in <Object?>[null, -1, true, 1.5, 10000001]) {
      final input = _valid()..['max_prompt_tokens'] = value;
      expect(
        () => decodeCapabilityManifestMap(input),
        throwsA(isA<FormatException>()),
      );
    }
    final tooLow = _valid()..['max_prompt_tokens'] = 39;
    expect(
      () => decodeCapabilityManifestMap(tooLow),
      throwsA(isA<FormatException>()),
    );
    final tooConcurrent = _valid()..['max_concurrent_calls'] = 101;
    expect(
      () => decodeCapabilityManifestMap(tooConcurrent),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects malformed or duplicate prompt fragments', () {
    final fragment = (_valid()['prompt_fragments'] as List).single as Map;
    for (final field in ['id', 'version', 'content', 'token_cost']) {
      final input = _valid();
      final copy = Map<String, Object?>.of(
        ((input['prompt_fragments'] as List).single as Map)
            .cast<String, Object?>(),
      )..remove(field);
      input['prompt_fragments'] = [copy];
      expect(
        () => decodeCapabilityManifestMap(input),
        throwsA(isA<FormatException>()),
      );
    }
    final duplicate = _valid();
    duplicate['prompt_fragments'] = [
      {...fragment.cast<String, Object?>()},
      {...fragment.cast<String, Object?>()},
    ];
    expect(
      () => decodeCapabilityManifestMap(duplicate),
      throwsA(isA<FormatException>()),
    );
    final notMap = _valid()..['prompt_fragments'] = ['raw'];
    expect(
      () => decodeCapabilityManifestMap(notMap),
      throwsA(isA<FormatException>()),
    );
  });

  test('enforces collection and field length bounds', () {
    final permissions = _valid()
      ..['required_permissions'] = [for (var i = 0; i < 33; i++) 'read:p$i'];
    expect(
      () => decodeCapabilityManifestMap(permissions),
      throwsA(isA<FormatException>()),
    );
    final fragmentContent = _valid();
    (((fragmentContent['prompt_fragments'] as List).single as Map))['content'] =
        'x' * 8001;
    expect(
      () => decodeCapabilityManifestMap(fragmentContent),
      throwsA(isA<FormatException>()),
    );
    final tooMany = _valid()..['known_limitations'] = List.filled(21, 'limit');
    expect(
      () => decodeCapabilityManifestMap(tooMany),
      throwsA(isA<FormatException>()),
    );
    final evidence = _valid()..['quality_evidence'] = 'x' * 4001;
    expect(
      () => decodeCapabilityManifestMap(evidence),
      throwsA(isA<FormatException>()),
    );
  });
}
