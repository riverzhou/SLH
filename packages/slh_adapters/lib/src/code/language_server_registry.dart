import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// A trusted, process-local language server choice.
///
/// The workspace can select a file path, but it can never choose the command,
/// arguments, environment or initialization options. Those come from built-in
/// presets or the user's process environment ([languageServersEnvironmentKey]).
final class LanguageServerSpec {
  const LanguageServerSpec({
    required this.id,
    required this.displayName,
    required this.command,
    required this.args,
    required this.languageIds,
    required this.executable,
    required this.unavailableReason,
    this.initializationOptions,
    this.settings,
    this.waitForAnalyzerIdle = false,
    this.waitForServerStatus = false,
    this.isBuiltinDart = false,
    this.manifestFiles = const <String>[],
    this.fileNames = const <String, String>{},
    this.diagnosticsUnavailableReason,
  });

  final String id;
  final String displayName;
  final String command;
  final List<String> args;

  /// Normalized lowercase extension (with leading dot) to LSP languageId.
  final Map<String, String> languageIds;

  /// Resolved executable path, or null when the preset is unavailable.
  final String? executable;
  final String? unavailableReason;
  final Object? initializationOptions;
  final Map<String, Object?>? settings;

  /// Dart's server has a private `$/analyzerStatus` notification. Other LSP
  /// servers must not be made to wait for a notification they never send.
  final bool waitForAnalyzerIdle;

  /// rust-analyzer's opt-in `experimental/serverStatus` readiness signal.
  final bool waitForServerStatus;
  final bool isBuiltinDart;

  /// Trusted workspace-relative manifest marker files for automatic server
  /// selection (for example `Gemfile`); custom servers only.
  final List<String> manifestFiles;

  /// Exact lowercase basenames to LSP languageId (for extensionless files such
  /// as `Dockerfile` and `Containerfile`).
  final Map<String, String> fileNames;

  /// Trusted built-in diagnostics dependency is unavailable (for example,
  /// Bash's shellcheck). Diagnostics must fail closed rather than reporting
  /// an unanalysed file as having no findings.
  final String? diagnosticsUnavailableReason;

  List<String> get extensions => languageIds.keys.toList(growable: false);

  bool get isAvailable => executable != null;

  String languageIdForExtension(String extension) =>
      languageIds[extension.toLowerCase()] ?? 'plaintext';

  String languageIdForPath(String path) {
    final basename = p.basename(path).toLowerCase();
    final extension = p.extension(path).toLowerCase();
    return fileNames[basename] ?? languageIds[extension] ?? 'plaintext';
  }

  bool supportsPath(String path) {
    final basename = p.basename(path).toLowerCase();
    final extension = p.extension(path).toLowerCase();
    return fileNames.containsKey(basename) ||
        (extension.isNotEmpty && languageIds.containsKey(extension));
  }

  String get commandLabel {
    final resolved = executable;
    if (resolved == null) return command;
    return p.basename(resolved);
  }
}

/// Environment key for user-trusted additional language server definitions.
const languageServersEnvironmentKey = 'SLH_LSP_SERVERS';

/// Upper bound for the raw JSON value of [languageServersEnvironmentKey].
const maxLanguageServersConfigChars = 64 * 1024;

const int _maxConfiguredServers = 32;
const int _maxExtensionsPerServer = 32;
const int _maxFileNamesPerServer = 32;
const int _maxServerArgs = 64;
const int _maxManifestFilesPerServer = 16;

final class LanguageServerRegistry {
  LanguageServerRegistry._({
    required List<LanguageServerSpec> servers,
    required this.configurationError,
  }) : _servers = List.unmodifiable(servers);

  factory LanguageServerRegistry.fromEnvironment({
    Map<String, String>? environment,
    String? dartExecutable,
  }) {
    final env = environment ?? Platform.environment;
    final customResult = _parseCustomServers(env);
    if (customResult.error != null) {
      return LanguageServerRegistry._(
        servers: const [],
        configurationError: customResult.error,
      );
    }
    final custom = customResult.servers;
    final builtins = _buildBuiltinServers(env, dartExecutable);
    return LanguageServerRegistry._(
      servers: [...custom, ...builtins],
      configurationError: null,
    );
  }

  final List<LanguageServerSpec> _servers;
  final String? configurationError;

  /// The built-in Dart server, independent of any custom extension override.
  LanguageServerSpec? get dartServer {
    for (final server in _servers) {
      if (server.isBuiltinDart) return server;
    }
    return null;
  }

  /// All configured and built-in servers in selection precedence order.
  List<LanguageServerSpec> get servers => _servers;

  /// Custom servers precede built-ins, so a user config can replace a preset.
  LanguageServerSpec? serverForFile(String filePath) {
    for (final server in _servers) {
      if (server.supportsPath(filePath)) return server;
    }
    return null;
  }

  List<String> get supportedExtensions {
    final seen = <String>{};
    for (final server in _servers) {
      seen.addAll(server.extensions);
    }
    final extensions = seen.toList()..sort();
    return extensions;
  }
}

({List<LanguageServerSpec> servers, String? error}) _parseCustomServers(
  Map<String, String> env,
) {
  final raw = _lookupEnvironment(env, languageServersEnvironmentKey)?.trim();
  if (raw == null || raw.isEmpty) {
    return (servers: const <LanguageServerSpec>[], error: null);
  }
  if (raw.length > maxLanguageServersConfigChars) {
    return (
      servers: const <LanguageServerSpec>[],
      error:
          '$languageServersEnvironmentKey exceeds '
          '$maxLanguageServersConfigChars characters.',
    );
  }
  final Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } on FormatException catch (e) {
    return (
      servers: const <LanguageServerSpec>[],
      error: '$languageServersEnvironmentKey is not valid JSON: ${e.message}',
    );
  }
  if (decoded is! Map) {
    return (
      servers: const <LanguageServerSpec>[],
      error: '$languageServersEnvironmentKey must be a JSON object.',
    );
  }
  final root = decoded.cast<String, Object?>();
  final unknownRoot = root.keys.where((key) => key != 'servers').toList();
  if (unknownRoot.isNotEmpty) {
    return (
      servers: const <LanguageServerSpec>[],
      error:
          '$languageServersEnvironmentKey has unknown field(s): '
          '${unknownRoot.join(', ')}.',
    );
  }
  final rawServers = root['servers'];
  if (rawServers is! List || rawServers.isEmpty) {
    return (
      servers: const <LanguageServerSpec>[],
      error: '$languageServersEnvironmentKey.servers must be a non-empty list.',
    );
  }
  if (rawServers.length > _maxConfiguredServers) {
    return (
      servers: const <LanguageServerSpec>[],
      error:
          '$languageServersEnvironmentKey allows at most '
          '$_maxConfiguredServers servers.',
    );
  }
  final servers = <LanguageServerSpec>[];
  final ids = <String>{};
  final extensions = <String>{};
  final fileNamesSeen = <String>{};
  final manifestFilesSeen = <String>{};
  for (var index = 0; index < rawServers.length; index++) {
    final where = 'servers[$index]';
    final rawServer = rawServers[index];
    if (rawServer is! Map) {
      return (
        servers: const <LanguageServerSpec>[],
        error: '$where must be a JSON object.',
      );
    }
    final server = rawServer.cast<String, Object?>();
    final allowedFields = {
      'id',
      'display_name',
      'command',
      'args',
      'extensions',
      'file_names',
      'language_id',
      'language_ids',
      'initialization_options',
      'settings',
      'wait_for_analyzer_idle',
      'wait_for_server_status',
      'manifest_files',
    };
    final unknown = server.keys.where((k) => !allowedFields.contains(k));
    if (unknown.isNotEmpty) {
      return (
        servers: const <LanguageServerSpec>[],
        error: '$where has unknown field(s): ${unknown.join(', ')}.',
      );
    }
    final id = server['id'];
    if (id is! String || !RegExp(r'^[a-z][a-z0-9_-]{0,31}$').hasMatch(id)) {
      return (
        servers: const <LanguageServerSpec>[],
        error:
            '$where.id must be 1-32 lowercase letters, digits, _ or -, '
            'starting with a letter.',
      );
    }
    if (!ids.add(id)) {
      return (
        servers: const <LanguageServerSpec>[],
        error: 'Duplicate language server id: $id.',
      );
    }
    final rawDisplay = server['display_name'];
    final String displayName;
    if (rawDisplay == null) {
      displayName = id;
    } else if (rawDisplay is String &&
        rawDisplay.trim().isNotEmpty &&
        rawDisplay.length <= 60) {
      displayName = rawDisplay.trim();
    } else {
      return (
        servers: const <LanguageServerSpec>[],
        error: '$where.display_name must be a non-empty string (<=60 chars).',
      );
    }
    final command = server['command'];
    if (command is! String ||
        command.trim().isEmpty ||
        command.length > 1024 ||
        command.contains('\u0000') ||
        command.contains('\n') ||
        command.contains('\r')) {
      return (
        servers: const <LanguageServerSpec>[],
        error: '$where.command must be a non-empty executable string.',
      );
    }
    final rawArgs = server['args'];
    final args = <String>[];
    if (rawArgs != null) {
      if (rawArgs is! List || rawArgs.length > _maxServerArgs) {
        return (
          servers: const <LanguageServerSpec>[],
          error:
              '$where.args must be an array of at most $_maxServerArgs strings.',
        );
      }
      for (final arg in rawArgs) {
        if (arg is! String || arg.length > 2048 || arg.contains('\u0000')) {
          return (
            servers: const <LanguageServerSpec>[],
            error:
                '$where.args entries must be strings (<=2048 chars, no NUL).',
          );
        }
        args.add(arg);
      }
    }
    final rawExtensions = server['extensions'];
    final normalizedExtensions = <String>[];
    if (rawExtensions != null) {
      if (rawExtensions is! List ||
          rawExtensions.length > _maxExtensionsPerServer) {
        return (
          servers: const <LanguageServerSpec>[],
          error:
              '$where.extensions must be an array of at most '
              '$_maxExtensionsPerServer extensions.',
        );
      }
      for (final rawExtension in rawExtensions) {
        if (rawExtension is! String) {
          return (
            servers: const <LanguageServerSpec>[],
            error: '$where.extensions entries must be strings.',
          );
        }
        final extension = rawExtension.trim().toLowerCase();
        if (!RegExp(r'^\.[a-z0-9_+.-]{1,31}$').hasMatch(extension)) {
          return (
            servers: const <LanguageServerSpec>[],
            error:
                '$where.extensions entry "$rawExtension" must start with a dot '
                'and contain only letters, digits, _, +, . or -.',
          );
        }
        if (extensions.contains(extension)) {
          return (
            servers: const <LanguageServerSpec>[],
            error: 'Duplicate custom language server extension: $extension.',
          );
        }
        extensions.add(extension);
        normalizedExtensions.add(extension);
      }
    }
    final rawFileNames = server['file_names'];
    final normalizedFileNames = <String>[];
    if (rawFileNames != null) {
      if (rawFileNames is! List ||
          rawFileNames.isEmpty ||
          rawFileNames.length > _maxFileNamesPerServer) {
        return (
          servers: const <LanguageServerSpec>[],
          error:
              '$where.file_names must be a non-empty array of at most '
              '$_maxFileNamesPerServer exact file names.',
        );
      }
      for (final rawFileName in rawFileNames) {
        if (rawFileName is! String) {
          return (
            servers: const <LanguageServerSpec>[],
            error: '$where.file_names entries must be strings.',
          );
        }
        final fileName = rawFileName.trim().toLowerCase();
        if (!RegExp(r'^[a-z0-9_+.-]{1,120}$').hasMatch(fileName)) {
          return (
            servers: const <LanguageServerSpec>[],
            error:
                '$where.file_names entry "$rawFileName" must be a basename '
                'without / or \\ and contain only letters, digits, _, +, . '
                'or - (<=120 chars).',
          );
        }
        if (!fileNamesSeen.add(fileName)) {
          return (
            servers: const <LanguageServerSpec>[],
            error: 'Duplicate custom language server file name: $fileName.',
          );
        }
        normalizedFileNames.add(fileName);
      }
    }
    if (normalizedExtensions.isEmpty && normalizedFileNames.isEmpty) {
      return (
        servers: const <LanguageServerSpec>[],
        error: '$where requires non-empty extensions or file_names.',
      );
    }
    final rawManifestFiles = server['manifest_files'];
    final normalizedManifestFiles = <String>[];
    if (rawManifestFiles != null) {
      if (rawManifestFiles is! List ||
          rawManifestFiles.isEmpty ||
          rawManifestFiles.length > _maxManifestFilesPerServer) {
        return (
          servers: const <LanguageServerSpec>[],
          error:
              '$where.manifest_files must be a non-empty array of at most '
              '$_maxManifestFilesPerServer workspace-relative file paths.',
        );
      }
      for (final rawManifest in rawManifestFiles) {
        if (rawManifest is! String) {
          return (
            servers: const <LanguageServerSpec>[],
            error: '$where.manifest_files entries must be strings.',
          );
        }
        final manifest = _normalizeManifestFile(rawManifest);
        if (manifest == null) {
          return (
            servers: const <LanguageServerSpec>[],
            error:
                '$where.manifest_files entry "$rawManifest" must be a '
                'workspace-relative file path without ., .. or empty '
                'segments (<=240 chars).',
          );
        }
        if (!manifestFilesSeen.add(manifest.toLowerCase())) {
          return (
            servers: const <LanguageServerSpec>[],
            error:
                'Duplicate custom language server manifest marker: $manifest.',
          );
        }
        normalizedManifestFiles.add(manifest);
      }
    }
    final rawLanguageId = server['language_id'];
    final rawLanguageIds = server['language_ids'];
    if (rawLanguageId != null && rawLanguageIds != null) {
      return (
        servers: const <LanguageServerSpec>[],
        error: '$where must use either language_id or language_ids, not both.',
      );
    }
    final languageIds = <String, String>{};
    final fileNames = <String, String>{};
    if (rawLanguageId != null) {
      if (rawLanguageId is! String ||
          rawLanguageId.trim().isEmpty ||
          rawLanguageId.length > 128) {
        return (
          servers: const <LanguageServerSpec>[],
          error: '$where.language_id must be a non-empty string (<=128 chars).',
        );
      }
      for (final extension in normalizedExtensions) {
        languageIds[extension] = rawLanguageId.trim();
      }
      for (final fileName in normalizedFileNames) {
        fileNames[fileName] = rawLanguageId.trim();
      }
    } else if (rawLanguageIds is Map) {
      for (final entry in rawLanguageIds.entries) {
        if (entry.key is! String ||
            entry.value is! String ||
            (entry.value as String).trim().isEmpty ||
            (entry.value as String).length > 128) {
          return (
            servers: const <LanguageServerSpec>[],
            error:
                '$where.language_ids must map extensions or file names to '
                'non-empty languageId strings (<=128 chars).',
          );
        }
        final key = (entry.key as String).trim().toLowerCase();
        final value = (entry.value as String).trim();
        if (normalizedExtensions.contains(key)) {
          languageIds[key] = value;
        } else if (normalizedFileNames.contains(key)) {
          fileNames[key] = value;
        } else {
          return (
            servers: const <LanguageServerSpec>[],
            error:
                '$where.language_ids key "$key" is not listed in '
                'extensions or file_names.',
          );
        }
      }
      final missing = [
        ...normalizedExtensions.where((e) => !languageIds.containsKey(e)),
        ...normalizedFileNames.where((n) => !fileNames.containsKey(n)),
      ];
      if (missing.isNotEmpty) {
        return (
          servers: const <LanguageServerSpec>[],
          error:
              '$where.language_ids is missing mapping(s) for '
              '${missing.join(', ')}.',
        );
      }
    } else if (normalizedExtensions.length + normalizedFileNames.length == 1) {
      return (
        servers: const <LanguageServerSpec>[],
        error: '$where requires language_id or language_ids.',
      );
    } else {
      return (
        servers: const <LanguageServerSpec>[],
        error:
            '$where requires language_ids for multiple extensions/file names '
            '(or language_id when all share one id).',
      );
    }
    final initializationOptions = server['initialization_options'];
    if (initializationOptions != null && initializationOptions is! Map) {
      return (
        servers: const <LanguageServerSpec>[],
        error: '$where.initialization_options must be a JSON object.',
      );
    }
    final rawSettings = server['settings'];
    if (rawSettings != null && rawSettings is! Map) {
      return (
        servers: const <LanguageServerSpec>[],
        error: '$where.settings must be a JSON object.',
      );
    }
    final Map<String, Object?>? settings = rawSettings == null
        ? null
        : Map<String, Object?>.unmodifiable(
            (rawSettings as Map).cast<String, Object?>(),
          );
    final rawWaitForAnalyzerIdle = server['wait_for_analyzer_idle'];
    if (rawWaitForAnalyzerIdle != null && rawWaitForAnalyzerIdle is! bool) {
      return (
        servers: const <LanguageServerSpec>[],
        error: '$where.wait_for_analyzer_idle must be a boolean.',
      );
    }
    final rawWaitForServerStatus = server['wait_for_server_status'];
    if (rawWaitForServerStatus != null && rawWaitForServerStatus is! bool) {
      return (
        servers: const <LanguageServerSpec>[],
        error: '$where.wait_for_server_status must be a boolean.',
      );
    }
    final explicitCommandPath = command.trim();
    final executable = _resolveConfiguredExecutable(explicitCommandPath, env);
    servers.add(
      LanguageServerSpec(
        id: id,
        displayName: displayName,
        command: explicitCommandPath,
        args: List<String>.unmodifiable(args),
        languageIds: Map<String, String>.unmodifiable(languageIds),
        fileNames: Map<String, String>.unmodifiable(fileNames),
        executable: executable,
        unavailableReason: executable == null
            ? '$displayName language server executable not found: '
                  '$explicitCommandPath. Install it on PATH or point command '
                  'at the executable in $languageServersEnvironmentKey.'
            : null,
        initializationOptions: initializationOptions,
        settings: settings,
        waitForAnalyzerIdle: rawWaitForAnalyzerIdle == true,
        waitForServerStatus: rawWaitForServerStatus == true,
        manifestFiles: List<String>.unmodifiable(normalizedManifestFiles),
      ),
    );
  }
  return (servers: servers, error: null);
}

String? _normalizeManifestFile(String raw) {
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

String? _resolveConfiguredExecutable(String command, Map<String, String> env) {
  if (command.contains('/') || command.contains(r'\')) {
    final file = File(command);
    return file.existsSync() ? p.absolute(command) : null;
  }
  return _findExecutableOnPath(command, env);
}

List<LanguageServerSpec> _buildBuiltinServers(
  Map<String, String> env,
  String? dartExecutable,
) {
  final servers = <LanguageServerSpec>[
    LanguageServerSpec(
      id: 'dart',
      displayName: 'Dart',
      command: 'dart',
      args: const [
        'language-server',
        '--protocol=lsp',
        '--client-id=slh-code-intel',
        '--client-version=0.1',
      ],
      languageIds: const {'.dart': 'dart'},
      executable: dartExecutable,
      unavailableReason: dartExecutable == null
          ? 'Dart executable not found. Install the Dart or Flutter SDK '
                '(dart on PATH) or set SLH_DART_PATH.'
          : null,
      initializationOptions: null,
      waitForAnalyzerIdle: true,
      isBuiltinDart: true,
    ),
  ];
  for (final preset in _builtinPresets) {
    final value = _lookupEnvironment(env, preset.pathEnvironmentKey)?.trim();
    final hasOverride = value != null && value.isNotEmpty;
    final executable = hasOverride
        ? _resolveConfiguredExecutable(value, env)
        : _findExecutableOnPath(preset.command, env);
    final source = hasOverride ? value : preset.command;
    servers.add(
      LanguageServerSpec(
        id: preset.id,
        displayName: preset.displayName,
        command: source,
        args: preset.args,
        languageIds: preset.languageIds,
        executable: executable,
        unavailableReason: executable == null
            ? '${preset.displayName} language server executable not found: '
                  '$source. ${preset.installHint} '
                  '${preset.pathEnvironmentKey}=<path> or configure '
                  '$languageServersEnvironmentKey.'
            : null,
        waitForAnalyzerIdle: false,
        waitForServerStatus: preset.waitForServerStatus,
        settings: preset.settings,
        fileNames: preset.fileNames,
        diagnosticsUnavailableReason: preset.diagnosticHelperCommand == null
            ? null
            : _findExecutableOnPath(preset.diagnosticHelperCommand!, env) ==
                  null
            ? '${preset.displayName} diagnostics require '
                  '${preset.diagnosticHelperCommand} on PATH. '
                  '${preset.diagnosticHelperInstallHint ?? ''}'
            : null,
      ),
    );
  }
  return servers;
}

final class _BuiltinPreset {
  const _BuiltinPreset({
    required this.id,
    required this.displayName,
    required this.command,
    required this.args,
    required this.languageIds,
    required this.pathEnvironmentKey,
    required this.installHint,
    this.waitForServerStatus = false,
    this.settings,
    this.fileNames = const <String, String>{},
    this.diagnosticHelperCommand,
    this.diagnosticHelperInstallHint,
  });

  final String id;
  final String displayName;
  final String command;
  final List<String> args;
  final Map<String, String> languageIds;
  final String pathEnvironmentKey;
  final String installHint;
  final bool waitForServerStatus;
  final Map<String, Object?>? settings;
  final Map<String, String> fileNames;
  final String? diagnosticHelperCommand;
  final String? diagnosticHelperInstallHint;
}

const List<_BuiltinPreset> _builtinPresets = [
  _BuiltinPreset(
    id: 'go',
    displayName: 'Go',
    command: 'gopls',
    args: [],
    languageIds: {'.go': 'go'},
    pathEnvironmentKey: 'SLH_GOPLS_PATH',
    installHint: 'Install gopls (go install golang.org/x/tools/gopls@latest).',
    settings: {
      'gopls': {
        'hints': {
          'assignVariableTypes': true,
          'compositeLiteralFields': true,
          'parameterNames': true,
          'rangeVariableTypes': true,
        },
      },
    },
  ),
  _BuiltinPreset(
    id: 'clangd',
    displayName: 'C/C++',
    command: 'clangd',
    args: [],
    languageIds: {
      '.c': 'c',
      '.h': 'c',
      '.cc': 'cpp',
      '.cpp': 'cpp',
      '.cxx': 'cpp',
      '.c++': 'cpp',
      '.hh': 'cpp',
      '.hpp': 'cpp',
      '.hxx': 'cpp',
      '.h++': 'cpp',
    },
    pathEnvironmentKey: 'SLH_CLANGD_PATH',
    installHint: 'Install clangd (LLVM).',
  ),
  _BuiltinPreset(
    id: 'rust',
    displayName: 'Rust',
    command: 'rust-analyzer',
    args: [],
    languageIds: {'.rs': 'rust'},
    pathEnvironmentKey: 'SLH_RUST_ANALYZER_PATH',
    installHint: 'Install the rust-analyzer component.',
    waitForServerStatus: true,
  ),
  _BuiltinPreset(
    id: 'python',
    displayName: 'Python',
    command: 'pyright-langserver',
    args: ['--stdio'],
    languageIds: {'.py': 'python', '.pyi': 'python'},
    pathEnvironmentKey: 'SLH_PYRIGHT_PATH',
    installHint: 'Install pyright (pyright-langserver on PATH).',
  ),
  _BuiltinPreset(
    id: 'typescript',
    displayName: 'TypeScript/JavaScript',
    command: 'typescript-language-server',
    args: ['--stdio'],
    languageIds: {
      '.ts': 'typescript',
      '.tsx': 'typescriptreact',
      '.mts': 'typescript',
      '.cts': 'typescript',
      '.js': 'javascript',
      '.jsx': 'javascriptreact',
      '.mjs': 'javascript',
      '.cjs': 'javascript',
    },
    pathEnvironmentKey: 'SLH_TYPESCRIPT_LANGUAGE_SERVER_PATH',
    installHint:
        'Install typescript-language-server (npm i -g '
        'typescript-language-server typescript@5).',
  ),
  _BuiltinPreset(
    id: 'json',
    displayName: 'JSON',
    command: 'vscode-json-language-server',
    args: ['--stdio'],
    languageIds: {'.json': 'json', '.jsonc': 'jsonc'},
    pathEnvironmentKey: 'SLH_JSON_LANGUAGE_SERVER_PATH',
    installHint:
        'Install vscode-langservers-extracted (npm i -g '
        'vscode-langservers-extracted).',
  ),
  _BuiltinPreset(
    id: 'css',
    displayName: 'CSS/SCSS/LESS',
    command: 'vscode-css-language-server',
    args: ['--stdio'],
    languageIds: {'.css': 'css', '.scss': 'scss', '.less': 'less'},
    pathEnvironmentKey: 'SLH_CSS_LANGUAGE_SERVER_PATH',
    installHint:
        'Install vscode-langservers-extracted (npm i -g '
        'vscode-langservers-extracted).',
  ),
  _BuiltinPreset(
    id: 'html',
    displayName: 'HTML',
    command: 'vscode-html-language-server',
    args: ['--stdio'],
    languageIds: {'.html': 'html', '.htm': 'html'},
    pathEnvironmentKey: 'SLH_HTML_LANGUAGE_SERVER_PATH',
    installHint:
        'Install vscode-langservers-extracted (npm i -g '
        'vscode-langservers-extracted).',
  ),
  _BuiltinPreset(
    id: 'csharp',
    displayName: 'C#',
    command: 'csharp-ls',
    args: [],
    languageIds: {'.cs': 'csharp'},
    pathEnvironmentKey: 'SLH_CSHARP_LS_PATH',
    installHint: 'Install csharp-ls (dotnet tool install -g csharp-ls).',
  ),
  _BuiltinPreset(
    id: 'yaml',
    displayName: 'YAML',
    command: 'yaml-language-server',
    args: ['--stdio'],
    languageIds: {'.yaml': 'yaml', '.yml': 'yaml'},
    pathEnvironmentKey: 'SLH_YAML_LANGUAGE_SERVER_PATH',
    installHint:
        'Install yaml-language-server (npm i -g yaml-language-server).',
  ),
  _BuiltinPreset(
    id: 'bash',
    displayName: 'Bash/Shell',
    command: 'bash-language-server',
    args: ['start'],
    languageIds: {'.sh': 'shellscript', '.bash': 'shellscript'},
    pathEnvironmentKey: 'SLH_BASH_LANGUAGE_SERVER_PATH',
    installHint:
        'Install bash-language-server (npm i -g bash-language-server) and '
        'shellcheck (https://github.com/koalaman/shellcheck/releases) so '
        'diagnostics work.',
    diagnosticHelperCommand: 'shellcheck',
    diagnosticHelperInstallHint:
        'Install shellcheck (https://github.com/koalaman/shellcheck/releases) '
        'on PATH so Bash/Shell diagnostics work.',
  ),
  _BuiltinPreset(
    id: 'php',
    displayName: 'PHP',
    command: 'intelephense',
    args: ['--stdio'],
    languageIds: {'.php': 'php'},
    pathEnvironmentKey: 'SLH_PHP_LANGUAGE_SERVER_PATH',
    installHint: 'Install intelephense (npm i -g intelephense).',
  ),
  _BuiltinPreset(
    id: 'dockerfile',
    displayName: 'Dockerfile',
    command: 'docker-langserver',
    args: ['--stdio'],
    languageIds: {'.dockerfile': 'dockerfile'},
    fileNames: {'dockerfile': 'dockerfile', 'containerfile': 'dockerfile'},
    pathEnvironmentKey: 'SLH_DOCKERFILE_LANGUAGE_SERVER_PATH',
    installHint:
        'Install dockerfile-language-server-nodejs '
        '(npm i -g dockerfile-language-server-nodejs).',
  ),
  _BuiltinPreset(
    id: 'prisma',
    displayName: 'Prisma',
    command: 'prisma-language-server',
    args: ['--stdio'],
    languageIds: {'.prisma': 'prisma'},
    pathEnvironmentKey: 'SLH_PRISMA_LANGUAGE_SERVER_PATH',
    installHint:
        'Install @prisma/language-server '
        '(npm i -g @prisma/language-server).',
  ),
  _BuiltinPreset(
    id: 'svelte',
    displayName: 'Svelte',
    command: 'svelteserver',
    args: ['--stdio'],
    languageIds: {'.svelte': 'svelte'},
    pathEnvironmentKey: 'SLH_SVELTE_LANGUAGE_SERVER_PATH',
    installHint:
        'Install svelte-language-server '
        '(npm i -g svelte-language-server).',
  ),
  _BuiltinPreset(
    id: 'vim',
    displayName: 'Vimscript',
    command: 'vim-language-server',
    args: ['--stdio'],
    languageIds: {'.vim': 'vim'},
    pathEnvironmentKey: 'SLH_VIM_LANGUAGE_SERVER_PATH',
    installHint: 'Install vim-language-server (npm i -g vim-language-server).',
  ),
  _BuiltinPreset(
    id: 'toml',
    displayName: 'TOML',
    command: 'taplo',
    args: ['lsp', '--no-auto-config', 'stdio'],
    languageIds: {'.toml': 'toml'},
    pathEnvironmentKey: 'SLH_TOML_LANGUAGE_SERVER_PATH',
    installHint:
        'Install the taplo CLI (https://github.com/tamasfe/taplo/releases) '
        'on PATH or set SLH_TOML_LANGUAGE_SERVER_PATH.',
  ),
];

String? _lookupEnvironment(Map<String, String> env, String key) {
  final direct = env[key];
  if (direct != null) return direct;
  for (final entry in env.entries) {
    if (entry.key.toLowerCase() == key.toLowerCase()) return entry.value;
  }
  return null;
}

String? _findExecutableOnPath(String command, Map<String, String> env) {
  final pathValue = _lookupEnvironment(env, 'PATH') ?? '';
  final separator = Platform.isWindows ? ';' : ':';
  final suffixes = <String>[''];
  if (Platform.isWindows) {
    final extensions = _lookupEnvironment(env, 'PATHEXT');
    if (extensions != null && extensions.trim().isNotEmpty) {
      for (final extension in extensions.split(';')) {
        final trimmed = extension.trim().toLowerCase();
        if (trimmed.isNotEmpty && !suffixes.contains(trimmed)) {
          suffixes.add(trimmed);
        }
      }
    } else {
      suffixes.addAll(const ['.exe', '.cmd', '.bat', '.com']);
    }
  }
  for (final rawDirectory in pathValue.split(separator)) {
    final directory = rawDirectory.trim().replaceAll('"', '');
    if (directory.isEmpty) continue;
    for (final suffix in suffixes) {
      final candidate = p.join(directory, '$command$suffix');
      if (File(candidate).existsSync()) return p.absolute(candidate);
    }
  }
  return null;
}
