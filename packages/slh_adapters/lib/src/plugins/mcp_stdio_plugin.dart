import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:slh_domain/slh_domain.dart';

import '../code/slh_agent_tool.dart';

/// Local stdio MCP server configuration. There is deliberately no HTTP/OAuth,
/// secret field, auto-install, or daemon option in this first version.
final class McpStdioPluginConfig {
  const McpStdioPluginConfig({
    required this.id,
    required this.name,
    required this.description,
    required this.command,
    this.args = const [],
    this.enabled = false,
    this.timeoutSeconds = 20,
    this.maxTools = 32,
  });

  final String id;
  final String name;
  final String description;
  final String command;
  final List<String> args;
  final bool enabled;
  final int timeoutSeconds;
  final int maxTools;
}

final class McpStdioException implements Exception {
  const McpStdioException(this.message);
  final String message;
  @override
  String toString() => message;
}

final class _RpcResponse {
  const _RpcResponse(this.result, this.error);
  final Map<String, Object?>? result;
  final String? error;
}

final class _StdioConnection {
  _StdioConnection(this.process, this.timeout);

  final Process process;
  final Duration timeout;
  final Map<int, Completer<_RpcResponse>> _pending = {};
  late final StreamSubscription<String> _lines;
  late final StreamSubscription<String> _errs;
  final StringBuffer _stderr = StringBuffer();
  int _nextId = 1;
  bool _closed = false;

  static Future<_StdioConnection> start({
    required String command,
    required List<String> args,
    required String workingDirectory,
    required Duration timeout,
  }) async {
    Process process;
    try {
      process = await Process.start(
        command,
        args,
        workingDirectory: workingDirectory,
        runInShell: false,
        includeParentEnvironment: false,
        environment: _sanitizedEnvironment(),
      );
    } on Object catch (error) {
      throw McpStdioException('无法启动 MCP server：${_safeError(error)}');
    }
    final connection = _StdioConnection(process, timeout);
    connection._lines = process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(connection._onLine, onDone: connection._onClosed);
    connection._errs = process.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(connection._onErrorLine);
    unawaited(process.exitCode.then((_) => connection._onClosed()));
    return connection;
  }

  static Map<String, String> _sanitizedEnvironment() {
    const allowed = {
      'PATH',
      'PATHEXT',
      'SYSTEMROOT',
      'WINDIR',
      'TEMP',
      'TMP',
      'USERPROFILE',
      'HOME',
      'LOCALAPPDATA',
      'APPDATA',
      'PROGRAMFILES',
      'PROGRAMFILES(X86)',
      'SYSTEMDRIVE',
      'COMSPEC',
    };
    return {
      for (final entry in Platform.environment.entries)
        if (allowed.contains(entry.key.toUpperCase())) entry.key: entry.value,
    };
  }

  void _onLine(String line) {
    if (line.trim().isEmpty) return;
    Object? decoded;
    try {
      decoded = jsonDecode(line);
    } on Object {
      return;
    }
    if (decoded is! Map) return;
    final id = decoded['id'];
    if (id is! int) return;
    final completer = _pending.remove(id);
    if (completer == null || completer.isCompleted) return;
    final rawError = decoded['error'];
    if (rawError is Map) {
      final message = rawError['message'];
      completer.complete(
        _RpcResponse(null, message is String ? message : 'MCP 返回 error'),
      );
      return;
    }
    final result = decoded['result'];
    completer.complete(
      _RpcResponse(
        result is Map ? Map<String, Object?>.from(result) : null,
        null,
      ),
    );
  }

  void _onErrorLine(String line) {
    if (_stderr.length < 2000) _stderr.write('${_single(line)}\n');
  }

  void _onClosed() {
    _closed = true;
    for (final pending in _pending.values) {
      if (!pending.isCompleted) {
        pending.complete(_RpcResponse(null, 'MCP server 已关闭'));
      }
    }
    _pending.clear();
  }

  Future<_RpcResponse> request(
    String method, {
    Map<String, Object?>? params,
  }) async {
    if (_closed) return const _RpcResponse(null, 'MCP server 已关闭');
    final id = _nextId++;
    final completer = Completer<_RpcResponse>();
    _pending[id] = completer;
    try {
      final payload = <String, Object?>{
        'jsonrpc': '2.0',
        'id': id,
        'method': method,
      };
      if (params != null) payload['params'] = params;
      process.stdin.write('${jsonEncode(payload)}\n');
      await process.stdin.flush();
    } on Object {
      _pending.remove(id);
      return const _RpcResponse(null, 'MCP server 输入已关闭');
    }
    try {
      return await completer.future.timeout(timeout);
    } on TimeoutException {
      _pending.remove(id);
      return _RpcResponse(null, 'MCP 请求超时（${timeout.inSeconds}s）');
    }
  }

  void notify(String method, {Map<String, Object?>? params}) {
    if (_closed) return;
    try {
      final payload = <String, Object?>{'jsonrpc': '2.0', 'method': method};
      if (params != null) payload['params'] = params;
      process.stdin.write('${jsonEncode(payload)}\n');
    } on Object {
      // A dead server will be reported by the next request.
    }
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    try {
      await process.stdin.close().timeout(const Duration(seconds: 1));
    } on Object {
      // Best effort; kill below is authoritative.
    }
    try {
      process.kill();
    } on Object {
      // Already gone.
    }
    try {
      await process.exitCode.timeout(const Duration(seconds: 2));
    } on Object {
      try {
        process.kill(ProcessSignal.sigkill);
      } on Object {
        // Nothing else can be done safely.
      }
    }
    await _lines.cancel();
    await _errs.cancel();
  }

  String diagnostic() => _stderr.toString().trim();
}

String _single(String value) => value.replaceAll(RegExp(r'\s+'), ' ').trim();

String _safeError(Object error) {
  if (error is McpStdioException) return error.message;
  return error.runtimeType.toString();
}

String _clip(String value, int max) =>
    value.length <= max ? value : '${value.substring(0, max)}…（已截断）';

Future<Map<String, Object?>> _initialize(
  _StdioConnection connection, {
  required Duration timeout,
}) async {
  final response = await connection
      .request(
        'initialize',
        params: const {
          'protocolVersion': '2024-11-05',
          'capabilities': <String, Object?>{},
          'clientInfo': {'name': 'slh', 'version': '0.1.0'},
        },
      )
      .timeout(timeout);
  if (response.error != null) {
    throw McpStdioException('initialize 失败：${_clip(response.error!, 500)}');
  }
  if (response.result == null) {
    throw const McpStdioException('initialize 响应无效');
  }
  connection.notify('notifications/initialized');
  return response.result!;
}

String _toolName(String serverId, String original) {
  final tail = original
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9_-]+'), '_')
      .replaceAll(RegExp(r'_+'), '_');
  final raw = 'mcp_${serverId}_${tail.isEmpty ? 'tool' : tail}';
  return raw.length <= 64 ? raw : raw.substring(0, 64);
}

String _mcpDescription(
  McpStdioPluginConfig config,
  Map<String, Object?> serverTool,
) {
  final raw = serverTool['description'];
  final text = raw is String ? _single(raw) : '';
  return _clip(
    '[MCP · ${config.name}] ${text.isEmpty ? config.description : text}',
    1200,
  );
}

String _workspaceCwd(String? Function()? root) {
  final value = root?.call()?.trim() ?? '';
  if (value.isNotEmpty && Directory(value).existsSync()) return value;
  return Directory.current.path;
}

/// A model-facing MCP tool. Every call requires a fresh user approval; the
/// server process is spawned only after approval and is closed after the call.
final class McpStdioTool implements SlhAgentTool {
  McpStdioTool({
    required this.config,
    required this.originalName,
    required this.serverTool,
    required this.approvalBroker,
    this.workspaceRootProvider,
    this.pluginDirectory,
  }) : spec = SlhToolSpec(
         name: _toolName(config.id, originalName),
         description: _mcpDescription(config, serverTool),
         inputSchema: serverTool['inputSchema'] is Map
             ? Map<String, Object?>.from(serverTool['inputSchema']! as Map)
             : const {'type': 'object', 'properties': <String, Object?>{}},
         readOnly:
             (serverTool['annotations'] is Map &&
             (serverTool['annotations']! as Map)['readOnlyHint'] == true),
       );

  final McpStdioPluginConfig config;
  final String originalName;
  final Map<String, Object?> serverTool;
  final SlhInputApprovalBroker? approvalBroker;
  final String? Function()? workspaceRootProvider;
  final String? pluginDirectory;
  @override
  final SlhToolSpec spec;

  @override
  Future<SlhToolResult> call(Map<String, Object?> input) async {
    final broker = approvalBroker;
    if (broker == null) {
      return const SlhToolResult.error(
        'MCP 工具调用需要审批 surface；未启动 server，未执行工具。',
      );
    }
    final argumentText = _clip(_single(jsonEncode(input)), 700);
    final request = SlhInputApprovalRequest(
      toolName: 'mcp_call',
      target: _clip(_single('${config.name} / $originalName'), 300),
      actions: [
        _clip(
          _single(
            '启动本地 stdio MCP server（不经过 shell）：${config.command} '
            '${config.args.join(' ')}',
          ),
          1000,
        ),
        _clip(_single('调用工具：$originalName；参数：$argumentText'), 1200),
        '超时 ${config.timeoutSeconds}s；输出有界；本次调用结束后关闭 server 进程',
      ],
    );
    final decision = await broker.request(request);
    if (!decision.approved) {
      return SlhToolResult.error(
        'MCP 工具调用未获批准（${_single(decision.reason ?? 'denied')}）；'
        '未启动 server，未执行工具。',
      );
    }
    final timeout = Duration(seconds: config.timeoutSeconds);
    final deadline = DateTime.now().add(timeout);
    Duration remaining() {
      final left = deadline.difference(DateTime.now());
      return left.isNegative ? Duration.zero : left;
    }

    _StdioConnection? connection;
    try {
      connection = await _StdioConnection.start(
        command: config.command,
        args: config.args,
        workingDirectory: _workspaceCwd(workspaceRootProvider),
        timeout: timeout,
      ).timeout(timeout);
      await _initialize(connection, timeout: timeout).timeout(remaining());
      final response = await connection
          .request(
            'tools/call',
            params: {'name': originalName, 'arguments': input},
          )
          .timeout(remaining());
      if (response.error != null) {
        final stderr = connection.diagnostic();
        return SlhToolResult.error(
          _clip(
            'MCP 工具调用失败：${response.error!}'
            '${stderr.isEmpty ? '' : '\nserver stderr: ${_clip(stderr, 1200)}'}',
            12000,
          ),
        );
      }
      final result = response.result ?? const <String, Object?>{};
      final isError = result['isError'] == true;
      final content = result['content'];
      final text = StringBuffer();
      if (content is List) {
        for (final item in content) {
          if (item is! Map) continue;
          if (item['type'] == 'text' && item['text'] is String) {
            text.writeln(item['text']! as String);
          } else {
            text.writeln(jsonEncode(item));
          }
          if (text.length > spec.maxOutputChars) break;
        }
      }
      final output = _clip(
        text.toString().trim().isEmpty
            ? jsonEncode(result)
            : text.toString().trim(),
        spec.maxOutputChars,
      );
      return isError
          ? SlhToolResult.error(output)
          : SlhToolResult(text: output);
    } on TimeoutException {
      return const SlhToolResult.error('MCP 工具调用超时；本次调用启动的 server 进程已关闭。');
    } on McpStdioException catch (error) {
      return SlhToolResult.error(_clip(error.message, 12000));
    } on Object catch (error) {
      return SlhToolResult.error(
        _clip('MCP 工具调用异常：${_safeError(error)}', 12000),
      );
    } finally {
      await connection?.close();
    }
  }
}

/// Start a configured server only to run initialize + tools/list, then close
/// it. No server process is kept alive between calls.
Future<List<SlhAgentTool>> discoverMcpStdioTools(
  McpStdioPluginConfig config, {
  SlhInputApprovalBroker? approvalBroker,
  String? Function()? workspaceRootProvider,
  String? pluginDirectory,
}) async {
  if (!config.enabled) return const [];
  final timeout = Duration(seconds: config.timeoutSeconds);
  final stopwatch = Stopwatch()..start();
  _StdioConnection? connection;
  try {
    connection = await _StdioConnection.start(
      command: config.command,
      args: config.args,
      workingDirectory: _workspaceCwd(workspaceRootProvider),
      timeout: timeout,
    ).timeout(timeout);
    await _initialize(connection, timeout: timeout);
    final remaining = timeout - stopwatch.elapsed;
    if (remaining.isNegative) throw const McpStdioException('MCP 初始化超时');
    final response = await connection.request('tools/list').timeout(remaining);
    if (response.error != null) {
      final stderr = connection.diagnostic();
      throw McpStdioException(
        'tools/list 失败：${_clip(response.error!, 500)}'
        '${stderr.isEmpty ? '' : '；server stderr: ${_clip(stderr, 800)}'}',
      );
    }
    final tools = response.result?['tools'];
    if (tools is! List) throw const McpStdioException('tools/list 响应无效');
    final result = <SlhAgentTool>[];
    for (final item in tools.take(config.maxTools)) {
      if (item is! Map) continue;
      final map = Map<String, Object?>.from(item);
      final originalName = map['name'];
      if (originalName is! String ||
          originalName.trim().isEmpty ||
          originalName.length > 128) {
        continue;
      }
      result.add(
        McpStdioTool(
          config: config,
          originalName: originalName.trim(),
          serverTool: map,
          approvalBroker: approvalBroker,
          workspaceRootProvider: workspaceRootProvider,
          pluginDirectory: pluginDirectory,
        ),
      );
    }
    return result;
  } on TimeoutException {
    throw McpStdioException('MCP server 初始化超时（${config.timeoutSeconds}s）');
  } on McpStdioException {
    rethrow;
  } on Object catch (error) {
    throw McpStdioException('MCP server 加载失败：${_safeError(error)}');
  } finally {
    await connection?.close();
  }
}
