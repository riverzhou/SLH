import 'dart:convert';

/// Versioned prompt asset. Stable instructions are never interpolated with
/// per-turn data; the summary instructions are reserved for the upstream
/// compaction request only.
final class PromptAssetProfile {
  PromptAssetProfile({
    required this.id,
    required this.version,
    required this.stableInstructions,
    required this.summaryInstructions,
  }) {
    if (id.trim().isEmpty || version < 1) {
      throw const FormatException('Prompt profile id/version is invalid.');
    }
    if (stableInstructions.trim().isEmpty) {
      throw FormatException('Prompt profile $id has empty stableInstructions.');
    }
    if (!summaryInstructions.trimLeft().startsWith(
      'You compress conversations.',
    )) {
      throw FormatException(
        'Prompt profile $id summaryInstructions must start with the '
        'upstream compaction prefix.',
      );
    }
  }

  final String id;
  final int version;
  final String stableInstructions;
  final String summaryInstructions;

  factory PromptAssetProfile.fromJson(Map<String, Object?> json) {
    String string(String key) {
      final value = json[key];
      if (value is! String || value.trim().isEmpty) {
        throw FormatException(
          'Prompt field "$key" must be a non-empty string.',
        );
      }
      return value;
    }

    final version = json['version'];
    if (version is! int) {
      throw const FormatException('Prompt version must be an integer.');
    }
    return PromptAssetProfile(
      id: string('id'),
      version: version,
      stableInstructions: string('stableInstructions'),
      summaryInstructions: string('summaryInstructions'),
    );
  }
}

final class PromptAssetRegistry {
  PromptAssetRegistry(this.profiles) {
    if (profiles.isEmpty) {
      throw const FormatException('Prompt asset registry is empty.');
    }
  }

  final Map<String, PromptAssetProfile> profiles;

  PromptAssetProfile? byId(String id) => profiles[id];

  static PromptAssetRegistry parse(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('Prompt registry root must be an object.');
    }
    if (decoded['schemaVersion'] != 1) {
      throw const FormatException('Unsupported prompt registry schemaVersion.');
    }
    final rawProfiles = decoded['profiles'];
    if (rawProfiles is! List<Object?>) {
      throw const FormatException('Prompt registry needs a profiles array.');
    }
    final profiles = <String, PromptAssetProfile>{};
    for (final raw in rawProfiles) {
      if (raw is! Map<String, Object?>) {
        throw const FormatException('Each prompt profile must be an object.');
      }
      final profile = PromptAssetProfile.fromJson(raw);
      if (profiles.containsKey(profile.id)) {
        throw FormatException('Duplicate prompt profile id: ${profile.id}');
      }
      profiles[profile.id] = profile;
    }
    return PromptAssetRegistry(profiles);
  }
}
