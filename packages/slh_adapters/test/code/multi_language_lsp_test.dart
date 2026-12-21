import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:path/path.dart' as p;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:test/test.dart';

Map<String, SlhAgentTool> _tools(
  String root, {
  Map<String, String>? environment,
}) {
  return {
    for (final tool in createCodingWorkspaceTools(
      root,
      environment: environment,
    ))
      tool.spec.name: _TestTimeoutTool(tool),
  };
}

/// Real gopls cold requests can exceed the production 20s default under CI
/// load. Individual tests that assert timeout behaviour still pass an explicit
/// `timeout_ms`; only calls that omit it gain the schema's allowed 60s budget.
final class _TestTimeoutTool implements SlhAgentTool {
  const _TestTimeoutTool(this._inner);

  final SlhAgentTool _inner;

  @override
  SlhToolSpec get spec => _inner.spec;

  @override
  Future<SlhToolResult> call(Map<String, Object?> input) {
    final properties = _inner.spec.inputSchema['properties'];
    if (input.containsKey('timeout_ms') ||
        properties is! Map ||
        !properties.containsKey('timeout_ms')) {
      return _inner.call(input);
    }
    return _inner.call({...input, 'timeout_ms': 60000});
  }
}

bool _commandAvailable(String command) {
  try {
    final result = Platform.isWindows
        ? Process.runSync('where', [command])
        : Process.runSync('which', [command]);
    return result.exitCode == 0;
  } on Object {
    return false;
  }
}

String _hash(File file) => sha256.convert(file.readAsBytesSync()).toString();

Directory _goFixture() {
  final root = Directory.systemTemp.createTempSync('slh-multilang-go-');
  File(p.join(root.path, 'go.mod')).writeAsStringSync('''
module example.com/slhgo

go 1.23
''');
  File(p.join(root.path, 'main.go')).writeAsStringSync('''
package main

import "fmt"

type Widget struct {
\tName string
}

func (w Widget) Greet(prefix string) string {
\treturn prefix + w.Name
}

func main() {
\tw := Widget{Name: "SLH"}
\tfmt.Println(w.Greet("hi "))
}
''');
  Directory(p.join(root.path, 'broken')).createSync();
  File(p.join(root.path, 'broken', 'bad.go')).writeAsStringSync('''
package broken

func bad() {
\tmissingName()
}
''');
  return root;
}

Directory _cFixture() {
  final root = Directory.systemTemp.createTempSync('slh-multilang-c-');
  File(p.join(root.path, 'main.c')).writeAsStringSync('''
#include <stdio.h>

typedef struct {
    const char *name;
} Widget;

static int add(int a, int b) {
    return a + b;
}

int main(void) {
    Widget w = {"SLH"};
    printf("%s %d\\n", w.name, add(1, 2));
    return 0;
}
''');
  File(p.join(root.path, 'counter.cpp')).writeAsStringSync('''
class Counter {
public:
    int add(int a, int b) { return a + b; }
};

int useCounter() {
    Counter c;
    return c.add(1, 2);
}
''');
  File(p.join(root.path, 'bad.c')).writeAsStringSync('''
#include <stdio.h>

int add(int a, int b) {
    return a + b
}

int useBad(void) {
    int value = ad(1, 2);
    printf("%d\\n", value);
    return 0;
}
''');
  File(p.join(root.path, 'CMakeLists.txt')).writeAsStringSync('''
cmake_minimum_required(VERSION 3.20)
project(slh_fixture C CXX)
''');
  return root;
}

const String _fakeServerSource = r'''
import 'dart:async';
import 'dart:convert';
import 'dart:io';

final List<int> _buffer = [];
Future<void> _handleQueue = Future<void>.value();
late final File _log;
late final File? _configLog;
String _languageId = 'unknown';
Object? _initializationOptions;
Object? _clientCapabilities;
String _fileUri = '';
bool _omitHover = false;
bool _requestSettings = false;
bool _omitCodeLens = false;
bool _omitDocumentLink = false;
bool _resolveCodeLens = false;
bool _malformedDocumentLink = false;
bool _malformedCodeLens = false;
bool _renameResourceOps = false;
bool _malformedResourceOp = false;
bool _codeActionResourceOps = false;
bool _resolveCodeActions = false;
bool _malformedCodeActionResolve = false;
bool _resolveDocumentLinks = false;
bool _malformedDocumentLinkResolve = false;
bool _resolveCompletions = false;
bool _malformedCompletionResolve = false;

String _alternateDiagnosticUri(String uri) {
  try {
    final parsed = Uri.parse(uri);
    if (parsed.scheme != 'file') return uri;
    var path = parsed.toFilePath().replaceAll('\\', '/');
    if (Platform.isWindows) {
      if (path.isNotEmpty) {
        path = '${path[0].toLowerCase()}${path.substring(1)}';
      }
      path = path.replaceFirst(':', '%3A');
      return 'file:///$path';
    }
  } on Object {
    // Keep the original URI when it cannot be transformed.
  }
  return uri;
}

Future<void> _send(Map<String, Object?> message) async {
  final bytes = utf8.encode(jsonEncode(message));
  stdout.add(utf8.encode('Content-Length: ${bytes.length}\r\n\r\n'));
  stdout.add(bytes);
  await stdout.flush();
}

Future<void> _handle(Map<String, Object?> message) async {
  final method = message['method'];
  final id = message['id'];
  if (method == null && id == 900) {
    _configLog?.writeAsStringSync(jsonEncode(message['result']), flush: true);
    return;
  }
  if (method == 'initialize') {
    final params = message['params'];
    if (params is Map) {
      _initializationOptions = params['initializationOptions'];
      _clientCapabilities = params['capabilities'];
      final options = _initializationOptions;
      if (options is Map && options['omit_hover'] == true) {
        _omitHover = true;
      }
      if (options is Map && options['request_settings'] == true) {
        _requestSettings = true;
      }
      if (options is Map && options['omit_code_lens'] == true) {
        _omitCodeLens = true;
      }
      if (options is Map && options['omit_document_link'] == true) {
        _omitDocumentLink = true;
      }
      if (options is Map && options['resolve_code_lens'] == true) {
        _resolveCodeLens = true;
      }
      if (options is Map && options['malformed_document_link'] == true) {
        _malformedDocumentLink = true;
      }
      if (options is Map && options['malformed_code_lens'] == true) {
        _malformedCodeLens = true;
      }
      if (options is Map && options['rename_resource_ops'] == true) {
        _renameResourceOps = true;
      }
      if (options is Map && options['malformed_resource_op'] == true) {
        _malformedResourceOp = true;
      }
      if (options is Map && options['code_action_resource_ops'] == true) {
        _codeActionResourceOps = true;
      }
      if (options is Map && options['resolve_code_actions'] == true) {
        _resolveCodeActions = true;
      }
      if (options is Map &&
          options['malformed_code_action_resolve'] == true) {
        _malformedCodeActionResolve = true;
      }
      if (options is Map && options['resolve_document_links'] == true) {
        _resolveDocumentLinks = true;
      }
      if (options is Map &&
          options['malformed_document_link_resolve'] == true) {
        _malformedDocumentLinkResolve = true;
      }
      if (options is Map && options['resolve_completions'] == true) {
        _resolveCompletions = true;
      }
      if (options is Map &&
          options['malformed_completion_resolve'] == true) {
        _malformedCompletionResolve = true;
      }
      if (options is Map && options['session_log'] is String) {
        File(options['session_log'] as String).writeAsStringSync(
          'initialize\n',
          mode: FileMode.append,
          flush: true,
        );
      }
    }
    if (id != null) {
      await _send({
        'jsonrpc': '2.0',
        'id': id,
        'result': {
          'capabilities': {
            'textDocumentSync': 1,
            'documentSymbolProvider': true,
            'definitionProvider': true,
            'referencesProvider': true,
            'hoverProvider': !_omitHover,
            'completionProvider':
                _resolveCompletions || _malformedCompletionResolve
                ? <String, Object?>{'resolveProvider': true}
                : <String, Object?>{},
            'codeActionProvider': _resolveCodeActions || _malformedCodeActionResolve
                ? {'resolveProvider': true}
                : true,
            'documentFormattingProvider': true,
            'renameProvider': true,
            'workspaceSymbolProvider': true,
            if (!_omitCodeLens)
              'codeLensProvider': {'resolveProvider': _resolveCodeLens},
            if (!_omitDocumentLink)
              'documentLinkProvider':
                  _resolveDocumentLinks || _malformedDocumentLinkResolve
                  ? {'resolveProvider': true}
                  : <String, Object?>{},
          },
          'serverInfo': {'name': 'slh-fake-lsp', 'version': '1'},
        },
      });
    }
    return;
  }
  if (method == 'initialized') {
    if (_requestSettings) {
      await _send({
        'jsonrpc': '2.0',
        'id': 900,
        'method': 'workspace/configuration',
        'params': {
          'items': [
            {'section': 'fake.settings'},
            {'section': 'fake.missing'},
            <String, Object?>{},
          ],
        },
      });
    }
    return;
  }
  if (method == 'textDocument/didOpen') {
    final params = message['params'];
    if (params is Map) {
      final document = params['textDocument'];
      if (document is Map) {
        _languageId = '${document['languageId']}';
        _fileUri = '${document['uri']}';
      }
    }
    _log.writeAsStringSync(
      '${jsonEncode({'languageId': _languageId, 'initializationOptions': _initializationOptions})}\n',
      mode: FileMode.append,
      flush: true,
    );
    final options = _initializationOptions;
    var supportsPublishDiagnostics = true;
    if (options is Map && options['require_publish_capability'] == true) {
      final caps = _clientCapabilities;
      final textDocument = caps is Map ? caps['textDocument'] : null;
      supportsPublishDiagnostics =
          textDocument is Map && textDocument['publishDiagnostics'] is Map;
    }
    var diagnosticUri = _fileUri;
    if (options is Map && options['alternate_diagnostic_uri'] == true) {
      diagnosticUri = _alternateDiagnosticUri(_fileUri);
    }
    if (!(options is Map && options['omit_diagnostics'] == true) &&
        supportsPublishDiagnostics) {
      await _send({
        'jsonrpc': '2.0',
        'method': 'textDocument/publishDiagnostics',
        'params': {
          'uri': diagnosticUri,
          'version': 1,
          'diagnostics': [
            {
              'range': {
                'start': {'line': 1, 'character': 6},
                'end': {'line': 1, 'character': 11},
              },
              'severity': 2,
              'code': 'FAKE_WARN',
              'source': 'fake-lsp',
              'message': 'fake warning value',
            },
            {
              'range': {
                'start': {'line': 2, 'character': 0},
                'end': {'line': 2, 'character': 1},
              },
              'severity': 1,
              'code': 'FAKE_ERROR',
              'source': 'fake-lsp',
              'message': 'fake error',
            },
          ],
        },
      });
    }
    return;
  }
  if (method == 'textDocument/documentSymbol' && id != null) {
    await _send({
      'jsonrpc': '2.0',
      'id': id,
      'result': [
        {
          'name': 'FakeThing',
          'detail': 'fake detail',
          'kind': 5,
          'range': {
            'start': {'line': 0, 'character': 0},
            'end': {'line': 2, 'character': 1},
          },
          'selectionRange': {
            'start': {'line': 0, 'character': 6},
            'end': {'line': 0, 'character': 15},
          },
          'children': [],
        },
      ],
    });
    return;
  }
  if (method == 'textDocument/hover' && id != null) {
    final marker = _initializationOptions is Map
        ? '${(_initializationOptions as Map)['marker']}'
        : 'missing';
    await _send({
      'jsonrpc': '2.0',
      'id': id,
      'result': {
        'contents': {
          'kind': 'markdown',
          'value':
              'fake-hover lang=$_languageId marker=$marker',
        },
        'range': {
          'start': {'line': 0, 'character': 6},
          'end': {'line': 0, 'character': 15},
        },
      },
    });
    return;
  }
  if (method == 'textDocument/completion' && id != null) {
    await _send({
      'jsonrpc': '2.0',
      'id': id,
      'result': {
        'isIncomplete': false,
        'items': [
          {
            'label': 'FakeSuggestion',
            'kind': 6,
            'detail': 'fake completion detail',
            'insertText': 'FakeSuggestion',
            'preselect': true,
            if (_resolveCompletions || _malformedCompletionResolve)
              'data': {
                'slot': 'completion',
                'secret': 'COMPLETION_DATA_SECRET',
              },
          },
        ],
      },
    });
    return;
  }
  if (method == 'completionItem/resolve' && id != null) {
    _log.writeAsStringSync('completionItemResolve\n', mode: FileMode.append);
    if (_malformedCompletionResolve) {
      await _send({
        'jsonrpc': '2.0',
        'id': id,
        'result': ['not-an-object'],
      });
      return;
    }
    final params = message['params'];
    await _send({
      'jsonrpc': '2.0',
      'id': id,
      'result': {
        'label': params is Map ? params['label'] : 'FakeSuggestion',
        'kind': 6,
        'detail': 'resolved fake detail',
        'insertText': 'FakeSuggestion',
        'preselect': true,
        'documentation': {
          'kind': 'markdown',
          'value': '**Resolved docs**\nMore details',
        },
        'additionalTextEdits': [
          {
            'range': {
              'start': {'line': 0, 'character': 0},
              'end': {'line': 0, 'character': 0},
            },
            'newText': '// auto import',
          },
        ],
      },
    });
    return;
  }
  if (method == 'textDocument/codeAction' && id != null) {
    await _send({
      'jsonrpc': '2.0',
      'id': id,
      'result': [
        {
          'title': 'Fix fake warning',
          'kind': 'quickfix',
          'isPreferred': true,
          'edit': {
            'changes': {
              _fileUri: [
                {
                  'range': {
                    'start': {'line': 1, 'character': 6},
                    'end': {'line': 1, 'character': 11},
                  },
                  'newText': '2',
                },
              ],
            },
          },
        },
        {
          'title': 'Fake command',
          'kind': 'refactor',
          'command': {
            'title': 'Fake command',
            'command': 'fake.apply',
            'arguments': [],
          },
        },
        if (_codeActionResourceOps)
          {
            'title': 'Create docs',
            'kind': 'refactor',
            'edit': {
              'documentChanges': [
                {
                  'kind': 'create',
                  'uri': 'file:///outside/action-created.txt',
                  'options': {'overwrite': true},
                },
                {
                  'kind': 'rename',
                  'oldUri': 'file:///outside/action-old.txt',
                  'newUri': 'file:///outside/action-new.txt',
                },
              ],
            },
          },
        if (_resolveCodeActions || _malformedCodeActionResolve)
          {
            'title': 'Resolved fix',
            'kind': 'quickfix',
            'data': {'slot': 'edit', 'secret': 'CODE_ACTION_DATA_SECRET'},
          },
      ],
    });
    return;
  }
  if (method == 'codeAction/resolve' && id != null) {
    _log.writeAsStringSync('codeActionResolve\n', mode: FileMode.append);
    if (_malformedCodeActionResolve) {
      await _send({
        'jsonrpc': '2.0',
        'id': id,
        'result': ['not-an-object'],
      });
      return;
    }
    final params = message['params'];
    final title = params is Map && params['title'] is String
        ? params['title'] as String
        : 'Resolved fix';
    await _send({
      'jsonrpc': '2.0',
      'id': id,
      'result': {
        'title': title,
        'kind': 'quickfix',
        'isPreferred': true,
        'edit': {
          'changes': {
            _fileUri: [
              {
                'range': {
                  'start': {'line': 1, 'character': 6},
                  'end': {'line': 1, 'character': 11},
                },
                'newText': '9',
              },
            ],
          },
        },
        'command': {
          'title': 'Resolved command',
          'command': 'fake.resolved.apply',
          'arguments': ['CODE_ACTION_RESOLVE_SECRET'],
        },
      },
    });
    return;
  }
  if (method == 'textDocument/documentLink' && id != null) {
    final links = <Map<String, Object?>>[
      {
        'range': {
          'start': {'line': 1, 'character': 0},
          'end': {'line': 1, 'character': 4},
        },
        'target': 'file:///outside/never-opened.txt',
        'tooltip': 'Fake file link',
      },
      {
        'range': {
          'start': {'line': 0, 'character': 2},
          'end': {'line': 0, 'character': 6},
        },
        'target': 'https://example.invalid/fake-doc',
        'tooltip': 'Fake doc tooltip',
        'data': {'secret': 'DOCUMENT_LINK_DATA_SECRET'},
      },
      {
        'range': {
          'start': {'line': 2, 'character': 0},
          'end': {'line': 2, 'character': 3},
        },
        'data': {'secret': 'DOC_LINK_RESOLVE_SECRET'},
      },
    ];
    if (_malformedDocumentLink) {
      links.add({
        'range': {
          'start': {'line': 2, 'character': 5},
          'end': {'line': 2, 'character': 1},
        },
        'target': 'https://example.invalid/bad',
      });
    }
    await _send({'jsonrpc': '2.0', 'id': id, 'result': links});
    return;
  }
  if (method == 'documentLink/resolve' && id != null) {
    _log.writeAsStringSync('documentLinkResolve\n', mode: FileMode.append);
    if (_malformedDocumentLinkResolve) {
      await _send({
        'jsonrpc': '2.0',
        'id': id,
        'result': ['not-an-object'],
      });
      return;
    }
    final params = message['params'];
    final range = params is Map ? params['range'] : null;
    await _send({
      'jsonrpc': '2.0',
      'id': id,
      'result': {
        'range': range,
        'target': 'https://example.invalid/resolved-link',
        'tooltip': 'Resolved fake link',
      },
    });
    return;
  }
  if (method == 'textDocument/codeLens' && id != null) {
    final lenses = <Map<String, Object?>>[
      {
        'range': {
          'start': {'line': 1, 'character': 2},
          'end': {'line': 1, 'character': 8},
        },
        'data': {'slot': 'second', 'secret': 'CODE_LENS_DATA_SECRET'},
      },
      {
        'range': {
          'start': {'line': 0, 'character': 0},
          'end': {'line': 0, 'character': 5},
        },
        'data': {'slot': 'first', 'secret': 'CODE_LENS_DATA_SECRET'},
      },
    ];
    if (_malformedCodeLens) {
      lenses.add({
        'range': {
          'start': {'line': 0, 'character': 9},
          'end': {'line': 0, 'character': 1},
        },
        'data': {'slot': 'bad'},
      });
    }
    if (_resolveCodeLens) {
      await _send({'jsonrpc': '2.0', 'id': id, 'result': lenses});
      return;
    }
    for (var index = 0; index < lenses.length; index++) {
      lenses[index] = {
        ...lenses[index],
        'command': {
          'title': 'Fake lens $index',
          'command': 'fake.lens$index',
          'arguments': ['CODE_LENS_CMD_SECRET'],
        },
      };
    }
    await _send({'jsonrpc': '2.0', 'id': id, 'result': lenses});
    return;
  }
  if (method == 'codeLens/resolve' && id != null) {
    _log.writeAsStringSync('codeLensResolve\n', mode: FileMode.append);
    final params = message['params'];
    final raw = params is Map ? params['data'] : null;
    final slot = raw is Map ? '${raw['slot']}' : 'unknown';
    final range = params is Map ? params['range'] : null;
    await _send({
      'jsonrpc': '2.0',
      'id': id,
      'result': {
        'range': range,
        'data': raw,
        'command': {
          'title': 'Resolved lens $slot',
          'command': 'fake.runLens',
          'arguments': [
            {'secret': 'CODE_LENS_RESOLVE_ARG_SECRET'},
          ],
        },
      },
    });
    return;
  }
  if (method == 'textDocument/formatting' && id != null) {
    await _send({
      'jsonrpc': '2.0',
      'id': id,
      'result': [
        {
          'range': {
            'start': {'line': 0, 'character': 0},
            'end': {'line': 0, 'character': 0},
          },
          'newText': '// formatted\n',
        },
      ],
    });
    return;
  }
  if (method == 'textDocument/rename' && id != null) {
    final params = message['params'];
    final newName = params is Map && params['newName'] is String
        ? params['newName'] as String
        : 'Renamed';
    final textEdits = [
      {
        'range': {
          'start': {'line': 0, 'character': 6},
          'end': {'line': 0, 'character': 15},
        },
        'newText': newName,
      },
    ];
    if (_renameResourceOps || _malformedResourceOp) {
      final documentChanges = <Map<String, Object?>>[
        {
          'textDocument': {'uri': _fileUri, 'version': 1},
          'edits': textEdits,
        },
      ];
      if (_renameResourceOps) {
        documentChanges.addAll([
          {
            'kind': 'create',
            'uri': 'file:///outside/rename-created.fake',
            'options': {'overwrite': true, 'ignoreIfExists': true},
          },
          {
            'kind': 'rename',
            'oldUri': _fileUri,
            'newUri': 'file:///outside/rename-moved.fake',
            'options': {'ignoreIfExists': true},
          },
          {
            'kind': 'delete',
            'uri': 'file:///outside/rename-deleted.fake',
            'options': {'recursive': true},
          },
        ]);
      }
      if (_malformedResourceOp) {
        documentChanges.add({'kind': 'create', 'uri': 42});
      }
      await _send({
        'jsonrpc': '2.0',
        'id': id,
        'result': {'documentChanges': documentChanges},
      });
      return;
    }
    await _send({
      'jsonrpc': '2.0',
      'id': id,
      'result': {
        'changes': {
          _fileUri: textEdits,
        },
      },
    });
    return;
  }
  if ((method == 'textDocument/definition' ||
          method == 'textDocument/references') &&
      id != null) {
    final locations = [
      {
        'uri': _fileUri,
        'range': {
          'start': {'line': 0, 'character': 6},
          'end': {'line': 0, 'character': 15},
        },
      },
      {
        'uri': _fileUri,
        'range': {
          'start': {'line': 1, 'character': 2},
          'end': {'line': 1, 'character': 6},
        },
      },
    ];
    await _send({
      'jsonrpc': '2.0',
      'id': id,
      'result': method == 'textDocument/references'
          ? locations
          : [locations.first],
    });
    return;
  }
  if (method == 'shutdown' && id != null) {
    await _send({'jsonrpc': '2.0', 'id': id, 'result': null});
    return;
  }
  if (method == 'workspace/symbol' && id != null) {
    await _send({
      'jsonrpc': '2.0',
      'id': id,
      'result': [
        {
          'name': 'FakeThing',
          'kind': 5,
          'containerName': 'fake',
          'location': {
            'uri': _fileUri,
            'range': {
              'start': {'line': 0, 'character': 6},
              'end': {'line': 0, 'character': 15},
            },
          },
        },
      ],
    });
    return;
  }
  if (method == 'exit') {
    exit(0);
  }
}

void _consume() {
  while (true) {
    final headerEnd = _findHeaderEnd();
    if (headerEnd < 0) return;
    final header = latin1.decode(_buffer.sublist(0, headerEnd));
    final match = RegExp(r'Content-Length:\s*(\d+)', caseSensitive: false)
        .firstMatch(header);
    if (match == null) exit(2);
    final length = int.parse(match.group(1)!);
    final total = headerEnd + 4 + length;
    if (_buffer.length < total) return;
    final body = utf8.decode(_buffer.sublist(headerEnd + 4, total));
    _buffer.removeRange(0, total);
    final decoded = jsonDecode(body);
    if (decoded is Map) {
      _handleQueue = _handleQueue.then(
        (_) => _handle(decoded.cast<String, Object?>()),
      );
    }
  }
}

int _findHeaderEnd() {
  for (var i = 0; i + 3 < _buffer.length; i++) {
    if (_buffer[i] == 13 &&
        _buffer[i + 1] == 10 &&
        _buffer[i + 2] == 13 &&
        _buffer[i + 3] == 10) {
      return i;
    }
  }
  return -1;
}

Future<void> main(List<String> args) async {
  _log = File(args.first);
  _configLog = args.length > 1 ? File(args[1]) : null;
  stdin.listen((chunk) {
    _buffer.addAll(chunk);
    _consume();
  });
}
''';

void main() {
  test('Go built-in uses real gopls for navigation, symbols, completion, diagnostics and actions', () async {
    if (!_commandAvailable('gopls')) return;
    final root = _goFixture();
    addTearDown(() => _deleteTempTree(root));
    final tools = _tools(root.path);
    final source = File(p.join(root.path, 'main.go'));
    final original = source.readAsStringSync();
    final hash = _hash(source);

    final symbols = await tools['code_symbols']!.call({'path': 'main.go'});
    expect(symbols.isError, isFalse, reason: symbols.text);
    expect(
      symbols.text,
      contains('Go symbol outline (LSP documentSymbol via gopls'),
    );
    expect(symbols.text, contains('Struct Widget'));
    expect(symbols.text, contains('Widget).Greet'));
    expect(symbols.text, contains('Function main'));
    expect(symbols.text, contains('file sha256: $hash'));
    expect(symbols.text.length, lessThanOrEqualTo(12000));

    final hover = await tools['code_hover']!.call({
      'path': 'main.go',
      'line': 15,
      'column': 16,
    });
    expect(hover.isError, isFalse, reason: hover.text);
    expect(hover.text, contains('Go hover (LSP textDocument/hover via gopls'));
    expect(hover.text, contains('func (w Widget) Greet'));
    expect(hover.text, contains('source sha256: $hash'));
    expect(hover.text.length, lessThanOrEqualTo(12000));

    final definition = await tools['code_definition']!.call({
      'path': 'main.go',
      'line': 15,
      'column': 16,
    });
    expect(definition.isError, isFalse, reason: definition.text);
    expect(
      definition.text,
      contains('Go definition (LSP textDocument/definition via gopls'),
    );
    expect(definition.text, contains('- main.go range=9:'));
    expect(definition.text, contains('selection=9:17-9:22'));
    expect(definition.text, contains('sha256:$hash'));

    final references = await tools['code_references']!.call({
      'path': 'main.go',
      'line': 5,
      'column': 6,
      'include_declarations': true,
    });
    expect(references.isError, isFalse, reason: references.text);
    expect(
      references.text,
      contains('Go references (LSP textDocument/references via gopls'),
    );
    expect(references.text, contains('include_declarations: true'));
    expect(references.text, contains('- main.go range='));
    expect(references.text, contains('sha256:$hash'));

    final completion = await tools['code_completion']!.call({
      'path': 'main.go',
      'line': 15,
      'column': 14,
    });
    expect(completion.isError, isFalse, reason: completion.text);
    expect(
      completion.text,
      contains('Go completions (LSP textDocument/completion via gopls'),
    );
    expect(completion.text, contains('source sha256: $hash'));
    expect(completion.text, contains('completion list:'));
    expect(completion.text, contains('Widget'));
    expect(completion.text.length, lessThanOrEqualTo(12000));

    final workspaceSymbols = await tools['code_workspace_symbols']!.call({
      'query': 'Widget',
      'path': 'main.go',
    });
    expect(workspaceSymbols.isError, isFalse, reason: workspaceSymbols.text);
    expect(
      workspaceSymbols.text,
      contains('Go workspace symbol search (LSP workspace/symbol via gopls'),
    );
    expect(workspaceSymbols.text, contains('seed: main.go sha256: $hash'));
    expect(workspaceSymbols.text, contains('Widget.Greet'));
    expect(workspaceSymbols.text, contains('path=main.go'));
    expect(workspaceSymbols.text, contains('selection: explicit path'));

    final autoSymbols = await tools['code_workspace_symbols']!.call({
      'query': 'Widget',
    });
    expect(autoSymbols.isError, isFalse, reason: autoSymbols.text);
    expect(
      autoSymbols.text,
      contains('Go workspace symbol search (LSP workspace/symbol via gopls'),
    );
    expect(autoSymbols.text, contains('selection: auto: go.mod'));
    expect(autoSymbols.text, contains('seed: main.go sha256: $hash'));
    expect(autoSymbols.text, contains('Widget.Greet'));

    final diagnostics = await tools['code_diagnostics']!.call({
      'paths': ['broken/bad.go'],
    });
    expect(diagnostics.isError, isFalse, reason: diagnostics.text);
    expect(
      diagnostics.text,
      contains('Go language server diagnostics (read-only; LSP'),
    );
    expect(
      diagnostics.text,
      contains(
        'ERROR broken/bad.go:4:2 [UndeclaredName] undefined: missingName',
      ),
    );
    expect(
      diagnostics.text,
      contains(
        '- broken/bad.go sha256:'
        '${_hash(File(p.join(root.path, 'broken', 'bad.go')))}',
      ),
    );
    final directoryDiagnostics = await tools['code_diagnostics']!.call({
      'paths': ['broken'],
    });
    expect(
      directoryDiagnostics.isError,
      isFalse,
      reason: directoryDiagnostics.text,
    );
    expect(
      directoryDiagnostics.text,
      contains(
        'ERROR broken/bad.go:4:2 [UndeclaredName] undefined: missingName',
      ),
    );
    final autoDiagnostics = await tools['code_diagnostics']!.call({});
    expect(autoDiagnostics.isError, isFalse, reason: autoDiagnostics.text);
    expect(
      autoDiagnostics.text,
      contains(
        'ERROR broken/bad.go:4:2 [UndeclaredName] undefined: missingName',
      ),
    );
    expect(autoDiagnostics.text, contains('paths: broken/bad.go, main.go'));

    Directory(p.join(root.path, 'empty')).createSync();
    final emptyDiagnostics = await tools['code_diagnostics']!.call({
      'paths': ['empty'],
    });
    expect(emptyDiagnostics.isError, isTrue);
    expect(emptyDiagnostics.text, contains('No Go source files found'));
    Directory(p.join(root.path, 'many')).createSync();
    for (var index = 1; index <= 21; index++) {
      File(
        p.join(root.path, 'many', 'file${index.toString().padLeft(2, '0')}.go'),
      ).writeAsStringSync('package many\n');
    }
    final tooManyDiagnostics = await tools['code_diagnostics']!.call({
      'paths': ['many'],
    });
    expect(tooManyDiagnostics.isError, isTrue);
    expect(tooManyDiagnostics.text, contains('Found 21 Go source files'));
    expect(tooManyDiagnostics.text, contains('at most 20 non-Dart files'));

    final actions = await tools['code_actions']!.call({
      'path': 'main.go',
      'line': 15,
      'column': 13,
    });
    expect(actions.isError, isFalse, reason: actions.text);
    expect(
      actions.text,
      contains('Go code actions (LSP textDocument/codeAction via gopls'),
    );
    expect(actions.text, contains('source sha256: $hash'));
    expect(actions.text, contains('Inline call to Println'));
    expect(actions.text, contains('Preview only; nothing was applied.'));

    expect(source.readAsStringSync(), original);
    expect(Directory(p.join(root.path, '.dart_tool')).existsSync(), isFalse);
    final unreadEdit = await tools['edit_file']!.call({
      'path': 'main.go',
      'old_string': 'Widget',
      'new_string': 'RenamedWidget',
    });
    expect(unreadEdit.isError, isTrue);
  }, timeout: const Timeout(Duration(seconds: 120)));

  test('C and C++ built-ins use real clangd for hover, navigation, completion, diagnostics and actions', () async {
    if (!_commandAvailable('clangd')) return;
    final root = _cFixture();
    addTearDown(() => _deleteTempTree(root));
    final tools = _tools(root.path);
    final cFile = File(p.join(root.path, 'main.c'));
    final original = cFile.readAsStringSync();

    final symbols = await tools['code_symbols']!.call({'path': 'main.c'});
    expect(symbols.isError, isFalse, reason: symbols.text);
    expect(
      symbols.text,
      contains('C/C++ symbol outline (LSP documentSymbol via clangd'),
    );
    expect(symbols.text, contains('Function add'));
    expect(symbols.text, contains('Function main'));

    final hover = await tools['code_hover']!.call({
      'path': 'main.c',
      'line': 13,
      'column': 37,
    });
    expect(hover.isError, isFalse, reason: hover.text);
    expect(
      hover.text,
      contains('C/C++ hover (LSP textDocument/hover via clangd'),
    );
    expect(hover.text, contains('function add'));
    expect(hover.text, contains('int a'));

    final definition = await tools['code_definition']!.call({
      'path': 'main.c',
      'line': 13,
      'column': 37,
    });
    expect(definition.isError, isFalse, reason: definition.text);
    expect(definition.text, contains('C/C++ definition'));
    expect(definition.text, contains('- main.c range=7:'));

    final completion = await tools['code_completion']!.call({
      'path': 'main.c',
      'line': 13,
      'column': 32,
    });
    expect(completion.isError, isFalse, reason: completion.text);
    expect(
      completion.text,
      contains('C/C++ completions (LSP textDocument/completion via clangd'),
    );
    expect(completion.text, contains('add'));

    final workspaceSymbols = await tools['code_workspace_symbols']!.call({
      'query': 'add',
      'path': 'main.c',
    });
    expect(workspaceSymbols.isError, isFalse, reason: workspaceSymbols.text);
    expect(
      workspaceSymbols.text,
      contains(
        'C/C++ workspace symbol search (LSP workspace/symbol via clangd',
      ),
    );
    expect(workspaceSymbols.text, contains('Function add'));
    expect(workspaceSymbols.text, contains('seed: main.c'));
    expect(workspaceSymbols.text, contains('selection: explicit path'));

    final autoSymbols = await tools['code_workspace_symbols']!.call({
      'query': 'add',
    });
    expect(autoSymbols.isError, isFalse, reason: autoSymbols.text);
    expect(
      autoSymbols.text,
      contains(
        'C/C++ workspace symbol search (LSP workspace/symbol via clangd',
      ),
    );
    expect(autoSymbols.text, contains('selection: auto: CMakeLists.txt'));
    expect(autoSymbols.text, contains('Function add'));

    final badDiagnostics = await tools['code_diagnostics']!.call({
      'paths': ['bad.c'],
    });
    expect(badDiagnostics.isError, isFalse, reason: badDiagnostics.text);
    expect(
      badDiagnostics.text,
      contains('C/C++ language server diagnostics (read-only; LSP'),
    );
    expect(
      badDiagnostics.text,
      contains(
        'ERROR bad.c:5:1 [expected_semi_after_stmt] '
        "Expected ';' after return statement",
      ),
    );
    expect(
      badDiagnostics.text,
      contains(
        'ERROR bad.c:8:17 [-Wimplicit-function-declaration] '
        "Call to undeclared function 'ad'",
      ),
    );
    expect(
      badDiagnostics.text,
      contains('- bad.c sha256:${_hash(File(p.join(root.path, 'bad.c')))}'),
    );
    final workspaceDiagnostics = await tools['code_diagnostics']!.call({});
    expect(
      workspaceDiagnostics.isError,
      isFalse,
      reason: workspaceDiagnostics.text,
    );
    expect(
      workspaceDiagnostics.text,
      contains('C/C++ language server diagnostics (read-only; LSP'),
    );
    expect(
      workspaceDiagnostics.text,
      contains(
        'ERROR bad.c:5:1 [expected_semi_after_stmt] '
        "Expected ';' after return statement",
      ),
    );
    expect(
      workspaceDiagnostics.text,
      contains(
        'ERROR bad.c:8:17 [-Wimplicit-function-declaration] '
        "Call to undeclared function 'ad'",
      ),
    );

    final badActions = await tools['code_actions']!.call({
      'path': 'bad.c',
      'line': 5,
      'column': 2,
    });
    expect(badActions.isError, isFalse, reason: badActions.text);
    expect(
      badActions.text,
      contains('C/C++ code actions (LSP textDocument/codeAction via clangd'),
    );
    expect(
      badActions.text,
      contains("- [quickfix] insert ';' preferred=true edits=1 files=bad.c"),
    );
    expect(badActions.text, contains('nothing was applied'));

    final cppSymbols = await tools['code_symbols']!.call({
      'path': 'counter.cpp',
    });
    expect(cppSymbols.isError, isFalse, reason: cppSymbols.text);
    expect(cppSymbols.text, contains('Class Counter'));
    expect(cppSymbols.text, contains('Function useCounter'));
    expect(cppSymbols.text, contains('Method add'));

    final cppHover = await tools['code_hover']!.call({
      'path': 'counter.cpp',
      'line': 8,
      'column': 14,
    });
    expect(cppHover.isError, isFalse, reason: cppHover.text);
    expect(cppHover.text, contains('add'));
    expect(cFile.readAsStringSync(), original);
  }, timeout: const Timeout(Duration(seconds: 120)));

  test(
    'trusted SLH_LSP_SERVERS adds a language and passes languageId/options',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-multilang-fake-');
      final serverDir = Directory.systemTemp.createTempSync(
        'slh-fake-lsp-server-',
      );
      addTearDown(() async {
        await _deleteTempTree(root);
        await _deleteTempTree(serverDir);
      });
      Directory(p.join(root.path, 'lib')).createSync();
      final source = File(p.join(root.path, 'lib', 'example.fake'));
      source.writeAsStringSync('''
class FakeThing {
  int value = 1;
}
''');
      final script = File(p.join(serverDir.path, 'fake_lsp.dart'));
      script.writeAsStringSync(_fakeServerSource);
      final log = File(p.join(serverDir.path, 'wire.log'));
      final configLog = File(p.join(serverDir.path, 'config.json'));
      final env = <String, String>{
        ...Platform.environment,
        'SLH_LSP_SERVERS': jsonEncode({
          'servers': [
            {
              'id': 'fake',
              'display_name': 'FakeLang',
              'command': Platform.resolvedExecutable,
              'args': [script.path, log.path, configLog.path],
              'extensions': ['.fake'],
              'language_id': 'fake-lang',
              'settings': {
                'fake': {
                  'settings': {'mode': 'strict', 'level': 2},
                },
                'other': true,
              },
              'initialization_options': {
                'marker': 'custom-ok',
                'require_publish_capability': true,
                'alternate_diagnostic_uri': true,
                'request_settings': true,
              },
            },
          ],
        }),
      };
      final tools = _tools(root.path, environment: env);
      final original = source.readAsStringSync();
      final hash = _hash(source);

      final symbols = await tools['code_symbols']!.call({
        'path': 'lib/example.fake',
      });
      expect(symbols.isError, isFalse, reason: symbols.text);
      expect(symbols.text, contains('FakeLang symbol outline'));
      expect(symbols.text, contains('Class FakeThing'));
      expect(symbols.text, contains('detail=fake detail'));
      expect(symbols.text, contains('file sha256: $hash'));

      final hover = await tools['code_hover']!.call({
        'path': 'lib/example.fake',
        'line': 1,
        'column': 7,
      });
      expect(hover.isError, isFalse, reason: hover.text);
      expect(hover.text, contains('FakeLang hover'));
      expect(
        hover.text,
        contains('fake-hover lang=fake-lang marker=custom-ok'),
      );
      expect(hover.text, contains('range: 1:7-1:16'));

      final definition = await tools['code_definition']!.call({
        'path': 'lib/example.fake',
        'line': 1,
        'column': 7,
      });
      expect(definition.isError, isFalse, reason: definition.text);
      expect(definition.text, contains('FakeLang definition'));
      expect(definition.text, contains('- lib/example.fake range=1:7-1:16'));
      expect(definition.text, contains('sha256:$hash'));

      final references = await tools['code_references']!.call({
        'path': 'lib/example.fake',
        'line': 1,
        'column': 7,
        'include_declarations': true,
      });
      expect(references.isError, isFalse, reason: references.text);
      expect(references.text, contains('FakeLang references'));
      expect(references.text, contains('Summary: 2 shown of 2'));

      final completion = await tools['code_completion']!.call({
        'path': 'lib/example.fake',
        'line': 1,
        'column': 7,
      });
      expect(completion.isError, isFalse, reason: completion.text);
      expect(completion.text, contains('FakeLang completions'));
      expect(completion.text, contains('FakeSuggestion'));
      expect(completion.text, contains('preselect=true'));

      final workspaceSymbols = await tools['code_workspace_symbols']!.call({
        'query': 'Fake',
        'path': 'lib/example.fake',
      });
      expect(workspaceSymbols.isError, isFalse, reason: workspaceSymbols.text);
      expect(
        workspaceSymbols.text,
        contains('FakeLang workspace symbol search'),
      );
      expect(
        workspaceSymbols.text,
        contains('seed: lib/example.fake sha256: $hash'),
      );
      expect(workspaceSymbols.text, contains('Class FakeThing'));
      expect(workspaceSymbols.text, contains('path=lib/example.fake'));

      final diagnostics = await tools['code_diagnostics']!.call({
        'paths': ['lib/example.fake'],
      });
      expect(diagnostics.isError, isFalse, reason: diagnostics.text);
      expect(
        diagnostics.text,
        contains('FakeLang language server diagnostics (read-only; LSP'),
      );
      expect(
        diagnostics.text,
        contains('WARNING lib/example.fake:2:7 [FAKE_WARN] fake warning value'),
      );
      expect(
        diagnostics.text,
        contains('ERROR lib/example.fake:3:1 [FAKE_ERROR] fake error'),
      );
      expect(diagnostics.text, contains('sha256:$hash'));

      final errorsOnly = await tools['code_diagnostics']!.call({
        'paths': ['lib/example.fake'],
        'min_severity': 'error',
      });
      expect(errorsOnly.isError, isFalse, reason: errorsOnly.text);
      expect(errorsOnly.text, contains('[FAKE_ERROR]'));
      expect(errorsOnly.text, isNot(contains('[FAKE_WARN]')));
      expect(errorsOnly.text, contains('1 below severity threshold'));

      final boundedDiagnostics = await tools['code_diagnostics']!.call({
        'paths': ['lib/example.fake'],
        'max_items': 1,
      });
      expect(boundedDiagnostics.isError, isFalse);
      expect(
        boundedDiagnostics.text,
        contains('Summary: 1 shown of 2 matched'),
      );
      expect(boundedDiagnostics.text, contains('Truncated: item budget 1'));

      final actions = await tools['code_actions']!.call({
        'path': 'lib/example.fake',
        'line': 2,
        'column': 7,
      });
      expect(actions.isError, isFalse, reason: actions.text);
      expect(actions.text, contains('FakeLang code actions'));
      expect(
        actions.text,
        contains('- [quickfix] Fix fake warning preferred=true edits=1'),
      );
      expect(actions.text, contains('files=lib/example.fake'));
      expect(
        actions.text,
        contains('- [refactor] Fake command command=fake.apply'),
      );
      expect(actions.text, contains('Preview only; nothing was applied.'));

      final formatPreview = await tools['code_format']!.call({
        'path': 'lib/example.fake',
        'dry_run': true,
      });
      expect(formatPreview.isError, isFalse, reason: formatPreview.text);
      expect(formatPreview.text, contains('FakeLang formatter preview'));
      expect(formatPreview.text, contains('dry_run=true; no files modified'));
      expect(source.readAsStringSync(), original);
      final readSource = await tools['read_file']!.call({
        'path': 'lib/example.fake',
      });
      expect(readSource.isError, isFalse, reason: readSource.text);
      final formatApplied = await tools['code_format']!.call({
        'path': 'lib/example.fake',
      });
      expect(formatApplied.isError, isFalse, reason: formatApplied.text);
      expect(
        formatApplied.text,
        contains('Formatted lib/example.fake with FakeLang LSP'),
      );
      expect(source.readAsStringSync(), startsWith('// formatted\n'));
      final restoredFormat = await tools['restore_file']!.call({
        'path': 'lib/example.fake',
      });
      expect(restoredFormat.isError, isFalse, reason: restoredFormat.text);
      expect(source.readAsStringSync(), original);

      final renamePreview = await tools['code_rename_preview']!.call({
        'path': 'lib/example.fake',
        'line': 1,
        'column': 7,
        'new_name': 'RenamedFake',
      });
      expect(renamePreview.isError, isFalse, reason: renamePreview.text);
      expect(renamePreview.text, contains('FakeLang rename preview'));
      expect(
        renamePreview.text,
        contains('- lib/example.fake range=1:7-1:16 new=RenamedFake'),
      );
      expect(source.readAsStringSync(), original);
      final renameApplied = await tools['code_rename_apply']!.call({
        'path': 'lib/example.fake',
        'line': 1,
        'column': 7,
        'new_name': 'RenamedFake',
      });
      expect(renameApplied.isError, isFalse, reason: renameApplied.text);
      expect(
        renameApplied.text,
        contains('Applied FakeLang LSP rename to "RenamedFake"'),
      );
      expect(source.readAsStringSync(), contains('class RenamedFake'));
      final restoredRename = await tools['restore_file']!.call({
        'path': 'lib/example.fake',
      });
      expect(restoredRename.isError, isFalse, reason: restoredRename.text);
      expect(source.readAsStringSync(), original);

      final records = log
          .readAsLinesSync()
          .map((line) => jsonDecode(line) as Map<String, Object?>)
          .toList();
      expect(records, hasLength(14));
      for (final record in records) {
        expect(record['languageId'], 'fake-lang');
        expect(record['initializationOptions'], {
          'marker': 'custom-ok',
          'require_publish_capability': true,
          'alternate_diagnostic_uri': true,
          'request_settings': true,
        });
      }
      expect(jsonDecode(configLog.readAsStringSync()), [
        {'mode': 'strict', 'level': 2},
        null,
        {
          'fake': {
            'settings': {'mode': 'strict', 'level': 2},
          },
          'other': true,
        },
      ]);
      expect(source.readAsStringSync(), original);
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test('a language server capability is enforced before the request', () async {
    final root = Directory.systemTemp.createTempSync('slh-multilang-cap-');
    final serverDir = Directory.systemTemp.createTempSync('slh-fake-lsp-cap-');
    addTearDown(() async {
      await _deleteTempTree(root);
      await _deleteTempTree(serverDir);
    });
    final source = File(p.join(root.path, 'example.nohover'));
    source.writeAsStringSync('class FakeThing {}\n');
    final script = File(p.join(serverDir.path, 'fake_lsp.dart'));
    script.writeAsStringSync(_fakeServerSource);
    final env = <String, String>{
      ...Platform.environment,
      'SLH_LSP_SERVERS': jsonEncode({
        'servers': [
          {
            'id': 'fake',
            'display_name': 'FakeLang',
            'command': Platform.resolvedExecutable,
            'args': [script.path, p.join(serverDir.path, 'wire.log')],
            'extensions': ['.nohover'],
            'language_id': 'fake-lang',
            'initialization_options': {'omit_hover': true},
          },
        ],
      }),
    };
    final tools = _tools(root.path, environment: env);
    final symbols = await tools['code_symbols']!.call({
      'path': 'example.nohover',
    });
    expect(symbols.isError, isFalse, reason: symbols.text);
    expect(symbols.text, contains('Class FakeThing'));

    final hover = await tools['code_hover']!.call({
      'path': 'example.nohover',
      'line': 1,
      'column': 1,
    });
    expect(hover.isError, isTrue);
    expect(
      hover.text,
      contains('does not advertise hoverProvider; cannot run'),
    );
    expect(File(p.join(root.path, '.dart_tool')).existsSync(), isFalse);
  });

  test('waiting for LSP diagnostics is bounded by timeout', () async {
    final root = Directory.systemTemp.createTempSync('slh-multilang-diag-');
    final serverDir = Directory.systemTemp.createTempSync('slh-fake-lsp-diag-');
    addTearDown(() async {
      await _deleteTempTree(root);
      await _deleteTempTree(serverDir);
    });
    final source = File(p.join(root.path, 'example.nodiag'));
    source.writeAsStringSync('class FakeThing {}\n');
    final script = File(p.join(serverDir.path, 'fake_lsp.dart'));
    script.writeAsStringSync(_fakeServerSource);
    final env = <String, String>{
      ...Platform.environment,
      'SLH_LSP_SERVERS': jsonEncode({
        'servers': [
          {
            'id': 'fake',
            'display_name': 'FakeLang',
            'command': Platform.resolvedExecutable,
            'args': [script.path, p.join(serverDir.path, 'wire.log')],
            'extensions': ['.nodiag'],
            'language_id': 'fake-lang',
            'initialization_options': {'omit_diagnostics': true},
          },
        ],
      }),
    };
    final tools = _tools(root.path, environment: env);
    final stopwatch = Stopwatch()..start();
    final diagnostics = await tools['code_diagnostics']!.call({
      'paths': ['example.nodiag'],
      'timeout_ms': 1000,
    });
    stopwatch.stop();
    expect(diagnostics.isError, isTrue);
    expect(diagnostics.text, contains('timed out after'));
    expect(diagnostics.text, contains('FakeLang diagnostics failed'));
    expect(stopwatch.elapsedMilliseconds, lessThan(6000));
  });

  test(
    'diagnostics batch reuses one server session for multiple files',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-batch-diag-');
      final serverDir = Directory.systemTemp.createTempSync(
        'slh-fake-batch-lsp-',
      );
      addTearDown(() async {
        await _deleteTempTree(root);
        await _deleteTempTree(serverDir);
      });
      for (final name in ['a.batch', 'b.batch']) {
        File(p.join(root.path, name))
            .writeAsStringSync('class ${name[0].toUpperCase()} {}\n');
      }
      final script = File(p.join(serverDir.path, 'fake_lsp.dart'));
      script.writeAsStringSync(_fakeServerSource);
      final wire = File(p.join(serverDir.path, 'wire.log'));
      final sessions = File(p.join(serverDir.path, 'sessions.log'));
      final env = <String, String>{
        ...Platform.environment,
        'SLH_LSP_SERVERS': jsonEncode({
          'servers': [
            {
              'id': 'batchfake',
              'display_name': 'BatchFake',
              'command': Platform.resolvedExecutable,
              'args': [script.path, wire.path],
              'extensions': ['.batch'],
              'language_id': 'batch-lang',
              'initialization_options': {
                'alternate_diagnostic_uri': true,
                'require_publish_capability': true,
                'session_log': sessions.path,
              },
            },
          ],
        }),
      };
      final tools = _tools(root.path, environment: env);
      final result = await tools['code_diagnostics']!.call({
        'paths': ['a.batch', 'b.batch'],
        'timeout_ms': 30000,
      });
      expect(result.isError, isFalse, reason: result.text);
      expect(
        result.text,
        contains('ERROR a.batch:3:1 [FAKE_ERROR] fake error'),
      );
      expect(
        result.text,
        contains('ERROR b.batch:3:1 [FAKE_ERROR] fake error'),
      );
      expect(result.text, contains('2 file(s) over one server session'));
      expect(sessions.readAsLinesSync(), hasLength(1));
      final opens = wire
          .readAsLinesSync()
          .map((line) => jsonDecode(line) as Map<String, Object?>)
          .toList();
      expect(opens, hasLength(2));
      for (final open in opens) {
        expect(open['languageId'], 'batch-lang');
      }
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test('all_languages groups explicit files across trusted servers and shares budget', () async {
    final root = Directory.systemTemp.createTempSync('slh-grouped-diag-');
    final serverDir = Directory.systemTemp.createTempSync(
      'slh-fake-grouped-lsp-',
    );
    addTearDown(() async {
      await _deleteTempTree(root);
      await _deleteTempTree(serverDir);
    });
    File(p.join(root.path, 'a.alpha')).writeAsStringSync('class A {}\n');
    File(p.join(root.path, 'b.beta')).writeAsStringSync('class B {}\n');
    final script = File(p.join(serverDir.path, 'fake_lsp.dart'));
    script.writeAsStringSync(_fakeServerSource);
    final alphaWire = File(p.join(serverDir.path, 'alpha.wire.log'));
    final betaWire = File(p.join(serverDir.path, 'beta.wire.log'));
    final alphaSessions = File(p.join(serverDir.path, 'alpha.sessions.log'));
    final betaSessions = File(p.join(serverDir.path, 'beta.sessions.log'));
    final env = <String, String>{
      ...Platform.environment,
      'SLH_LSP_SERVERS': jsonEncode({
        'servers': [
          {
            'id': 'alpha',
            'display_name': 'AlphaLang',
            'command': Platform.resolvedExecutable,
            'args': [script.path, alphaWire.path],
            'extensions': ['.alpha'],
            'language_id': 'alpha-lang',
            'initialization_options': {
              'alternate_diagnostic_uri': true,
              'require_publish_capability': true,
              'session_log': alphaSessions.path,
            },
          },
          {
            'id': 'beta',
            'display_name': 'BetaLang',
            'command': Platform.resolvedExecutable,
            'args': [script.path, betaWire.path],
            'extensions': ['.beta'],
            'language_id': 'beta-lang',
            'initialization_options': {
              'alternate_diagnostic_uri': true,
              'require_publish_capability': true,
              'session_log': betaSessions.path,
            },
          },
        ],
      }),
    };
    final tools = _tools(root.path, environment: env);
    final mixed = await tools['code_diagnostics']!.call({
      'paths': ['a.alpha', 'b.beta'],
    });
    expect(mixed.isError, isTrue);
    expect(mixed.text, contains('must select one language server per call'));

    final grouped = await tools['code_diagnostics']!.call({
      'paths': ['a.alpha', 'b.beta'],
      'all_languages': true,
      'timeout_ms': 30000,
    });
    expect(grouped.isError, isFalse, reason: grouped.text);
    expect(grouped.text, contains('Multi-language LSP diagnostics'));
    expect(
      grouped.text,
      contains('all_languages: 2 server group(s), 2 file(s)'),
    );
    expect(grouped.text, contains('--- AlphaLang (1 file(s)) ---'));
    expect(grouped.text, contains('--- BetaLang (1 file(s)) ---'));
    expect(grouped.text, contains('ERROR a.alpha:3:1 [FAKE_ERROR] fake error'));
    expect(grouped.text, contains('ERROR b.beta:3:1 [FAKE_ERROR] fake error'));
    expect(
      grouped.text,
      contains(
        'Summary: 4 shown across 2 of 2 server group(s) (max_items 50).',
      ),
    );
    expect(alphaSessions.readAsLinesSync(), hasLength(1));
    expect(betaSessions.readAsLinesSync(), hasLength(1));
    expect(alphaWire.readAsLinesSync(), hasLength(1));
    expect(betaWire.readAsLinesSync(), hasLength(1));

    final sharedBudget = await tools['code_diagnostics']!.call({
      'paths': ['a.alpha', 'b.beta'],
      'all_languages': true,
      'max_items': 2,
      'timeout_ms': 30000,
    });
    expect(sharedBudget.isError, isFalse, reason: sharedBudget.text);
    expect(
      sharedBudget.text,
      contains('WARNING a.alpha:2:7 [FAKE_WARN] fake warning value'),
    );
    expect(
      sharedBudget.text,
      contains('WARNING b.beta:2:7 [FAKE_WARN] fake warning value'),
    );
    expect(
      sharedBudget.text,
      contains('Summary: 2 shown across 2 of 2 server group(s) (max_items 2).'),
    );
    expect(alphaSessions.readAsLinesSync(), hasLength(2));
    expect(betaSessions.readAsLinesSync(), hasLength(2));
  }, timeout: const Timeout(Duration(seconds: 120)));

  test(
    'trusted SLH_LSP_SERVERS file_names routes extensionless basenames',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-filnames-');
      final serverDir = Directory.systemTemp.createTempSync(
        'slh-filnames-server-',
      );
      addTearDown(() async {
        await _deleteTempTree(root);
        await _deleteTempTree(serverDir);
      });
      final source = File(p.join(root.path, 'Taskfile'))
        ..writeAsStringSync('class FakeThing {}\n');
      final script = File(p.join(serverDir.path, 'fake_lsp.dart'))
        ..writeAsStringSync(_fakeServerSource);
      final log = File(p.join(serverDir.path, 'wire.log'));
      final configLog = File(p.join(serverDir.path, 'config.json'));
      final env = <String, String>{
        ...Platform.environment,
        'SLH_LSP_SERVERS': jsonEncode({
          'servers': [
            {
              'id': 'taskfake',
              'display_name': 'TaskfileFake',
              'command': Platform.resolvedExecutable,
              'args': [script.path, log.path, configLog.path],
              'file_names': ['Taskfile'],
              'language_id': 'taskfile-lang',
            },
          ],
        }),
      };
      final tools = _tools(root.path, environment: env);
      final hash = _hash(source);

      final symbols = await tools['code_symbols']!.call({
        'path': 'Taskfile',
        'timeout_ms': 30000,
      });
      expect(symbols.isError, isFalse, reason: symbols.text);
      expect(symbols.text, contains('TaskfileFake symbol outline'));
      expect(symbols.text, contains('Class FakeThing'));
      expect(symbols.text, contains('file sha256: $hash'));

      final diagnostics = await tools['code_diagnostics']!.call({
        'paths': ['Taskfile'],
        'timeout_ms': 30000,
      });
      expect(diagnostics.isError, isFalse, reason: diagnostics.text);
      expect(
        diagnostics.text,
        contains('TaskfileFake language server diagnostics'),
      );
      final records = log
          .readAsLinesSync()
          .map((line) => jsonDecode(line) as Map<String, Object?>)
          .toList();
      expect(records, isNotEmpty);
      for (final record in records) {
        expect(record['languageId'], 'taskfile-lang');
      }
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test('SLH_LSP_SERVERS rejects malformed or unsafe definitions', () async {
    final root = Directory.systemTemp.createTempSync('slh-multilang-config-');
    addTearDown(() => _deleteTempTree(root));
    final source = File(p.join(root.path, 'example.fake'));
    source.writeAsStringSync('class Example {}\n');
    final dartSource = File(p.join(root.path, 'example.dart'));
    dartSource.writeAsStringSync('class Example {}\n');

    Future<void> expectConfigError(String config, String needle) async {
      final tools = _tools(
        root.path,
        environment: {...Platform.environment, 'SLH_LSP_SERVERS': config},
      );
      final result = await tools['code_hover']!.call({
        'path': 'example.dart',
        'line': 1,
        'column': 1,
      });
      expect(result.isError, isTrue, reason: result.text);
      expect(result.text, contains(needle));
    }

    await expectConfigError('{not json', 'SLH_LSP_SERVERS is not valid JSON');
    await expectConfigError(
      '{"servers":[]}',
      'SLH_LSP_SERVERS.servers must be a non-empty list',
    );
    await expectConfigError(
      jsonEncode({
        'servers': [
          {
            'id': 'a',
            'command': 'tool-a',
            'extensions': ['.fake'],
            'language_id': 'fake',
          },
          {
            'id': 'b',
            'command': 'tool-b',
            'extensions': ['.fake'],
            'language_id': 'fake',
          },
        ],
      }),
      'Duplicate custom language server extension: .fake',
    );
    await expectConfigError(
      jsonEncode({
        'servers': [
          {
            'id': 'a',
            'command': 'tool-a',
            'file_names': ['Taskfile'],
            'language_id': 'fake',
          },
          {
            'id': 'b',
            'command': 'tool-b',
            'file_names': ['taskfile'],
            'language_id': 'fake',
          },
        ],
      }),
      'Duplicate custom language server file name: taskfile.',
    );
    await expectConfigError(
      jsonEncode({
        'servers': [
          {
            'id': 'a',
            'command': 'tool-a',
            'file_names': 'Taskfile',
            'language_id': 'fake',
          },
        ],
      }),
      'file_names must be a non-empty array',
    );
    await expectConfigError(
      jsonEncode({
        'servers': [
          {
            'id': 'a',
            'command': 'tool-a',
            'file_names': ['../Taskfile'],
            'language_id': 'fake',
          },
        ],
      }),
      'must be a basename without / or \\',
    );
    await expectConfigError(
      jsonEncode({
        'servers': [
          {
            'id': 'a',
            'command': 'tool-a',
            'file_names': ['Taskfile'],
          },
        ],
      }),
      'requires language_id or language_ids',
    );
    await expectConfigError(
      jsonEncode({
        'servers': [
          {
            'id': 'a',
            'command': 'tool-a',
            'extensions': ['.fake', '.fake2'],
            'language_id': 'fake',
            'unexpected': true,
          },
        ],
      }),
      'unknown field(s): unexpected',
    );
    await expectConfigError(
      jsonEncode({
        'servers': [
          {
            'id': 'a',
            'command': 'tool-a',
            'extensions': ['.fake', '.fake2'],
            'language_ids': {'.fake': 'fake'},
          },
        ],
      }),
      'language_ids is missing mapping(s) for .fake2',
    );
    await expectConfigError(
      jsonEncode({
        'servers': [
          {
            'id': 'a',
            'command': 'tool-a',
            'extensions': ['.fake'],
            'language_id': 'fake',
            'settings': ['bad'],
          },
        ],
      }),
      'settings must be a JSON object',
    );
    await expectConfigError(
      jsonEncode({
        'servers': [
          {
            'id': 'a',
            'command': 'tool-a',
            'extensions': ['.fake'],
            'language_id': 'fake',
            'wait_for_server_status': 'yes',
          },
        ],
      }),
      'wait_for_server_status must be a boolean',
    );
    await expectConfigError(
      jsonEncode({
        'servers': [
          {
            'id': 'a',
            'command': 'tool-a',
            'extensions': ['.fake'],
            'language_id': 'fake',
            'manifest_files': 'Gemfile',
          },
        ],
      }),
      'manifest_files must be a non-empty array',
    );
    await expectConfigError(
      jsonEncode({
        'servers': [
          {
            'id': 'a',
            'command': 'tool-a',
            'extensions': ['.fake'],
            'language_id': 'fake',
            'manifest_files': <String>[],
          },
        ],
      }),
      'manifest_files must be a non-empty array',
    );
    await expectConfigError(
      jsonEncode({
        'servers': [
          {
            'id': 'a',
            'command': 'tool-a',
            'extensions': ['.fake'],
            'language_id': 'fake',
            'manifest_files': ['../Gemfile'],
          },
        ],
      }),
      'must be a workspace-relative file path',
    );
    await expectConfigError(
      jsonEncode({
        'servers': [
          {
            'id': 'a',
            'command': 'tool-a',
            'extensions': ['.fake'],
            'language_id': 'fake',
            'manifest_files': ['C:/Gemfile'],
          },
        ],
      }),
      'must be a workspace-relative file path',
    );
    await expectConfigError(
      jsonEncode({
        'servers': [
          {
            'id': 'a',
            'command': 'tool-a',
            'extensions': ['.fake'],
            'language_id': 'fake',
            'manifest_files': ['Gemfile'],
          },
          {
            'id': 'b',
            'command': 'tool-b',
            'extensions': ['.fake2'],
            'language_id': 'fake',
            'manifest_files': ['gemfile'],
          },
        ],
      }),
      'Duplicate custom language server manifest marker: gemfile',
    );
  });

  test(
    'missing language servers and unsupported extensions fail clearly',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-multilang-miss-');
      addTearDown(() => _deleteTempTree(root));
      File(p.join(root.path, 'main.go')).writeAsStringSync('package main\n');
      final missingGo = p.join(root.path, 'missing-gopls.exe');
      final goTools = _tools(
        root.path,
        environment: {'SLH_GOPLS_PATH': missingGo},
      );
      final goResult = await goTools['code_symbols']!.call({'path': 'main.go'});
      expect(goResult.isError, isTrue);
      expect(
        goResult.text,
        contains('Go language server executable not found'),
      );
      expect(goResult.text, contains('SLH_GOPLS_PATH'));
      File(p.join(root.path, 'go.mod')).writeAsStringSync('module example\n');
      final autoMissingGo = await goTools['code_workspace_symbols']!.call({
        'query': 'main',
      });
      expect(autoMissingGo.isError, isTrue);
      expect(
        autoMissingGo.text,
        contains('Go language server executable not found'),
      );

      File(p.join(root.path, 'notes.txt')).writeAsStringSync('hello\n');
      final tools = _tools(root.path);
      final unsupported = await tools['code_hover']!.call({
        'path': 'notes.txt',
        'line': 1,
        'column': 1,
      });
      expect(unsupported.isError, isTrue);
      expect(
        unsupported.text,
        contains('No language server is configured for ".txt" files'),
      );
      expect(unsupported.text, contains('SLH_LSP_SERVERS'));
      final unsupportedSeed = await tools['code_workspace_symbols']!.call({
        'query': 'hello',
        'path': 'notes.txt',
      });
      expect(unsupportedSeed.isError, isTrue);
      expect(
        unsupportedSeed.text,
        contains('No language server is configured for ".txt" files'),
      );
      final blankSeed = await tools['code_workspace_symbols']!.call({
        'query': 'hello',
        'path': '  ',
      });
      expect(blankSeed.isError, isTrue);
      expect(blankSeed.text, contains('path must be a non-empty'));
      final missingSeed = await tools['code_workspace_symbols']!.call({
        'query': 'hello',
        'path': 'missing.go',
      });
      expect(missingSeed.isError, isTrue);
      expect(missingSeed.text, contains('does not exist'));

      final custom = jsonEncode({
        'servers': [
          {
            'id': 'fake',
            'display_name': 'FakeLang',
            'command': 'definitely-missing-slh-lsp-executable',
            'extensions': ['.fake'],
            'language_id': 'fake',
          },
        ],
      });
      File(p.join(root.path, 'example.fake')).writeAsStringSync('x\n');
      final missingCustom = _tools(
        root.path,
        environment: {...Platform.environment, 'SLH_LSP_SERVERS': custom},
      );
      final result = await missingCustom['code_symbols']!.call({
        'path': 'example.fake',
      });
      expect(result.isError, isTrue);
      expect(
        result.text,
        contains('FakeLang language server executable not found'),
      );
    },
  );

  test('Go built-in formats and applies a cross-file rename with gopls', () async {
    if (!_commandAvailable('gopls')) return;
    final root = _goFixture();
    addTearDown(() => _deleteTempTree(root));
    final tools = _tools(root.path);
    Directory(p.join(root.path, 'formatting')).createSync();
    final messy = File(p.join(root.path, 'formatting', 'messy.go'));
    messy.writeAsStringSync('''
package formatting

func messy( a int,b int)int{
return a+b
}
''');
    final use = File(p.join(root.path, 'use.go'));
    use.writeAsStringSync('''
package main

func makeWidget() Widget { return Widget{Name: "x"} }
''');
    final messyOriginal = messy.readAsStringSync();
    final messyHash = _hash(messy);

    final preview = await tools['code_format']!.call({
      'path': 'formatting/messy.go',
      'dry_run': true,
    });
    expect(preview.isError, isFalse, reason: preview.text);
    expect(preview.text, contains('Go formatter preview'));
    expect(preview.text, contains('dry_run=true; no files modified'));
    expect(preview.text, contains('sha256: $messyHash'));
    expect(preview.text, contains('(proposed)'));
    expect(messy.readAsStringSync(), messyOriginal);

    final unreadEdit = await tools['edit_file']!.call({
      'path': 'formatting/messy.go',
      'old_string': 'func messy',
      'new_string': 'func messy2',
    });
    expect(unreadEdit.isError, isTrue);
    final unreadFormat = await tools['code_format']!.call({
      'path': 'formatting/messy.go',
    });
    expect(unreadFormat.isError, isTrue);
    expect(
      unreadFormat.text,
      contains('Read the file with read_file before formatting'),
    );

    final readMessy = await tools['read_file']!.call({
      'path': 'formatting/messy.go',
    });
    expect(readMessy.isError, isFalse, reason: readMessy.text);
    final applied = await tools['code_format']!.call({
      'path': 'formatting/messy.go',
    });
    expect(applied.isError, isFalse, reason: applied.text);
    expect(applied.text, contains('Formatted formatting/messy.go'));
    expect(applied.text, contains('read-back verified'));
    final formatted = messy.readAsStringSync();
    expect(formatted, isNot(messyOriginal));
    expect(formatted, contains('func messy(a int, b int) int {'));
    expect(formatted, contains('return a + b'));
    expect(_hash(messy), isNot(messyHash));
    final again = await tools['code_format']!.call({
      'path': 'formatting/messy.go',
    });
    expect(again.isError, isFalse, reason: again.text);
    expect(again.text, contains('Already formatted'));
    final restoredFormat = await tools['restore_file']!.call({
      'path': 'formatting/messy.go',
    });
    expect(restoredFormat.isError, isFalse, reason: restoredFormat.text);
    expect(messy.readAsStringSync(), messyOriginal);

    final main = File(p.join(root.path, 'main.go'));
    final mainOriginal = main.readAsStringSync();
    final useOriginal = use.readAsStringSync();
    final renamePreview = await tools['code_rename_preview']!.call({
      'path': 'main.go',
      'line': 5,
      'column': 6,
      'new_name': 'Gadget',
    });
    expect(renamePreview.isError, isFalse, reason: renamePreview.text);
    expect(
      renamePreview.text,
      contains('Go rename preview (LSP textDocument/rename via gopls'),
    );
    expect(renamePreview.text, contains('- main.go range=5:6-5:12 new=Gadget'));
    expect(renamePreview.text, contains('- use.go range=3:19-3:25 new=Gadget'));
    expect(renamePreview.text, contains('IMPORTANT: preview only'));
    expect(main.readAsStringSync(), mainOriginal);
    expect(use.readAsStringSync(), useOriginal);

    final badName = await tools['code_rename_preview']!.call({
      'path': 'main.go',
      'line': 5,
      'column': 6,
      'new_name': 'bad name',
    });
    expect(badName.isError, isTrue);
    expect(badName.text, contains('without whitespace or control characters'));

    final unreadSource = await tools['code_rename_apply']!.call({
      'path': 'main.go',
      'line': 5,
      'column': 6,
      'new_name': 'Gadget',
    });
    expect(unreadSource.isError, isTrue);
    expect(
      unreadSource.text,
      contains('Read the source file with read_file before applying rename'),
    );
    await tools['read_file']!.call({'path': 'main.go'});
    final unreadUse = await tools['code_rename_apply']!.call({
      'path': 'main.go',
      'line': 5,
      'column': 6,
      'new_name': 'Gadget',
    });
    expect(unreadUse.isError, isTrue);
    expect(
      unreadUse.text,
      contains(
        'Read the affected file with read_file before applying rename: use.go',
      ),
    );
    expect(main.readAsStringSync(), mainOriginal);
    expect(use.readAsStringSync(), useOriginal);
    await tools['read_file']!.call({'path': 'use.go'});

    final renameApplied = await tools['code_rename_apply']!.call({
      'path': 'main.go',
      'line': 5,
      'column': 6,
      'new_name': 'Gadget',
    });
    expect(renameApplied.isError, isFalse, reason: renameApplied.text);
    expect(
      renameApplied.text,
      contains('Applied Go LSP rename to "Gadget" in 2 file(s)'),
    );
    expect(renameApplied.text, contains('read-back verified'));
    expect(renameApplied.text, contains('Pre-edit bytes saved'));
    expect(main.readAsStringSync(), contains('type Gadget struct'));
    expect(use.readAsStringSync(), contains('makeWidget() Gadget'));
    expect(main.readAsStringSync(), isNot(contains('Widget')));
    expect(use.readAsStringSync(), isNot(contains('() Widget')));
    expect(use.readAsStringSync(), isNot(contains('Widget{')));
    final restoredMain = await tools['restore_file']!.call({'path': 'main.go'});
    final restoredUse = await tools['restore_file']!.call({'path': 'use.go'});
    expect(restoredMain.isError, isFalse, reason: restoredMain.text);
    expect(restoredUse.isError, isFalse, reason: restoredUse.text);
    expect(main.readAsStringSync(), mainOriginal);
    expect(use.readAsStringSync(), useOriginal);
  }, timeout: const Timeout(Duration(seconds: 180)));

  test('C built-in formats and renames with clangd', () async {
    if (!_commandAvailable('clangd')) return;
    final root = _cFixture();
    addTearDown(() => _deleteTempTree(root));
    final tools = _tools(root.path);
    final messy = File(p.join(root.path, 'messy.c'));
    messy.writeAsStringSync(
      'int formatting_target(void){int value=1;return value;}\n',
    );
    final messyOriginal = messy.readAsStringSync();

    final preview = await tools['code_format']!.call({
      'path': 'messy.c',
      'dry_run': true,
    });
    expect(preview.isError, isFalse, reason: preview.text);
    expect(preview.text, contains('C/C++ formatter preview'));
    expect(preview.text, contains('sha256: ${_hash(messy)}'));
    expect(preview.text, contains('dry_run=true; no files modified'));
    expect(messy.readAsStringSync(), messyOriginal);
    await tools['read_file']!.call({'path': 'messy.c'});
    final formatted = await tools['code_format']!.call({'path': 'messy.c'});
    expect(formatted.isError, isFalse, reason: formatted.text);
    expect(formatted.text, contains('Formatted messy.c'));
    expect(formatted.text, contains('read-back verified'));
    final formattedText = messy.readAsStringSync();
    expect(formattedText, isNot(messyOriginal));
    expect(formattedText, contains('int value = 1;'));
    expect(formattedText, contains('return value;'));
    final restoredFormat = await tools['restore_file']!.call({
      'path': 'messy.c',
    });
    expect(restoredFormat.isError, isFalse, reason: restoredFormat.text);
    expect(messy.readAsStringSync(), messyOriginal);

    final cFile = File(p.join(root.path, 'main.c'));
    final original = cFile.readAsStringSync();
    final renamePreview = await tools['code_rename_preview']!.call({
      'path': 'main.c',
      'line': 7,
      'column': 13,
      'new_name': 'sum',
    });
    expect(renamePreview.isError, isFalse, reason: renamePreview.text);
    expect(
      renamePreview.text,
      contains('C/C++ rename preview (LSP textDocument/rename via clangd'),
    );
    expect(renamePreview.text, contains('- main.c range=7:12-7:15 new=sum'));
    expect(renamePreview.text, contains('- main.c range=13:31-13:34 new=sum'));
    expect(cFile.readAsStringSync(), original);
    await tools['read_file']!.call({'path': 'main.c'});
    final appliedRename = await tools['code_rename_apply']!.call({
      'path': 'main.c',
      'line': 7,
      'column': 13,
      'new_name': 'sum',
    });
    expect(appliedRename.isError, isFalse, reason: appliedRename.text);
    expect(appliedRename.text, contains('Applied C/C++ LSP rename to "sum"'));
    expect(appliedRename.text, contains('read-back verified'));
    expect(cFile.readAsStringSync(), contains('static int sum(int a, int b)'));
    expect(cFile.readAsStringSync(), contains('sum(1, 2)'));
    expect(cFile.readAsStringSync(), isNot(contains('add(')));
    final restored = await tools['restore_file']!.call({'path': 'main.c'});
    expect(restored.isError, isFalse, reason: restored.text);
    expect(cFile.readAsStringSync(), original);
  }, timeout: const Timeout(Duration(seconds: 180)));

  test(
    'real gopls exposes document links and code lenses without changing files',
    () async {
      final gopls = Process.runSync('gopls', ['version']);
      if (gopls.exitCode != 0) return;
      final root = Directory.systemTemp.createTempSync('slh-links-lenses-');
      addTearDown(() => _deleteTempTree(root));
      File(p.join(root.path, 'go.mod'))
          .writeAsStringSync('module slh_links_lenses\n\ngo 1.23\n');
      final source = File(p.join(root.path, 'main.go'));
      source.writeAsStringSync('''
// Package main docs: https://go.dev/ and [fmt](https://pkg.go.dev/fmt).
package main

import "fmt"

//go:generate echo hello

func main() { fmt.Println("hi") }
''');
      final original = source.readAsStringSync();
      final hash = _hash(source);
      final tools = _tools(root.path);

      final links = await tools['code_document_links']!.call({
        'path': 'main.go',
        'timeout_ms': 60000,
      });
      expect(links.isError, isFalse, reason: links.text);
      expect(
        links.text,
        contains(
          'Go document links (LSP textDocument/documentLink via gopls '
          'language-server; read-only):',
        ),
      );
      expect(links.text, contains('source: main.go'));
      expect(links.text, contains('source sha256: $hash'));
      expect(links.text, contains('document links: 3 shown of 3'));
      expect(links.text, contains('range=1:23-1:38 target=https://go.dev/'));
      expect(
        links.text,
        contains('range=1:49-1:71 target=https://pkg.go.dev/fmt'),
      );
      expect(
        links.text,
        contains('range=4:9-4:12 target=https://pkg.go.dev/fmt'),
      );
      expect(links.text, isNot(contains(root.path)));
      expect(links.text.length, lessThanOrEqualTo(12000));

      final boundedLinks = await tools['code_document_links']!.call({
        'path': 'main.go',
        'max_items': 1,
        'timeout_ms': 60000,
      });
      expect(boundedLinks.isError, isFalse, reason: boundedLinks.text);
      expect(boundedLinks.text, contains('document links: 1 shown of 3'));
      expect(boundedLinks.text, contains('- link[0]:'));
      expect(boundedLinks.text, isNot(contains('- link[1]:')));
      expect(boundedLinks.text, contains('Truncated: item budget 1 reached'));

      final lenses = await tools['code_lenses']!.call({
        'path': 'main.go',
        'timeout_ms': 60000,
      });
      expect(lenses.isError, isFalse, reason: lenses.text);
      expect(
        lenses.text,
        contains(
          'Go code lenses (LSP textDocument/codeLens via gopls '
          'language-server; read-only):',
        ),
      );
      expect(lenses.text, contains('source sha256: $hash'));
      expect(lenses.text, contains('code lenses: 2 shown of 2'));
      expect(lenses.text, contains('title=run go generate'));
      expect(lenses.text, contains('title=run go generate ./...'));
      expect(lenses.text, contains('command=gopls.generate'));
      expect(lenses.text, contains('lens commands are not executed'));
      expect(lenses.text, isNot(contains('arguments=')));
      expect(lenses.text, isNot(contains('"Dir"')));
      expect(lenses.text, isNot(contains(root.path)));

      final boundedLenses = await tools['code_lenses']!.call({
        'path': 'main.go',
        'max_items': 1,
        'timeout_ms': 60000,
      });
      expect(boundedLenses.isError, isFalse, reason: boundedLenses.text);
      expect(boundedLenses.text, contains('code lenses: 1 shown of 2'));
      expect(boundedLenses.text, contains('- lens[0]:'));
      expect(boundedLenses.text, isNot(contains('- lens[1]:')));
      expect(boundedLenses.text, contains('Truncated: item budget 1 reached'));

      expect(source.readAsStringSync(), original);
      expect(File(p.join(root.path, 'go.sum')).existsSync(), isFalse);
      expect(Directory(p.join(root.path, '.dart_tool')).existsSync(), isFalse);
      final missingLinks = await tools['code_document_links']!.call({
        'path': 'nope.go',
      });
      expect(missingLinks.isError, isTrue);
      expect(missingLinks.text, contains('does not exist'));
      final missingLenses = await tools['code_lenses']!.call({});
      expect(missingLenses.isError, isTrue);
      expect(missingLenses.text, contains('path is required'));
      final readonly = createReadOnlyWorkspaceTools(root.path)
          .map((tool) => tool.spec.name)
          .toSet();
      expect(readonly, isNot(contains('code_document_links')));
      expect(readonly, isNot(contains('code_lenses')));
      expect(tools.keys, contains('code_document_links'));
      expect(tools.keys, contains('code_lenses'));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'custom LSP links and lenses are bounded, resolve-only, and fail closed',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-fake-links-');
      final serverDir = Directory.systemTemp.createTempSync(
        'slh-fake-links-server-',
      );
      addTearDown(() async {
        await _deleteTempTree(root);
        await _deleteTempTree(serverDir);
      });
      final source = File(p.join(root.path, 'example.probe'));
      source.writeAsStringSync('fake code lens and document link source\n');
      final original = source.readAsStringSync();
      final script = File(p.join(serverDir.path, 'fake_lsp.dart'));
      script.writeAsStringSync(_fakeServerSource);
      final log = File(p.join(serverDir.path, 'wire.log'));

      Map<String, SlhAgentTool> toolsWith(
        Map<String, Object?> initializationOptions,
      ) {
        return _tools(
          root.path,
          environment: {
            ...Platform.environment,
            'SLH_LSP_SERVERS': jsonEncode({
              'servers': [
                {
                  'id': 'fake',
                  'display_name': 'FakeLang',
                  'command': Platform.resolvedExecutable,
                  'args': [script.path, log.path],
                  'extensions': ['.probe'],
                  'language_id': 'probe-lang',
                  'initialization_options': initializationOptions,
                },
              ],
            }),
          },
        );
      }

      final linkedTools = toolsWith({'omit_diagnostics': true});
      final links = await linkedTools['code_document_links']!.call({
        'path': 'example.probe',
      });
      expect(links.isError, isFalse, reason: links.text);
      expect(
        links.text,
        contains(
          'FakeLang document links (LSP textDocument/documentLink via '
          'dart language-server; read-only):',
        ),
      );
      expect(links.text, contains('document links: 3 shown of 3'));
      expect(
        links.text,
        contains(
          'range=1:3-1:7 target=https://example.invalid/fake-doc '
          'tooltip=Fake doc tooltip',
        ),
      );
      expect(
        links.text,
        contains(
          'range=2:1-2:5 target=file:///outside/never-opened.txt '
          'tooltip=Fake file link',
        ),
      );
      expect(links.text, contains('range=3:1-3:4 target=(none)'));
      expect(links.text, isNot(contains('DOCUMENT_LINK_DATA_SECRET')));
      expect(links.text, contains('they are never opened or fetched'));
      final boundedLinks = await linkedTools['code_document_links']!.call({
        'path': 'example.probe',
        'max_items': 1,
      });
      expect(boundedLinks.isError, isFalse, reason: boundedLinks.text);
      expect(boundedLinks.text, contains('document links: 1 shown of 3'));
      expect(boundedLinks.text, isNot(contains('- link[1]:')));

      final resolvedTools = toolsWith({
        'omit_diagnostics': true,
        'resolve_code_lens': true,
      });
      final oneLens = await resolvedTools['code_lenses']!.call({
        'path': 'example.probe',
        'max_items': 1,
      });
      expect(oneLens.isError, isFalse, reason: oneLens.text);
      expect(oneLens.text, contains('code lenses: 1 shown of 2'));
      expect(oneLens.text, contains('title=Resolved lens first'));
      expect(oneLens.text, contains('command=fake.runLens'));
      expect(oneLens.text, isNot(contains('Resolved lens second')));
      expect(oneLens.text, isNot(contains('CODE_LENS_DATA_SECRET')));
      expect(oneLens.text, isNot(contains('CODE_LENS_RESOLVE_ARG_SECRET')));
      expect(oneLens.text, isNot(contains('CODE_LENS_CMD_SECRET')));
      expect(oneLens.text, isNot(contains('arguments=')));
      expect(
        log.readAsLinesSync().where((line) => line == 'codeLensResolve').length,
        1,
      );

      final twoLenses = await resolvedTools['code_lenses']!.call({
        'path': 'example.probe',
        'max_items': 2,
      });
      expect(twoLenses.isError, isFalse, reason: twoLenses.text);
      expect(twoLenses.text, contains('code lenses: 2 shown of 2'));
      expect(twoLenses.text, contains('title=Resolved lens first'));
      expect(twoLenses.text, contains('title=Resolved lens second'));
      expect(twoLenses.text, isNot(contains('CODE_LENS_DATA_SECRET')));
      expect(twoLenses.text, isNot(contains('CODE_LENS_RESOLVE_ARG_SECRET')));
      expect(
        log.readAsLinesSync().where((line) => line == 'codeLensResolve').length,
        3,
      );

      final noCaps = toolsWith({
        'omit_diagnostics': true,
        'omit_document_link': true,
        'omit_code_lens': true,
      });
      final noLinks = await noCaps['code_document_links']!.call({
        'path': 'example.probe',
      });
      expect(noLinks.isError, isTrue);
      expect(noLinks.text, contains('does not advertise documentLinkProvider'));
      final noLenses = await noCaps['code_lenses']!.call({
        'path': 'example.probe',
      });
      expect(noLenses.isError, isTrue);
      expect(noLenses.text, contains('does not advertise codeLensProvider'));

      final badLinkTools = toolsWith({
        'omit_diagnostics': true,
        'malformed_document_link': true,
      });
      final badLinks = await badLinkTools['code_document_links']!.call({
        'path': 'example.probe',
      });
      expect(badLinks.isError, isTrue);
      expect(badLinks.text, contains('documentLink has invalid range bounds'));

      final badLensTools = toolsWith({
        'omit_diagnostics': true,
        'malformed_code_lens': true,
      });
      final badLenses = await badLensTools['code_lenses']!.call({
        'path': 'example.probe',
      });
      expect(badLenses.isError, isTrue);
      expect(badLenses.text, contains('codeLens has invalid range bounds'));
      expect(source.readAsStringSync(), original);
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test('Dart built-in supports document links and code lens queries', () async {
    if (resolveDartExecutable() == null) return;
    final root = Directory.systemTemp.createTempSync('slh-dart-links-lenses-');
    addTearDown(() => _deleteTempTree(root));
    File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync(
      'name: slh_dart_links_lenses\nenvironment:\n'
      '  sdk: ">=3.14.0 <4.0.0"\n',
    );
    Directory(p.join(root.path, 'lib')).createSync();
    final source = File(p.join(root.path, 'lib', 'main.dart'));
    source.writeAsStringSync('''
/// See https://dart.dev/language for language documentation.
library;

int value = 1;

/// Returns the value.
int readValue() => value;

void main() {
  print(readValue());
}
''');
    final tools = _tools(root.path);
    final links = await tools['code_document_links']!.call({
      'path': 'lib/main.dart',
    });
    expect(links.isError, isFalse, reason: links.text);
    expect(links.text, contains('Dart document links'));
    expect(links.text, contains('source: lib/main.dart'));
    final lenses = await tools['code_lenses']!.call({'path': 'lib/main.dart'});
    expect(lenses.isError, isFalse, reason: lenses.text);
    expect(lenses.text, contains('Dart code lenses'));
    expect(lenses.text, contains('source: lib/main.dart'));
    expect(source.readAsStringSync(), contains('https://dart.dev/language'));
  }, timeout: const Timeout(Duration(seconds: 120)));

  test('WorkspaceEdit resource operations are previewed read-only and never applied', () async {
    final root = Directory.systemTemp.createTempSync('slh-resource-ops-');
    final serverDir = Directory.systemTemp.createTempSync(
      'slh-resource-ops-server-',
    );
    addTearDown(() async {
      await _deleteTempTree(root);
      await _deleteTempTree(serverDir);
    });
    final source = File(p.join(root.path, 'example.fake'));
    source.writeAsStringSync('''
class FakeThing {
  int value = 1;
}
''');
    final original = source.readAsStringSync();
    final script = File(p.join(serverDir.path, 'fake_lsp.dart'));
    script.writeAsStringSync(_fakeServerSource);
    final log = File(p.join(serverDir.path, 'wire.log'));

    Map<String, SlhAgentTool> toolsWith(Map<String, Object?> options) => _tools(
      root.path,
      environment: {
        ...Platform.environment,
        'SLH_LSP_SERVERS': jsonEncode({
          'servers': [
            {
              'id': 'fake',
              'display_name': 'FakeLang',
              'command': Platform.resolvedExecutable,
              'args': [script.path, log.path],
              'extensions': ['.fake'],
              'language_id': 'fake-lang',
              'initialization_options': options,
            },
          ],
        }),
      },
    );

    final tools = toolsWith({
      'rename_resource_ops': true,
      'omit_diagnostics': true,
    });
    final read = await tools['read_file']!.call({'path': 'example.fake'});
    expect(read.isError, isFalse, reason: read.text);
    final preview = await tools['code_rename_preview']!.call({
      'path': 'example.fake',
      'line': 1,
      'column': 7,
      'new_name': 'RenamedThing',
    });
    expect(preview.isError, isFalse, reason: preview.text);
    expect(
      preview.text,
      contains('- example.fake range=1:7-1:16 new=RenamedThing'),
    );
    expect(
      preview.text,
      contains(
        'resource operations: 3 shown of 3 (reported only; NOT applied)',
      ),
    );
    expect(
      preview.text,
      contains(
        '- resource[0]: create uri=file:///outside/rename-created.fake '
        'options=overwrite,ignoreIfExists',
      ),
    );
    expect(
      preview.text,
      contains(
        '- resource[1]: rename old=example.fake '
        'new=file:///outside/rename-moved.fake options=ignoreIfExists',
      ),
    );
    expect(
      preview.text,
      contains(
        '- resource[2]: delete uri=file:///outside/rename-deleted.fake '
        'options=recursive',
      ),
    );
    expect(
      preview.text,
      contains('NOTE: code_rename_apply refuses WorkspaceEdits'),
    );
    expect(preview.text.length, lessThanOrEqualTo(12000));
    expect(source.readAsStringSync(), original);

    final refused = await tools['code_rename_apply']!.call({
      'path': 'example.fake',
      'line': 1,
      'column': 7,
      'new_name': 'RenamedThing',
    });
    expect(refused.isError, isTrue, reason: refused.text);
    expect(
      refused.text,
      contains(
        'server also returned 3 resource operation(s) '
        '(create, rename, delete)',
      ),
    );
    expect(refused.text, contains('Resource operations are unsupported'));
    expect(refused.text, contains('no files were changed'));
    expect(source.readAsStringSync(), original);
    expect(
      root
          .listSync(recursive: true)
          .whereType<File>()
          .map((file) => p.basename(file.path))
          .toList(),
      ['example.fake'],
    );
    expect(Directory(p.join(root.path, '.dart_tool')).existsSync(), isFalse);

    final badTools = toolsWith({
      'malformed_resource_op': true,
      'omit_diagnostics': true,
    });
    final badPreview = await badTools['code_rename_preview']!.call({
      'path': 'example.fake',
      'line': 1,
      'column': 7,
      'new_name': 'RenamedThing',
    });
    expect(badPreview.isError, isTrue);
    expect(
      badPreview.text,
      contains('create resource operation is missing uri'),
    );
    expect(source.readAsStringSync(), original);

    final actionTools = toolsWith({'code_action_resource_ops': true});
    final actions = await actionTools['code_actions']!.call({
      'path': 'example.fake',
      'line': 2,
      'column': 7,
    });
    expect(actions.isError, isFalse, reason: actions.text);
    expect(actions.text, contains('- [refactor] Create docs resource_ops=2'));
    expect(
      actions.text,
      contains(
        'resource: create uri=file:///outside/action-created.txt '
        'options=overwrite',
      ),
    );
    expect(
      actions.text,
      contains(
        'resource: rename old=file:///outside/action-old.txt '
        'new=file:///outside/action-new.txt',
      ),
    );
    expect(actions.text, contains('Preview only; nothing was applied.'));
    expect(source.readAsStringSync(), original);
  }, timeout: const Timeout(Duration(seconds: 120)));

  test(
    'SLH_LSP_SERVERS manifest_files enables auto language selection',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-lsp-manifest-');
      final serverDir = Directory.systemTemp.createTempSync(
        'slh-lsp-manifest-server-',
      );
      addTearDown(() async {
        await _deleteTempTree(root);
        await _deleteTempTree(serverDir);
      });
      File(p.join(root.path, 'Gemfile')).writeAsStringSync('source "x"\n');
      Directory(p.join(root.path, 'lib')).createSync();
      final source = File(p.join(root.path, 'lib', 'example.fake'));
      source.writeAsStringSync('''
class FakeThing {
  int value = 1;
}
''');
      final original = source.readAsStringSync();
      final script = File(p.join(serverDir.path, 'fake_lsp.dart'));
      script.writeAsStringSync(_fakeServerSource);
      final log = File(p.join(serverDir.path, 'wire.log'));
      final tools = _tools(
        root.path,
        environment: {
          ...Platform.environment,
          'SLH_LSP_SERVERS': jsonEncode({
            'servers': [
              {
                'id': 'fake',
                'display_name': 'FakeLang',
                'command': Platform.resolvedExecutable,
                'args': [script.path, log.path],
                'extensions': ['.fake'],
                'language_id': 'fake-lang',
                'manifest_files': ['Gemfile'],
              },
            ],
          }),
        },
      );

      final symbols = await tools['code_workspace_symbols']!.call({
        'query': 'Fake',
      });
      expect(symbols.isError, isFalse, reason: symbols.text);
      expect(symbols.text, contains('FakeLang workspace symbol search'));
      expect(symbols.text, contains('selection: auto: Gemfile'));
      expect(symbols.text, contains('seed: lib/example.fake'));
      expect(symbols.text, contains('FakeThing'));

      final diagnostics = await tools['code_diagnostics']!.call({});
      expect(diagnostics.isError, isFalse, reason: diagnostics.text);
      expect(
        diagnostics.text,
        contains('FakeLang language server diagnostics'),
      );
      expect(diagnostics.text, contains('FAKE_WARN'));
      expect(diagnostics.text, contains('FAKE_ERROR'));
      expect(diagnostics.text, contains('lib/example.fake'));
      expect(diagnostics.text, contains('paths: lib/example.fake'));
      expect(diagnostics.text, contains('server: FakeLang'));
      expect(Directory(p.join(root.path, '.dart_tool')).existsSync(), isFalse);
      expect(source.readAsStringSync(), original);
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'code_actions resolves unresolved actions read-only and fails closed',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-action-resolve-');
      final serverDir = Directory.systemTemp.createTempSync(
        'slh-action-resolve-server-',
      );
      addTearDown(() async {
        await _deleteTempTree(root);
        await _deleteTempTree(serverDir);
      });
      final source = File(p.join(root.path, 'example.fake'));
      source.writeAsStringSync('''
class FakeThing {
  int value = 1;
}
''');
      final original = source.readAsStringSync();
      final script = File(p.join(serverDir.path, 'fake_lsp.dart'));
      script.writeAsStringSync(_fakeServerSource);
      final log = File(p.join(serverDir.path, 'wire.log'));
      Map<String, SlhAgentTool> toolsWith(Map<String, Object?> options) =>
          _tools(
            root.path,
            environment: {
              ...Platform.environment,
              'SLH_LSP_SERVERS': jsonEncode({
                'servers': [
                  {
                    'id': 'fake',
                    'display_name': 'FakeLang',
                    'command': Platform.resolvedExecutable,
                    'args': [script.path, log.path],
                    'extensions': ['.fake'],
                    'language_id': 'fake-lang',
                    'initialization_options': options,
                  },
                ],
              }),
            },
          );

      final resolvedTools = toolsWith({'resolve_code_actions': true});
      final actions = await resolvedTools['code_actions']!.call({
        'path': 'example.fake',
        'line': 2,
        'column': 7,
      });
      expect(actions.isError, isFalse, reason: actions.text);
      expect(
        actions.text,
        contains(
          '- [quickfix] Resolved fix preferred=true edits=1 '
          'files=example.fake command=fake.resolved.apply',
        ),
      );
      expect(actions.text, contains('Preview only; nothing was applied.'));
      expect(actions.text, isNot(contains('CODE_ACTION_DATA_SECRET')));
      expect(actions.text, isNot(contains('CODE_ACTION_RESOLVE_SECRET')));
      expect(
        log
            .readAsLinesSync()
            .where((line) => line == 'codeActionResolve')
            .length,
        1,
      );
      expect(source.readAsStringSync(), original);

      final noResolveTools = toolsWith({'resolve_code_actions': false});
      final noResolve = await noResolveTools['code_actions']!.call({
        'path': 'example.fake',
        'line': 2,
        'column': 7,
      });
      expect(noResolve.isError, isFalse, reason: noResolve.text);
      expect(
        log
            .readAsLinesSync()
            .where((line) => line == 'codeActionResolve')
            .length,
        1,
      );
      expect(source.readAsStringSync(), original);

      final badTools = toolsWith({'malformed_code_action_resolve': true});
      final bad = await badTools['code_actions']!.call({
        'path': 'example.fake',
        'line': 2,
        'column': 7,
      });
      expect(bad.isError, isTrue);
      expect(
        bad.text,
        contains('Unexpected codeAction/resolve result (not an object)'),
      );
      expect(source.readAsStringSync(), original);
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'code_document_links resolves missing targets read-only and fails closed',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-link-resolve-');
      final serverDir = Directory.systemTemp.createTempSync(
        'slh-link-resolve-server-',
      );
      addTearDown(() async {
        await _deleteTempTree(root);
        await _deleteTempTree(serverDir);
      });
      final source = File(p.join(root.path, 'example.fake'));
      source.writeAsStringSync('''fake document link source
second line
third line
''');
      final original = source.readAsStringSync();
      final script = File(p.join(serverDir.path, 'fake_lsp.dart'));
      script.writeAsStringSync(_fakeServerSource);
      final log = File(p.join(serverDir.path, 'wire.log'));
      Map<String, SlhAgentTool> toolsWith(Map<String, Object?> options) =>
          _tools(
            root.path,
            environment: {
              ...Platform.environment,
              'SLH_LSP_SERVERS': jsonEncode({
                'servers': [
                  {
                    'id': 'fake',
                    'display_name': 'FakeLang',
                    'command': Platform.resolvedExecutable,
                    'args': [script.path, log.path],
                    'extensions': ['.fake'],
                    'language_id': 'fake-lang',
                    'initialization_options': options,
                  },
                ],
              }),
            },
          );

      final resolvedTools = toolsWith({'resolve_document_links': true});
      final links = await resolvedTools['code_document_links']!.call({
        'path': 'example.fake',
      });
      expect(links.isError, isFalse, reason: links.text);
      expect(links.text, contains('document links: 3 shown of 3'));
      expect(
        links.text,
        contains(
          'range=3:1-3:4 target=https://example.invalid/resolved-link '
          'tooltip=Resolved fake link',
        ),
      );
      expect(links.text, isNot(contains('DOC_LINK_RESOLVE_SECRET')));
      expect(links.text, contains('they are never opened or fetched'));
      expect(
        log
            .readAsLinesSync()
            .where((line) => line == 'documentLinkResolve')
            .length,
        1,
      );
      expect(source.readAsStringSync(), original);

      final noResolveTools = toolsWith({'resolve_document_links': false});
      final noResolve = await noResolveTools['code_document_links']!.call({
        'path': 'example.fake',
      });
      expect(noResolve.isError, isFalse, reason: noResolve.text);
      expect(noResolve.text, contains('range=3:1-3:4 target=(none)'));
      expect(
        log
            .readAsLinesSync()
            .where((line) => line == 'documentLinkResolve')
            .length,
        1,
      );
      expect(source.readAsStringSync(), original);

      final badTools = toolsWith({'malformed_document_link_resolve': true});
      final bad = await badTools['code_document_links']!.call({
        'path': 'example.fake',
      });
      expect(bad.isError, isTrue);
      expect(
        bad.text,
        contains('Unexpected documentLink/resolve result (not an object)'),
      );
      expect(source.readAsStringSync(), original);
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'code_completion resolves documentation read-only and fails closed',
    () async {
      final root = Directory.systemTemp.createTempSync(
        'slh-completion-resolve-',
      );
      final serverDir = Directory.systemTemp.createTempSync(
        'slh-completion-resolve-server-',
      );
      addTearDown(() async {
        await _deleteTempTree(root);
        await _deleteTempTree(serverDir);
      });
      final source = File(p.join(root.path, 'example.fake'));
      source.writeAsStringSync('class FakeThing {}\n');
      final original = source.readAsStringSync();
      final script = File(p.join(serverDir.path, 'fake_lsp.dart'));
      script.writeAsStringSync(_fakeServerSource);
      final log = File(p.join(serverDir.path, 'wire.log'));
      Map<String, SlhAgentTool> toolsWith(Map<String, Object?> options) =>
          _tools(
            root.path,
            environment: {
              ...Platform.environment,
              'SLH_LSP_SERVERS': jsonEncode({
                'servers': [
                  {
                    'id': 'fake',
                    'display_name': 'FakeLang',
                    'command': Platform.resolvedExecutable,
                    'args': [script.path, log.path],
                    'extensions': ['.fake'],
                    'language_id': 'fake-lang',
                    'initialization_options': options,
                  },
                ],
              }),
            },
          );

      final resolvedTools = toolsWith({'resolve_completions': true});
      final completion = await resolvedTools['code_completion']!.call({
        'path': 'example.fake',
        'line': 1,
        'column': 7,
      });
      expect(completion.isError, isFalse, reason: completion.text);
      expect(completion.text, contains('FakeSuggestion'));
      expect(completion.text, contains('detail=resolved fake detail'));
      expect(
        completion.text,
        contains('documentation=**Resolved docs** More details'),
      );
      expect(completion.text, contains('additional_edits=1'));
      expect(completion.text, isNot(contains('COMPLETION_DATA_SECRET')));
      expect(completion.text, isNot(contains('auto import')));
      expect(
        log
            .readAsLinesSync()
            .where((line) => line == 'completionItemResolve')
            .length,
        1,
      );
      expect(source.readAsStringSync(), original);

      final noResolveTools = toolsWith({'resolve_completions': false});
      final noResolve = await noResolveTools['code_completion']!.call({
        'path': 'example.fake',
        'line': 1,
        'column': 7,
      });
      expect(noResolve.isError, isFalse, reason: noResolve.text);
      expect(noResolve.text, contains('detail=fake completion detail'));
      expect(noResolve.text, isNot(contains('documentation=')));
      expect(
        log
            .readAsLinesSync()
            .where((line) => line == 'completionItemResolve')
            .length,
        1,
      );
      expect(source.readAsStringSync(), original);

      final badTools = toolsWith({'malformed_completion_resolve': true});
      final bad = await badTools['code_completion']!.call({
        'path': 'example.fake',
        'line': 1,
        'column': 7,
      });
      expect(bad.isError, isTrue);
      expect(
        bad.text,
        contains('Unexpected completionItem/resolve result (not an object)'),
      );
      expect(source.readAsStringSync(), original);
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test('code_workspace_symbols all_languages groups trusted servers with shared budgets', () async {
    final root = Directory.systemTemp.createTempSync('slh-all-symbols-');
    final serverDir = Directory.systemTemp.createTempSync(
      'slh-all-symbols-server-',
    );
    addTearDown(() async {
      await _deleteTempTree(root);
      await _deleteTempTree(serverDir);
    });
    File(p.join(root.path, 'a.fake')).writeAsStringSync('class FakeA {}\n');
    File(p.join(root.path, 'b.other')).writeAsStringSync('class FakeB {}\n');
    final script = File(p.join(serverDir.path, 'fake_lsp.dart'));
    script.writeAsStringSync(_fakeServerSource);
    final log = File(p.join(serverDir.path, 'wire.log'));
    final tools = _tools(
      root.path,
      environment: {
        ...Platform.environment,
        'SLH_LSP_SERVERS': jsonEncode({
          'servers': [
            {
              'id': 'fakea',
              'display_name': 'FakeA',
              'command': Platform.resolvedExecutable,
              'args': [script.path, log.path],
              'extensions': ['.fake'],
              'language_id': 'fake-a',
            },
            {
              'id': 'fakeb',
              'display_name': 'FakeB',
              'command': Platform.resolvedExecutable,
              'args': [script.path, log.path],
              'extensions': ['.other'],
              'language_id': 'fake-b',
            },
          ],
        }),
      },
    );

    final all = await tools['code_workspace_symbols']!.call({
      'query': 'Fake',
      'all_languages': true,
    });
    expect(all.isError, isFalse, reason: all.text);
    expect(
      all.text,
      contains(
        'Multi-language workspace symbol search (LSP workspace/symbol, '
        'read-only):',
      ),
    );
    expect(
      all.text,
      contains('all_languages: 2 server group(s), one session per group'),
    );
    expect(all.text, contains('groups: FakeA (a.fake), FakeB (b.other)'));
    expect(all.text, contains('--- FakeA (seed a.fake) ---'));
    expect(all.text, contains('--- FakeB (seed b.other) ---'));
    expect(all.text, contains('FakeA workspace symbol search'));
    expect(all.text, contains('FakeB workspace symbol search'));
    expect(all.text, contains('path=a.fake'));
    expect(all.text, contains('path=b.other'));
    expect(
      all.text,
      contains(
        'Summary: 2 shown across 2 of 2 server group(s) (max_items 20).',
      ),
    );
    expect(all.text.length, lessThanOrEqualTo(12000));

    final limited = await tools['code_workspace_symbols']!.call({
      'query': 'Fake',
      'all_languages': true,
      'max_items': 1,
    });
    expect(limited.isError, isFalse, reason: limited.text);
    expect(limited.text, contains('--- FakeA (seed a.fake) ---'));
    expect(limited.text, isNot(contains('--- FakeB (seed b.other) ---')));
    expect(
      limited.text,
      contains('Truncated: item budget 1 reached; remaining results/groups'),
    );
    expect(
      limited.text,
      contains('Summary: 1 shown across 1 of 2 server group(s) (max_items 1).'),
    );

    final withPath = await tools['code_workspace_symbols']!.call({
      'query': 'Fake',
      'all_languages': true,
      'path': 'a.fake',
    });
    expect(withPath.isError, isTrue);
    expect(
      withPath.text,
      contains('all_languages cannot be combined with path'),
    );
    final badFlag = await tools['code_workspace_symbols']!.call({
      'query': 'Fake',
      'all_languages': 'yes',
    });
    expect(badFlag.isError, isTrue);
    expect(badFlag.text, contains('all_languages must be a boolean'));
  }, timeout: const Timeout(Duration(seconds: 120)));

  test(
    'code_workspace_symbols all_languages uses real Dart and Go servers',
    () async {
      if (!_commandAvailable('gopls') || !_commandAvailable('dart')) return;
      final root = Directory.systemTemp.createTempSync('slh-all-real-');
      addTearDown(() => _deleteTempTree(root));
      File(p.join(root.path, 'go.mod')).writeAsStringSync('''
module example.com/slhrealall

go 1.23
''');
      File(p.join(root.path, 'main.go')).writeAsStringSync('''
package main

type Widget struct{}

func (w Widget) Greet() string { return "hi" }

func main() { _ = Widget{}.Greet() }
''');
      Directory(p.join(root.path, 'lib')).createSync();
      File(p.join(root.path, 'lib', 'app.dart'))
          .writeAsStringSync('class WidgetDart {}\n');
      final tools = _tools(root.path);

      final result = await tools['code_workspace_symbols']!.call({
        'query': 'Widget',
        'all_languages': true,
      });
      expect(result.isError, isFalse, reason: result.text);
      expect(
        result.text,
        contains('all_languages: 2 server group(s), one session per group'),
      );
      expect(
        result.text,
        contains('groups: Dart (lib/app.dart), Go (main.go)'),
      );
      expect(result.text, contains('--- Dart (seed lib/app.dart) ---'));
      expect(result.text, contains('--- Go (seed main.go) ---'));
      expect(result.text, contains('Dart workspace symbol search'));
      expect(result.text, contains('Go workspace symbol search'));
      expect(result.text, contains('WidgetDart'));
      expect(result.text, contains('Widget'));
      expect(result.text, contains('Summary: '));
      expect(result.text.length, lessThanOrEqualTo(12000));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );
}

/// Retries cleanup briefly when a failed real LSP test left a child holding a
/// directory open; successful tests still remove the tree on the first attempt.
Future<void> _deleteTempTree(Directory root) async {
  for (var attempt = 0; attempt < 60; attempt++) {
    if (!root.existsSync()) return;
    try {
      root.deleteSync(recursive: true);
      return;
    } on FileSystemException {
      if (attempt == 59) rethrow;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }
}
