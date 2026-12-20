import 'dart:convert';
import 'dart:io';

/// Trusted, process-local project check definitions for languages without a
/// built-in manifest preset.
///
/// Commands come only from the user's process environment. Workspace files
/// (including README/AGENTS) can select which manifest exists, but can never
/// provide a command, arguments, or environment.
const projectChecksEnvironmentKey = 'SLH_PROJECT_CHECKS';

/// Upper bound for the raw JSON value of [projectChecksEnvironmentKey].
const maxProjectChecksConfigChars = 64 * 1024;

const int _maxConfiguredChecks = 64;

final class TrustedProjectCheckSpec {
  const TrustedProjectCheckSpec({
    required this.id,
    required this.kind,
    required this.command,
    this.manifest,
    this.testFilterTemplate,
  });

  final String id;
  final String kind;
  final String command;

  /// Normalized, workspace-relative marker file that must exist before this
  /// check is offered. Null means the check applies whenever configured.
  final String? manifest;

  /// Optional trusted command template for `run_check.test_filter`; contains
  /// exactly one `{filter}` placeholder replaced by a shell-quoted value.
  final String? testFilterTemplate;
}

final class TrustedProjectCheckRegistry {
  TrustedProjectCheckRegistry._({
    required List<TrustedProjectCheckSpec> checks,
    required this.configurationError,
  }) : checks = List.unmodifiable(checks);

  factory TrustedProjectCheckRegistry.fromEnvironment({
    Map<String, String>? environment,
  }) {
    final env = environment ?? Platform.environment;
    final parsed = _parseTrustedProjectChecks(env);
    return TrustedProjectCheckRegistry._(
      checks: parsed.checks,
      configurationError: parsed.error,
    );
  }

  final List<TrustedProjectCheckSpec> checks;
  final String? configurationError;
}

({List<TrustedProjectCheckSpec> checks, String? error})
_parseTrustedProjectChecks(Map<String, String> environment) {
  final raw = _lookupEnvironment(
    environment,
    projectChecksEnvironmentKey,
  )?.trim();
  if (raw == null || raw.isEmpty) {
    return (checks: const <TrustedProjectCheckSpec>[], error: null);
  }
  if (raw.length > maxProjectChecksConfigChars) {
    return (
      checks: const <TrustedProjectCheckSpec>[],
      error:
          '$projectChecksEnvironmentKey exceeds '
          '$maxProjectChecksConfigChars characters.',
    );
  }
  final Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } on FormatException catch (e) {
    return (
      checks: const <TrustedProjectCheckSpec>[],
      error: '$projectChecksEnvironmentKey is not valid JSON: ${e.message}',
    );
  }
  if (decoded is! Map) {
    return (
      checks: const <TrustedProjectCheckSpec>[],
      error: '$projectChecksEnvironmentKey must be a JSON object.',
    );
  }
  final root = decoded.cast<String, Object?>();
  final unknownRoot = root.keys.where((key) => key != 'checks').toList();
  if (unknownRoot.isNotEmpty) {
    return (
      checks: const <TrustedProjectCheckSpec>[],
      error:
          '$projectChecksEnvironmentKey has unknown field(s): '
          '${unknownRoot.join(', ')}.',
    );
  }
  final rawChecks = root['checks'];
  if (rawChecks is! List || rawChecks.isEmpty) {
    return (
      checks: const <TrustedProjectCheckSpec>[],
      error: '$projectChecksEnvironmentKey.checks must be a non-empty list.',
    );
  }
  if (rawChecks.length > _maxConfiguredChecks) {
    return (
      checks: const <TrustedProjectCheckSpec>[],
      error:
          '$projectChecksEnvironmentKey allows at most '
          '$_maxConfiguredChecks checks.',
    );
  }
  final checks = <TrustedProjectCheckSpec>[];
  final ids = <String>{};
  for (var index = 0; index < rawChecks.length; index++) {
    final where = 'checks[$index]';
    final rawCheck = rawChecks[index];
    if (rawCheck is! Map) {
      return (
        checks: const <TrustedProjectCheckSpec>[],
        error: '$where must be a JSON object.',
      );
    }
    final check = rawCheck.cast<String, Object?>();
    final unknown = check.keys.where(
      (key) => !const {
        'id',
        'kind',
        'command',
        'manifest',
        'test_filter_template',
      }.contains(key),
    );
    if (unknown.isNotEmpty) {
      return (
        checks: const <TrustedProjectCheckSpec>[],
        error: '$where has unknown field(s): ${unknown.join(', ')}.',
      );
    }
    final id = check['id'];
    if (id is! String || !RegExp(r'^[a-z][a-z0-9_-]{0,63}$').hasMatch(id)) {
      return (
        checks: const <TrustedProjectCheckSpec>[],
        error:
            '$where.id must be 1-64 lowercase letters, digits, _ or -, '
            'starting with a letter.',
      );
    }
    if (!ids.add(id)) {
      return (
        checks: const <TrustedProjectCheckSpec>[],
        error: 'Duplicate custom project check id: $id.',
      );
    }
    final kind = check['kind'];
    if (kind is! String || !RegExp(r'^[a-z][a-z0-9_-]{0,31}$').hasMatch(kind)) {
      return (
        checks: const <TrustedProjectCheckSpec>[],
        error:
            '$where.kind must be 1-32 lowercase letters, digits, _ or -, '
            'starting with a letter.',
      );
    }
    final rawCommand = check['command'];
    final command = rawCommand is String ? rawCommand.trim() : '';
    if (command.isEmpty ||
        command.length > 4096 ||
        RegExp(r'[\u0000-\u001F\u007F]').hasMatch(command)) {
      return (
        checks: const <TrustedProjectCheckSpec>[],
        error:
            '$where.command must be a non-empty single-line string '
            '(<=4096 chars, no control characters).',
      );
    }
    String? manifest;
    final rawManifest = check['manifest'];
    if (rawManifest != null) {
      if (rawManifest is! String) {
        return (
          checks: const <TrustedProjectCheckSpec>[],
          error: '$where.manifest must be a workspace-relative file path.',
        );
      }
      final normalized = _normalizeManifest(rawManifest);
      if (normalized == null) {
        return (
          checks: const <TrustedProjectCheckSpec>[],
          error:
              '$where.manifest must be a relative file path without '
              'empty, . or .. segments (<=240 chars).',
        );
      }
      manifest = normalized;
    }
    String? testFilterTemplate;
    final rawFilterTemplate = check['test_filter_template'];
    if (rawFilterTemplate != null) {
      if (kind != 'test') {
        return (
          checks: const <TrustedProjectCheckSpec>[],
          error: '$where.test_filter_template requires kind "test".',
        );
      }
      final template = rawFilterTemplate is String
          ? rawFilterTemplate.trim()
          : '';
      if (rawFilterTemplate is! String ||
          template.isEmpty ||
          template.length > 4096 ||
          RegExp(r'[\u0000-\u001F\u007F]').hasMatch(template) ||
          '{filter}'.allMatches(template).length != 1) {
        return (
          checks: const <TrustedProjectCheckSpec>[],
          error:
              '$where.test_filter_template must be a non-empty single-line '
              'string (<=4096 chars) with exactly one {filter} placeholder.',
        );
      }
      testFilterTemplate = template;
    }
    checks.add(
      TrustedProjectCheckSpec(
        id: id,
        kind: kind,
        command: command,
        manifest: manifest,
        testFilterTemplate: testFilterTemplate,
      ),
    );
  }
  return (checks: checks, error: null);
}

String? _normalizeManifest(String raw) {
  final value = raw.trim();
  if (value.isEmpty || value.length > 240) return null;
  if (RegExp(r'[\u0000-\u001F\u007F]').hasMatch(value)) return null;
  final normalized = value.replaceAll('\\', '/');
  if (normalized.startsWith('/') ||
      RegExp(r'^[A-Za-z]:').hasMatch(normalized)) {
    return null;
  }
  final segments = normalized.split('/');
  if (segments.any(
    (segment) => segment.isEmpty || segment == '.' || segment == '..',
  )) {
    return null;
  }
  return segments.join('/');
}

String? _lookupEnvironment(Map<String, String> env, String key) {
  final direct = env[key];
  if (direct != null) return direct;
  for (final entry in env.entries) {
    if (entry.key.toLowerCase() == key.toLowerCase()) return entry.value;
  }
  return null;
}
