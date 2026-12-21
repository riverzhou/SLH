import 'dart:io';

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
