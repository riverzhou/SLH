import 'dart:convert';

import 'package:slh_domain/slh_domain.dart';

/// Versioned runtime model profile loaded from `assets/model_profiles.json`.
///
/// Profiles contain public model identifiers and names of environment
/// variables only. Real endpoints and credentials never enter this object or
/// the asset file.
final class ModelProfile {
  ModelProfile({
    required this.id,
    required this.displayName,
    required this.gateway,
    required this.baseUrlEnv,
    required this.model,
    required this.credentialEnv,
    required this.contextWindow,
    required this.maxOutputTokens,
    required this.promptProfile,
    required this.reasoningEffort,
    required this.thinkingEnabled,
    this.supportsImages = false,
    required this.subagentsEnabled,
    required this.allowPrivateHttp,
    required this.strategyDefaults,
  }) {
    if (id.trim().isEmpty || displayName.trim().isEmpty) {
      throw const FormatException('Profile id and displayName are required.');
    }
    if (gateway != 'openai' && gateway != 'anthropic') {
      throw FormatException('Unsupported gateway in profile $id: $gateway');
    }
    if (baseUrlEnv.trim().isEmpty ||
        model.trim().isEmpty ||
        credentialEnv.trim().isEmpty ||
        promptProfile.trim().isEmpty) {
      throw FormatException('Profile $id is missing required string fields.');
    }
    if (contextWindow <= 0 || maxOutputTokens < 0) {
      throw FormatException('Profile $id has invalid token limits.');
    }
    if (reasoningEffort != null &&
        !const [
          'none',
          'low',
          'medium',
          'high',
          'xhigh',
        ].contains(reasoningEffort)) {
      throw FormatException(
        'Profile $id has unsupported reasoningEffort: $reasoningEffort',
      );
    }
    // Budget validates the actual window/reservation relationship.
    Budget(contextWindow: contextWindow, maxOutputTokens: maxOutputTokens);
  }

  final String id;
  final String displayName;
  final String gateway;

  /// Environment variable holding the endpoint; never a literal URL.
  final String baseUrlEnv;
  final String model;

  /// Environment variable holding the credential; never a literal key.
  final String credentialEnv;
  final int contextWindow;
  final int maxOutputTokens;

  /// Versioned prompt profile id (for example `cloud_strong.v1`).
  final String promptProfile;
  final String? reasoningEffort;
  final bool thinkingEnabled;
  final bool supportsImages;
  final bool subagentsEnabled;
  final bool allowPrivateHttp;
  final ContextStrategyConfig strategyDefaults;

  factory ModelProfile.fromJson(Map<String, Object?> json) {
    String string(String key) {
      final value = json[key];
      if (value is! String || value.trim().isEmpty) {
        throw FormatException(
          'Profile field "$key" must be a non-empty string.',
        );
      }
      return value.trim();
    }

    int integer(String key) {
      final value = json[key];
      if (value is! int) {
        throw FormatException('Profile field "$key" must be an integer.');
      }
      return value;
    }

    bool boolean(String key) {
      final value = json[key];
      if (value is! bool) {
        throw FormatException('Profile field "$key" must be a boolean.');
      }
      return value;
    }

    final id = string('id');
    final rawEffort = json['reasoningEffort'];
    if (rawEffort != null && rawEffort is! String) {
      throw FormatException('Profile $id reasoningEffort must be string/null.');
    }
    final effortText = rawEffort is String ? rawEffort.trim() : null;
    final rawStrategy = json['strategyDefaults'];
    if (rawStrategy is! Map<String, Object?>) {
      throw FormatException('Profile $id strategyDefaults must be an object.');
    }
    final rawTruncation = rawStrategy['toolOutputTruncation'];
    if (rawTruncation is! Map<String, Object?>) {
      throw FormatException(
        'Profile $id toolOutputTruncation must be an object.',
      );
    }
    final ratio = rawStrategy['summaryThresholdRatio'];
    if (ratio is! num || ratio <= 0 || ratio > 1) {
      throw FormatException(
        'Profile $id summaryThresholdRatio must be in (0, 1].',
      );
    }
    final keep = rawStrategy['keepRecentMessages'];
    if (keep is! int || keep < 1 || keep > 1000) {
      throw FormatException('Profile $id keepRecentMessages is invalid.');
    }
    final maxChars = rawTruncation['maxCharacters'];
    if (maxChars is! int || maxChars < 256) {
      throw FormatException('Profile $id toolOutputTruncation is invalid.');
    }
    final rolling = rawStrategy['rollingSummaryEnabled'];
    final truncationEnabled = rawTruncation['enabled'];
    final supportsImages = json['supportsImages'] ?? false;
    if (rolling is! bool || truncationEnabled is! bool) {
      throw FormatException('Profile $id strategy switches must be booleans.');
    }
    if (supportsImages is! bool) {
      throw FormatException('Profile $id supportsImages must be a boolean.');
    }
    return ModelProfile(
      id: id,
      displayName: string('displayName'),
      gateway: string('gateway').toLowerCase(),
      baseUrlEnv: string('baseUrlEnv'),
      model: string('model'),
      credentialEnv: string('credentialEnv'),
      contextWindow: integer('contextWindow'),
      maxOutputTokens: integer('maxOutputTokens'),
      promptProfile: string('promptProfile'),
      reasoningEffort: effortText == null || effortText.isEmpty
          ? null
          : effortText.toLowerCase(),
      thinkingEnabled: boolean('thinkingEnabled'),
      supportsImages: supportsImages,
      subagentsEnabled: boolean('subagentsEnabled'),
      allowPrivateHttp: boolean('allowPrivateHttp'),
      strategyDefaults: ContextStrategyConfig(
        rollingSummaryEnabled: rolling,
        summaryThresholdRatio: ratio.toDouble(),
        keepRecentMessages: keep,
        toolOutputTruncation: ToolOutputTruncationPolicy(
          enabled: truncationEnabled,
          maxCharacters: maxChars,
        ),
      ),
    );
  }
}

/// Parsed asset registry. Unknown profile ids are never silently accepted.
final class ModelProfileRegistry {
  ModelProfileRegistry(this.profiles) {
    if (profiles.isEmpty) {
      throw const FormatException('Model profile registry is empty.');
    }
  }

  final Map<String, ModelProfile> profiles;

  ModelProfile? byId(String id) => profiles[id];

  static ModelProfileRegistry parse(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('Profile registry root must be an object.');
    }
    if (decoded['schemaVersion'] != 1) {
      throw const FormatException(
        'Unsupported profile registry schemaVersion.',
      );
    }
    final rawProfiles = decoded['profiles'];
    if (rawProfiles is! List<Object?>) {
      throw const FormatException('Profile registry needs a profiles array.');
    }
    final result = <String, ModelProfile>{};
    for (final raw in rawProfiles) {
      if (raw is! Map<String, Object?>) {
        throw const FormatException('Each profile must be an object.');
      }
      final profile = ModelProfile.fromJson(raw);
      if (result.containsKey(profile.id)) {
        throw FormatException('Duplicate profile id: ${profile.id}');
      }
      result[profile.id] = profile;
    }
    return ModelProfileRegistry(result);
  }
}
