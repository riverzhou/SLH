import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'slh_agent_tool.dart';

/// Bounded read-only tools for one verified workspace root.
///
/// All paths are resolved against the canonical root, symlink escapes are
/// rejected, and every listing/search has a hard result/file limit. No tool
/// in this set mutates the workspace or makes network calls.
List<SlhAgentTool> createReadOnlyWorkspaceTools(String workspaceRoot) {
  final workspace = _Workspace(workspaceRoot);
  return [
    _CallbackTool(
      spec: const SlhToolSpec(
        name: 'read_file',
        description:
            'Read a UTF-8 text file in the workspace with line numbers. Use '
            'offset/limit for large files; this tool never writes.',
        displayName: '读取文件',
        maxOutputChars: 24000,
        inputSchema: {
          'type': 'object',
          'properties': {
            'path': {
              'type': 'string',
              'description':
                  'Workspace-relative or workspace-contained absolute path',
            },
            'offset': {
              'type': 'integer',
              'minimum': 1,
              'description': '1-based first line (default 1)',
            },
            'limit': {
              'type': 'integer',
              'minimum': 1,
              'maximum': 400,
              'description': 'Lines to return (default 200)',
            },
          },
          'required': ['path'],
          'additionalProperties': false,
        },
      ),
      run: (input) => workspace.readFile(input),
    ),
    _CallbackTool(
      spec: const SlhToolSpec(
        name: 'list_directory',
        description:
            'List files and directories under a workspace directory, up to '
            'depth 2 and 200 entries. .git, build, .dart_tool and node_modules '
            'are skipped.',
        displayName: '列出目录',
        inputSchema: {
          'type': 'object',
          'properties': {
            'path': {
              'type': 'string',
              'description': 'Workspace-relative directory (default ".")',
            },
            'depth': {
              'type': 'integer',
              'minimum': 1,
              'maximum': 2,
              'description': 'Recursion depth (default 1)',
            },
          },
          'additionalProperties': false,
        },
      ),
      run: (input) => workspace.listDirectory(input),
    ),
    _CallbackTool(
      spec: const SlhToolSpec(
        name: 'glob',
        description:
            'Find workspace file paths matching a glob. Supports *, **, and ?; '
            'e.g. "lib/**/*.dart". Returns paths sorted, up to 100 by default.',
        displayName: '查找文件',
        inputSchema: {
          'type': 'object',
          'properties': {
            'pattern': {
              'type': 'string',
              'description': 'Glob pattern (workspace-relative)',
            },
            'path': {
              'type': 'string',
              'description': 'Workspace-relative search root (default ".")',
            },
            'limit': {'type': 'integer', 'minimum': 1, 'maximum': 500},
          },
          'required': ['pattern'],
          'additionalProperties': false,
        },
      ),
      run: (input) => workspace.glob(input),
    ),
    _CallbackTool(
      spec: const SlhToolSpec(
        name: 'grep',
        description:
            'Search UTF-8 workspace files for a regular expression (or literal '
            'text), returning path:line: text. Bounded; use include/glob to '
            'narrow. This tool never writes.',
        displayName: '搜索内容',
        inputSchema: {
          'type': 'object',
          'properties': {
            'pattern': {
              'type': 'string',
              'description': 'Regex, or literal text when literal=true',
            },
            'path': {
              'type': 'string',
              'description': 'Workspace-relative root (default ".")',
            },
            'include': {
              'type': 'string',
              'description':
                  'Optional filename or relative-path glob (e.g. "*.dart")',
            },
            'literal': {'type': 'boolean'},
            'caseSensitive': {'type': 'boolean'},
            'limit': {'type': 'integer', 'minimum': 1, 'maximum': 500},
          },
          'required': ['pattern'],
          'additionalProperties': false,
        },
      ),
      run: (input) => workspace.grep(input),
    ),
    _CallbackTool(
      spec: const SlhToolSpec(
        name: 'git_status',
        description: 'Read-only git status --short --branch for the workspace.',
        displayName: '查看 Git 状态',
        maxOutputChars: 16000,
        inputSchema: {
          'type': 'object',
          'properties': {},
          'additionalProperties': false,
        },
      ),
      run: (_) => workspace.gitStatus(),
    ),
    _CallbackTool(
      spec: const SlhToolSpec(
        name: 'git_diff',
        description:
            'Read-only git diff for the workspace, optionally for one path or '
            'the staged index. Disables pager and external diff helpers.',
        displayName: '查看 Git 差异',
        maxOutputChars: 24000,
        inputSchema: {
          'type': 'object',
          'properties': {
            'path': {
              'type': 'string',
              'description': 'Optional workspace-relative path',
            },
            'staged': {
              'type': 'boolean',
              'description': 'Diff the index when true',
            },
          },
          'additionalProperties': false,
        },
      ),
      run: (input) => workspace.gitDiff(input),
    ),
  ];
}

final class _CallbackTool implements SlhAgentTool {
  _CallbackTool({required this.spec, required this.run});
  @override
  final SlhToolSpec spec;
  final Future<SlhToolResult> Function(Map<String, Object?> input) run;
  @override
  Future<SlhToolResult> call(Map<String, Object?> input) => run(input);
}

final class _WorkspaceError implements Exception {
  const _WorkspaceError(this.message);
  final String message;
}

final class _Workspace {
  _Workspace(String root) : root = Directory(p.canonicalize(root)).absolute {
    if (!this.root.existsSync()) {
      throw ArgumentError.value(
        root,
        'workspaceRoot',
        'Workspace root does not exist.',
      );
    }
    canonicalRoot = this.root.resolveSymbolicLinksSync();
  }

  final Directory root;
  late final String canonicalRoot;
  static const ignoredDirectories = {
    '.git',
    '.dart_tool',
    'build',
    'node_modules',
    '.venv',
    '.idea',
  };
  static const int maxFileBytesForSearch = 2 * 1024 * 1024;

  SlhToolResult _fail(String message) => SlhToolResult.error(message);

  String _canonicalExisting(String relativeOrAbsolute) {
    final raw = relativeOrAbsolute.trim();
    if (raw.isEmpty || raw.contains('\u0000')) {
      throw const _WorkspaceError('Path is empty or invalid.');
    }
    final candidate = p.isAbsolute(raw)
        ? p.normalize(raw)
        : p.normalize(p.join(canonicalRoot, raw));
    if (!p.isWithin(canonicalRoot, candidate) &&
        !p.equals(canonicalRoot, candidate)) {
      throw const _WorkspaceError('Path is outside the workspace.');
    }
    final entity = FileSystemEntity.typeSync(candidate, followLinks: false);
    if (entity == FileSystemEntityType.notFound) {
      throw _WorkspaceError('Path does not exist: $raw');
    }
    final resolved = File(candidate).resolveSymbolicLinksSync();
    if (!p.isWithin(canonicalRoot, resolved) &&
        !p.equals(canonicalRoot, resolved)) {
      throw const _WorkspaceError('Path resolves outside the workspace.');
    }
    return resolved;
  }

  String _relative(String absolute) =>
      p.relative(absolute, from: canonicalRoot).replaceAll('\\', '/');

  Future<SlhToolResult> readFile(Map<String, Object?> input) async {
    try {
      final raw = input['path'];
      if (raw is! String) throw const _WorkspaceError('path is required.');
      final file = File(_canonicalExisting(raw));
      if (!file.existsSync()) throw _WorkspaceError('Not a file: $raw');
      if (file.lengthSync() > 16 * 1024 * 1024) {
        return _fail(
          'File is larger than 16 MiB; narrow the task or search it with grep instead.',
        );
      }
      final text = file.readAsStringSync();
      if (text.contains('\u0000')) {
        return _fail('Binary file; read_file supports UTF-8 text only.');
      }
      final lines = const LineSplitter().convert(text);
      final offset = _intArg(input, 'offset', 1, 1, 1000000);
      final limit = _intArg(input, 'limit', 200, 1, 400);
      final start = offset - 1;
      if (start >= lines.length && lines.isNotEmpty) {
        return SlhToolResult(
          text:
              '${_relative(file.path)} has ${lines.length} lines; offset $offset is past the end.',
        );
      }
      final end = (start + limit).clamp(0, lines.length);
      final out = StringBuffer()
        ..writeln(
          '${_relative(file.path)} · lines ${start + 1}–$end of ${lines.length}',
        )
        ..writeln('(read-only; line numbers are 1-based)');
      for (var index = start; index < end; index++) {
        out.writeln('${index + 1}: ${lines[index]}');
      }
      if (end < lines.length) {
        out.writeln(
          '… truncated: ${lines.length - end} more lines; use offset/limit.',
        );
      }
      return SlhToolResult(text: out.toString().trimRight());
    } on _WorkspaceError catch (e) {
      return _fail(e.message);
    } on FileSystemException catch (e) {
      return _fail('Cannot read file: ${e.message}');
    } on FormatException catch (e) {
      return _fail('Not valid UTF-8 text: ${e.message}');
    }
  }

  Future<SlhToolResult> listDirectory(Map<String, Object?> input) async {
    try {
      final raw = input['path'];
      final path = raw is String && raw.trim().isNotEmpty ? raw : '.';
      final dir = Directory(_canonicalExisting(path));
      if (!dir.existsSync()) return _fail('Not a directory: $path');
      final depth = _intArg(input, 'depth', 1, 1, 2);
      final entries = <String>[];
      var limited = false;
      void visit(Directory current, int remaining) {
        if (limited) return;
        final children = current.listSync(followLinks: false)
          ..sort((a, b) => a.path.compareTo(b.path));
        for (final child in children) {
          if (limited) return;
          final name = p.basename(child.path);
          if (child is Directory && ignoredDirectories.contains(name)) continue;
          final rel = _relative(child.path);
          if (child is Link) {
            entries.add('$rel -> (symlink skipped)');
          } else if (child is Directory) {
            entries.add('$rel/');
            if (remaining > 1) visit(child, remaining - 1);
          } else if (child is File) {
            entries.add('$rel (${child.lengthSync()} B)');
          }
          if (entries.length >= 200) {
            limited = true;
            return;
          }
        }
      }

      visit(dir, depth);
      final header = '${_relative(dir.path)}/ (depth $depth)';
      return SlhToolResult(
        text: [
          header,
          if (entries.isEmpty) '(empty)',
          ...entries,
          if (limited) '… truncated at 200 entries',
        ].join('\n'),
      );
    } on _WorkspaceError catch (e) {
      return _fail(e.message);
    } on FileSystemException catch (e) {
      return _fail('Cannot list directory: ${e.message}');
    }
  }

  List<File> _walk(String rawPath, {String? globPattern}) {
    final start = Directory(_canonicalExisting(rawPath));
    if (!start.existsSync()) throw _WorkspaceError('Not a directory: $rawPath');
    final matcher = globPattern == null ? null : _globRegExp(globPattern);
    final files = <File>[];
    var scanned = 0;
    void visit(Directory dir) {
      if (files.length >= 5000 || scanned >= 30000) return;
      final children = dir.listSync(followLinks: false)
        ..sort((a, b) => a.path.compareTo(b.path));
      for (final child in children) {
        if (files.length >= 5000 || scanned >= 30000) return;
        if (child is Link) continue;
        if (child is Directory) {
          if (ignoredDirectories.contains(p.basename(child.path))) continue;
          visit(child);
        } else if (child is File) {
          scanned++;
          if (matcher == null || matcher.hasMatch(_relative(child.path))) {
            files.add(child);
          }
        }
      }
    }

    visit(start);
    files.sort((a, b) => _relative(a.path).compareTo(_relative(b.path)));
    return files;
  }

  Future<SlhToolResult> glob(Map<String, Object?> input) async {
    try {
      final pattern = input['pattern'];
      if (pattern is! String || pattern.trim().isEmpty) {
        return _fail('pattern is required.');
      }
      final rootPath = input['path'];
      final start = rootPath is String && rootPath.trim().isNotEmpty
          ? rootPath
          : '.';
      final limit = _intArg(input, 'limit', 100, 1, 500);
      final files = _walk(start, globPattern: pattern.trim());
      final paths = [for (final f in files) _relative(f.path)];
      final out = StringBuffer()
        ..writeln(
          '${paths.length} match(es) for $pattern in ${_relative(_canonicalExisting(start))}/',
        );
      for (final path in paths.take(limit)) {
        out.writeln(path);
      }
      if (paths.length > limit) {
        out.writeln(
          '… truncated at $limit of ${paths.length}; narrow the pattern/path.',
        );
      }
      if (paths.length >= 5000) {
        out.writeln('(search hit the 5,000-file safety cap)');
      }
      return SlhToolResult(text: out.toString().trimRight());
    } on _WorkspaceError catch (e) {
      return _fail(e.message);
    } on FileSystemException catch (e) {
      return _fail('Cannot search files: ${e.message}');
    }
  }

  Future<SlhToolResult> grep(Map<String, Object?> input) async {
    try {
      final patternText = input['pattern'];
      if (patternText is! String || patternText.isEmpty) {
        return _fail('pattern is required.');
      }
      final literal = input['literal'] == true;
      final caseSensitive = input['caseSensitive'] != false;
      final RegExp expression;
      try {
        expression = RegExp(
          literal ? RegExp.escape(patternText) : patternText,
          caseSensitive: caseSensitive,
        );
      } on FormatException catch (e) {
        return _fail('Invalid regex: ${e.message}');
      }
      final rawPath = input['path'];
      final start = rawPath is String && rawPath.trim().isNotEmpty
          ? rawPath
          : '.';
      final include = input['include'];
      final includeString = include is String && include.trim().isNotEmpty
          ? include.trim()
          : null;
      final limit = _intArg(input, 'limit', 100, 1, 500);
      final all = _walk(start);
      final matches = <String>[];
      var matchedFiles = 0;
      var scannedBytes = 0;
      for (final file in all) {
        if (matches.length >= limit) break;
        final rel = _relative(file.path);
        if (includeString != null) {
          final includeMatch = includeString.contains('/')
              ? _globRegExp(includeString).hasMatch(rel)
              : _globRegExp(includeString).hasMatch(p.basename(rel));
          if (!includeMatch) continue;
        }
        final length = file.lengthSync();
        if (length > maxFileBytesForSearch) continue;
        scannedBytes += length;
        if (scannedBytes > 64 * 1024 * 1024) break;
        final bytes = file.readAsBytesSync();
        if (bytes.contains(0)) continue;
        final text = utf8.decode(bytes, allowMalformed: true);
        var foundInFile = false;
        final lines = const LineSplitter().convert(text);
        for (var i = 0; i < lines.length; i++) {
          if (expression.hasMatch(lines[i])) {
            if (!foundInFile) {
              foundInFile = true;
              matchedFiles++;
            }
            final preview = lines[i].length > 300
                ? '${lines[i].substring(0, 300)}…'
                : lines[i];
            matches.add('$rel:${i + 1}: $preview');
            if (matches.length >= limit) break;
          }
        }
      }
      final out = StringBuffer()
        ..writeln(
          '${matches.length} match(es) in $matchedFiles file(s) for ${literal ? 'literal' : 'regex'}: $patternText',
        );
      if (matches.isEmpty) out.writeln('(no matches)');
      out.write(matches.join('\n'));
      if (matches.length >= limit) {
        out.writeln(
          '\n… truncated at $limit matches; narrow path/include/pattern.',
        );
      }
      return SlhToolResult(text: out.toString().trimRight());
    } on _WorkspaceError catch (e) {
      return _fail(e.message);
    } on FileSystemException catch (e) {
      return _fail('Cannot search workspace: ${e.message}');
    }
  }

  Future<SlhToolResult> gitStatus() async =>
      _git(['status', '--short', '--branch']);

  Future<SlhToolResult> gitDiff(Map<String, Object?> input) async {
    final args = <String>[
      'diff',
      '--no-ext-diff',
      '--no-textconv',
      if (input['staged'] == true) '--cached',
    ];
    final raw = input['path'];
    if (raw != null) {
      if (raw is! String) return _fail('path must be a string');
      try {
        final resolved = _canonicalExisting(raw);
        args.addAll(['--', _relative(resolved)]);
      } on _WorkspaceError catch (e) {
        return _fail(e.message);
      }
    }
    return _git(args);
  }

  Future<SlhToolResult> _git(List<String> args) async {
    try {
      final result = await Process.run(
        'git',
        ['--no-pager', '-c', 'core.pager=cat', ...args],
        workingDirectory: root.path,
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
        environment: const {
          'GIT_PAGER': 'cat',
          'PAGER': 'cat',
          'GIT_OPTIONAL_LOCKS': '0',
        },
      ).timeout(const Duration(seconds: 12));
      if (result.exitCode != 0) {
        final err = '${result.stderr}'.trim();
        return _fail(
          '[exit code: ${result.exitCode}] git ${args.first} failed${err.isEmpty ? '' : '\n$err'}',
        );
      }
      final out = '${result.stdout}'.trim();
      return SlhToolResult(
        text: out.isEmpty
            ? '(git ${args.first}: no output)'
            : '$out\n[exit code: 0]',
      );
    } on ProcessException catch (e) {
      return _fail('git is not available or failed to start: ${e.message}');
    } on Object catch (e) {
      return _fail('git command failed: $e');
    }
  }

  static int _intArg(
    Map<String, Object?> input,
    String key,
    int fallback,
    int min,
    int max,
  ) {
    final raw = input[key];
    if (raw is int) return raw.clamp(min, max);
    return fallback;
  }
}

RegExp _globRegExp(String pattern) {
  final normalized = pattern.trim().replaceAll('\\', '/');
  final out = StringBuffer('^');
  for (var i = 0; i < normalized.length; i++) {
    final char = normalized[i];
    if (char == '*') {
      if (i + 1 < normalized.length && normalized[i + 1] == '*') {
        if (i + 2 < normalized.length && normalized[i + 2] == '/') {
          out.write('(?:.*/)?');
          i += 2;
        } else {
          out.write('.*');
          i += 1;
        }
      } else {
        out.write('[^/]*');
      }
    } else if (char == '?') {
      out.write('[^/]');
    } else {
      out.write(RegExp.escape(char));
    }
  }
  out.write(r'$');
  return RegExp(out.toString());
}
