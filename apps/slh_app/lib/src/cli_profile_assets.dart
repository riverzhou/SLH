import 'dart:convert';
import 'dart:io';

import 'model_profiles.dart';

/// Resolves the CLI model-profile registry after prompt assets were resolved.
///
/// An explicit [explicitPath] (or `SLH_MODEL_PROFILES`) wins. Otherwise the
/// canonical asset layout places `model_profiles.json` beside the `prompts/`
/// directory that contains the prompt registry.
File resolveCliModelProfilesFile(
  File promptRegistryFile, {
  String? explicitPath,
}) {
  final rawPath = (explicitPath ?? Platform.environment['SLH_MODEL_PROFILES'])
      ?.trim();
  if (rawPath != null && rawPath.isNotEmpty) {
    final file = File(rawPath);
    if (!file.existsSync()) {
      throw const FormatException(
        'Model profile registry file does not exist.',
      );
    }
    return file;
  }
  final promptsDir = promptRegistryFile.parent;
  final candidates = [
    File(
      '${promptsDir.parent.path}${Platform.pathSeparator}model_profiles.json',
    ),
    File('${promptsDir.path}${Platform.pathSeparator}model_profiles.json'),
  ];
  for (final candidate in candidates) {
    if (candidate.existsSync()) return candidate;
  }
  throw const FormatException(
    'Model profile registry not found; set SLH_MODEL_PROFILES or keep '
    'model_profiles.json beside prompt assets.',
  );
}

/// Renders public, single-line profile metadata for the CLI list command.
///
/// Endpoint and credential environment variable names/values are deliberately
/// omitted; this never performs a model request or reads secret values.
String renderCliModelProfileList(ModelProfileRegistry registry) {
  final ordered = registry.profiles.values.toList()
    ..sort((a, b) => a.id.compareTo(b.id));
  final out = StringBuffer()
    ..writeln(
      'Registered model profiles (read-only; no model request, credential '
      'lookup, or network access):',
    );
  for (final profile in ordered) {
    out.writeln(
      '- ${_cliProfileField(profile.id, 96)}: '
      '${_cliProfileField(profile.displayName)} | '
      'gateway=${_cliProfileField(profile.gateway, 32)} | '
      'model=${_cliProfileField(profile.model)} | '
      'prompt=${_cliProfileField(profile.promptProfile, 96)} | '
      'images=${profile.supportsImages ? 'yes' : 'no'}',
    );
  }
  out.writeln('profiles: ${ordered.length}');
  return out.toString();
}

/// Renders the same public profile metadata as sorted, aggregate JSON.
///
/// Fields use the same control-character flattening and length caps as the
/// text list. Endpoint/credential environment names and secret values are
/// omitted; no model, key or network lookup is performed.
String renderCliModelProfileListJson(ModelProfileRegistry registry) {
  final ordered = registry.profiles.values.toList()
    ..sort((a, b) => a.id.compareTo(b.id));
  return '${jsonEncode({
    'schema': 'slh.cli.model_profiles.v1',
    'profiles': [
      for (final profile in ordered) {'id': _cliProfileField(profile.id, 96), 'display_name': _cliProfileField(profile.displayName), 'gateway': _cliProfileField(profile.gateway, 32), 'model': _cliProfileField(profile.model), 'prompt_profile': _cliProfileField(profile.promptProfile, 96), 'images': profile.supportsImages},
    ],
  })}\n';
}

String _cliProfileField(String raw, [int maxLength = 160]) {
  final cleaned = raw
      .replaceAll(RegExp(r'[\x00-\x1F\x7F]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (cleaned.length <= maxLength) return cleaned;
  var end = maxLength - 1;
  final code = cleaned.codeUnitAt(end - 1);
  if (code >= 0xD800 && code <= 0xDBFF) end--;
  return '${cleaned.substring(0, end)}…';
}
