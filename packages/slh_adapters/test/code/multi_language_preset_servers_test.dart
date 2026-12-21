import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:path/path.dart' as p;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_adapters/src/code/language_server_registry.dart';
import 'package:test/test.dart';

Map<String, SlhAgentTool> _tools(
  String root, {
  Map<String, String>? environment,
}) => {
  for (final tool in createCodingWorkspaceTools(root, environment: environment))
    tool.spec.name: tool,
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
  for (var attempt = 0; attempt < 60; attempt++) {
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

  test('JSON, CSS, HTML and YAML built-ins use real language servers for symbols and diagnostics', () async {
    if (!_presetAvailable(
          'vscode-json-language-server',
          'SLH_JSON_LANGUAGE_SERVER_PATH',
        ) ||
        !_presetAvailable(
          'vscode-css-language-server',
          'SLH_CSS_LANGUAGE_SERVER_PATH',
        ) ||
        !_presetAvailable(
          'vscode-html-language-server',
          'SLH_HTML_LANGUAGE_SERVER_PATH',
        ) ||
        !_presetAvailable(
          'yaml-language-server',
          'SLH_YAML_LANGUAGE_SERVER_PATH',
        )) {
      return;
    }
    final root = _fixture({
      'data.json': '{\n  "name": "probe",\n  "count": 2\n}\n',
      'style.css': '.button {\n  color: red;\n  font-weight: bold;\n}\n',
      'index.html': '<!doctype html><html><body><button id="go">Go</button></body></html>\n',
      'config.yaml': 'name: probe\ncount: 2\nitems:\n  - alpha\n  - beta\n',
    });
    addTearDown(() => _deleteWithRetry(root));
    final tools = _tools(root.path);
    final fixtures = [
      (
        path: 'data.json',
        outline: 'JSON symbol outline',
        declaration: 'String name detail=probe',
        diagnostics: 'JSON language server diagnostics',
      ),
      (
        path: 'style.css',
        outline: 'CSS/SCSS/LESS symbol outline',
        declaration: 'Class .button',
        diagnostics: 'CSS/SCSS/LESS language server diagnostics',
      ),
      (
        path: 'index.html',
        outline: 'HTML symbol outline',
        declaration: 'Field button#go',
        diagnostics: 'HTML language server diagnostics',
      ),
      (
        path: 'config.yaml',
        outline: 'YAML symbol outline',
        declaration: 'Array items',
        diagnostics: 'YAML language server diagnostics',
      ),
    ];
    for (final fixture in fixtures) {
      final source = File(p.join(root.path, fixture.path));
      final hash = _hash(source);
      final symbols = await tools['code_symbols']!.call({
        'path': fixture.path,
        'timeout_ms': 30000,
      });
      expect(symbols.isError, isFalse, reason: symbols.text);
      expect(symbols.text, contains(fixture.outline));
      expect(symbols.text, contains(fixture.declaration));
      expect(symbols.text, contains('file sha256: $hash'));
      final diagnostics = await tools['code_diagnostics']!.call({
        'paths': [fixture.path],
        'timeout_ms': 30000,
      });
      expect(diagnostics.isError, isFalse, reason: diagnostics.text);
      expect(diagnostics.text, contains(fixture.diagnostics));
      expect(diagnostics.text, contains('No diagnostics matched.'));
      expect(diagnostics.text, contains('paths: ${fixture.path}'));
      expect(diagnostics.text, contains('server:'));
      expect(source.readAsStringSync(), isNotEmpty);
    }
  }, timeout: const Timeout(Duration(seconds: 120)));

  test(
    'C# built-in uses real csharp-ls for symbols, diagnostics and hover',
    () async {
      if (!_presetAvailable('csharp-ls', 'SLH_CSHARP_LS_PATH')) return;
      final root = _fixture({
        'probe.csproj':
            '<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup>'
            '<OutputType>Library</OutputType>'
            '<TargetFramework>net11.0</TargetFramework>'
            '<Nullable>enable</Nullable>'
            '</PropertyGroup></Project>\n',
        'Counter.cs':
            'namespace Probe;\n\npublic class Counter\n{\n'
            '    public int Add(int a, int b) => a + b;\n'
            '}\n',
      });
      addTearDown(() => _deleteWithRetry(root));
      final tools = _tools(root.path);
      final source = File(p.join(root.path, 'Counter.cs'));
      final hash = _hash(source);
      final symbols = await tools['code_symbols']!.call({
        'path': 'Counter.cs',
        'timeout_ms': 30000,
      });
      expect(symbols.isError, isFalse, reason: symbols.text);
      expect(symbols.text, contains('C# symbol outline'));
      expect(symbols.text, contains('Class Counter container=Probe'));
      expect(
        symbols.text,
        contains(
          'Method Add(int a, int b) detail=int Counter.Add(int a, int b)',
        ),
      );
      expect(symbols.text, contains('file sha256: $hash'));
      final hover = await tools['code_hover']!.call({
        'path': 'Counter.cs',
        'line': 5,
        'column': 30,
        'timeout_ms': 30000,
      });
      expect(hover.isError, isFalse, reason: hover.text);
      expect(hover.text, contains('C# hover'));
      expect(hover.text, contains('Represents a 32-bit signed integer.'));
      final diagnostics = await tools['code_diagnostics']!.call({
        'paths': ['Counter.cs'],
        'timeout_ms': 30000,
      });
      expect(diagnostics.isError, isFalse, reason: diagnostics.text);
      expect(diagnostics.text, contains('C# language server diagnostics'));
      expect(diagnostics.text, contains('No diagnostics matched.'));
      expect(diagnostics.text, contains('server: C# (csharp-ls)'));
      expect(source.readAsStringSync(), contains('public class Counter'));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'Bash built-in uses real bash-language-server and shellcheck diagnostics',
    () async {
      if (!_presetAvailable(
            'bash-language-server',
            'SLH_BASH_LANGUAGE_SERVER_PATH',
          ) ||
          !_presetAvailable('shellcheck', 'SHELLCHECK_PATH')) {
        return;
      }
      final root = _fixture({
        'greet.sh':
            '#!/usr/bin/env bash\nset -eu\n\n'
            'greet() {\n  local name="\$1"\n'
            '  printf "hello %s\\\\n" "\$name"\n}\n\ngreet world\n',
      });
      addTearDown(() => _deleteWithRetry(root));
      final tools = _tools(root.path);
      final source = File(p.join(root.path, 'greet.sh'));
      final hash = _hash(source);
      final symbols = await tools['code_symbols']!.call({
        'path': 'greet.sh',
        'timeout_ms': 30000,
      });
      expect(symbols.isError, isFalse, reason: symbols.text);
      expect(symbols.text, contains('Bash/Shell symbol outline'));
      expect(symbols.text, contains('Function greet'));
      expect(symbols.text, contains('Variable name'));
      expect(symbols.text, contains('file sha256: $hash'));
      final diagnostics = await tools['code_diagnostics']!.call({
        'paths': ['greet.sh'],
        'timeout_ms': 30000,
      });
      expect(diagnostics.isError, isFalse, reason: diagnostics.text);
      expect(
        diagnostics.text,
        contains('Bash/Shell language server diagnostics'),
      );
      expect(diagnostics.text, contains('No diagnostics matched.'));
      expect(
        diagnostics.text,
        contains('server: Bash/Shell (bash-language-server)'),
      );
      expect(source.readAsStringSync(), contains('greet world'));

      source.writeAsStringSync('''
#!/usr/bin/env bash
if true then
  echo "missing fi"
''');
      final bad = await tools['code_diagnostics']!.call({
        'paths': ['greet.sh'],
        'timeout_ms': 30000,
      });
      expect(bad.isError, isFalse, reason: bad.text);
      expect(bad.text, contains('server: Bash/Shell (bash-language-server)'));
      expect(bad.text, contains('ERROR greet.sh:2:1 [SC1073]'));
      expect(bad.text, contains('WARNING greet.sh:2:9 [SC1010]'));
      expect(bad.text, contains('ERROR greet.sh:4:1 [SC1050]'));
      expect(bad.text, contains('ERROR greet.sh:4:1 [SC1072]'));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'PHP built-in uses real intelephense for symbols and diagnostics',
    () async {
      if (!_presetAvailable('intelephense', 'SLH_PHP_LANGUAGE_SERVER_PATH')) {
        return;
      }
      final root = _fixture({
        'Counter.php': r'''<?php
class Counter {
    public function add(int $a, int $b): int {
        return $a + $b;
    }
}
''',
        'Broken.php': r'''<?php
function broken( {
''',
      });
      addTearDown(() => _deleteWithRetry(root));
      final tools = _tools(root.path);
      final source = File(p.join(root.path, 'Counter.php'));
      final hash = _hash(source);
      final symbols = await tools['code_symbols']!.call({
        'path': 'Counter.php',
        'timeout_ms': 30000,
      });
      expect(symbols.isError, isFalse, reason: symbols.text);
      expect(symbols.text, contains('PHP symbol outline'));
      expect(symbols.text, contains('Class Counter'));
      expect(symbols.text, contains('Method add container=Counter'));
      expect(symbols.text, contains('Variable \$a container=add'));
      expect(symbols.text, contains('file sha256: $hash'));
      final diagnostics = await tools['code_diagnostics']!.call({
        'paths': ['Counter.php'],
        'timeout_ms': 30000,
      });
      expect(diagnostics.isError, isFalse, reason: diagnostics.text);
      expect(diagnostics.text, contains('PHP language server diagnostics'));
      expect(diagnostics.text, contains('No diagnostics matched.'));
      expect(diagnostics.text, contains('server: PHP (intelephense)'));
      expect(source.readAsStringSync(), contains('class Counter'));
      final broken = File(p.join(root.path, 'Broken.php'));
      final brokenHash = _hash(broken);
      final errors = await tools['code_diagnostics']!.call({
        'paths': ['Broken.php'],
        'timeout_ms': 30000,
      });
      expect(errors.isError, isFalse, reason: errors.text);
      expect(
        errors.text,
        contains("ERROR Broken.php:2:18 [P1001] Unexpected '{'. Expected ')'."),
      );
      expect(errors.text, contains('- Broken.php sha256:$brokenHash'));
      expect(broken.readAsStringSync(), contains('function broken( {'));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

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

  test('newer LSP navigation tools work and gate capabilities on TypeScript server', () async {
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
interface Shape {
  area(): number;
}

class Square implements Shape {
  area(): number {
    return 16;
  }
}

function add(a: number, b: number): number {
  return a + b;
}

function use(): number {
  return add(1, 2);
}

const shape: Shape = new Square();
console.log(shape.area(), use());
''',
    });
    addTearDown(() => _deleteWithRetry(root));
    final tools = _tools(root.path);
    final source = File(p.join(root.path, 'src', 'main.ts'));
    final hash = _hash(source);

    final implementation = await tools['code_implementation']!.call({
      'path': 'src/main.ts',
      'line': 1,
      'column': 11,
      'timeout_ms': 30000,
    });
    expect(implementation.isError, isFalse, reason: implementation.text);
    expect(
      implementation.text,
      contains(
        'TypeScript/JavaScript implementations (LSP '
        'textDocument/implementation',
      ),
    );
    expect(implementation.text, contains('range=5:7-5:13 selection=5:7-5:13'));
    expect(
      implementation.text,
      contains('Summary: 1 shown of 1 implementation locations'),
    );

    final typeDefinition = await tools['code_type_definition']!.call({
      'path': 'src/main.ts',
      'line': 19,
      'column': 7,
      'timeout_ms': 30000,
    });
    expect(typeDefinition.isError, isFalse, reason: typeDefinition.text);
    expect(
      typeDefinition.text,
      contains('TypeScript/JavaScript type definitions'),
    );
    expect(typeDefinition.text, contains('range=1:11-1:16'));
    expect(
      typeDefinition.text,
      contains('Summary: 1 shown of 1 type definition locations'),
    );
    expect(typeDefinition.text, contains('sha256:$hash'));

    final signature = await tools['code_signature_help']!.call({
      'path': 'src/main.ts',
      'line': 16,
      'column': 14,
      'timeout_ms': 30000,
    });
    expect(signature.isError, isFalse, reason: signature.text);
    expect(signature.text, contains('TypeScript/JavaScript signature help'));
    expect(signature.text, contains('active_signature: 0'));
    expect(signature.text, contains('active_parameter: 0'));
    expect(
      signature.text,
      contains('- signature[0] (active): add(a: number, b: number): number'),
    );
    expect(signature.text, contains('parameter[0] (active): a: number'));
    expect(signature.text, contains('parameter[1]: b: number'));

    final unsupported = await tools['code_call_hierarchy']!.call({
      'path': 'src/main.ts',
      'line': 11,
      'column': 10,
      'timeout_ms': 30000,
    });
    expect(unsupported.isError, isTrue);
    expect(
      unsupported.text,
      contains('does not advertise callHierarchyProvider'),
    );

    final highlights = await tools['code_document_highlights']!.call({
      'path': 'src/main.ts',
      'line': 2,
      'column': 4,
      'timeout_ms': 30000,
    });
    expect(highlights.isError, isFalse, reason: highlights.text);
    expect(
      highlights.text,
      contains('TypeScript/JavaScript document highlights'),
    );
    expect(highlights.text, contains('kind=read range=2:3-2:7'));
    expect(highlights.text, contains('kind=read range=6:3-6:7'));
    expect(highlights.text, contains('kind=read range=20:19-20:23'));
    expect(highlights.text, contains('Summary: 3 shown of 3 highlights'));
  }, timeout: const Timeout(Duration(seconds: 180)));

  test(
    'newer LSP navigation tools work and gate capabilities on pyright server',
    () async {
      if (!_presetAvailable('pyright-langserver', 'SLH_PYRIGHT_PATH')) return;
      final root = _fixture({
        'pyproject.toml': '''
[project]
name = "slh-lh50-probe"
version = "0.1.0"
''',
        'main.py': '''
from typing import Protocol


class Shape(Protocol):
    def area(self) -> float: ...


class Square:
    def area(self) -> float:
        return 16


def add(a: int, b: int) -> int:
    return a + b


def use() -> int:
    return add(1, 2)


shape: Shape = Square()
''',
      });
      addTearDown(() => _deleteWithRetry(root));
      final tools = _tools(root.path);
      final source = File(p.join(root.path, 'main.py'));
      final hash = _hash(source);

      final implementation = await tools['code_implementation']!.call({
        'path': 'main.py',
        'line': 4,
        'column': 7,
        'timeout_ms': 30000,
      });
      expect(implementation.isError, isTrue);
      expect(
        implementation.text,
        contains('does not advertise implementationProvider'),
      );

      final typeDefinition = await tools['code_type_definition']!.call({
        'path': 'main.py',
        'line': 21,
        'column': 7,
        'timeout_ms': 30000,
      });
      expect(typeDefinition.isError, isFalse, reason: typeDefinition.text);
      expect(
        typeDefinition.text,
        contains('No type definition found at that position.'),
      );
      expect(typeDefinition.text, contains('source sha256: $hash'));

      final signature = await tools['code_signature_help']!.call({
        'path': 'main.py',
        'line': 18,
        'column': 16,
        'timeout_ms': 30000,
      });
      expect(signature.isError, isFalse, reason: signature.text);
      expect(signature.text, contains('Python signature help'));
      expect(
        signature.text,
        contains('- signature[0] (active): (a: int, b: int) -> int'),
      );
      expect(signature.text, contains('parameter[0] (active): a: int'));
      expect(signature.text, contains('parameter[1]: b: int'));

      final hierarchy = await tools['code_call_hierarchy']!.call({
        'path': 'main.py',
        'line': 13,
        'column': 5,
        'timeout_ms': 30000,
      });
      expect(hierarchy.isError, isFalse, reason: hierarchy.text);
      expect(hierarchy.text, contains('Python call hierarchy'));
      expect(hierarchy.text, contains('prepared item: add [Function]'));
      expect(hierarchy.text, contains('callers: 1 shown of 1'));
      expect(hierarchy.text, contains('- caller[0]: use [Function]'));
      expect(
        hierarchy.text,
        contains('call_site[0]: main.py range=18:12-18:15'),
      );
      expect(hierarchy.text, contains('sha256:$hash'));

      final highlights = await tools['code_document_highlights']!.call({
        'path': 'main.py',
        'line': 5,
        'column': 9,
        'timeout_ms': 30000,
      });
      expect(highlights.isError, isFalse, reason: highlights.text);
      expect(highlights.text, contains('Python document highlights'));
      expect(highlights.text, contains('kind=read range=5:9-5:13'));
      expect(highlights.text, contains('Summary: 1 shown of 1 highlights'));
    },
    timeout: const Timeout(Duration(seconds: 180)),
  );

  test('Dockerfile built-in routes Dockerfile and Containerfile basenames', () {
    final registry = LanguageServerRegistry.fromEnvironment(
      environment: const <String, String>{},
    );
    final docker = registry.serverForFile('Dockerfile');
    expect(docker, isNotNull);
    expect(docker!.id, 'dockerfile');
    expect(registry.serverForFile('path/to/containerfile')?.id, 'dockerfile');
    expect(registry.serverForFile('fixture.dockerfile')?.id, 'dockerfile');
    expect(docker.languageIdForPath('Dockerfile'), 'dockerfile');
    expect(docker.languageIdForPath('path/to/Containerfile'), 'dockerfile');
    expect(registry.serverForFile('Dockerfile.dev'), isNull);
    expect(docker.languageIdForExtension('.dockerfile'), 'dockerfile');
  });

  test('Dockerfile built-in uses real docker-langserver for symbols and diagnostics', () async {
    if (!_presetAvailable(
      'docker-langserver',
      'SLH_DOCKERFILE_LANGUAGE_SERVER_PATH',
    )) {
      return;
    }
    final root = _fixture({
      'Dockerfile': r'''
FROM alpine:3.20
ARG APP_VERSION=1.0
ENV PORT=8080
WORKDIR /app
COPY app.txt /app/app.txt
RUN echo "$APP_VERSION" > /app/version.txt
EXPOSE 8080
CMD ["sh", "-c", "cat /app/version.txt"]
''',
      'Containerfile': 'FROM alpine:3.20\nRUN echo container\n',
    });
    addTearDown(() => _deleteWithRetry(root));
    final tools = _tools(root.path);
    final source = File(p.join(root.path, 'Dockerfile'));
    final hash = _hash(source);

    final symbols = await tools['code_symbols']!.call({
      'path': 'Dockerfile',
      'timeout_ms': 30000,
    });
    expect(symbols.isError, isFalse, reason: symbols.text);
    expect(
      symbols.text,
      contains(
        'Dockerfile symbol outline (LSP documentSymbol via '
        'docker-langserver',
      ),
    );
    expect(symbols.text, contains('Function FROM'));
    expect(symbols.text, contains('Function RUN'));
    expect(symbols.text, contains('Function CMD'));
    expect(symbols.text, contains('file sha256: $hash'));
    expect(_hash(source), hash);

    final container = await tools['code_symbols']!.call({
      'path': 'Containerfile',
      'timeout_ms': 30000,
    });
    expect(container.isError, isFalse, reason: container.text);
    expect(container.text, contains('Function FROM'));
    expect(container.text, contains('Function RUN'));

    final diagnostics = await tools['code_diagnostics']!.call({
      'paths': ['Dockerfile'],
      'timeout_ms': 30000,
    });
    expect(diagnostics.isError, isFalse, reason: diagnostics.text);
    expect(diagnostics.text, contains('No diagnostics matched.'));

    source.writeAsStringSync('FRM alpine:3.20\nRUN echo hi\n');
    final bad = await tools['code_diagnostics']!.call({
      'paths': ['Dockerfile'],
      'timeout_ms': 30000,
    });
    expect(bad.isError, isFalse, reason: bad.text);
    expect(bad.text, contains('Unknown instruction: FRM'));
    expect(bad.text, contains('No source image provided with `FROM`'));
    expect(bad.text, contains('server: Dockerfile (docker-langserver)'));
  }, timeout: const Timeout(Duration(seconds: 120)));

  test('Prisma built-in uses real prisma-language-server for symbols and diagnostics', () async {
    if (!_presetAvailable(
      'prisma-language-server',
      'SLH_PRISMA_LANGUAGE_SERVER_PATH',
    )) {
      return;
    }
    final root = _fixture({
      'schema.prisma': r'''
datasource db {
  provider = "sqlite"
}

generator client {
  provider = "prisma-client-js"
}

model User {
  id Int @id @default(autoincrement())
  email String @unique
  name String?
}
''',
    });
    addTearDown(() => _deleteWithRetry(root));
    final tools = _tools(root.path);
    final source = File(p.join(root.path, 'schema.prisma'));
    final hash = _hash(source);

    final symbols = await tools['code_symbols']!.call({
      'path': 'schema.prisma',
      'timeout_ms': 30000,
    });
    expect(symbols.isError, isFalse, reason: symbols.text);
    expect(
      symbols.text,
      contains(
        'Prisma symbol outline (LSP documentSymbol via '
        'prisma-language-server',
      ),
    );
    expect(symbols.text, contains('Struct db'));
    expect(symbols.text, contains('Function client'));
    expect(symbols.text, contains('Class User'));
    expect(symbols.text, contains('file sha256: $hash'));
    expect(_hash(source), hash);

    final diagnostics = await tools['code_diagnostics']!.call({
      'paths': ['schema.prisma'],
      'timeout_ms': 30000,
    });
    expect(diagnostics.isError, isFalse, reason: diagnostics.text);
    expect(diagnostics.text, contains('No diagnostics matched.'));

    source.writeAsStringSync(
      'model Broken {\n  id Int @id\n  missingType Missing\n',
    );
    final bad = await tools['code_diagnostics']!.call({
      'paths': ['schema.prisma'],
      'timeout_ms': 30000,
    });
    expect(bad.isError, isFalse, reason: bad.text);
    expect(bad.text, contains('Error validating'));
    expect(bad.text, contains('This line is invalid.'));
    expect(bad.text, contains('server: Prisma (prisma-language-server)'));
  }, timeout: const Timeout(Duration(seconds: 120)));

  test('Svelte built-in uses real svelteserver for symbols and diagnostics', () async {
    if (!_presetAvailable('svelteserver', 'SLH_SVELTE_LANGUAGE_SERVER_PATH')) {
      return;
    }
    final root = _fixture({
      'App.svelte': r'''
<script>
  let count = 0;
  function increment() {
    count += 1;
  }
</script>
<button on:click={increment}>Count: {count}</button>
''',
    });
    addTearDown(() => _deleteWithRetry(root));
    final tools = _tools(root.path);
    final source = File(p.join(root.path, 'App.svelte'));
    final hash = _hash(source);

    final symbols = await tools['code_symbols']!.call({
      'path': 'App.svelte',
      'timeout_ms': 30000,
    });
    expect(symbols.isError, isFalse, reason: symbols.text);
    expect(
      symbols.text,
      contains(
        'Svelte symbol outline (LSP documentSymbol via '
        'svelteserver',
      ),
    );
    expect(symbols.text, contains('Variable count'));
    expect(symbols.text, contains('Function increment'));
    expect(symbols.text, contains('Field button'));
    expect(symbols.text, contains('file sha256: $hash'));
    expect(_hash(source), hash);

    final diagnostics = await tools['code_diagnostics']!.call({
      'paths': ['App.svelte'],
      'timeout_ms': 30000,
    });
    expect(diagnostics.isError, isFalse, reason: diagnostics.text);
    expect(diagnostics.text, contains('event_directive_deprecated'));
    expect(diagnostics.text, contains('legacy_mode_deprecated'));
    expect(diagnostics.text, contains('server: Svelte (svelteserver)'));

    source.writeAsStringSync(
      '<script>\n  let broken = ;\n</script>\n{#if count}\n  <p>missing</p>\n',
    );
    final bad = await tools['code_diagnostics']!.call({
      'paths': ['App.svelte'],
      'timeout_ms': 30000,
    });
    expect(bad.isError, isFalse, reason: bad.text);
    expect(bad.text, contains('js_parse_error'));
    expect(bad.text, contains('Expression expected.'));
    expect(bad.text, contains('server: Svelte (svelteserver)'));
  }, timeout: const Timeout(Duration(seconds: 120)));

  test('Vim built-in uses real vim-language-server for diagnostics', () async {
    if (!_presetAvailable(
      'vim-language-server',
      'SLH_VIM_LANGUAGE_SERVER_PATH',
    )) {
      return;
    }
    final root = _fixture({
      'plugin.vim': r'''
function! Greet(name) abort
  echom 'Hello ' . a:name
endfunction

command! Hello call Greet('world')
''',
    });
    addTearDown(() => _deleteWithRetry(root));
    final tools = _tools(root.path);
    final source = File(p.join(root.path, 'plugin.vim'));
    final hash = _hash(source);

    final symbols = await tools['code_symbols']!.call({
      'path': 'plugin.vim',
      'timeout_ms': 30000,
    });
    expect(symbols.isError, isFalse, reason: symbols.text);
    expect(
      symbols.text,
      contains(
        'Vimscript symbol outline (LSP documentSymbol via '
        'vim-language-server',
      ),
    );
    expect(symbols.text, contains('file sha256: $hash'));
    expect(_hash(source), hash);

    final diagnostics = await tools['code_diagnostics']!.call({
      'paths': ['plugin.vim'],
      'timeout_ms': 30000,
    });
    expect(diagnostics.isError, isFalse, reason: diagnostics.text);
    expect(diagnostics.text, contains('No diagnostics matched.'));
    expect(
      diagnostics.text,
      contains('server: Vimscript (vim-language-server)'),
    );

    source.writeAsStringSync('function! Broken(\n  echom "x"\n');
    final bad = await tools['code_diagnostics']!.call({
      'paths': ['plugin.vim'],
      'timeout_ms': 30000,
    });
    expect(bad.isError, isFalse, reason: bad.text);
    expect(bad.text, contains('[vimlsp] unexpected token'));
    expect(bad.text, contains('server: Vimscript (vim-language-server)'));
  }, timeout: const Timeout(Duration(seconds: 120)));

  test('TOML built-in uses real taplo for symbols and diagnostics', () async {
    if (!_presetAvailable('taplo', 'SLH_TOML_LANGUAGE_SERVER_PATH')) return;
    final root = _fixture({
      'pyproject.toml': '''
[project]
name = "slh-probe"
version = "0.1.0"
requires-python = ">=3.11"

[tool.demo]
enabled = true
''',
    });
    addTearDown(() => _deleteWithRetry(root));
    final tools = _tools(root.path);
    final source = File(p.join(root.path, 'pyproject.toml'));
    final hash = _hash(source);

    final symbols = await tools['code_symbols']!.call({
      'path': 'pyproject.toml',
    });
    expect(symbols.isError, isFalse, reason: symbols.text);
    expect(
      symbols.text,
      contains('TOML symbol outline (LSP documentSymbol via taplo'),
    );
    expect(symbols.text, contains('Object project range='));
    expect(symbols.text, contains('String name container=project'));
    expect(symbols.text, contains('Boolean enabled container=demo'));
    expect(symbols.text, contains('file sha256: $hash'));
    expect(_hash(source), hash);

    final diagnostics = await tools['code_diagnostics']!.call({
      'paths': ['pyproject.toml'],
    });
    expect(diagnostics.isError, isFalse, reason: diagnostics.text);
    expect(diagnostics.text, contains('server: TOML (taplo)'));
    expect(diagnostics.text, contains('No diagnostics matched.'));

    source.writeAsStringSync('[project\nname = "broken"\n');
    final bad = await tools['code_diagnostics']!.call({
      'paths': ['pyproject.toml'],
    });
    expect(bad.isError, isFalse, reason: bad.text);
    expect(bad.text, contains('server: TOML (taplo)'));
    expect(bad.text, contains('[Even Better TOML]'));
    expect(bad.text, contains('expected "]"'));
    expect(bad.text, contains('ERROR pyproject.toml:1:9'));
  }, timeout: const Timeout(Duration(seconds: 120)));

  test('Bash diagnostics fail closed with an actionable error when shellcheck is absent', () async {
    final root = Directory.systemTemp.createTempSync(
      'slh-bash-missing-shellcheck-',
    );
    addTearDown(() => _deleteWithRetry(root));
    final workspace = Directory(p.join(root.path, 'workspace'))..createSync();
    final bin = Directory(p.join(root.path, 'bin'))..createSync();
    final dummyServer = File(p.join(bin.path, 'bash-language-server.exe'))
      ..writeAsStringSync('');
    File(p.join(workspace.path, 'sample.sh')).writeAsStringSync('''
#!/usr/bin/env bash
if true then
  echo "broken"
''');
    final env = <String, String>{
      'PATH': bin.path,
      'PATHEXT': '.EXE;.CMD;.BAT;.COM',
      'SLH_BASH_LANGUAGE_SERVER_PATH': dummyServer.path,
    };
    final tools = _tools(workspace.path, environment: env);
    final missing = await tools['code_diagnostics']!.call({
      'paths': ['sample.sh'],
      'timeout_ms': 30000,
    });
    expect(missing.isError, isTrue, reason: missing.text);
    expect(
      missing.text,
      contains('Bash/Shell diagnostics require shellcheck on PATH.'),
    );
    expect(
      missing.text,
      contains('https://github.com/koalaman/shellcheck/releases'),
    );
    expect(missing.text, isNot(contains('No diagnostics matched.')));

    final missingAllLanguages = await tools['code_diagnostics']!.call({
      'paths': ['sample.sh'],
      'all_languages': true,
      'timeout_ms': 30000,
    });
    expect(
      missingAllLanguages.isError,
      isTrue,
      reason: missingAllLanguages.text,
    );
    expect(
      missingAllLanguages.text,
      contains('Bash/Shell diagnostics require shellcheck on PATH.'),
    );
    expect(
      missingAllLanguages.text,
      isNot(contains('No diagnostics matched.')),
    );

    final missingRegistry = LanguageServerRegistry.fromEnvironment(
      environment: env,
    );
    expect(
      missingRegistry
          .serverForFile(p.join(workspace.path, 'sample.sh'))
          ?.diagnosticsUnavailableReason,
      contains('require shellcheck'),
    );
    File(p.join(bin.path, 'shellcheck.exe')).writeAsStringSync('');
    final presentRegistry = LanguageServerRegistry.fromEnvironment(
      environment: env,
    );
    expect(
      presentRegistry
          .serverForFile(p.join(workspace.path, 'sample.sh'))
          ?.diagnosticsUnavailableReason,
      isNull,
    );
  });
}
