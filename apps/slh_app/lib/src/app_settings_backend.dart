import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_app/src/chat_bootstrap.dart';
import 'package:slh_app/src/local_settings_store.dart';
import 'package:slh_app/src/model_profiles.dart';
import 'package:slh_app/src/prompt_assets.dart';
import 'package:slh_app/src/secret_vault.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:slh_ui/slh_ui.dart';

/// Owns persisted preferences, the OS-backed credential vault, and the active
/// real [ChatConnection]. UI talks only to the [AppSettingsBackend] contract.
final class PersistentAppSettingsBackend implements AppSettingsBackend {
  PersistentAppSettingsBackend._({
    required this.store,
    required this.vault,
    required this._profiles,
    required this._promptAssets,
    required Map<String, String> environment,
  }) : _baseEnv = Map<String, String>.of(environment);

  static Future<PersistentAppSettingsBackend> load({
    required LocalSettingsStore store,
    required SecretVault vault,
    ModelProfileRegistry? profiles,
    PromptAssetRegistry? promptAssets,
    Map<String, String>? environment,
  }) async {
    final backend = PersistentAppSettingsBackend._(
      store: store,
      vault: vault,
      profiles: profiles,
      promptAssets: promptAssets,
      environment: environment ?? Platform.environment,
    );
    await backend._restore();
    return backend;
  }

  final LocalSettingsStore store;
  final SecretVault vault;
  final ModelProfileRegistry? _profiles;
  final PromptAssetRegistry? _promptAssets;
  final Map<String, String> _baseEnv;
  final Map<String, String> _endpoints = {};
  final Map<String, String> _apiKeys = {};
  String? _theme = 'light';
  String? _selectedProfileId;
  String _workspaceRoot = '';
  List<String> _recentWorkspaces = [];
  bool _codeEditEnabled = false;
  bool _codeObserveEnabled = false;
  ContextStrategyConfig? _strategy;
  ChatConnection? _connection;
  List<SlhAgentTool> _pluginTools = const [];
  SlhInputApprovalBroker? _pluginApprovalBroker;
  String? _lastError;
  late AppSettingsState _state;

  @override
  AppSettingsState get initialState => _state;

  /// Attach locally discovered plugin tools (for example MCP) after the
  /// composition root has loaded their manifests. Rebuilds the connection so
  /// the next request exposes them; no conversation/history is persisted here.
  void attachPluginTools({
    required List<SlhAgentTool> tools,
    SlhInputApprovalBroker? approvalBroker,
  }) {
    _pluginTools = List.unmodifiable(tools);
    _pluginApprovalBroker = approvalBroker;
    _swapConnection(_buildConnection());
    _refresh();
  }

  Future<void> _restore() async {
    final saved = store.load();
    final theme = saved['theme'];
    _theme = theme == 'dark' ? 'dark' : 'light';
    final rawStrategy = saved['strategy'];
    if (rawStrategy is Map<String, Object?>) {
      _strategy = _decodeStrategy(rawStrategy);
    }
    final rawEndpoints = saved['endpoints'];
    if (rawEndpoints is Map<String, Object?>) {
      for (final entry in rawEndpoints.entries) {
        if (entry.value is String) {
          _endpoints[entry.key] = entry.value! as String;
        }
      }
    }
    final savedProfile = saved['selectedProfileId'];
    if (savedProfile is String && _profiles?.byId(savedProfile) != null) {
      _selectedProfileId = savedProfile;
    }
    final savedWorkspace = saved['workspaceRoot'];
    if (savedWorkspace is String) _workspaceRoot = savedWorkspace.trim();
    if (_workspaceRoot.isEmpty) {
      _workspaceRoot = _baseEnv['SLH_WORKSPACE']?.trim() ?? '';
    }
    final rawRecent = saved['recentWorkspaces'];
    if (rawRecent is List) {
      final seen = <String>{};
      _recentWorkspaces = [
        for (final value in rawRecent)
          if (value is String && value.trim().isNotEmpty)
            if (seen.add(value.trim())) value.trim(),
      ].take(10).toList();
    }
    if (_workspaceRoot.isNotEmpty &&
        !_recentWorkspaces.contains(_workspaceRoot)) {
      _recentWorkspaces = [
        _workspaceRoot,
        ..._recentWorkspaces,
      ].take(10).toList();
    }
    final savedEdit = saved['codeEditEnabled'];
    if (savedEdit is bool) {
      _codeEditEnabled = savedEdit;
    } else {
      final mode = (_baseEnv['SLH_CODE_MODE'] ?? '').trim().toLowerCase();
      _codeEditEnabled = mode == 'edit' || mode == 'write' || mode == 'full';
    }
    final savedObserve = saved['codeObserveEnabled'];
    if (savedObserve is bool) {
      _codeObserveEnabled = savedObserve && _codeEditEnabled;
    } else {
      _codeObserveEnabled =
          _codeEditEnabled && _envFlag(_baseEnv['SLH_OBSERVE']);
    }
    for (final profile
        in _profiles?.profiles.values ?? const <ModelProfile>[]) {
      try {
        final key = await vault.read(profile.id);
        if (key != null && key.isNotEmpty) _apiKeys[profile.id] = key;
      } on Object {
        // Unreadable vault entries must not crash startup or leak ciphertext.
        _lastError = '已保存的密钥无法读取；请重新输入。';
      }
    }
    // Environment SLH_PROFILE is only the initial selection when the user has
    // not explicitly selected and persisted a profile in the UI yet.
    final envProfile = _baseEnv['SLH_PROFILE']?.trim();
    if (_selectedProfileId == null &&
        envProfile != null &&
        _profiles?.byId(envProfile) != null) {
      _selectedProfileId = envProfile;
    }
    _connection = _buildConnection();
    _strategy ??= _connection?.strategyConfig ?? const ContextStrategyConfig();
    _state = _snapshot();
  }

  ContextStrategyConfig? _decodeStrategy(Map<String, Object?> raw) {
    final truncation = raw['toolOutputTruncation'];
    if (truncation is! Map<String, Object?>) return null;
    final rolling = raw['rollingSummaryEnabled'];
    final ratio = raw['summaryThresholdRatio'];
    final keep = raw['keepRecentMessages'];
    final truncEnabled = truncation['enabled'];
    final maxChars = truncation['maxCharacters'];
    if (rolling is! bool ||
        ratio is! num ||
        keep is! int ||
        truncEnabled is! bool ||
        maxChars is! int) {
      return null;
    }
    try {
      return ContextStrategyConfig(
        rollingSummaryEnabled: rolling,
        summaryThresholdRatio: ratio.toDouble(),
        keepRecentMessages: keep,
        toolOutputTruncation: ToolOutputTruncationPolicy(
          enabled: truncEnabled,
          maxCharacters: maxChars,
        ),
      );
    } on Object {
      return null;
    }
  }

  Map<String, Object?> _encodeStrategy(ContextStrategyConfig config) => {
    'rollingSummaryEnabled': config.rollingSummaryEnabled,
    'summaryThresholdRatio': config.summaryThresholdRatio,
    'keepRecentMessages': config.keepRecentMessages,
    'toolOutputTruncation': {
      'enabled': config.toolOutputTruncation.enabled,
      'maxCharacters': config.toolOutputTruncation.maxCharacters,
    },
  };

  Map<String, Object?> _settingsJson() => {
    'version': 1,
    'theme': _theme,
    'selectedProfileId': _selectedProfileId,
    'workspaceRoot': _workspaceRoot,
    'recentWorkspaces': _recentWorkspaces,
    'codeEditEnabled': _codeEditEnabled,
    'codeObserveEnabled': _codeObserveEnabled,
    'endpoints': _endpoints,
    if (_strategy != null) 'strategy': _encodeStrategy(_strategy!),
  };

  void _persist() {
    try {
      store.save(_settingsJson());
    } on Object catch (error) {
      _lastError = '设置保存失败：$error';
    }
  }

  bool _hasEnvCredential(ModelProfile profile) {
    final raw = _baseEnv[profile.credentialEnv]?.trim();
    if (raw != null && raw.isNotEmpty) return true;
    if (profile.gateway == 'openai') {
      final openAi = _baseEnv['OPENAI_API_KEY']?.trim();
      if (openAi != null && openAi.isNotEmpty) return true;
    }
    return false;
  }

  String _endpointFor(ModelProfile profile) {
    final stored = _endpoints[profile.id]?.trim();
    if (stored != null && stored.isNotEmpty) return stored;
    return _baseEnv[profile.baseUrlEnv]?.trim() ?? '';
  }

  ChatConnection? _buildConnection() {
    final profileId = _selectedProfileId;
    if (profileId == null) {
      // Legacy env-only behavior, preserved when no profile has been selected.
      final env = <String, String>{..._baseEnv};
      if (_workspaceRoot.isNotEmpty) {
        env['SLH_WORKSPACE'] = _workspaceRoot;
      } else {
        env.remove('SLH_WORKSPACE');
      }
      env.remove('SLH_CODE_MODE');
      env.remove('SLH_OBSERVE');
      if (_codeEditEnabled) env['SLH_CODE_MODE'] = 'edit';
      if (_codeObserveEnabled) env['SLH_OBSERVE'] = '1';
      return chatConnectionFromEnvironment(
        env,
        profiles: _profiles,
        promptAssets: _promptAssets,
        extraTools: _pluginTools,
        extraApprovalBroker: _pluginApprovalBroker,
      );
    }
    final profile = _profiles?.byId(profileId);
    if (profile == null || _promptAssets == null) return null;
    final endpoint = _endpointFor(profile);
    if (endpoint.isEmpty) return null;
    final baseApiKey = _baseEnv['SLH_API_KEY']?.trim();
    final env = <String, String>{..._baseEnv};
    // Once the user chooses a profile in the UI, the profile and persisted
    // overrides define the connection; legacy conflicting env switches do not
    // silently override that choice. Credentials still fall back to env.
    for (final key in const [
      'SLH_PROVIDER',
      'SLH_MODEL',
      'SLH_BASE_URL',
      'SLH_CONTEXT_WINDOW',
      'SLH_MAX_OUTPUT_TOKENS',
      'SLH_THINKING',
      'SLH_REASONING_EFFORT',
      'SLH_SUBAGENTS',
      'SLH_ALLOW_PRIVATE_HTTP',
      'SLH_SYSTEM_PROMPT',
      'SLH_SUMMARY',
      'SLH_SUMMARY_THRESHOLD',
      'SLH_SUMMARY_KEEP',
      'SLH_TOOL_TRUNC',
      'SLH_TOOL_MAX_CHARS',
      'SLH_API_KEY',
      'SLH_WORKSPACE',
      'SLH_CODE_READONLY',
      'SLH_CODE_MODE',
      'SLH_OBSERVE',
    ]) {
      env.remove(key);
    }
    env['SLH_PROFILE'] = profileId;
    env[profile.baseUrlEnv] = endpoint;
    if (_workspaceRoot.isNotEmpty) env['SLH_WORKSPACE'] = _workspaceRoot;
    if (_codeEditEnabled) env['SLH_CODE_MODE'] = 'edit';
    if (_codeObserveEnabled) env['SLH_OBSERVE'] = '1';
    final storedKey = _apiKeys[profileId];
    if (storedKey != null) {
      env['SLH_API_KEY'] = storedKey;
    } else if (profile.credentialEnv == 'SLH_API_KEY' &&
        baseApiKey != null &&
        baseApiKey.isNotEmpty) {
      // Keep the legacy cloud credential env fallback when no UI-saved key.
      env['SLH_API_KEY'] = baseApiKey;
    }
    final strategy = _strategy;
    if (strategy != null) {
      env['SLH_SUMMARY'] = strategy.rollingSummaryEnabled ? '1' : '0';
      env['SLH_SUMMARY_THRESHOLD'] = '${strategy.summaryThresholdRatio}';
      env['SLH_SUMMARY_KEEP'] = '${strategy.keepRecentMessages}';
      env['SLH_TOOL_TRUNC'] = strategy.toolOutputTruncation.enabled ? '1' : '0';
      env['SLH_TOOL_MAX_CHARS'] =
          '${strategy.toolOutputTruncation.maxCharacters}';
    }
    return chatConnectionFromEnvironment(
      env,
      profiles: _profiles,
      promptAssets: _promptAssets,
      extraTools: _pluginTools,
      extraApprovalBroker: _pluginApprovalBroker,
    );
  }

  AppSettingsState _snapshot() {
    final selected = _selectedProfileId;
    final profiles = <AppProfileView>[
      for (final profile
          in _profiles?.profiles.values ?? const <ModelProfile>[])
        AppProfileView(
          id: profile.id,
          displayName: profile.displayName,
          modelName: profile.model,
          gatewayLabel: profile.gateway == 'anthropic'
              ? 'Anthropic · Messages'
              : (profile.allowPrivateHttp
                    ? 'Strata · Responses'
                    : 'OpenAI · Responses'),
          endpoint: _endpointFor(profile),
          hasCredential:
              _apiKeys.containsKey(profile.id) || _hasEnvCredential(profile),
          credentialLabel: _apiKeys.containsKey(profile.id)
              ? '密钥已保存到 ${vault.storageLabel}'
              : (_hasEnvCredential(profile)
                    ? '密钥来自环境变量 ${profile.credentialEnv}'
                    : (vault.persistent ? '尚未配置密钥' : vault.storageLabel)),
        ),
    ];
    return AppSettingsState(
      themeMode: _theme == 'dark' ? ThemeMode.dark : ThemeMode.light,
      strategyConfig: _strategy ?? const ContextStrategyConfig(),
      connection: _connection,
      profiles: profiles,
      selectedProfileId: selected,
      workspaceRoot: _workspaceRoot,
      recentWorkspaces: _recentWorkspaces,
      codeEditEnabled: _codeEditEnabled,
      codeObserveEnabled: _codeObserveEnabled,
      errorMessage: _lastError,
      persistenceNote: '设置文件：${store.file.path} · 密钥存储：${vault.storageLabel}',
    );
  }

  void _swapConnection(ChatConnection? next) {
    final old = _connection;
    _connection = next;
    if (old != null && !identical(old, next)) {
      unawaited(old.close());
    }
  }

  void _refresh() {
    _state = _snapshot();
  }

  @override
  Future<AppSettingsState> setThemeMode(ThemeMode mode) async {
    _theme = mode == ThemeMode.dark ? 'dark' : 'light';
    _lastError = null;
    _persist();
    _refresh();
    return _state;
  }

  @override
  Future<AppSettingsState> saveStrategy(ContextStrategyConfig config) async {
    _strategy = config;
    _connection?.applyStrategyConfig?.call(config);
    _lastError = null;
    _persist();
    _refresh();
    return _state;
  }

  @override
  Future<AppSettingsState> selectProfile(String profileId) async {
    if (_profiles?.byId(profileId) == null) {
      _lastError = '未知的模型档案：$profileId';
      _refresh();
      return _state;
    }
    _selectedProfileId = profileId;
    _lastError = null;
    _swapConnection(_buildConnection());
    if (_connection == null) {
      _lastError = '该档案尚未配置可用的 endpoint 或密钥；请在下方填写并保存。';
    }
    _persist();
    _refresh();
    return _state;
  }

  @override
  Future<AppSettingsState> saveProfileConnection(
    String profileId, {
    String? endpoint,
    String? apiKey,
    bool clearStoredCredential = false,
  }) async {
    final profile = _profiles?.byId(profileId);
    if (profile == null) {
      _lastError = '未知的模型档案：$profileId';
      _refresh();
      return _state;
    }
    _lastError = null;
    try {
      final cleanEndpoint = endpoint?.trim();
      if (cleanEndpoint != null && cleanEndpoint.isNotEmpty) {
        _endpoints[profileId] = cleanEndpoint;
      }
      if (clearStoredCredential) {
        await vault.delete(profileId);
        _apiKeys.remove(profileId);
      } else if (apiKey != null && apiKey.trim().isNotEmpty) {
        await vault.write(profileId, apiKey.trim());
        _apiKeys[profileId] = apiKey.trim();
      }
    } on Object catch (error) {
      _lastError = '无法保存配置：$error';
    }
    if (_selectedProfileId == profileId) {
      _swapConnection(_buildConnection());
      if (_connection == null && _lastError == null) {
        _lastError = '该档案尚未配置可用的 endpoint 或密钥；请检查后重试。';
      }
    }
    _persist();
    _refresh();
    return _state;
  }

  @override
  Future<AppSettingsState> saveWorkspaceRoot(String root) async {
    _workspaceRoot = root.trim();
    if (_workspaceRoot.isNotEmpty) {
      _recentWorkspaces = [
        _workspaceRoot,
        for (final path in _recentWorkspaces)
          if (path != _workspaceRoot) path,
      ].take(10).toList();
    }
    _lastError = null;
    _swapConnection(_buildConnection());
    if (_workspaceRoot.isNotEmpty && _connection == null) {
      _lastError = '工作区路径无效或当前模型连接未配置；请检查目录、endpoint 与密钥。';
    }
    _persist();
    _refresh();
    return _state;
  }

  @override
  Future<AppSettingsState> saveCodeToolSettings({
    required bool editEnabled,
    required bool observeEnabled,
  }) async {
    _codeEditEnabled = editEnabled;
    _codeObserveEnabled = editEnabled && observeEnabled;
    _lastError = null;
    _swapConnection(_buildConnection());
    if (_workspaceRoot.isNotEmpty && _connection == null) {
      _lastError = '无法应用代码工具设置；请检查工作区、endpoint 与密钥。';
    }
    _persist();
    _refresh();
    return _state;
  }

  Future<void> dispose() async {
    await _connection?.close();
  }
}

bool _envFlag(String? raw) {
  final value = raw?.trim().toLowerCase();
  return value == '1' || value == 'true' || value == 'on' || value == 'yes';
}
