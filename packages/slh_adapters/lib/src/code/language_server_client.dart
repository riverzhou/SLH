import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'language_server_registry.dart';

String _lspUriKey(String uri) {
  try {
    final parsed = Uri.parse(uri);
    if (parsed.scheme.toLowerCase() == 'file') {
      final normalized = p.normalize(parsed.toFilePath());
      return Platform.isWindows ? normalized.toLowerCase() : normalized;
    }
  } on Object {
    // Non-file or malformed URIs are matched by their exact string.
  }
  return uri;
}

Object? _lookupSettingsSection(Object? settings, String section) {
  if (settings is! Map) return null;
  if (settings.containsKey(section)) return settings[section];
  Object? current = settings;
  for (final part in section.split('.')) {
    if (current is! Map || !current.containsKey(part)) return null;
    current = current[part];
  }
  return current;
}

Future<void> _terminateLanguageServerProcess(Process process) async {
  if (Platform.isWindows) {
    try {
      await Process.run('taskkill', [
        '/PID',
        '${process.pid}',
        '/T',
        '/F',
      ]).timeout(const Duration(seconds: 2));
    } on Object {
      // Fall through to the direct child kill if taskkill is unavailable.
    }
  }
  try {
    process.kill();
  } on Object {
    // The process may already have exited.
  }
  try {
    await process.exitCode.timeout(const Duration(seconds: 2));
  } on TimeoutException {
    // The caller has already recorded the result/timeout.
  }
}

/// A bounded failure talking to a language server (LSP over stdio).
final class LspException implements Exception {
  const LspException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// One LSP DocumentSymbol, including the server's hierarchical children.
final class LspDocumentSymbol {
  const LspDocumentSymbol({
    required this.name,
    required this.detail,
    required this.kind,
    required this.rangeStartLine,
    required this.rangeStartColumn,
    required this.rangeEndLine,
    required this.rangeEndColumn,
    required this.selectionStartLine,
    required this.selectionStartColumn,
    required this.selectionEndLine,
    required this.selectionEndColumn,
    required this.children,
  });

  factory LspDocumentSymbol.fromJson(Object? raw) {
    if (raw is! Map) {
      throw const LspException('documentSymbol entry is not an object.');
    }
    final name = raw['name'];
    final kind = raw['kind'];
    final range = raw['range'] ?? raw['location']?['range'];
    final selectionRange = raw['selectionRange'] ?? range;
    if (name is! String || kind is! int) {
      throw const LspException('documentSymbol entry is missing name or kind.');
    }
    final rangeFields = _positionFields(range, 'range');
    final selectionFields = _positionFields(selectionRange, 'selectionRange');
    final detail = raw['detail'];
    final rawChildren = raw['children'];
    final children = <LspDocumentSymbol>[];
    if (rawChildren is List) {
      for (final child in rawChildren) {
        children.add(LspDocumentSymbol.fromJson(child));
      }
    } else if (rawChildren != null) {
      throw const LspException('documentSymbol children is not a list.');
    }
    return LspDocumentSymbol(
      name: name,
      detail: detail is String ? detail : '',
      kind: kind,
      rangeStartLine: rangeFields.$1,
      rangeStartColumn: rangeFields.$2,
      rangeEndLine: rangeFields.$3,
      rangeEndColumn: rangeFields.$4,
      selectionStartLine: selectionFields.$1,
      selectionStartColumn: selectionFields.$2,
      selectionEndLine: selectionFields.$3,
      selectionEndColumn: selectionFields.$4,
      children: children,
    );
  }

  final String name;
  final String detail;
  final int kind;
  final int rangeStartLine;
  final int rangeStartColumn;
  final int rangeEndLine;
  final int rangeEndColumn;
  final int selectionStartLine;
  final int selectionStartColumn;
  final int selectionEndLine;
  final int selectionEndColumn;
  final List<LspDocumentSymbol> children;
}

(int, int, int, int) _positionFields(Object? range, String label) {
  if (range is! Map) {
    throw LspException('documentSymbol $label is not an object.');
  }
  final start = range['start'];
  final end = range['end'];
  if (start is! Map || end is! Map) {
    throw LspException('documentSymbol $label is missing start/end.');
  }
  final sl = start['line'];
  final sc = start['character'];
  final el = end['line'];
  final ec = end['character'];
  if (sl is! int || sc is! int || el is! int || ec is! int) {
    throw LspException('documentSymbol $label has non-integer positions.');
  }
  return (sl, sc, el, ec);
}

/// One LSP Location (definition target or reference occurrence).
///
/// Positions are zero-based UTF-16 code units exactly as sent by the server.
final class LspLocation {
  const LspLocation({
    required this.uri,
    required this.rangeStartLine,
    required this.rangeStartColumn,
    required this.rangeEndLine,
    required this.rangeEndColumn,
    required this.selectionStartLine,
    required this.selectionStartColumn,
    required this.selectionEndLine,
    required this.selectionEndColumn,
  });

  factory LspLocation.fromJson(Object? raw) {
    if (raw is! Map) {
      throw const LspException('location entry is not an object.');
    }
    final targetUri = raw['targetUri'];
    if (targetUri is String) {
      // LocationLink (definition with linkSupport).
      final range = _positionFields(raw['targetRange'], 'targetRange');
      final selection = _positionFields(
        raw['targetSelectionRange'] ?? raw['targetRange'],
        'targetSelectionRange',
      );
      return LspLocation(
        uri: targetUri,
        rangeStartLine: range.$1,
        rangeStartColumn: range.$2,
        rangeEndLine: range.$3,
        rangeEndColumn: range.$4,
        selectionStartLine: selection.$1,
        selectionStartColumn: selection.$2,
        selectionEndLine: selection.$3,
        selectionEndColumn: selection.$4,
      );
    }
    final uri = raw['uri'];
    if (uri is! String) {
      throw const LspException('location entry is missing uri.');
    }
    final range = _positionFields(raw['range'], 'range');
    return LspLocation(
      uri: uri,
      rangeStartLine: range.$1,
      rangeStartColumn: range.$2,
      rangeEndLine: range.$3,
      rangeEndColumn: range.$4,
      selectionStartLine: range.$1,
      selectionStartColumn: range.$2,
      selectionEndLine: range.$3,
      selectionEndColumn: range.$4,
    );
  }

  final String uri;
  final int rangeStartLine;
  final int rangeStartColumn;
  final int rangeEndLine;
  final int rangeEndColumn;
  final int selectionStartLine;
  final int selectionStartColumn;
  final int selectionEndLine;
  final int selectionEndColumn;
}

List<LspLocation> _parseLspLocations(Object? result) {
  if (result == null) return const <LspLocation>[];
  if (result is List) {
    return [for (final raw in result) LspLocation.fromJson(raw)];
  }
  if (result is Map) {
    return [LspLocation.fromJson(result)];
  }
  throw const LspException('Unexpected LSP location result (not a list).');
}

Future<T> _withLanguageServerConnection<T>({
  required LanguageServerSpec server,
  required String workspaceRoot,
  required Duration timeout,
  required Future<T> Function(_LspConnection connection) action,
}) async {
  final deadline = DateTime.now().add(timeout);
  Process? process;
  _LspConnection? connection;
  try {
    final executable = server.executable;
    if (executable == null) {
      throw LspException(
        server.unavailableReason ??
            '${server.displayName} language server is unavailable.',
      );
    }
    process = await Process.start(
      executable,
      server.args,
      workingDirectory: workspaceRoot,
    );
    final liveConnection = _LspConnection(
      process,
      workspaceRoot,
      deadline,
      timeout,
      server,
    );
    connection = liveConnection;
    final value = await action(liveConnection);
    await liveConnection.gracefulShutdown();
    return value;
  } on ProcessException catch (e) {
    throw LspException(
      '${server.displayName} language server failed to start: ${e.message}.',
    );
  } on TimeoutException {
    throw LspException(
      '${server.displayName} language server timed out after '
      '${timeout.inMilliseconds}ms; '
      'the server was stopped.',
    );
  } on LspException {
    rethrow;
  } on FormatException catch (e) {
    throw LspException(
      'Invalid ${server.displayName} language server response: ${e.message}',
    );
  } finally {
    try {
      await process?.stdin.close();
    } on Object {
      // The server may already have closed its stdin.
    }
    if (process != null) {
      await _terminateLanguageServerProcess(process);
    }
    connection?.dispose();
  }
}

Future<T> _withLanguageServerDocumentConnection<T>({
  required LanguageServerSpec server,
  required String workspaceRoot,
  required String filePath,
  required String fileText,
  required Duration timeout,
  required Future<T> Function(_LspConnection connection, String fileUri) action,
}) {
  final fileUri = Uri.file(filePath).toString();
  return _withLanguageServerConnection<T>(
    server: server,
    workspaceRoot: workspaceRoot,
    timeout: timeout,
    action: (connection) async {
      await connection.initializeDocument(fileUri, fileText);
      if (server.waitForServerStatus) {
        await connection.waitUntilQuiescent();
      }
      return action(connection, fileUri);
    },
  );
}

/// Runs one bounded `documentSymbol` query with a fresh language server.
///
/// The server is started for this call, receives initialize/initialized,
/// didOpen, documentSymbol, shutdown, exit, and is killed in `finally` if it
/// did not exit. It never edits documents or invokes any LSP pattern/action.
Future<List<LspDocumentSymbol>> readDocumentSymbols({
  required LanguageServerSpec server,
  required String workspaceRoot,
  required String filePath,
  required String fileText,
  Duration timeout = const Duration(seconds: 20),
}) {
  return _withLanguageServerDocumentConnection(
    server: server,
    workspaceRoot: workspaceRoot,
    filePath: filePath,
    fileText: fileText,
    timeout: timeout,
    action: (connection, fileUri) async {
      connection.requireCapability(
        'documentSymbolProvider',
        'textDocument/documentSymbol',
      );
      final result = await connection._request('textDocument/documentSymbol', {
        'textDocument': {'uri': fileUri},
      });
      if (result == null) return const <LspDocumentSymbol>[];
      if (result is! List) {
        throw const LspException(
          'Unexpected documentSymbol result (not a list).',
        );
      }
      return [for (final raw in result) LspDocumentSymbol.fromJson(raw)];
    },
  );
}

/// Runs one read-only LSP `textDocument/definition` query at a zero-based
/// line/column (UTF-16 code units).
Future<List<LspLocation>> readDefinitions({
  required LanguageServerSpec server,
  required String workspaceRoot,
  required String filePath,
  required String fileText,
  required int line,
  required int column,
  Duration timeout = const Duration(seconds: 20),
}) {
  return _withLanguageServerDocumentConnection(
    server: server,
    workspaceRoot: workspaceRoot,
    filePath: filePath,
    fileText: fileText,
    timeout: timeout,
    action: (connection, fileUri) async {
      connection.requireCapability(
        'definitionProvider',
        'textDocument/definition',
      );
      final result = await connection._request('textDocument/definition', {
        'textDocument': {'uri': fileUri},
        'position': {'line': line, 'character': column},
      });
      return _parseLspLocations(result);
    },
  );
}

/// Runs one read-only LSP `textDocument/implementation` query at a zero-based
/// line/column (UTF-16 code units).
Future<List<LspLocation>> readImplementations({
  required LanguageServerSpec server,
  required String workspaceRoot,
  required String filePath,
  required String fileText,
  required int line,
  required int column,
  Duration timeout = const Duration(seconds: 20),
}) {
  return _withLanguageServerDocumentConnection(
    server: server,
    workspaceRoot: workspaceRoot,
    filePath: filePath,
    fileText: fileText,
    timeout: timeout,
    action: (connection, fileUri) async {
      connection.requireCapability(
        'implementationProvider',
        'textDocument/implementation',
      );
      final result = await connection._request('textDocument/implementation', {
        'textDocument': {'uri': fileUri},
        'position': {'line': line, 'character': column},
      });
      return _parseLspLocations(result);
    },
  );
}

/// Runs one read-only LSP `textDocument/typeDefinition` query at a zero-based
/// line/column (UTF-16 code units).
Future<List<LspLocation>> readTypeDefinitions({
  required LanguageServerSpec server,
  required String workspaceRoot,
  required String filePath,
  required String fileText,
  required int line,
  required int column,
  Duration timeout = const Duration(seconds: 20),
}) {
  return _withLanguageServerDocumentConnection(
    server: server,
    workspaceRoot: workspaceRoot,
    filePath: filePath,
    fileText: fileText,
    timeout: timeout,
    action: (connection, fileUri) async {
      connection.requireCapability(
        'typeDefinitionProvider',
        'textDocument/typeDefinition',
      );
      final result = await connection._request('textDocument/typeDefinition', {
        'textDocument': {'uri': fileUri},
        'position': {'line': line, 'character': column},
      });
      return _parseLspLocations(result);
    },
  );
}

/// Runs one read-only LSP `textDocument/references` query at a zero-based
/// line/column (UTF-16 code units). `includeDeclaration` mirrors the LSP
/// context flag (whether the declaration site itself is included).
Future<List<LspLocation>> readReferences({
  required LanguageServerSpec server,
  required String workspaceRoot,
  required String filePath,
  required String fileText,
  required int line,
  required int column,
  required bool includeDeclaration,
  Duration timeout = const Duration(seconds: 20),
}) {
  return _withLanguageServerDocumentConnection(
    server: server,
    workspaceRoot: workspaceRoot,
    filePath: filePath,
    fileText: fileText,
    timeout: timeout,
    action: (connection, fileUri) async {
      connection.requireCapability(
        'referencesProvider',
        'textDocument/references',
      );
      final result = await connection._request('textDocument/references', {
        'textDocument': {'uri': fileUri},
        'position': {'line': line, 'character': column},
        'context': {'includeDeclaration': includeDeclaration},
      });
      return _parseLspLocations(result);
    },
  );
}

final class LspSignatureParameter {
  const LspSignatureParameter({
    required this.label,
    required this.documentation,
  });

  final String label;
  final String documentation;
}

final class LspSignature {
  const LspSignature({
    required this.label,
    required this.documentation,
    required this.parameters,
  });

  final String label;
  final String documentation;
  final List<LspSignatureParameter> parameters;
}

final class LspSignatureHelp {
  const LspSignatureHelp({
    required this.signatures,
    required this.activeSignature,
    required this.activeParameter,
  });

  final List<LspSignature> signatures;
  final int activeSignature;
  final int? activeParameter;
}

String _signatureParameterLabel(Object? raw, String signatureLabel) {
  if (raw is String) return raw;
  if (raw is List && raw.length == 2) {
    final start = raw[0];
    final end = raw[1];
    if (start is int && end is int && start >= 0 && end >= start) {
      final units = signatureLabel.codeUnits;
      if (end <= units.length) {
        return String.fromCharCodes(units.sublist(start, end));
      }
    }
  }
  return '';
}

LspSignatureHelp? _parseSignatureHelp(Object? raw) {
  if (raw == null) return null;
  if (raw is! Map) {
    throw const LspException('signatureHelp result is not an object.');
  }
  final rawSignatures = raw['signatures'];
  if (rawSignatures is! List) {
    throw const LspException('signatureHelp signatures is not a list.');
  }
  final signatures = <LspSignature>[];
  for (final item in rawSignatures) {
    if (item is! Map) {
      throw const LspException('signatureHelp signature is not an object.');
    }
    final label = item['label'];
    if (label is! String) {
      throw const LspException('signatureHelp signature is missing label.');
    }
    final parameters = <LspSignatureParameter>[];
    final rawParameters = item['parameters'];
    if (rawParameters is List) {
      for (final parameter in rawParameters) {
        if (parameter is! Map) {
          throw const LspException('signatureHelp parameter is not an object.');
        }
        final documentation = parameter['documentation'];
        parameters.add(
          LspSignatureParameter(
            label: _signatureParameterLabel(parameter['label'], label),
            documentation: documentation == null
                ? ''
                : _hoverContentsToText(documentation),
          ),
        );
      }
    }
    final documentation = item['documentation'];
    signatures.add(
      LspSignature(
        label: label,
        documentation: documentation == null
            ? ''
            : _hoverContentsToText(documentation),
        parameters: parameters,
      ),
    );
  }
  final activeSignature = raw['activeSignature'];
  final activeParameter = raw['activeParameter'];
  return LspSignatureHelp(
    signatures: signatures,
    activeSignature: activeSignature is int ? activeSignature : 0,
    activeParameter: activeParameter is int ? activeParameter : null,
  );
}

/// Runs one read-only LSP `textDocument/signatureHelp` query at a zero-based
/// line/column (UTF-16 code units), normalizing only the returned signature
/// labels, parameter labels and documentation text.
Future<LspSignatureHelp?> readSignatureHelp({
  required LanguageServerSpec server,
  required String workspaceRoot,
  required String filePath,
  required String fileText,
  required int line,
  required int column,
  Duration timeout = const Duration(seconds: 20),
}) {
  return _withLanguageServerDocumentConnection(
    server: server,
    workspaceRoot: workspaceRoot,
    filePath: filePath,
    fileText: fileText,
    timeout: timeout,
    action: (connection, fileUri) async {
      connection.requireCapability(
        'signatureHelpProvider',
        'textDocument/signatureHelp',
      );
      final result = await connection._request('textDocument/signatureHelp', {
        'textDocument': {'uri': fileUri},
        'position': {'line': line, 'character': column},
      });
      return _parseSignatureHelp(result);
    },
  );
}

final class LspCallRange {
  const LspCallRange({
    required this.startLine,
    required this.startColumn,
    required this.endLine,
    required this.endColumn,
  });

  final int startLine;
  final int startColumn;
  final int endLine;
  final int endColumn;
}

final class LspCallHierarchyItem {
  const LspCallHierarchyItem({
    required this.name,
    required this.kind,
    required this.detail,
    required this.uri,
    required this.rangeStartLine,
    required this.rangeStartColumn,
    required this.rangeEndLine,
    required this.rangeEndColumn,
    required this.selectionStartLine,
    required this.selectionStartColumn,
    required this.selectionEndLine,
    required this.selectionEndColumn,
    required this.raw,
  });

  factory LspCallHierarchyItem.fromJson(Object? value) {
    if (value is! Map) {
      throw const LspException('callHierarchy item is not an object.');
    }
    final name = value['name'];
    final uri = value['uri'];
    if (name is! String || uri is! String) {
      throw const LspException('callHierarchy item is missing name or uri.');
    }
    final range = _positionFields(value['range'], 'range');
    final selection = _positionFields(
      value['selectionRange'] ?? value['range'],
      'selectionRange',
    );
    final kind = value['kind'];
    final detail = value['detail'];
    return LspCallHierarchyItem(
      name: name,
      kind: kind is int ? kind : 0,
      detail: detail is String ? detail : '',
      uri: uri,
      rangeStartLine: range.$1,
      rangeStartColumn: range.$2,
      rangeEndLine: range.$3,
      rangeEndColumn: range.$4,
      selectionStartLine: selection.$1,
      selectionStartColumn: selection.$2,
      selectionEndLine: selection.$3,
      selectionEndColumn: selection.$4,
      raw: Map<String, Object?>.from(value),
    );
  }

  final String name;
  final int kind;
  final String detail;
  final String uri;
  final int rangeStartLine;
  final int rangeStartColumn;
  final int rangeEndLine;
  final int rangeEndColumn;
  final int selectionStartLine;
  final int selectionStartColumn;
  final int selectionEndLine;
  final int selectionEndColumn;
  final Map<String, Object?> raw;
}

final class LspCallHierarchyCall {
  const LspCallHierarchyCall({
    required this.item,
    required this.fromRanges,
    this.children = const <LspCallHierarchyCall>[],
  });

  final LspCallHierarchyItem item;
  final List<LspCallRange> fromRanges;
  final List<LspCallHierarchyCall> children;
}

final class LspCallHierarchyResult {
  const LspCallHierarchyResult({
    required this.preparedItems,
    required this.calls,
    this.nodeBudgetReached = false,
  });

  final List<LspCallHierarchyItem> preparedItems;
  final List<LspCallHierarchyCall> calls;
  final bool nodeBudgetReached;
}

/// Runs one read-only `textDocument/prepareCallHierarchy` query followed by
/// either `callHierarchy/incomingCalls` or `callHierarchy/outgoingCalls` for
/// the first prepared item, in the same fresh language-server session.
Future<LspCallHierarchyResult?> readCallHierarchy({
  required LanguageServerSpec server,
  required String workspaceRoot,
  required String filePath,
  required String fileText,
  required int line,
  required int column,
  required bool outgoing,
  int maxDepth = 1,
  int? maxNodes,
  Duration timeout = const Duration(seconds: 20),
}) {
  return _withLanguageServerDocumentConnection(
    server: server,
    workspaceRoot: workspaceRoot,
    filePath: filePath,
    fileText: fileText,
    timeout: timeout,
    action: (connection, fileUri) async {
      connection.requireCapability(
        'callHierarchyProvider',
        'textDocument/prepareCallHierarchy',
      );
      final prepared = await connection._request(
        'textDocument/prepareCallHierarchy',
        {
          'textDocument': {'uri': fileUri},
          'position': {'line': line, 'character': column},
        },
      );
      if (prepared == null) return null;
      if (prepared is! List) {
        throw const LspException(
          'Unexpected prepareCallHierarchy result (not a list).',
        );
      }
      final preparedItems = <LspCallHierarchyItem>[];
      for (final raw in prepared) {
        preparedItems.add(LspCallHierarchyItem.fromJson(raw));
      }
      if (preparedItems.isEmpty) {
        return const LspCallHierarchyResult(
          preparedItems: <LspCallHierarchyItem>[],
          calls: <LspCallHierarchyCall>[],
        );
      }
      final method = outgoing
          ? 'callHierarchy/outgoingCalls'
          : 'callHierarchy/incomingCalls';
      var remaining = maxNodes;
      var budgetReached = false;
      String itemKey(LspCallHierarchyItem item) =>
          '${item.uri}|${item.selectionStartLine}:'
          '${item.selectionStartColumn}';

      Future<List<LspCallHierarchyCall>> fetchCalls(
        LspCallHierarchyItem parent,
        int depthRemaining,
        Set<String> ancestors,
      ) async {
        final rawResult = await connection._request(method, {
          'item': parent.raw,
        });
        if (rawResult == null) return const <LspCallHierarchyCall>[];
        if (rawResult is! List) {
          throw const LspException(
            'Unexpected callHierarchy calls result (not a list).',
          );
        }
        final calls = <LspCallHierarchyCall>[];
        for (final entry in rawResult) {
          if (remaining != null && remaining! <= 0) {
            budgetReached = true;
            break;
          }
          if (entry is! Map) {
            throw const LspException(
              'callHierarchy call entry is not an object.',
            );
          }
          final other = entry[outgoing ? 'to' : 'from'];
          final rangesRaw = entry['fromRanges'];
          if (other == null || rangesRaw is! List) {
            throw const LspException(
              'callHierarchy call entry is missing target or ranges.',
            );
          }
          final ranges = <LspCallRange>[];
          for (final rawRange in rangesRaw) {
            final fields = _positionFields(rawRange, 'fromRanges');
            ranges.add(
              LspCallRange(
                startLine: fields.$1,
                startColumn: fields.$2,
                endLine: fields.$3,
                endColumn: fields.$4,
              ),
            );
          }
          final item = LspCallHierarchyItem.fromJson(other);
          if (remaining != null) remaining = remaining! - 1;
          var children = const <LspCallHierarchyCall>[];
          final key = itemKey(item);
          if (depthRemaining > 1 && !ancestors.contains(key)) {
            children = await fetchCalls(item, depthRemaining - 1, {
              ...ancestors,
              key,
            });
          }
          calls.add(
            LspCallHierarchyCall(
              item: item,
              fromRanges: ranges,
              children: children,
            ),
          );
        }
        return calls;
      }

      final root = preparedItems.first;
      final calls = await fetchCalls(root, maxDepth < 1 ? 1 : maxDepth, {
        itemKey(root),
      });
      return LspCallHierarchyResult(
        preparedItems: preparedItems,
        calls: calls,
        nodeBudgetReached: budgetReached,
      );
    },
  );
}

final class LspTypeHierarchyResult {
  const LspTypeHierarchyResult({
    required this.preparedItems,
    required this.related,
  });

  final List<LspCallHierarchyItem> preparedItems;
  final List<LspCallHierarchyItem> related;
}

/// Runs one read-only `textDocument/prepareTypeHierarchy` query followed by
/// either `typeHierarchy/supertypes` or `typeHierarchy/subtypes` for the first
/// prepared item, in the same fresh language-server session.
Future<LspTypeHierarchyResult?> readTypeHierarchy({
  required LanguageServerSpec server,
  required String workspaceRoot,
  required String filePath,
  required String fileText,
  required int line,
  required int column,
  required bool supertypes,
  Duration timeout = const Duration(seconds: 20),
}) {
  return _withLanguageServerDocumentConnection(
    server: server,
    workspaceRoot: workspaceRoot,
    filePath: filePath,
    fileText: fileText,
    timeout: timeout,
    action: (connection, fileUri) async {
      connection.requireCapability(
        'typeHierarchyProvider',
        'textDocument/prepareTypeHierarchy',
      );
      final prepared = await connection._request(
        'textDocument/prepareTypeHierarchy',
        {
          'textDocument': {'uri': fileUri},
          'position': {'line': line, 'character': column},
        },
      );
      if (prepared == null) return null;
      if (prepared is! List) {
        throw const LspException(
          'Unexpected prepareTypeHierarchy result (not a list).',
        );
      }
      final preparedItems = <LspCallHierarchyItem>[];
      for (final raw in prepared) {
        preparedItems.add(LspCallHierarchyItem.fromJson(raw));
      }
      if (preparedItems.isEmpty) {
        return const LspTypeHierarchyResult(
          preparedItems: <LspCallHierarchyItem>[],
          related: <LspCallHierarchyItem>[],
        );
      }
      final rawRelated = await connection._request(
        supertypes ? 'typeHierarchy/supertypes' : 'typeHierarchy/subtypes',
        {'item': preparedItems.first.raw},
      );
      if (rawRelated == null) {
        return LspTypeHierarchyResult(
          preparedItems: preparedItems,
          related: const <LspCallHierarchyItem>[],
        );
      }
      if (rawRelated is! List) {
        throw const LspException(
          'Unexpected typeHierarchy related result (not a list).',
        );
      }
      final related = <LspCallHierarchyItem>[];
      for (final raw in rawRelated) {
        related.add(LspCallHierarchyItem.fromJson(raw));
      }
      return LspTypeHierarchyResult(
        preparedItems: preparedItems,
        related: related,
      );
    },
  );
}

final class LspSelectionRange {
  const LspSelectionRange({
    required this.startLine,
    required this.startColumn,
    required this.endLine,
    required this.endColumn,
    required this.parent,
  });

  factory LspSelectionRange.fromJson(Object? raw, {int depth = 0}) {
    if (depth > 32) {
      throw const LspException('selectionRange nesting exceeds 32.');
    }
    if (raw is! Map) {
      throw const LspException('selectionRange entry is not an object.');
    }
    final range = _positionFields(raw['range'], 'range');
    final parentRaw = raw['parent'];
    final parent = parentRaw == null
        ? null
        : LspSelectionRange.fromJson(parentRaw, depth: depth + 1);
    return LspSelectionRange(
      startLine: range.$1,
      startColumn: range.$2,
      endLine: range.$3,
      endColumn: range.$4,
      parent: parent,
    );
  }

  final int startLine;
  final int startColumn;
  final int endLine;
  final int endColumn;
  final LspSelectionRange? parent;
}

/// Runs one read-only LSP `textDocument/selectionRange` query at a zero-based
/// line/column (UTF-16 code units), returning the innermost range and its
/// parent chain.
Future<LspSelectionRange?> readSelectionRange({
  required LanguageServerSpec server,
  required String workspaceRoot,
  required String filePath,
  required String fileText,
  required int line,
  required int column,
  Duration timeout = const Duration(seconds: 20),
}) {
  return _withLanguageServerDocumentConnection(
    server: server,
    workspaceRoot: workspaceRoot,
    filePath: filePath,
    fileText: fileText,
    timeout: timeout,
    action: (connection, fileUri) async {
      connection.requireCapability(
        'selectionRangeProvider',
        'textDocument/selectionRange',
      );
      final result = await connection._request('textDocument/selectionRange', {
        'textDocument': {'uri': fileUri},
        'positions': [
          {'line': line, 'character': column},
        ],
      });
      if (result == null) return null;
      if (result is! List) {
        throw const LspException(
          'Unexpected selectionRange result (not a list).',
        );
      }
      if (result.isEmpty) return null;
      return LspSelectionRange.fromJson(result.first);
    },
  );
}

final class LspFoldingRange {
  const LspFoldingRange({
    required this.startLine,
    required this.endLine,
    required this.startCharacter,
    required this.endCharacter,
    required this.kind,
  });

  factory LspFoldingRange.fromJson(Object? raw) {
    if (raw is! Map) {
      throw const LspException('foldingRange entry is not an object.');
    }
    final startLine = raw['startLine'];
    final endLine = raw['endLine'];
    if (startLine is! int || endLine is! int || startLine < 0 || endLine < 0) {
      throw const LspException('foldingRange has invalid line bounds.');
    }
    if (startLine > endLine) {
      throw const LspException('foldingRange startLine exceeds endLine.');
    }
    int? optionalInt(String key) {
      final value = raw[key];
      if (value == null) return null;
      if (value is! int || value < 0) {
        throw LspException('foldingRange has invalid $key.');
      }
      return value;
    }

    final startCharacter = optionalInt('startCharacter');
    final endCharacter = optionalInt('endCharacter');
    if (startCharacter != null &&
        endCharacter != null &&
        startLine == endLine &&
        startCharacter > endCharacter) {
      throw const LspException(
        'foldingRange startCharacter exceeds endCharacter on the same line.',
      );
    }
    final rawKind = raw['kind'];
    if (rawKind != null && rawKind is! String) {
      throw const LspException('foldingRange kind is not a string.');
    }
    return LspFoldingRange(
      startLine: startLine,
      endLine: endLine,
      startCharacter: startCharacter,
      endCharacter: endCharacter,
      kind: rawKind as String?,
    );
  }

  final int startLine;
  final int endLine;
  final int? startCharacter;
  final int? endCharacter;
  final String? kind;
}

/// Runs one read-only LSP `textDocument/foldingRange` query for a document.
Future<List<LspFoldingRange>> readFoldingRanges({
  required LanguageServerSpec server,
  required String workspaceRoot,
  required String filePath,
  required String fileText,
  Duration timeout = const Duration(seconds: 20),
}) {
  return _withLanguageServerDocumentConnection(
    server: server,
    workspaceRoot: workspaceRoot,
    filePath: filePath,
    fileText: fileText,
    timeout: timeout,
    action: (connection, fileUri) async {
      connection.requireCapability(
        'foldingRangeProvider',
        'textDocument/foldingRange',
      );
      final result = await connection._request('textDocument/foldingRange', {
        'textDocument': {'uri': fileUri},
      });
      if (result == null) return const <LspFoldingRange>[];
      if (result is! List) {
        throw const LspException(
          'Unexpected foldingRange result (not a list).',
        );
      }
      final ranges = <LspFoldingRange>[];
      for (final raw in result) {
        ranges.add(LspFoldingRange.fromJson(raw));
      }
      return ranges;
    },
  );
}

final class LspInlayHint {
  const LspInlayHint({
    required this.line,
    required this.column,
    required this.label,
    required this.kind,
    required this.tooltip,
    required this.paddingLeft,
    required this.paddingRight,
  });

  factory LspInlayHint.fromJson(Object? raw) {
    if (raw is! Map) {
      throw const LspException('inlayHint entry is not an object.');
    }
    final position = raw['position'];
    if (position is! Map) {
      throw const LspException('inlayHint position is not an object.');
    }
    final line = position['line'];
    final column = position['character'];
    if (line is! int || column is! int || line < 0 || column < 0) {
      throw const LspException('inlayHint has invalid position.');
    }
    final rawLabel = raw['label'];
    final String label;
    if (rawLabel is String) {
      label = rawLabel;
    } else if (rawLabel is List) {
      final parts = <String>[];
      for (final part in rawLabel) {
        if (part is! Map || part['value'] is! String) {
          throw const LspException('inlayHint label part is invalid.');
        }
        parts.add(part['value'] as String);
      }
      label = parts.join();
    } else {
      throw const LspException(
        'inlayHint label is not a string or parts list.',
      );
    }
    final rawKind = raw['kind'];
    String? kind;
    if (rawKind != null) {
      if (rawKind is! int) {
        throw const LspException('inlayHint kind is not an integer.');
      }
      kind = switch (rawKind) {
        1 => 'type',
        2 => 'parameter',
        _ => 'kind-$rawKind',
      };
    }
    final rawTooltip = raw['tooltip'];
    String? tooltip;
    if (rawTooltip is String) {
      tooltip = rawTooltip;
    } else if (rawTooltip is Map && rawTooltip['value'] is String) {
      tooltip = rawTooltip['value'] as String;
    } else if (rawTooltip != null) {
      throw const LspException('inlayHint tooltip is invalid.');
    }
    final paddingLeft = raw['paddingLeft'];
    final paddingRight = raw['paddingRight'];
    if ((paddingLeft != null && paddingLeft is! bool) ||
        (paddingRight != null && paddingRight is! bool)) {
      throw const LspException('inlayHint padding flag is not a boolean.');
    }
    return LspInlayHint(
      line: line,
      column: column,
      label: label,
      kind: kind,
      tooltip: tooltip,
      paddingLeft: paddingLeft == true,
      paddingRight: paddingRight == true,
    );
  }

  final int line;
  final int column;
  final String label;
  final String? kind;
  final String? tooltip;
  final bool paddingLeft;
  final bool paddingRight;
}

/// Runs one read-only LSP `textDocument/inlayHint` query over an inclusive
/// zero-based line range.
Future<List<LspInlayHint>> readInlayHints({
  required LanguageServerSpec server,
  required String workspaceRoot,
  required String filePath,
  required String fileText,
  required int startLine,
  required int startColumn,
  required int endLine,
  required int endColumn,
  Duration timeout = const Duration(seconds: 20),
}) {
  return _withLanguageServerDocumentConnection(
    server: server,
    workspaceRoot: workspaceRoot,
    filePath: filePath,
    fileText: fileText,
    timeout: timeout,
    action: (connection, fileUri) async {
      connection.requireCapability(
        'inlayHintProvider',
        'textDocument/inlayHint',
      );
      final result = await connection._request('textDocument/inlayHint', {
        'textDocument': {'uri': fileUri},
        'range': {
          'start': {'line': startLine, 'character': startColumn},
          'end': {'line': endLine, 'character': endColumn},
        },
      });
      if (result == null) return const <LspInlayHint>[];
      if (result is! List) {
        throw const LspException('Unexpected inlayHint result (not a list).');
      }
      return [for (final raw in result) LspInlayHint.fromJson(raw)];
    },
  );
}

/// One LSP DocumentLink. Positions are zero-based UTF-16 code units and the
/// target is reported only: SLH never opens or fetches it.
final class LspDocumentLink {
  const LspDocumentLink({
    required this.startLine,
    required this.startColumn,
    required this.endLine,
    required this.endColumn,
    required this.target,
    required this.tooltip,
  });

  factory LspDocumentLink.fromJson(Object? raw) {
    if (raw is! Map) {
      throw const LspException('documentLink entry is not an object.');
    }
    final range = _positionFields(raw['range'], 'range');
    if (range.$1 < 0 ||
        range.$2 < 0 ||
        range.$3 < 0 ||
        range.$4 < 0 ||
        range.$3 < range.$1 ||
        (range.$3 == range.$1 && range.$4 < range.$2)) {
      throw const LspException('documentLink has invalid range bounds.');
    }
    final rawTarget = raw['target'];
    final rawTooltip = raw['tooltip'];
    if ((rawTarget != null && rawTarget is! String) ||
        (rawTooltip != null && rawTooltip is! String)) {
      throw const LspException('documentLink target/tooltip is not a string.');
    }
    return LspDocumentLink(
      startLine: range.$1,
      startColumn: range.$2,
      endLine: range.$3,
      endColumn: range.$4,
      target: rawTarget as String?,
      tooltip: rawTooltip as String?,
    );
  }

  final int startLine;
  final int startColumn;
  final int endLine;
  final int endColumn;
  final String? target;
  final String? tooltip;
}

/// Runs one read-only LSP `textDocument/documentLink` query.
Future<List<LspDocumentLink>> readDocumentLinks({
  required LanguageServerSpec server,
  required String workspaceRoot,
  required String filePath,
  required String fileText,
  int maxResolutions = 50,
  Duration timeout = const Duration(seconds: 20),
}) {
  return _withLanguageServerDocumentConnection(
    server: server,
    workspaceRoot: workspaceRoot,
    filePath: filePath,
    fileText: fileText,
    timeout: timeout,
    action: (connection, fileUri) async {
      connection.requireCapability(
        'documentLinkProvider',
        'textDocument/documentLink',
      );
      final result = await connection._request('textDocument/documentLink', {
        'textDocument': {'uri': fileUri},
      });
      if (result == null) return const <LspDocumentLink>[];
      if (result is! List) {
        throw const LspException(
          'Unexpected documentLink result (not a list).',
        );
      }
      final rawLinks = <Map<String, Object?>>[];
      final links = <LspDocumentLink>[];
      for (final raw in result) {
        if (raw is! Map) {
          throw const LspException('documentLink entry is not an object.');
        }
        final link = raw.cast<String, Object?>();
        rawLinks.add(link);
        links.add(LspDocumentLink.fromJson(link));
      }
      final provider = connection._capabilities['documentLinkProvider'];
      final supportsResolve =
          provider is Map && provider['resolveProvider'] == true;
      if (!supportsResolve || maxResolutions <= 0) return links;
      var resolvedCount = 0;
      final resolvedLinks = <LspDocumentLink>[];
      for (var index = 0; index < links.length; index++) {
        final link = links[index];
        if (link.target == null && resolvedCount < maxResolutions) {
          final resolved = await connection._request(
            'documentLink/resolve',
            rawLinks[index],
          );
          if (resolved is! Map) {
            throw const LspException(
              'Unexpected documentLink/resolve result (not an object).',
            );
          }
          resolvedLinks.add(LspDocumentLink.fromJson(resolved));
          resolvedCount++;
        } else {
          resolvedLinks.add(link);
        }
      }
      return resolvedLinks;
    },
  );
}

/// One LSP CodeLens. Only the range and command metadata are retained; command
/// arguments and opaque data are deliberately not exposed or executed.
final class LspCodeLens {
  const LspCodeLens({
    required this.startLine,
    required this.startColumn,
    required this.endLine,
    required this.endColumn,
    required this.title,
    required this.command,
  });

  factory LspCodeLens.fromJson(Object? raw) {
    if (raw is! Map) {
      throw const LspException('codeLens entry is not an object.');
    }
    final range = _positionFields(raw['range'], 'range');
    if (range.$1 < 0 ||
        range.$2 < 0 ||
        range.$3 < 0 ||
        range.$4 < 0 ||
        range.$3 < range.$1 ||
        (range.$3 == range.$1 && range.$4 < range.$2)) {
      throw const LspException('codeLens has invalid range bounds.');
    }
    String? title;
    String? command;
    final rawCommand = raw['command'];
    if (rawCommand != null) {
      if (rawCommand is! Map) {
        throw const LspException('codeLens command is not an object.');
      }
      final rawTitle = rawCommand['title'];
      final rawId = rawCommand['command'];
      if (rawTitle is! String ||
          rawTitle.trim().isEmpty ||
          rawId is! String ||
          rawId.trim().isEmpty) {
        throw const LspException(
          'codeLens command has a missing title or command id.',
        );
      }
      title = rawTitle;
      command = rawId;
    }
    return LspCodeLens(
      startLine: range.$1,
      startColumn: range.$2,
      endLine: range.$3,
      endColumn: range.$4,
      title: title,
      command: command,
    );
  }

  final int startLine;
  final int startColumn;
  final int endLine;
  final int endColumn;
  final String? title;
  final String? command;
}

/// Runs one read-only LSP `textDocument/codeLens` query. When the server
/// advertises `resolveProvider`, up to [maxResolutions] lenses without a
/// command are filled with `codeLens/resolve`; returned commands are never
/// executed.
Future<List<LspCodeLens>> readCodeLenses({
  required LanguageServerSpec server,
  required String workspaceRoot,
  required String filePath,
  required String fileText,
  int maxResolutions = 50,
  Duration timeout = const Duration(seconds: 20),
}) {
  return _withLanguageServerDocumentConnection(
    server: server,
    workspaceRoot: workspaceRoot,
    filePath: filePath,
    fileText: fileText,
    timeout: timeout,
    action: (connection, fileUri) async {
      connection.requireCapability('codeLensProvider', 'textDocument/codeLens');
      final result = await connection._request('textDocument/codeLens', {
        'textDocument': {'uri': fileUri},
      });
      if (result == null) return const <LspCodeLens>[];
      if (result is! List) {
        throw const LspException('Unexpected codeLens result (not a list).');
      }
      final pairs = <({LspCodeLens lens, Map<String, Object?> raw})>[];
      for (final raw in result) {
        if (raw is! Map) {
          throw const LspException('codeLens entry is not an object.');
        }
        final map = raw.cast<String, Object?>();
        pairs.add((lens: LspCodeLens.fromJson(map), raw: map));
      }
      pairs.sort((a, b) {
        final al = a.lens;
        final bl = b.lens;
        var order = al.startLine.compareTo(bl.startLine);
        if (order != 0) return order;
        order = al.startColumn.compareTo(bl.startColumn);
        if (order != 0) return order;
        order = al.endLine.compareTo(bl.endLine);
        if (order != 0) return order;
        order = al.endColumn.compareTo(bl.endColumn);
        if (order != 0) return order;
        order = (al.title ?? '').compareTo(bl.title ?? '');
        if (order != 0) return order;
        return (al.command ?? '').compareTo(bl.command ?? '');
      });
      final provider = connection._capabilities['codeLensProvider'];
      final supportsResolve =
          provider is Map && provider['resolveProvider'] == true;
      final lenses = <LspCodeLens>[];
      for (var index = 0; index < pairs.length; index++) {
        final pair = pairs[index];
        if (supportsResolve &&
            pair.lens.title == null &&
            index < maxResolutions) {
          final resolved = await connection._request(
            'codeLens/resolve',
            pair.raw,
          );
          if (resolved is! Map) {
            throw const LspException(
              'Unexpected codeLens/resolve result (not an object).',
            );
          }
          lenses.add(LspCodeLens.fromJson(resolved));
        } else {
          lenses.add(pair.lens);
        }
      }
      return lenses;
    },
  );
}

final class LspDocumentHighlight {
  const LspDocumentHighlight({
    required this.startLine,
    required this.startColumn,
    required this.endLine,
    required this.endColumn,
    required this.kind,
  });

  factory LspDocumentHighlight.fromJson(Object? raw) {
    if (raw is! Map) {
      throw const LspException('documentHighlight entry is not an object.');
    }
    final range = _positionFields(raw['range'], 'range');
    final kind = raw['kind'];
    return LspDocumentHighlight(
      startLine: range.$1,
      startColumn: range.$2,
      endLine: range.$3,
      endColumn: range.$4,
      kind: kind is int ? kind : 0,
    );
  }

  final int startLine;
  final int startColumn;
  final int endLine;
  final int endColumn;
  final int kind;
}

/// Runs one read-only LSP `textDocument/documentHighlight` query at a zero-based
/// line/column (UTF-16 code units). The returned ranges are file-relative.
Future<List<LspDocumentHighlight>> readDocumentHighlights({
  required LanguageServerSpec server,
  required String workspaceRoot,
  required String filePath,
  required String fileText,
  required int line,
  required int column,
  Duration timeout = const Duration(seconds: 20),
}) {
  return _withLanguageServerDocumentConnection(
    server: server,
    workspaceRoot: workspaceRoot,
    filePath: filePath,
    fileText: fileText,
    timeout: timeout,
    action: (connection, fileUri) async {
      connection.requireCapability(
        'documentHighlightProvider',
        'textDocument/documentHighlight',
      );
      final result = await connection._request(
        'textDocument/documentHighlight',
        {
          'textDocument': {'uri': fileUri},
          'position': {'line': line, 'character': column},
        },
      );
      if (result == null) return const <LspDocumentHighlight>[];
      if (result is! List) {
        throw const LspException(
          'Unexpected documentHighlight result (not a list).',
        );
      }
      return [for (final entry in result) LspDocumentHighlight.fromJson(entry)];
    },
  );
}

final class LspCompletionItem {
  const LspCompletionItem({
    required this.label,
    required this.kind,
    required this.detail,
    required this.insertText,
    required this.preselect,
    required this.documentation,
    required this.additionalEditCount,
  });

  factory LspCompletionItem.fromJson(Object? raw) {
    if (raw is! Map) {
      throw const LspException('completion item is not an object.');
    }
    final label = raw['label'];
    if (label is! String) {
      throw const LspException('completion item is missing label.');
    }
    final kind = raw['kind'];
    final detail = raw['detail'];
    final insertText = raw['insertText'];
    final textEdit = raw['textEdit'];
    final textEditNewText = textEdit is Map ? textEdit['newText'] : null;
    final preselect = raw['preselect'];
    final rawDocumentation = raw['documentation'];
    final String documentation;
    if (rawDocumentation == null) {
      documentation = '';
    } else if (rawDocumentation is String) {
      documentation = rawDocumentation;
    } else if (rawDocumentation is Map && rawDocumentation['value'] is String) {
      documentation = rawDocumentation['value'] as String;
    } else {
      throw const LspException('completion item documentation is invalid.');
    }
    final rawAdditionalEdits = raw['additionalTextEdits'];
    if (rawAdditionalEdits != null && rawAdditionalEdits is! List) {
      throw const LspException(
        'completion item additionalTextEdits is not a list.',
      );
    }
    return LspCompletionItem(
      label: label,
      kind: kind is int ? kind : 0,
      detail: detail is String ? detail : '',
      insertText: insertText is String
          ? insertText
          : textEditNewText is String
          ? textEditNewText
          : label,
      preselect: preselect == true,
      documentation: documentation,
      additionalEditCount: rawAdditionalEdits == null
          ? 0
          : (rawAdditionalEdits as List).length,
    );
  }

  final String label;
  final int kind;
  final String detail;
  final String insertText;
  final bool preselect;
  final String documentation;
  final int additionalEditCount;
}

final class LspCompletionList {
  const LspCompletionList({required this.items, required this.isIncomplete});

  factory LspCompletionList.fromJson(Object? raw) {
    if (raw == null) {
      return const LspCompletionList(
        items: <LspCompletionItem>[],
        isIncomplete: false,
      );
    }
    if (raw is List) {
      return LspCompletionList(
        items: [for (final item in raw) LspCompletionItem.fromJson(item)],
        isIncomplete: false,
      );
    }
    if (raw is Map) {
      final rawItems = raw['items'];
      if (rawItems is! List) {
        throw const LspException('completion list is missing an items array.');
      }
      return LspCompletionList(
        items: [for (final item in rawItems) LspCompletionItem.fromJson(item)],
        isIncomplete: raw['isIncomplete'] == true,
      );
    }
    throw const LspException('Unexpected completion result.');
  }

  final List<LspCompletionItem> items;
  final bool isIncomplete;
}

Future<LspCompletionList> readCompletion({
  required LanguageServerSpec server,
  required String workspaceRoot,
  required String filePath,
  required String fileText,
  required int line,
  required int column,
  int maxResolutions = 20,
  Duration timeout = const Duration(seconds: 20),
}) {
  return _withLanguageServerDocumentConnection(
    server: server,
    workspaceRoot: workspaceRoot,
    filePath: filePath,
    fileText: fileText,
    timeout: timeout,
    action: (connection, fileUri) async {
      connection.requireCapability(
        'completionProvider',
        'textDocument/completion',
      );
      if (server.waitForAnalyzerIdle) {
        // The Dart server can answer the very first completion request before
        // its analysis of the just-opened document is ready (empty list).
        // documentSymbol acts as an analysis barrier for that document.
        await connection._request('textDocument/documentSymbol', {
          'textDocument': {'uri': fileUri},
        });
      }
      final result = await connection._request('textDocument/completion', {
        'textDocument': {'uri': fileUri},
        'position': {'line': line, 'character': column},
        'context': {'triggerKind': 1},
      });
      final completion = LspCompletionList.fromJson(result);
      if (result == null) return completion;
      final provider = connection._capabilities['completionProvider'];
      final supportsResolve =
          provider is Map && provider['resolveProvider'] == true;
      if (!supportsResolve || maxResolutions <= 0) return completion;
      final rawItems = result is List
          ? result
          : ((result as Map)['items'] as List);
      final items = <LspCompletionItem>[];
      for (var index = 0; index < completion.items.length; index++) {
        if (index < maxResolutions) {
          final resolved = await connection._request(
            'completionItem/resolve',
            (rawItems[index] as Map).cast<String, Object?>(),
          );
          if (resolved is! Map) {
            throw const LspException(
              'Unexpected completionItem/resolve result (not an object).',
            );
          }
          items.add(LspCompletionItem.fromJson(resolved));
        } else {
          items.add(completion.items[index]);
        }
      }
      return LspCompletionList(
        items: items,
        isIncomplete: completion.isIncomplete,
      );
    },
  );
}

final class LspTextEdit {
  const LspTextEdit({
    required this.uri,
    required this.rangeStartLine,
    required this.rangeStartColumn,
    required this.rangeEndLine,
    required this.rangeEndColumn,
    required this.newText,
  });

  factory LspTextEdit.fromJson(String uri, Object? raw) {
    if (raw is! Map) {
      throw const LspException('text edit is not an object.');
    }
    final newText = raw['newText'];
    if (newText is! String) {
      throw const LspException('text edit is missing newText.');
    }
    final range = _positionFields(raw['range'], 'range');
    return LspTextEdit(
      uri: uri,
      rangeStartLine: range.$1,
      rangeStartColumn: range.$2,
      rangeEndLine: range.$3,
      rangeEndColumn: range.$4,
      newText: newText,
    );
  }

  final String uri;
  final int rangeStartLine;
  final int rangeStartColumn;
  final int rangeEndLine;
  final int rangeEndColumn;
  final String newText;
}

/// One unsupported-by-apply LSP WorkspaceEdit resource operation.
///
/// Resource operations are parsed only for read-only previews and for an
/// explicit fail-closed refusal before `code_rename_apply` writes anything.
final class LspResourceOperation {
  const LspResourceOperation({
    required this.kind,
    required this.uri,
    required this.oldUri,
    required this.newUri,
    required this.enabledOptions,
  });

  factory LspResourceOperation.fromJson(Object? raw) {
    if (raw is! Map) {
      throw const LspException('resource operation is not an object.');
    }
    final rawKind = raw['kind'];
    if (rawKind is! String ||
        (rawKind != 'create' && rawKind != 'rename' && rawKind != 'delete')) {
      throw LspException(
        'Unsupported workspace edit resource operation kind: '
        '${rawKind ?? '(missing)'}.',
      );
    }
    String requireUri(String field) {
      final value = raw[field];
      if (value is! String || value.trim().isEmpty) {
        throw LspException(
          'workspace edit $rawKind resource operation is missing $field.',
        );
      }
      return value;
    }

    final options = raw['options'];
    if (options != null && options is! Map) {
      throw LspException(
        'workspace edit $rawKind resource operation options is not an object.',
      );
    }
    bool enabled(String name) {
      if (options is! Map || !options.containsKey(name)) return false;
      final value = options[name];
      if (value is! bool) {
        throw LspException(
          'workspace edit resource option $name is not a boolean.',
        );
      }
      return value;
    }

    final enabledOptions = <String>[];
    void addIfEnabled(String name) {
      if (enabled(name)) enabledOptions.add(name);
    }

    switch (rawKind) {
      case 'create':
        addIfEnabled('overwrite');
        addIfEnabled('ignoreIfExists');
        return LspResourceOperation(
          kind: rawKind,
          uri: requireUri('uri'),
          oldUri: null,
          newUri: null,
          enabledOptions: List.unmodifiable(enabledOptions),
        );
      case 'rename':
        addIfEnabled('overwrite');
        addIfEnabled('ignoreIfExists');
        return LspResourceOperation(
          kind: rawKind,
          uri: null,
          oldUri: requireUri('oldUri'),
          newUri: requireUri('newUri'),
          enabledOptions: List.unmodifiable(enabledOptions),
        );
      case 'delete':
        addIfEnabled('recursive');
        addIfEnabled('ignoreIfNotExists');
        return LspResourceOperation(
          kind: rawKind,
          uri: requireUri('uri'),
          oldUri: null,
          newUri: null,
          enabledOptions: List.unmodifiable(enabledOptions),
        );
    }
    throw const LspException(
      'Unsupported workspace edit resource operation kind.',
    );
  }

  final String kind;
  final String? uri;
  final String? oldUri;
  final String? newUri;
  final List<String> enabledOptions;
}

/// Parsed WorkspaceEdit: supported text edits plus any structural resource
/// operations. Callers must inspect [resourceOperations] before applying edits.
final class LspWorkspaceEdit {
  const LspWorkspaceEdit({
    required this.textEdits,
    required this.resourceOperations,
  });

  static const empty = LspWorkspaceEdit(
    textEdits: <LspTextEdit>[],
    resourceOperations: <LspResourceOperation>[],
  );

  final List<LspTextEdit> textEdits;
  final List<LspResourceOperation> resourceOperations;
}

LspWorkspaceEdit _parseWorkspaceEdit(Object? raw) {
  if (raw == null) return LspWorkspaceEdit.empty;
  if (raw is! Map) {
    throw const LspException('Unexpected workspace edit result.');
  }
  final textEdits = <LspTextEdit>[];
  final resourceOperations = <LspResourceOperation>[];
  void parseTextEdits(String uri, Object? rawEdits) {
    if (rawEdits is! List) {
      throw const LspException('workspace edit edits is not a list.');
    }
    for (final edit in rawEdits) {
      textEdits.add(LspTextEdit.fromJson(uri, edit));
    }
  }

  final changes = raw['changes'];
  if (changes != null) {
    if (changes is! Map) {
      throw const LspException('workspace edit changes is not an object.');
    }
    for (final entry in changes.entries) {
      if (entry.key is! String) {
        throw const LspException('workspace edit has a non-string URI.');
      }
      parseTextEdits(entry.key as String, entry.value);
    }
  }
  final documentChanges = raw['documentChanges'];
  if (documentChanges != null && documentChanges is! List) {
    throw const LspException('workspace edit documentChanges is not a list.');
  }
  if (documentChanges is List) {
    for (final change in documentChanges) {
      if (change is! Map) {
        throw const LspException('documentChanges entry is not an object.');
      }
      // TextDocumentEdit: {"textDocument":{"uri":...},"edits":[...]}.
      final textDocument = change['textDocument'];
      if (textDocument is Map) {
        final uri = textDocument['uri'];
        if (uri is! String) {
          throw const LspException(
            'documentChanges textDocumentEdit is missing uri.',
          );
        }
        parseTextEdits(uri, change['edits']);
      } else {
        resourceOperations.add(LspResourceOperation.fromJson(change));
      }
    }
  }
  return LspWorkspaceEdit(
    textEdits: textEdits,
    resourceOperations: resourceOperations,
  );
}

Future<LspWorkspaceEdit> readRenamePreview({
  required LanguageServerSpec server,
  required String workspaceRoot,
  required String filePath,
  required String fileText,
  required int line,
  required int column,
  required String newName,
  Duration timeout = const Duration(seconds: 20),
}) {
  return _withLanguageServerDocumentConnection(
    server: server,
    workspaceRoot: workspaceRoot,
    filePath: filePath,
    fileText: fileText,
    timeout: timeout,
    action: (connection, fileUri) async {
      connection.requireCapability('renameProvider', 'textDocument/rename');
      final result = await connection._request('textDocument/rename', {
        'textDocument': {'uri': fileUri},
        'position': {'line': line, 'character': column},
        'newName': newName,
      });
      return _parseWorkspaceEdit(result);
    },
  );
}

final class LspWorkspaceSymbol {
  const LspWorkspaceSymbol({
    required this.name,
    required this.kind,
    required this.containerName,
    required this.uri,
    required this.rangeStartLine,
    required this.rangeStartColumn,
    required this.rangeEndLine,
    required this.rangeEndColumn,
  });

  factory LspWorkspaceSymbol.fromJson(Object? raw) {
    if (raw is! Map) {
      throw const LspException('workspace symbol is not an object.');
    }
    final name = raw['name'];
    final kind = raw['kind'];
    if (name is! String || kind is! int) {
      throw const LspException('workspace symbol is missing name or kind.');
    }
    final location = raw['location'];
    if (location is! Map) {
      throw const LspException('workspace symbol is missing location.');
    }
    final uri = location['uri'];
    if (uri is! String) {
      throw const LspException('workspace symbol location is missing uri.');
    }
    final range = _positionFields(location['range'], 'location.range');
    final container = raw['containerName'];
    return LspWorkspaceSymbol(
      name: name,
      kind: kind,
      containerName: container is String ? container : '',
      uri: uri,
      rangeStartLine: range.$1,
      rangeStartColumn: range.$2,
      rangeEndLine: range.$3,
      rangeEndColumn: range.$4,
    );
  }

  final String name;
  final int kind;
  final String containerName;
  final String uri;
  final int rangeStartLine;
  final int rangeStartColumn;
  final int rangeEndLine;
  final int rangeEndColumn;
}

Future<T> _withLanguageServerWorkspaceConnection<T>({
  required LanguageServerSpec server,
  required String workspaceRoot,
  required Duration timeout,
  required Future<T> Function(_LspConnection connection) action,
}) async {
  final deadline = DateTime.now().add(timeout);
  Process? process;
  _LspConnection? connection;
  try {
    final executable = server.executable;
    if (executable == null) {
      throw LspException(
        server.unavailableReason ??
            '${server.displayName} language server is unavailable.',
      );
    }
    process = await Process.start(
      executable,
      server.args,
      workingDirectory: workspaceRoot,
    );
    connection = _LspConnection(
      process,
      workspaceRoot,
      deadline,
      timeout,
      server,
    );
    await connection.initializeWorkspace();
    if (server.waitForAnalyzerIdle) {
      await connection.waitForAnalysisIdle();
    }
    final value = await action(connection);
    await connection.gracefulShutdown();
    return value;
  } on ProcessException catch (e) {
    throw LspException(
      '${server.displayName} language server failed to start: ${e.message}.',
    );
  } on TimeoutException {
    throw LspException(
      '${server.displayName} language server timed out after '
      '${timeout.inMilliseconds}ms; '
      'the server was stopped.',
    );
  } on LspException {
    rethrow;
  } on FormatException catch (e) {
    throw LspException(
      'Invalid ${server.displayName} language server response: ${e.message}',
    );
  } finally {
    try {
      await process?.stdin.close();
    } on Object {
      // The server may already have closed its stdin.
    }
    if (process != null) {
      await _terminateLanguageServerProcess(process);
    }
    connection?.dispose();
  }
}

Future<List<LspWorkspaceSymbol>> readWorkspaceSymbols({
  required LanguageServerSpec server,
  required String workspaceRoot,
  required String query,
  String? seedFilePath,
  String? seedFileText,
  Duration timeout = const Duration(seconds: 20),
}) {
  if (seedFilePath != null) {
    if (seedFileText == null) {
      throw ArgumentError('seedFileText is required with seedFilePath.');
    }
    return _withLanguageServerDocumentConnection(
      server: server,
      workspaceRoot: workspaceRoot,
      filePath: seedFilePath,
      fileText: seedFileText,
      timeout: timeout,
      action: (connection, fileUri) async {
        if (server.waitForAnalyzerIdle) {
          await connection.waitForAnalysisIdle();
        } else if (connection._advertises('documentSymbolProvider')) {
          // A documentSymbol round-trip is a bounded analysis barrier for
          // servers that index an opened document lazily (for example clangd)
          // before answering workspace/symbol with useful results.
          await connection._request('textDocument/documentSymbol', {
            'textDocument': {'uri': fileUri},
          });
        }
        return _queryWorkspaceSymbols(connection, query);
      },
    );
  }
  return _withLanguageServerWorkspaceConnection(
    server: server,
    workspaceRoot: workspaceRoot,
    timeout: timeout,
    action: (connection) => _queryWorkspaceSymbols(connection, query),
  );
}

Future<List<LspWorkspaceSymbol>> _queryWorkspaceSymbols(
  _LspConnection connection,
  String query,
) async {
  connection.requireCapability('workspaceSymbolProvider', 'workspace/symbol');
  final result = await connection._request('workspace/symbol', {
    'query': query,
  });
  if (result == null) return const <LspWorkspaceSymbol>[];
  if (result is! List) {
    throw const LspException(
      'Unexpected workspace/symbol result (not a list).',
    );
  }
  return [for (final raw in result) LspWorkspaceSymbol.fromJson(raw)];
}

Future<List<LspTextEdit>> readFormattingEdits({
  required LanguageServerSpec server,
  required String workspaceRoot,
  required String filePath,
  required String fileText,
  Duration timeout = const Duration(seconds: 20),
}) {
  return _withLanguageServerDocumentConnection(
    server: server,
    workspaceRoot: workspaceRoot,
    filePath: filePath,
    fileText: fileText,
    timeout: timeout,
    action: (connection, fileUri) async {
      connection.requireCapability(
        'documentFormattingProvider',
        'textDocument/formatting',
      );
      if (server.waitForAnalyzerIdle) {
        await connection.waitForAnalysisIdle();
      }
      final result = await connection._request('textDocument/formatting', {
        'textDocument': {'uri': fileUri},
        'options': {'tabSize': 2, 'insertSpaces': true},
      });
      if (result == null) return const <LspTextEdit>[];
      if (result is! List) {
        throw const LspException('Unexpected formatting result (not a list).');
      }
      return [for (final raw in result) LspTextEdit.fromJson(fileUri, raw)];
    },
  );
}

final class LspCodeAction {
  const LspCodeAction({
    required this.title,
    required this.kind,
    required this.isPreferred,
    required this.disabledReason,
    required this.edits,
    required this.resourceOperations,
    required this.command,
  });

  factory LspCodeAction.fromJson(Object? raw) {
    if (raw is! Map) {
      throw const LspException('code action is not an object.');
    }
    final title = raw['title'];
    if (title is! String) {
      throw const LspException('code action is missing title.');
    }
    final kind = raw['kind'];
    final disabled = raw['disabled'];
    String? disabledReason;
    if (disabled is Map) {
      final reason = disabled['reason'];
      disabledReason = reason is String ? reason : 'disabled';
    } else if (disabled == true) {
      disabledReason = 'disabled';
    }
    final edit = raw['edit'];
    final rawCommand = raw['command'];
    var command = '';
    if (rawCommand is String) {
      command = rawCommand;
    } else if (rawCommand is Map && rawCommand['command'] is String) {
      command = rawCommand['command'] as String;
    }
    final workspaceEdit = edit == null
        ? LspWorkspaceEdit.empty
        : _parseWorkspaceEdit(edit);
    return LspCodeAction(
      title: title,
      kind: kind is String ? kind : null,
      isPreferred: raw['isPreferred'] == true,
      disabledReason: disabledReason,
      edits: workspaceEdit.textEdits,
      resourceOperations: workspaceEdit.resourceOperations,
      command: command,
    );
  }

  final String title;
  final String? kind;
  final bool isPreferred;
  final String? disabledReason;
  final List<LspTextEdit> edits;
  final List<LspResourceOperation> resourceOperations;
  final String command;
}

int _compareLspPosition(int lineA, int charA, int lineB, int charB) {
  final byLine = lineA.compareTo(lineB);
  return byLine != 0 ? byLine : charA.compareTo(charB);
}

Map<String, Object?>? _diagnosticAt(
  List<Object?> diagnostics,
  int line,
  int character,
) {
  for (final raw in diagnostics) {
    if (raw is! Map) continue;
    try {
      final range = _positionFields(raw['range'], 'diagnostic.range');
      final afterStart = _compareLspPosition(
        line,
        character,
        range.$1,
        range.$2,
      );
      final beforeEnd = _compareLspPosition(
        line,
        character,
        range.$3,
        range.$4,
      );
      if (afterStart >= 0 && beforeEnd <= 0) {
        return raw.cast<String, Object?>();
      }
    } on LspException {
      // Ignore a malformed diagnostic from the server while locating context.
    }
  }
  return null;
}

List<Map<String, Object?>> _diagnosticsInRange(
  List<Object?> diagnostics,
  int startLine,
  int startCharacter,
  int endLine,
  int endCharacter,
) {
  final out = <Map<String, Object?>>[];
  for (final raw in diagnostics) {
    if (raw is! Map) continue;
    try {
      final range = _positionFields(raw['range'], 'diagnostic.range');
      final startsBeforeRangeEnd =
          _compareLspPosition(range.$1, range.$2, endLine, endCharacter) <= 0;
      final endsAfterRangeStart =
          _compareLspPosition(range.$3, range.$4, startLine, startCharacter) >=
          0;
      if (startsBeforeRangeEnd && endsAfterRangeStart) {
        out.add(raw.cast<String, Object?>());
      }
    } on LspException {
      // Ignore malformed diagnostics; they are not sent to codeAction context.
    }
  }
  return out;
}

Future<List<LspCodeAction>> readCodeActions({
  required LanguageServerSpec server,
  required String workspaceRoot,
  required String filePath,
  required String fileText,
  required int line,
  required int column,
  required int? endLine,
  required int? endColumn,
  int maxResolutions = 20,
  Duration timeout = const Duration(seconds: 20),
}) {
  return _withLanguageServerDocumentConnection(
    server: server,
    workspaceRoot: workspaceRoot,
    filePath: filePath,
    fileText: fileText,
    timeout: timeout,
    action: (connection, fileUri) async {
      connection.requireCapability(
        'codeActionProvider',
        'textDocument/codeAction',
      );
      if (server.waitForAnalyzerIdle) {
        await connection.waitForAnalysisIdle();
      } else {
        await connection.waitForInitialDiagnostics(fileUri);
      }
      final diagnostics = connection.diagnosticsFor(fileUri);
      final context = <Map<String, Object?>>[];
      var startLine = line;
      var startCharacter = column;
      var requestEndLine = endLine ?? line;
      var requestEndCharacter = endColumn ?? column;
      if (endLine == null && endColumn == null) {
        final diagnostic = _diagnosticAt(diagnostics, line, column);
        if (diagnostic != null) {
          final range = _positionFields(
            diagnostic['range'],
            'diagnostic.range',
          );
          startLine = range.$1;
          startCharacter = range.$2;
          requestEndLine = range.$3;
          requestEndCharacter = range.$4;
          context.add(diagnostic);
        }
      } else {
        context.addAll(
          _diagnosticsInRange(
            diagnostics,
            startLine,
            startCharacter,
            requestEndLine,
            requestEndCharacter,
          ),
        );
      }
      final result = await connection._request('textDocument/codeAction', {
        'textDocument': {'uri': fileUri},
        'range': {
          'start': {'line': startLine, 'character': startCharacter},
          'end': {'line': requestEndLine, 'character': requestEndCharacter},
        },
        'context': {'diagnostics': context, 'triggerKind': 1},
      });
      if (result == null) return const <LspCodeAction>[];
      if (result is! List) {
        throw const LspException('Unexpected codeAction result (not a list).');
      }
      final rawActions = <Map<String, Object?>>[];
      final actions = <LspCodeAction>[];
      for (final raw in result) {
        if (raw is! Map) {
          throw const LspException('codeAction entry is not an object.');
        }
        final action = raw.cast<String, Object?>();
        rawActions.add(action);
        actions.add(LspCodeAction.fromJson(action));
      }
      final provider = connection._capabilities['codeActionProvider'];
      final supportsResolve =
          provider is Map && provider['resolveProvider'] == true;
      if (!supportsResolve || maxResolutions <= 0) return actions;
      var resolvedCount = 0;
      final resolvedActions = <LspCodeAction>[];
      for (var index = 0; index < actions.length; index++) {
        final action = actions[index];
        final unresolved =
            action.command.isEmpty &&
            action.edits.isEmpty &&
            action.resourceOperations.isEmpty;
        if (unresolved && resolvedCount < maxResolutions) {
          final resolved = await connection._request(
            'codeAction/resolve',
            rawActions[index],
          );
          if (resolved is! Map) {
            throw const LspException(
              'Unexpected codeAction/resolve result (not an object).',
            );
          }
          resolvedActions.add(LspCodeAction.fromJson(resolved));
          resolvedCount++;
        } else {
          resolvedActions.add(action);
        }
      }
      return resolvedActions;
    },
  );
}

final class LspDiagnostic {
  const LspDiagnostic({
    required this.severity,
    required this.code,
    required this.source,
    required this.message,
    required this.startLine,
    required this.startColumn,
    required this.endLine,
    required this.endColumn,
  });

  factory LspDiagnostic.fromJson(Object? raw) {
    if (raw is! Map) {
      throw const LspException('diagnostic entry is not an object.');
    }
    final message = raw['message'];
    if (message is! String) {
      throw const LspException('diagnostic is missing message.');
    }
    final range = _positionFields(raw['range'], 'diagnostic.range');
    final rawSeverity = raw['severity'];
    final severity = rawSeverity is int && rawSeverity >= 1 && rawSeverity <= 4
        ? rawSeverity
        : 2;
    final rawCode = raw['code'];
    final rawSource = raw['source'];
    return LspDiagnostic(
      severity: severity,
      code: rawCode == null ? '' : '$rawCode',
      source: rawSource is String ? rawSource : '',
      message: message,
      startLine: range.$1,
      startColumn: range.$2,
      endLine: range.$3,
      endColumn: range.$4,
    );
  }

  /// LSP DiagnosticSeverity: 1 error, 2 warning, 3 information, 4 hint.
  final int severity;
  final String code;
  final String source;
  final String message;
  final int startLine;
  final int startColumn;
  final int endLine;
  final int endColumn;

  int get severityRank => switch (severity) {
    1 => 3,
    2 => 2,
    3 => 1,
    _ => 0,
  };

  String get severityLabel => switch (severity) {
    1 => 'ERROR',
    2 => 'WARNING',
    3 => 'INFO',
    _ => 'HINT',
  };
}

final class LspFileDiagnostics {
  const LspFileDiagnostics({required this.filePath, required this.diagnostics});

  final String filePath;
  final List<LspDiagnostic> diagnostics;
}

Future<List<LspFileDiagnostics>> readDiagnosticsBatch({
  required LanguageServerSpec server,
  required String workspaceRoot,
  required List<({String filePath, String fileText})> files,
  Duration timeout = const Duration(seconds: 20),
}) {
  if (files.isEmpty) {
    return Future.value(const <LspFileDiagnostics>[]);
  }
  return _withLanguageServerConnection<List<LspFileDiagnostics>>(
    server: server,
    workspaceRoot: workspaceRoot,
    timeout: timeout,
    action: (connection) async {
      await connection.initializeSession();
      final results = <LspFileDiagnostics>[];
      for (var index = 0; index < files.length; index++) {
        final file = files[index];
        final fileUri = Uri.file(file.filePath).toString();
        await connection.openDocument(fileUri, file.fileText);
        if (server.waitForAnalyzerIdle) {
          await connection.waitForAnalysisIdle();
          results.add(
            LspFileDiagnostics(
              filePath: file.filePath,
              diagnostics: _parseDiagnostics(
                connection.diagnosticsFor(fileUri),
              ),
            ),
          );
          continue;
        }
        if (server.waitForServerStatus && index == 0) {
          await connection.waitUntilQuiescent();
        }
        results.add(
          LspFileDiagnostics(
            filePath: file.filePath,
            diagnostics: await connection.waitForInitialDiagnostics(fileUri),
          ),
        );
      }
      return results;
    },
  );
}

Future<List<LspDiagnostic>> readDiagnostics({
  required LanguageServerSpec server,
  required String workspaceRoot,
  required String filePath,
  required String fileText,
  Duration timeout = const Duration(seconds: 20),
}) async {
  final results = await readDiagnosticsBatch(
    server: server,
    workspaceRoot: workspaceRoot,
    files: [(filePath: filePath, fileText: fileText)],
    timeout: timeout,
  );
  return results.isEmpty ? const <LspDiagnostic>[] : results.first.diagnostics;
}

List<LspDiagnostic> _parseDiagnostics(List<Object?> rawDiagnostics) {
  final out = <LspDiagnostic>[];
  for (final raw in rawDiagnostics) {
    try {
      out.add(LspDiagnostic.fromJson(raw));
    } on LspException {
      // Keep usable diagnostics even if one server entry is malformed.
    }
  }
  return out;
}

final class LspHover {
  const LspHover({
    required this.contents,
    required this.rangeStartLine,
    required this.rangeStartColumn,
    required this.rangeEndLine,
    required this.rangeEndColumn,
  });

  factory LspHover.fromJson(Object? raw) {
    if (raw is! Map) {
      throw const LspException('hover result is not an object.');
    }
    final contents = _hoverContentsToText(raw['contents']);
    final rawRange = raw['range'];
    int? startLine;
    int? startColumn;
    int? endLine;
    int? endColumn;
    if (rawRange != null) {
      final range = _positionFields(rawRange, 'hover.range');
      startLine = range.$1;
      startColumn = range.$2;
      endLine = range.$3;
      endColumn = range.$4;
    }
    return LspHover(
      contents: contents,
      rangeStartLine: startLine,
      rangeStartColumn: startColumn,
      rangeEndLine: endLine,
      rangeEndColumn: endColumn,
    );
  }

  final String contents;
  final int? rangeStartLine;
  final int? rangeStartColumn;
  final int? rangeEndLine;
  final int? rangeEndColumn;
}

String _hoverContentsToText(Object? raw) {
  if (raw is String) return raw;
  if (raw is Map) {
    final value = raw['value'];
    if (value is String) return value;
    throw const LspException('hover contents.value is not a string.');
  }
  if (raw is List) {
    final parts = <String>[];
    for (final item in raw) {
      if (item is String) {
        parts.add(item);
      } else if (item is Map) {
        final value = item['value'];
        if (value is! String) {
          throw const LspException('hover MarkedString.value is not a string.');
        }
        final language = item['language'];
        if (language is String && language.isNotEmpty) {
          parts.add('```$language\n$value\n```');
        } else {
          parts.add(value);
        }
      } else {
        throw const LspException(
          'hover contents has an unsupported array item.',
        );
      }
    }
    return parts.join('\n\n');
  }
  throw const LspException('hover contents has an unsupported shape.');
}

Future<LspHover?> readHover({
  required LanguageServerSpec server,
  required String workspaceRoot,
  required String filePath,
  required String fileText,
  required int line,
  required int column,
  Duration timeout = const Duration(seconds: 20),
}) {
  return _withLanguageServerDocumentConnection(
    server: server,
    workspaceRoot: workspaceRoot,
    filePath: filePath,
    fileText: fileText,
    timeout: timeout,
    action: (connection, fileUri) async {
      connection.requireCapability('hoverProvider', 'textDocument/hover');
      if (server.waitForAnalyzerIdle) {
        await connection.waitForAnalysisIdle();
      }
      final result = await connection._request('textDocument/hover', {
        'textDocument': {'uri': fileUri},
        'position': {'line': line, 'character': column},
      });
      if (result == null) return null;
      return LspHover.fromJson(result);
    },
  );
}

final class _LspConnection {
  _LspConnection(
    this.process,
    this.workspaceRoot,
    this.deadline,
    this.timeout,
    this.server,
  ) {
    _stderrSub = process.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .listen((chunk) {
          if (_stderr.length < 2000) {
            final room = 2000 - _stderr.length;
            _stderr.write(_clipUtf16Head(chunk, room));
          }
        });
    _stdout = StreamIterator<List<int>>(process.stdout);
    process.stdin.done.catchError((Object _, StackTrace _) {});
  }

  final Process process;
  final String workspaceRoot;
  final DateTime deadline;
  final Duration timeout;
  final LanguageServerSpec server;
  final List<int> _buffer = [];
  final StringBuffer _stderr = StringBuffer();
  late final StreamIterator<List<int>> _stdout;
  StreamSubscription<String>? _stderrSub;
  var _nextId = 1;
  final Map<String, List<Object?>> _publishedDiagnostics = {};
  Map<String, Object?> _capabilities = const {};

  bool _advertises(String capability) {
    final value = _capabilities[capability];
    return value == true || value is Map;
  }

  void requireCapability(String capability, String method) {
    if (_advertises(capability)) return;
    throw LspException(
      '${server.displayName} language server does not advertise '
      '$capability; cannot run $method.',
    );
  }

  void dispose() {
    _stderrSub?.cancel();
  }

  List<Object?> diagnosticsFor(String uri) =>
      _publishedDiagnostics[_lspUriKey(uri)] ?? const <Object?>[];

  Future<List<LspDiagnostic>> waitForInitialDiagnostics(String fileUri) async {
    final key = _lspUriKey(fileUri);
    while (!_publishedDiagnostics.containsKey(key)) {
      final message = await _readMessage();
      final method = message['method'];
      final id = message['id'];
      if (method is String && id != null) {
        await _answerServerRequest(method, id, message['params']);
      }
    }
    return _parseDiagnostics(diagnosticsFor(fileUri));
  }

  void _recordDiagnostics(Map<String, Object?> message) {
    if (message['method'] != 'textDocument/publishDiagnostics') return;
    final params = message['params'];
    if (params is! Map) return;
    final uri = params['uri'];
    final diagnostics = params['diagnostics'];
    if (uri is String && diagnostics is List) {
      _publishedDiagnostics[_lspUriKey(uri)] = List<Object?>.from(diagnostics);
    }
  }

  Future<void> initializeWorkspace() async {
    final rootUri = Uri.directory(workspaceRoot).toString();
    final init = await _request('initialize', {
      'processId': pid,
      'rootUri': rootUri,
      'initializationOptions': ?server.initializationOptions,
      'workspaceFolders': [
        {'uri': rootUri, 'name': 'slh-workspace-symbols'},
      ],
      'capabilities': {
        'workspace': {
          'symbol': {
            'symbolKind': {
              'valueSet': [for (var i = 1; i <= 26; i++) i],
            },
          },
          if (server.settings != null) 'configuration': true,
        },
      },
    });
    if (init is! Map) {
      throw const LspException('Unexpected initialize result.');
    }
    final capabilities = init['capabilities'];
    _capabilities = capabilities is Map
        ? capabilities.cast<String, Object?>()
        : const {};
    _notify('initialized', const {});
  }

  Future<void> waitForAnalysisIdle() async {
    while (true) {
      final message = await _readMessage();
      final method = message['method'];
      final id = message['id'];
      if (method is String && id != null) {
        await _answerServerRequest(method, id, message['params']);
        continue;
      }
      if (method == r'$/analyzerStatus') {
        final params = message['params'];
        if (params is Map && params['isAnalyzing'] == false) return;
      }
    }
  }

  Future<void> waitUntilQuiescent() async {
    while (true) {
      final message = await _readMessage();
      final method = message['method'];
      final id = message['id'];
      if (method is String && id != null) {
        await _answerServerRequest(method, id, message['params']);
        continue;
      }
      if (method == 'experimental/serverStatus') {
        final params = message['params'];
        if (params is Map && params['quiescent'] == true) return;
      }
    }
  }

  Future<void> initializeSession() async {
    final rootUri = Uri.directory(workspaceRoot).toString();
    final init = await _request('initialize', {
      'processId': pid,
      'rootUri': rootUri,
      'initializationOptions': ?server.initializationOptions,
      'workspaceFolders': [
        {'uri': rootUri, 'name': 'slh-code-intel'},
      ],
      'capabilities': {
        if (server.waitForServerStatus)
          'experimental': {'serverStatusNotification': true},
        if (server.settings != null) 'workspace': {'configuration': true},
        'textDocument': {
          'documentSymbol': {'hierarchicalDocumentSymbolSupport': true},
          'definition': {'linkSupport': true},
          'references': <String, Object?>{},
          'hover': <String, Object?>{},
          if (!server.isBuiltinDart) ...{
            'publishDiagnostics': {
              'relatedInformation': false,
              'versionSupport': true,
              'tagSupport': {
                'valueSet': [1, 2],
              },
              'codeDescriptionSupport': false,
              'dataSupport': false,
            },
            'completion': {
              'completionItem': {
                'snippetSupport': false,
                'documentationFormat': ['plaintext', 'markdown'],
                'resolveSupport': {
                  'properties': [
                    'documentation',
                    'detail',
                    'additionalTextEdits',
                  ],
                },
              },
            },
            'codeAction': {
              'codeActionLiteralSupport': {
                'codeActionKind': {
                  'valueSet': ['quickfix', 'refactor', 'source', 'command'],
                },
              },
              'isPreferredSupport': true,
              'disabledSupport': true,
              'dataSupport': true,
              'resolveSupport': {
                'properties': ['edit', 'command'],
              },
            },
            'rename': {'prepareSupport': false},
            'formatting': <String, Object?>{},
            'codeLens': {
              'resolveSupport': {
                'properties': ['command'],
              },
            },
            'documentLink': {'tooltipSupport': true},
          },
        },
      },
    });
    if (init is! Map) {
      throw const LspException('Unexpected initialize result.');
    }
    final capabilities = init['capabilities'];
    _capabilities = capabilities is Map
        ? capabilities.cast<String, Object?>()
        : const {};
    _notify('initialized', const {});
  }

  Future<void> openDocument(String fileUri, String fileText) async {
    String languageId = 'plaintext';
    try {
      final parsed = Uri.parse(fileUri);
      if (parsed.scheme == 'file') {
        languageId = server.languageIdForExtension(
          p.extension(parsed.toFilePath()).toLowerCase(),
        );
      }
    } on FormatException {
      // The outer request still fails closed if the URI is malformed.
    }
    _notify('textDocument/didOpen', {
      'textDocument': {
        'uri': fileUri,
        'languageId': languageId,
        'version': 1,
        'text': fileText,
      },
    });
  }

  Future<void> initializeDocument(String fileUri, String fileText) async {
    await initializeSession();
    await openDocument(fileUri, fileText);
  }

  Future<void> gracefulShutdown() async {
    try {
      await _request('shutdown', null);
      _notify('exit', null);
      if (!Platform.isWindows) {
        try {
          await process.exitCode.timeout(const Duration(seconds: 2));
        } on TimeoutException {
          // finally kills a server that ignores exit.
        }
      }
    } on Object {
      // The symbols are already in hand; finally kills any lingering server.
    }
  }

  Future<Object?> _request(String method, Object? params) async {
    final id = _nextId++;
    _send({'jsonrpc': '2.0', 'id': id, 'method': method, 'params': ?params});
    while (true) {
      final message = await _readMessage();
      final messageMethod = message['method'];
      final messageId = message['id'];
      if (messageMethod is String && messageId != null) {
        await _answerServerRequest(messageMethod, messageId, message['params']);
        continue;
      }
      if (messageId == id && messageMethod == null) {
        final error = message['error'];
        if (error != null) {
          final text = error is Map ? '${error['message'] ?? error}' : '$error';
          throw LspException('LSP $method failed: $text');
        }
        return message['result'];
      }
      // Notifications (publishDiagnostics, $/analyzerStatus, logMessage, ...)
      // and unrelated responses are ignored while waiting for this request.
    }
  }

  Future<void> _answerServerRequest(
    String method,
    Object id,
    Object? params,
  ) async {
    Object? result;
    if (method == 'workspace/configuration' && params is Map) {
      final items = params['items'];
      if (items is List) {
        result = [for (final item in items) _configurationValue(item)];
      }
    } else if (method == 'workspace/workspaceFolders') {
      result = [
        {'uri': Uri.directory(workspaceRoot).toString(), 'name': 'workspace'},
      ];
    }
    _send({'jsonrpc': '2.0', 'id': id, 'result': result});
  }

  Object? _configurationValue(Object? item) {
    final settings = server.settings;
    if (settings == null) return null;
    if (item is Map) {
      final rawSection = item['section'];
      if (rawSection is String && rawSection.trim().isNotEmpty) {
        return _lookupSettingsSection(settings, rawSection.trim());
      }
    }
    return settings;
  }

  void _notify(String method, Object? params) {
    _send({'jsonrpc': '2.0', 'method': method, 'params': ?params});
  }

  void _send(Map<String, Object?> message) {
    final bytes = utf8.encode(jsonEncode(message));
    try {
      process.stdin.add(utf8.encode('Content-Length: ${bytes.length}\r\n\r\n'));
      process.stdin.add(bytes);
    } on Object catch (e) {
      throw LspException('Failed to send LSP message: $e');
    }
  }

  Future<Map<String, Object?>> _readMessage() async {
    while (true) {
      final headerEnd = _findHeaderEnd(_buffer);
      if (headerEnd >= 0) {
        final header = latin1.decode(_buffer.sublist(0, headerEnd));
        final match = RegExp(
          r'Content-Length:\s*(\d+)',
          caseSensitive: false,
        ).firstMatch(header);
        if (match == null) {
          throw const LspException(
            'Invalid LSP frame: missing Content-Length header.',
          );
        }
        final length = int.tryParse(match.group(1)!);
        if (length == null || length < 0 || length > 4 * 1024 * 1024) {
          throw const LspException('Invalid LSP Content-Length.');
        }
        final total = headerEnd + 4 + length;
        if (_buffer.length >= total) {
          final body = utf8.decode(
            _buffer.sublist(headerEnd + 4, total),
            allowMalformed: false,
          );
          _buffer.removeRange(0, total);
          final Object? decoded;
          try {
            decoded = jsonDecode(body);
          } on FormatException catch (e) {
            throw LspException('Invalid LSP JSON: ${e.message}');
          }
          final Map<String, Object?> message;
          if (decoded is Map<String, Object?>) {
            message = decoded;
          } else if (decoded is Map) {
            message = decoded.cast<String, Object?>();
          } else {
            throw const LspException('Invalid message (not an object).');
          }
          _recordDiagnostics(message);
          return message;
        }
      }
      final remaining = deadline.difference(DateTime.now());
      if (remaining <= Duration.zero) {
        throw TimeoutException(
          '${server.displayName} language server timed out',
          timeout,
        );
      }
      final bool hasMore;
      try {
        hasMore = await _stdout.moveNext().timeout(remaining);
      } on TimeoutException {
        throw TimeoutException(
          '${server.displayName} language server timed out',
          timeout,
        );
      }
      if (!hasMore) {
        throw LspException(
          '${server.displayName} language server closed its output before '
          'responding.'
          '${_stderrText.isEmpty ? '' : ' stderr: $_stderrText'}',
        );
      }
      _buffer.addAll(_stdout.current);
    }
  }

  String get _stderrText {
    final text = _stderr.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
    return text.length > 500 ? '${_clipUtf16Head(text, 500)}…' : text;
  }
}

String _clipUtf16Head(String text, int maxChars) {
  if (text.length <= maxChars) return text;
  if (maxChars <= 0) return '';
  var end = maxChars;
  final lastUnit = text.codeUnitAt(end - 1);
  if (lastUnit >= 0xD800 && lastUnit <= 0xDBFF) end--;
  return text.substring(0, end);
}

int _findHeaderEnd(List<int> bytes) {
  for (var i = 0; i + 3 < bytes.length; i++) {
    if (bytes[i] == 13 &&
        bytes[i + 1] == 10 &&
        bytes[i + 2] == 13 &&
        bytes[i + 3] == 10) {
      return i;
    }
  }
  return -1;
}
