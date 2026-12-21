import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slh_domain/slh_domain.dart';

import '../chat/chat_connection.dart';

/// Non-secret, display-only view of one selectable model profile.
@immutable
final class AppProfileView {
  const AppProfileView({
    required this.id,
    required this.displayName,
    required this.modelName,
    required this.gatewayLabel,
    required this.endpoint,
    required this.hasCredential,
    required this.credentialLabel,
  });

  final String id;
  final String displayName;
  final String modelName;
  final String gatewayLabel;

  /// Configured endpoint URL, or an empty string when not configured yet.
  final String endpoint;
  final bool hasCredential;
  final String credentialLabel;
}

@immutable
final class AppSettingsState {
  const AppSettingsState({
    this.themeMode = ThemeMode.light,
    this.strategyConfig = const ContextStrategyConfig(),
    this.connection,
    this.profiles = const [],
    this.selectedProfileId,
    this.workspaceRoot = '',
    this.recentWorkspaces = const [],
    this.codeEditEnabled = false,
    this.codeObserveEnabled = false,
    this.errorMessage,
    this.persistenceNote,
  });

  final ThemeMode themeMode;
  final ContextStrategyConfig strategyConfig;
  final ChatConnection? connection;
  final List<AppProfileView> profiles;
  final String? selectedProfileId;

  /// Optional workspace path for read-only code mode; persisted locally.
  final String workspaceRoot;

  /// Recently opened workspace roots, newest first; persisted locally.
  final List<String> recentWorkspaces;
  final bool codeEditEnabled;
  final bool codeObserveEnabled;
  final String? errorMessage;
  final String? persistenceNote;

  AppSettingsState copyWith({
    ThemeMode? themeMode,
    ContextStrategyConfig? strategyConfig,
    ChatConnection? connection,
    bool clearConnection = false,
    List<AppProfileView>? profiles,
    String? selectedProfileId,
    bool clearSelectedProfile = false,
    String? workspaceRoot,
    List<String>? recentWorkspaces,
    bool? codeEditEnabled,
    bool? codeObserveEnabled,
    String? errorMessage,
    bool clearError = false,
    String? persistenceNote,
  }) {
    return AppSettingsState(
      themeMode: themeMode ?? this.themeMode,
      strategyConfig: strategyConfig ?? this.strategyConfig,
      connection: clearConnection ? null : connection ?? this.connection,
      profiles: profiles ?? this.profiles,
      selectedProfileId: clearSelectedProfile
          ? null
          : selectedProfileId ?? this.selectedProfileId,
      workspaceRoot: workspaceRoot ?? this.workspaceRoot,
      recentWorkspaces: recentWorkspaces == null
          ? this.recentWorkspaces
          : List.unmodifiable(recentWorkspaces),
      codeEditEnabled: codeEditEnabled ?? this.codeEditEnabled,
      codeObserveEnabled: codeObserveEnabled ?? this.codeObserveEnabled,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      persistenceNote: persistenceNote ?? this.persistenceNote,
    );
  }
}

/// Composition-root bridge for persistent settings and OS-backed secrets.
///
/// The UI never touches files, environment variables, or platform vault APIs
/// directly. The app shell implements this bridge and returns the new
/// [AppSettingsState] after each durable write / connection rebuild.
abstract interface class AppSettingsBackend {
  AppSettingsState get initialState;
  Future<AppSettingsState> setThemeMode(ThemeMode mode);
  Future<AppSettingsState> saveStrategy(ContextStrategyConfig config);
  Future<AppSettingsState> selectProfile(String profileId);
  Future<AppSettingsState> saveProfileConnection(
    String profileId, {
    String? endpoint,
    String? apiKey,
    bool clearStoredCredential = false,
  });
  Future<AppSettingsState> saveWorkspaceRoot(String root);
  Future<AppSettingsState> saveCodeToolSettings({
    required bool editEnabled,
    required bool observeEnabled,
  });
}

final appSettingsBackendProvider = Provider<AppSettingsBackend?>((ref) => null);

final appSettingsProvider =
    NotifierProvider<AppSettingsController, AppSettingsState>(
      AppSettingsController.new,
    );

final class AppSettingsController extends Notifier<AppSettingsState> {
  @override
  AppSettingsState build() =>
      ref.watch(appSettingsBackendProvider)?.initialState ??
      const AppSettingsState();

  Future<void> toggleTheme() async {
    final next = state.themeMode == ThemeMode.dark
        ? ThemeMode.light
        : ThemeMode.dark;
    if (ref.read(appSettingsBackendProvider) == null) {
      state = state.copyWith(themeMode: next);
      return;
    }
    await _apply((backend) => backend.setThemeMode(next));
  }

  Future<void> saveStrategy(ContextStrategyConfig config) async {
    if (ref.read(appSettingsBackendProvider) == null) {
      state = state.copyWith(strategyConfig: config);
      return;
    }
    await _apply((backend) => backend.saveStrategy(config));
  }

  Future<void> selectProfile(String profileId) async {
    await _apply((backend) => backend.selectProfile(profileId));
  }

  Future<void> saveProfileConnection(
    String profileId, {
    String? endpoint,
    String? apiKey,
    bool clearStoredCredential = false,
  }) async {
    await _apply(
      (backend) => backend.saveProfileConnection(
        profileId,
        endpoint: endpoint,
        apiKey: apiKey,
        clearStoredCredential: clearStoredCredential,
      ),
    );
  }

  Future<void> saveWorkspaceRoot(String root) async {
    await _apply((backend) => backend.saveWorkspaceRoot(root));
  }

  Future<void> saveCodeToolSettings({
    required bool editEnabled,
    required bool observeEnabled,
  }) async {
    await _apply(
      (backend) => backend.saveCodeToolSettings(
        editEnabled: editEnabled,
        observeEnabled: observeEnabled,
      ),
    );
  }

  Future<void> _apply(
    Future<AppSettingsState> Function(AppSettingsBackend backend) operation,
  ) async {
    final backend = ref.read(appSettingsBackendProvider);
    if (backend == null) return;
    try {
      state = await operation(backend);
    } on Object catch (error) {
      state = state.copyWith(errorMessage: error.toString());
    }
  }
}
