import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:path/path.dart' as p;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:test/test.dart';

Map<String, SlhAgentTool> _tools(String root) => {
  for (final tool in createCodingWorkspaceTools(root)) tool.spec.name: tool,
};

bool _presetAvailable(String command, String environmentKey) {
  final explicit = Platform.environment[environmentKey]?.trim();
  if (explicit != null && explicit.isNotEmpty) {
    return File(explicit).existsSync();
  }
  try {
    final result = Platform.isWindows
        ? Process.runSync('where', [command])
        : Process.runSync('which', [command]);
    return result.exitCode == 0;
  } on Object {
    return false;
  }
}

Directory _fixture(Map<String, String> files) {
  final root = Directory.systemTemp.createTempSync('slh-preset-server-');
  for (final entry in files.entries) {
    final file = File(p.join(root.path, entry.key));
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(entry.value);
  }
  return root;
}

String _hash(File file) => sha256.convert(file.readAsBytesSync()).toString();

Future<void> _deleteWithRetry(Directory root) async {
  FileSystemException? lastError;
  for (var attempt = 0; attempt < 30; attempt++) {
    try {
      if (root.existsSync()) root.deleteSync(recursive: true);
      return;
    } on FileSystemException catch (error) {
      lastError = error;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }
  if (root.existsSync() && lastError != null) throw lastError;
}

void main() {
  test(
    'pyright preset returns real Python symbols, navigation and diagnostics',
    () async {
      if (!_presetAvailable('pyright-langserver', 'SLH_PYRIGHT_PATH')) return;
      final root = _fixture({
        'pyproject.toml': '''
[project]
name = "slh-preset-probe"
version = "0.1.0"
''',
        'main.py': '''
def add(a: int, b: int) -> int:
    return a + b


def use():
    return add(1, "x")
''',
      });
      addTearDown(() => _deleteWithRetry(root));
      final tools = _tools(root.path);
      final source = File(p.join(root.path, 'main.py'));
      final hash = _hash(source);

      final symbols = await tools['code_symbols']!.call({
        'path': 'main.py',
        'timeout_ms': 30000,
      });
      expect(symbols.isError, isFalse, reason: symbols.text);
      expect(symbols.text, contains('Python symbol outline'));
      expect(symbols.text, contains('Function add'));
      expect(symbols.text, contains('Variable a'));
      expect(symbols.text, contains('Function use'));
      expect(symbols.text, contains('file sha256: $hash'));

      final definition = await tools['code_definition']!.call({
        'path': 'main.py',
        'line': 6,
        'column': 12,
        'timeout_ms': 30000,
      });
      expect(definition.isError, isFalse, reason: definition.text);
      expect(definition.text, contains('Python definition'));
      expect(
        definition.text,
        contains('- main.py range=1:5-1:8 selection=1:5-1:8'),
      );
      expect(definition.text, contains('sha256:$hash'));

      final hover = await tools['code_hover']!.call({
        'path': 'main.py',
        'line': 6,
        'column': 12,
        'timeout_ms': 30000,
      });
      expect(hover.isError, isFalse, reason: hover.text);
      expect(hover.text, contains('Python hover'));
      expect(hover.text, contains('def add('));
      expect(hover.text, contains('-> int'));

      final diagnostics = await tools['code_diagnostics']!.call({
        'paths': ['main.py'],
        'timeout_ms': 30000,
      });
      expect(diagnostics.isError, isFalse, reason: diagnostics.text);
      expect(
        diagnostics.text,
        contains('Python language server diagnostics (read-only; LSP'),
      );
      expect(
        diagnostics.text,
        contains('ERROR main.py:6:19 [reportArgumentType]'),
      );
      expect(diagnostics.text, contains('cannot be assigned to parameter "b"'));
      expect(diagnostics.text, contains('- main.py sha256:$hash'));
      expect(source.readAsStringSync(), contains('add(1, "x")'));

      final directoryDiagnostics = await tools['code_diagnostics']!.call({
        'paths': ['.'],
        'timeout_ms': 30000,
      });
      expect(
        directoryDiagnostics.isError,
        isFalse,
        reason: directoryDiagnostics.text,
      );
      expect(
        directoryDiagnostics.text,
        contains('ERROR main.py:6:19 [reportArgumentType]'),
      );

      final workspaceSymbols = await tools['code_workspace_symbols']!.call({
        'query': 'add',
        'timeout_ms': 30000,
      });
      expect(workspaceSymbols.isError, isFalse, reason: workspaceSymbols.text);
      expect(
        workspaceSymbols.text,
        contains('Python workspace symbol search (LSP workspace/symbol'),
      );
      expect(
        workspaceSymbols.text,
        contains('selection: auto: pyproject.toml'),
      );
      expect(workspaceSymbols.text, contains('seed: main.py sha256: $hash'));
      expect(workspaceSymbols.text, contains('Function add'));
      expect(workspaceSymbols.text, contains('path=main.py'));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test('typescript-language-server preset returns real TS symbols, navigation and diagnostics', () async {
    if (!_presetAvailable(
      'typescript-language-server',
      'SLH_TYPESCRIPT_LANGUAGE_SERVER_PATH',
    )) {
      return;
    }
    final root = _fixture({
      'tsconfig.json': '''
{
  "compilerOptions": {
    "strict": true,
    "target": "ES2020",
    "module": "CommonJS",
    "outDir": "dist"
  },
  "include": ["src"]
}
''',
      'src/main.ts': '''
export function add(a: number, b: number): number {
  return a + b;
}

export function use(): number {
  return add(1, "two");
}
''',
    });
    addTearDown(() => _deleteWithRetry(root));
    final tools = _tools(root.path);
    final source = File(p.join(root.path, 'src', 'main.ts'));
    final hash = _hash(source);

    final symbols = await tools['code_symbols']!.call({
      'path': 'src/main.ts',
      'timeout_ms': 30000,
    });
    expect(symbols.isError, isFalse, reason: symbols.text);
    expect(symbols.text, contains('TypeScript/JavaScript symbol outline'));
    expect(symbols.text, contains('Function add'));
    expect(symbols.text, contains('Function use'));
    expect(symbols.text, contains('file sha256: $hash'));

    final definition = await tools['code_definition']!.call({
      'path': 'src/main.ts',
      'line': 6,
      'column': 10,
      'timeout_ms': 30000,
    });
    expect(definition.isError, isFalse, reason: definition.text);
    expect(definition.text, contains('TypeScript/JavaScript definition'));
    expect(
      definition.text,
      contains('- src/main.ts range=1:1-3:2 selection=1:17-1:20'),
    );
    expect(definition.text, contains('sha256:$hash'));

    final hover = await tools['code_hover']!.call({
      'path': 'src/main.ts',
      'line': 6,
      'column': 10,
      'timeout_ms': 30000,
    });
    expect(hover.isError, isFalse, reason: hover.text);
    expect(hover.text, contains('TypeScript/JavaScript hover'));
    expect(hover.text, contains('function add(a: number, b: number): number'));

    final diagnostics = await tools['code_diagnostics']!.call({
      'paths': ['src/main.ts'],
      'timeout_ms': 30000,
    });
    expect(diagnostics.isError, isFalse, reason: diagnostics.text);
    expect(
      diagnostics.text,
      contains(
        'TypeScript/JavaScript language server diagnostics (read-only; LSP',
      ),
    );
    expect(
      diagnostics.text,
      contains('ERROR src/main.ts:6:17 [2345] Argument of type'),
    );
    expect(
      diagnostics.text,
      contains("Argument of type 'string' is not assignable"),
    );
    expect(diagnostics.text, contains('- src/main.ts sha256:$hash'));
    expect(source.readAsStringSync(), contains('add(1, "two")'));

    final autoDiagnostics = await tools['code_diagnostics']!.call({
      'timeout_ms': 30000,
    });
    expect(autoDiagnostics.isError, isFalse, reason: autoDiagnostics.text);
    expect(
      autoDiagnostics.text,
      contains('ERROR src/main.ts:6:17 [2345] Argument of type'),
    );

    final workspaceSymbols = await tools['code_workspace_symbols']!.call({
      'query': 'add',
      'timeout_ms': 30000,
    });
    expect(workspaceSymbols.isError, isFalse, reason: workspaceSymbols.text);
    expect(
      workspaceSymbols.text,
      contains(
        'TypeScript/JavaScript workspace symbol search '
        '(LSP workspace/symbol',
      ),
    );
    expect(workspaceSymbols.text, contains('selection: auto: tsconfig.json'));
    expect(workspaceSymbols.text, contains('seed: src/main.ts sha256: $hash'));
    expect(workspaceSymbols.text, contains('Function add'));
    expect(workspaceSymbols.text, contains('path=src/main.ts'));
  }, timeout: const Timeout(Duration(seconds: 120)));

  test('rust-analyzer preset waits for quiescence and returns symbols, navigation and diagnostics', () async {
    if (!_presetAvailable('rust-analyzer', 'SLH_RUST_ANALYZER_PATH')) return;
    final root = _fixture({
      'Cargo.toml': '''
[package]
name = "slhpresetprobe"
version = "0.1.0"
edition = "2021"

[dependencies]
''',
      'src/main.rs': '''
struct Widget {
    name: String,
}

impl Widget {
    fn greet(&self, prefix: &str) -> String {
        format!("{}{}", prefix, self.name)
    }
}

fn main() {
    let w = Widget { name: "SLH".to_string() };
    println!("{}", w.greet("hi "));
}
''',
      'src/util.rs': '''
pub fn helper(value: i32) -> i32 {
    value + 1
}
''',
    });
    addTearDown(() => _deleteWithRetry(root));
    final tools = _tools(root.path);
    final source = File(p.join(root.path, 'src', 'main.rs'));
    final hash = _hash(source);

    final symbols = await tools['code_symbols']!.call({
      'path': 'src/main.rs',
      'timeout_ms': 60000,
    });
    expect(symbols.isError, isFalse, reason: symbols.text);
    expect(symbols.text, contains('Rust symbol outline'));
    expect(symbols.text, contains('Struct Widget'));
    expect(symbols.text, contains('Field name'));
    expect(symbols.text, contains('Method greet'));
    expect(symbols.text, contains('Function main'));
    expect(symbols.text, contains('file sha256: $hash'));

    final hover = await tools['code_hover']!.call({
      'path': 'src/main.rs',
      'line': 13,
      'column': 22,
      'timeout_ms': 30000,
    });
    expect(hover.isError, isFalse, reason: hover.text);
    expect(hover.text, contains('Rust hover'));
    expect(hover.text, contains('fn greet(&self, prefix: &str) -> String'));
    expect(hover.text, contains('range: 13:22-13:27'));

    final definition = await tools['code_definition']!.call({
      'path': 'src/main.rs',
      'line': 13,
      'column': 22,
      'timeout_ms': 30000,
    });
    expect(definition.isError, isFalse, reason: definition.text);
    expect(definition.text, contains('Rust definition'));
    expect(
      definition.text,
      contains('- src/main.rs range=6:5-8:6 selection=6:8-6:13'),
    );
    expect(definition.text, contains('sha256:$hash'));

    final diagnostics = await tools['code_diagnostics']!.call({
      'paths': ['src/main.rs'],
      'timeout_ms': 30000,
    });
    expect(diagnostics.isError, isFalse, reason: diagnostics.text);
    expect(
      diagnostics.text,
      contains('Rust language server diagnostics (read-only; LSP'),
    );
    expect(diagnostics.text, contains('No diagnostics matched.'));
    expect(diagnostics.text, contains('Summary: 0 shown of 0 matched'));
    expect(source.readAsStringSync(), contains('w.greet("hi ")'));

    final directoryDiagnostics = await tools['code_diagnostics']!.call({
      'paths': ['src'],
      'timeout_ms': 30000,
    });
    expect(
      directoryDiagnostics.isError,
      isFalse,
      reason: directoryDiagnostics.text,
    );
    expect(
      directoryDiagnostics.text,
      contains('Rust language server diagnostics (read-only; LSP'),
    );
    expect(directoryDiagnostics.text, contains('No diagnostics matched.'));

    final workspaceSymbols = await tools['code_workspace_symbols']!.call({
      'query': 'Widget',
      'timeout_ms': 60000,
    });
    expect(workspaceSymbols.isError, isFalse, reason: workspaceSymbols.text);
    expect(
      workspaceSymbols.text,
      contains('Rust workspace symbol search (LSP workspace/symbol'),
    );
    expect(workspaceSymbols.text, contains('selection: auto: Cargo.toml'));
    expect(workspaceSymbols.text, contains('seed: src/main.rs sha256: $hash'));
    expect(workspaceSymbols.text, contains('Struct Widget'));
    expect(workspaceSymbols.text, contains('path=src/main.rs'));
  }, timeout: const Timeout(Duration(seconds: 180)));

  test('all_languages diagnostics groups Go and Python in one call', () async {
    if (!_presetAvailable('gopls', 'SLH_GOPLS_PATH') ||
        !_presetAvailable('pyright-langserver', 'SLH_PYRIGHT_PATH')) {
      return;
    }
    final root = _fixture({
      'go.mod': 'module slhgrouped\n\ngo 1.20\n',
      'broken/bad.go': '''
package broken

func bad() {
	misnamedCall()
}
''',
      'main.py': '''
def add(a: int, b: int) -> int:
    return a + b


def use():
    return add(1, "x")
''',
    });
    addTearDown(() => _deleteWithRetry(root));
    final tools = _tools(root.path);
    final mixed = await tools['code_diagnostics']!.call({
      'paths': ['broken/bad.go', 'main.py'],
    });
    expect(mixed.isError, isTrue);
    expect(mixed.text, contains('must select one language server per call'));

    final grouped = await tools['code_diagnostics']!.call({
      'all_languages': true,
      'timeout_ms': 60000,
    });
    expect(grouped.isError, isFalse, reason: grouped.text);
    expect(grouped.text, contains('Multi-language LSP diagnostics'));
    expect(
      grouped.text,
      contains('all_languages: 2 server group(s), 2 file(s)'),
    );
    expect(grouped.text, contains('--- Go (1 file(s)) ---'));
    expect(grouped.text, contains('--- Python (1 file(s)) ---'));
    expect(
      grouped.text,
      contains(
        'ERROR broken/bad.go:4:2 [UndeclaredName] undefined: misnamedCall',
      ),
    );
    expect(grouped.text, contains('ERROR main.py:6:19 [reportArgumentType]'));
    expect(
      grouped.text,
      contains(
        'Summary: 2 shown across 2 of 2 server group(s) (max_items 50).',
      ),
    );
  }, timeout: const Timeout(Duration(seconds: 180)));
}
