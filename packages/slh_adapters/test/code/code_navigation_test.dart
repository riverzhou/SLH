import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:path/path.dart' as p;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:test/test.dart';

Map<String, SlhAgentTool> _tools(String root, {String? dartPath}) => {
  for (final tool in createCodingWorkspaceTools(root, dartPath: dartPath))
    tool.spec.name: tool,
};

Directory _fixture() {
  final root = Directory.systemTemp.createTempSync('slh-navigation-');
  File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync(
    'name: slh_navigation_fixture\nenvironment:\n  sdk: ">=3.14.0 <4.0.0"\n',
  );
  Directory(p.join(root.path, 'lib')).createSync();
  File(p.join(root.path, 'notes.unknown')).writeAsStringSync('plain text\n');
  File(p.join(root.path, 'lib', 'nav.dart')).writeAsStringSync('''
class Greeter {
  final String name;
  Greeter(this.name);
  String greet(String who) => 'Hello \$who';
}

int add(int a, int b) => a + b;

void main() {
  final g = Greeter('world');
  final total = add(1, 2);
  print(g.greet('you') + '\$total');
}
''');
  return root;
}

void main() {
  test(
    'code_definition uses real Dart LSP and returns bounded hashed targets',
    () async {
      if (resolveDartExecutable() == null) return;
      final root = _fixture();
      addTearDown(() => _deleteTempTree(root));
      final tools = _tools(root.path);
      final nav = File(p.join(root.path, 'lib', 'nav.dart'));
      final hash = sha256.convert(nav.readAsBytesSync()).toString();

      final constructorDef = await tools['code_definition']!.call({
        'path': 'lib/nav.dart',
        'line': 10,
        'column': 13,
      });
      expect(constructorDef.isError, isFalse, reason: constructorDef.text);
      expect(
        constructorDef.text,
        contains('Dart definition (LSP textDocument/definition'),
      );
      expect(
        constructorDef.text,
        contains('source: lib/nav.dart line 10 column 13'),
      );
      expect(constructorDef.text, contains('source sha256: $hash'));
      expect(constructorDef.text, contains('- lib/nav.dart range=3:3-3:22'));
      expect(constructorDef.text, contains('selection=3:3-3:10'));
      expect(constructorDef.text, contains('- lib/nav.dart sha256:$hash'));
      expect(constructorDef.text, isNot(contains(root.path)));
      expect(File(p.join(root.path, '.dart_tool')).existsSync(), isFalse);

      final functionDef = await tools['code_definition']!.call({
        'path': 'lib/nav.dart',
        'line': 11,
        'column': 17,
      });
      expect(functionDef.isError, isFalse, reason: functionDef.text);
      expect(functionDef.text, contains('range=7:1-7:32'));
      expect(functionDef.text, contains('selection=7:5-7:8'));

      final methodDef = await tools['code_definition']!.call({
        'path': 'lib/nav.dart',
        'line': 12,
        'column': 11,
      });
      expect(methodDef.isError, isFalse, reason: methodDef.text);
      expect(methodDef.text, contains('range=4:3-4:44'));
      expect(methodDef.text, contains('selection=4:10-4:15'));

      final none = await tools['code_definition']!.call({
        'path': 'lib/nav.dart',
        'line': 9,
        'column': 1,
      });
      expect(none.isError, isFalse, reason: none.text);
      expect(none.text, contains('No definition found at that position.'));

      final unreadEdit = await tools['edit_file']!.call({
        'path': 'lib/nav.dart',
        'old_string': 'class Greeter',
        'new_string': 'class Greeter2',
      });
      expect(unreadEdit.isError, isTrue);
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'code_implementation uses real Dart LSP to find class and method overrides',
    () async {
      if (resolveDartExecutable() == null) return;
      final root = Directory.systemTemp.createTempSync('slh-impl-navigation-');
      addTearDown(() => _deleteTempTree(root));
      File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync(
        'name: slh_impl_fixture\nenvironment:\n  sdk: ">=3.14.0 <4.0.0"\n',
      );
      Directory(p.join(root.path, 'lib')).createSync();
      final source = File(p.join(root.path, 'lib', 'shapes.dart'));
      source.writeAsStringSync('''
abstract class Shape {
  double area();
}

class Square implements Shape {
  @override
  double area() => 16;
}

class Circle implements Shape {
  @override
  double area() => 3.14;
}

void main() {
  final Shape shape = Square();
  print(shape.area());
}
''');
      final hash = sha256.convert(source.readAsBytesSync()).toString();
      final tools = _tools(root.path);

      final classImpl = await tools['code_implementation']!.call({
        'path': 'lib/shapes.dart',
        'line': 1,
        'column': 16,
      });
      expect(classImpl.isError, isFalse, reason: classImpl.text);
      expect(
        classImpl.text,
        contains('Dart implementations (LSP textDocument/implementation'),
      );
      expect(
        classImpl.text,
        contains('source: lib/shapes.dart line 1 column 16'),
      );
      expect(classImpl.text, contains('source sha256: $hash'));
      expect(classImpl.text, contains('range=5:7-5:13'));
      expect(classImpl.text, contains('range=10:7-10:13'));
      expect(
        classImpl.text,
        contains('Summary: 2 shown of 2 implementation locations'),
      );
      expect(classImpl.text, isNot(contains(root.path)));

      final methodImpl = await tools['code_implementation']!.call({
        'path': 'lib/shapes.dart',
        'line': 2,
        'column': 10,
      });
      expect(methodImpl.isError, isFalse, reason: methodImpl.text);
      expect(methodImpl.text, contains('range=7:10-7:14'));
      expect(methodImpl.text, contains('range=12:10-12:14'));

      final none = await tools['code_implementation']!.call({
        'path': 'lib/shapes.dart',
        'line': 15,
        'column': 6,
      });
      expect(none.isError, isFalse, reason: none.text);
      expect(none.text, contains('No implementations found at that position.'));

      final bounded = await tools['code_implementation']!.call({
        'path': 'lib/shapes.dart',
        'line': 1,
        'column': 16,
        'max_items': 1,
      });
      expect(bounded.isError, isFalse, reason: bounded.text);
      expect(bounded.text, contains('Summary: 1 shown of 2'));
      expect(bounded.text, contains('Truncated: item budget 1 reached'));
      expect(
        bounded.text
            .split('\n')
            .where((line) => line.contains(' range='))
            .length,
        1,
      );
      expect(bounded.text.length, lessThanOrEqualTo(12000));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'code_type_definition uses real gopls to locate interface types',
    () async {
      final gopls = Process.runSync('gopls', ['version']);
      if (gopls.exitCode != 0) return;
      final root = Directory.systemTemp.createTempSync('slh-typede-f-');
      addTearDown(() => _deleteTempTree(root));
      File(p.join(root.path, 'go.mod'))
          .writeAsStringSync('module slh_typede_f\n\ngo 1.23\n');
      final source = File(p.join(root.path, 'main.go'));
      source.writeAsStringSync('''
package main

type Speaker interface {
	Speak() string
}

type Dog struct{}

func (d Dog) Speak() string { return "woof" }

func main() {
	var s Speaker = Dog{}
	println(s.Speak())
}
''');
      final hash = sha256.convert(source.readAsBytesSync()).toString();
      final tools = _tools(root.path);
      final variable = await tools['code_type_definition']!.call({
        'path': 'main.go',
        'line': 12,
        'column': 6,
      });
      expect(variable.isError, isFalse, reason: variable.text);
      expect(
        variable.text,
        contains('Go type definitions (LSP textDocument/typeDefinition'),
      );
      expect(variable.text, contains('source sha256: $hash'));
      expect(variable.text, contains('range=3:6-3:13'));
      expect(variable.text, contains('Summary: 1 shown of 1 type definition'));
      expect(variable.text, isNot(contains(root.path)));

      final usage = await tools['code_type_definition']!.call({
        'path': 'main.go',
        'line': 13,
        'column': 10,
      });
      expect(usage.isError, isFalse, reason: usage.text);
      expect(usage.text, contains('range=3:6-3:13'));
      expect(usage.text, contains('Summary: 1 shown of 1 type definition'));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'code_signature_help uses real Dart LSP for active call signatures',
    () async {
      if (resolveDartExecutable() == null) return;
      final root = Directory.systemTemp.createTempSync('slh-signature-help-');
      addTearDown(() => _deleteTempTree(root));
      File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync(
        'name: slh_signature_fixture\n'
        'environment:\n  sdk: ">=3.14.0 <4.0.0"\n',
      );
      Directory(p.join(root.path, 'lib')).createSync();
      final source = File(p.join(root.path, 'lib', 'shapes.dart'));
      source.writeAsStringSync('''
abstract class Shape {
  double area();
}

class Square implements Shape {
  @override
  double area() => 16;
}

class Circle implements Shape {
  @override
  double area() => 3.14;
}

void main() {
  final Shape shape = Square();
  print(shape.area());
}
''');
      final hash = sha256.convert(source.readAsBytesSync()).toString();
      final tools = _tools(root.path);
      final printHelp = await tools['code_signature_help']!.call({
        'path': 'lib/shapes.dart',
        'line': 17,
        'column': 9,
      });
      expect(printHelp.isError, isFalse, reason: printHelp.text);
      expect(
        printHelp.text,
        contains('Dart signature help (LSP textDocument/signatureHelp'),
      );
      expect(printHelp.text, contains('source sha256: $hash'));
      expect(printHelp.text, contains('active_signature: 0'));
      expect(printHelp.text, contains('active_parameter: 0'));
      expect(
        printHelp.text,
        contains('- signature[0] (active): print(Object? object)'),
      );
      expect(printHelp.text, contains('parameter[0] (active): Object? object'));
      expect(
        printHelp.text,
        contains('documentation: Prints an object to the console'),
      );
      expect(
        printHelp.text,
        contains('Summary: 1 shown of 1 signatures (max_items 5)'),
      );
      expect(printHelp.text, isNot(contains(root.path)));

      final areaHelp = await tools['code_signature_help']!.call({
        'path': 'lib/shapes.dart',
        'line': 17,
        'column': 20,
      });
      expect(areaHelp.isError, isFalse, reason: areaHelp.text);
      expect(areaHelp.text, contains('- signature[0] (active): area()'));

      final none = await tools['code_signature_help']!.call({
        'path': 'lib/shapes.dart',
        'line': 15,
        'column': 6,
      });
      expect(none.isError, isFalse, reason: none.text);
      expect(none.text, contains('No signature help found at that position.'));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'code_call_hierarchy uses real gopls for incoming and outgoing calls',
    () async {
      final gopls = Process.runSync('gopls', ['version']);
      if (gopls.exitCode != 0) return;
      final root = Directory.systemTemp.createTempSync('slh-callhierarchy-');
      addTearDown(() => _deleteTempTree(root));
      File(p.join(root.path, 'go.mod'))
          .writeAsStringSync('module slh_callhierarchy\n\ngo 1.23\n');
      final source = File(p.join(root.path, 'main.go'));
      source.writeAsStringSync('''
package main

func helper(x int) int {
	return x + 1
}

func caller() int {
	return helper(1)
}

func another() int {
	return helper(2)
}

func main() {
	println(caller(), another())
}
''');
      final hash = sha256.convert(source.readAsBytesSync()).toString();
      final tools = _tools(root.path);
      final incoming = await tools['code_call_hierarchy']!.call({
        'path': 'main.go',
        'line': 3,
        'column': 7,
      });
      expect(incoming.isError, isFalse, reason: incoming.text);
      expect(
        incoming.text,
        contains('Go call hierarchy (LSP callHierarchy/incomingCalls'),
      );
      expect(incoming.text, contains('source sha256: $hash'));
      expect(incoming.text, contains('direction: incoming'));
      expect(incoming.text, contains('prepared item: helper [Function]'));
      expect(incoming.text, contains('callers: 2 shown of 2'));
      expect(incoming.text, contains('- caller[0]: caller [Function]'));
      expect(incoming.text, contains('- caller[1]: another [Function]'));
      expect(incoming.text, contains('call_site[0]: main.go range=8:9-8:15'));
      expect(incoming.text, contains('call_site[0]: main.go range=12:9-12:15'));
      expect(incoming.text, contains('- main.go sha256:$hash'));
      expect(incoming.text, isNot(contains(root.path)));

      final outgoing = await tools['code_call_hierarchy']!.call({
        'path': 'main.go',
        'line': 7,
        'column': 7,
        'direction': 'outgoing',
      });
      expect(outgoing.isError, isFalse, reason: outgoing.text);
      expect(outgoing.text, contains('callHierarchy/outgoingCalls'));
      expect(outgoing.text, contains('direction: outgoing'));
      expect(outgoing.text, contains('callees: 1 shown of 1'));
      expect(outgoing.text, contains('- callee[0]: helper [Function]'));
      expect(outgoing.text, contains('call_site[0]: main.go range=8:9-8:15'));

      final bounded = await tools['code_call_hierarchy']!.call({
        'path': 'main.go',
        'line': 3,
        'column': 7,
        'max_items': 1,
      });
      expect(bounded.isError, isFalse, reason: bounded.text);
      expect(bounded.text, contains('callers: 1 shown of 2'));
      expect(bounded.text, contains('Truncated: item budget 1 reached'));
      expect(
        bounded.text
            .split('\n')
            .where((line) => line.startsWith('- caller['))
            .length,
        1,
      );

      final tree = await tools['code_call_hierarchy']!.call({
        'path': 'main.go',
        'line': 3,
        'column': 7,
        'max_depth': 2,
      });
      expect(tree.isError, isFalse, reason: tree.text);
      expect(tree.text, contains('max_depth: 2'));
      expect(
        tree.text,
        contains('call_tree: depth 2; nodes listed: 4 (max_items 20).'),
      );
      expect(tree.text, contains('- caller[0.0]: main [Function]'));
      expect(tree.text, contains('- caller[1.0]: main [Function]'));
      expect(tree.text, contains('call_site[0]: main.go range=16:10-16:16'));
      expect(tree.text, contains('call_site[0]: main.go range=16:20-16:27'));
      expect(tree.text, contains('- main.go sha256:$hash'));
      expect(tree.text, isNot(contains(root.path)));

      final treeBounded = await tools['code_call_hierarchy']!.call({
        'path': 'main.go',
        'line': 3,
        'column': 7,
        'max_depth': 2,
        'max_items': 2,
      });
      expect(treeBounded.isError, isFalse, reason: treeBounded.text);
      expect(
        treeBounded.text,
        contains('call_tree: depth 2; nodes listed: 2 (max_items 2).'),
      );
      expect(
        treeBounded.text,
        contains('Truncated: call tree node budget 2 reached'),
      );
      expect(treeBounded.text, contains('- caller[0.0]: main [Function]'));
      expect(treeBounded.text, isNot(contains('- caller[1]: another')));

      final invalidDirection = await tools['code_call_hierarchy']!.call({
        'path': 'main.go',
        'line': 3,
        'column': 7,
        'direction': 'sideways',
      });
      expect(invalidDirection.isError, isTrue);
      expect(
        invalidDirection.text,
        contains('direction must be incoming or outgoing'),
      );
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'code_type_hierarchy uses real gopls for supertypes and subtypes',
    () async {
      final gopls = Process.runSync('gopls', ['version']);
      if (gopls.exitCode != 0) return;
      final root = Directory.systemTemp.createTempSync('slh-typehierarchy-');
      addTearDown(() => _deleteTempTree(root));
      File(p.join(root.path, 'go.mod'))
          .writeAsStringSync('module slh_typehierarchy\n\ngo 1.23\n');
      final source = File(p.join(root.path, 'main.go'));
      source.writeAsStringSync('''
package main

type Speaker interface {
	Speak() string
}

type Dog struct{}

func (d Dog) Speak() string { return "woof" }

type Cat struct{}

func (c Cat) Speak() string { return "meow" }

func main() {
	var s Speaker = Dog{}
	println(s.Speak())
	var c Speaker = Cat{}
	println(c.Speak())
}
''');
      final hash = sha256.convert(source.readAsBytesSync()).toString();
      final tools = _tools(root.path);
      final subtypes = await tools['code_type_hierarchy']!.call({
        'path': 'main.go',
        'line': 3,
        'column': 7,
        'direction': 'subtypes',
      });
      expect(subtypes.isError, isFalse, reason: subtypes.text);
      expect(
        subtypes.text,
        contains('Go type hierarchy (LSP typeHierarchy/subtypes'),
      );
      expect(subtypes.text, contains('source sha256: $hash'));
      expect(subtypes.text, contains('direction: subtypes'));
      expect(
        subtypes.text,
        contains(
          'prepared item: Speaker [Interface] at main.go range=3:6-3:13',
        ),
      );
      expect(subtypes.text, contains('subtypes: 2 shown of 2'));
      expect(
        subtypes.text,
        contains('- subtype[0]: Cat [Class] at main.go range=11:6-11:9'),
      );
      expect(
        subtypes.text,
        contains('- subtype[1]: Dog [Class] at main.go range=7:6-7:9'),
      );
      expect(subtypes.text, contains('- main.go sha256:$hash'));
      expect(subtypes.text, isNot(contains(root.path)));

      final supertypes = await tools['code_type_hierarchy']!.call({
        'path': 'main.go',
        'line': 7,
        'column': 7,
      });
      expect(supertypes.isError, isFalse, reason: supertypes.text);
      expect(
        supertypes.text,
        contains('Go type hierarchy (LSP typeHierarchy/supertypes'),
      );
      expect(supertypes.text, contains('direction: supertypes'));
      expect(
        supertypes.text,
        contains('prepared item: Dog [Class] at main.go range=7:6-7:9'),
      );
      expect(supertypes.text, contains('supertypes: 1 shown of 1'));
      expect(
        supertypes.text,
        contains(
          '- supertype[0]: Speaker [Interface] at main.go range=3:6-3:13',
        ),
      );

      final bounded = await tools['code_type_hierarchy']!.call({
        'path': 'main.go',
        'line': 3,
        'column': 7,
        'direction': 'subtypes',
        'max_items': 1,
      });
      expect(bounded.isError, isFalse, reason: bounded.text);
      expect(bounded.text, contains('subtypes: 1 shown of 2'));
      expect(bounded.text, contains('Truncated: item budget 1 reached'));
      expect(
        bounded.text
            .split('\n')
            .where((line) => line.startsWith('- subtype['))
            .length,
        1,
      );

      final invalidDirection = await tools['code_type_hierarchy']!.call({
        'path': 'main.go',
        'line': 3,
        'column': 7,
        'direction': 'sideways',
      });
      expect(invalidDirection.isError, isTrue);
      expect(
        invalidDirection.text,
        contains('direction must be supertypes or subtypes'),
      );
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'code_selection_range uses real gopls for nested syntactic ranges',
    () async {
      final gopls = Process.runSync('gopls', ['version']);
      if (gopls.exitCode != 0) return;
      final root = Directory.systemTemp.createTempSync('slh-selectionrange-');
      addTearDown(() => _deleteTempTree(root));
      File(p.join(root.path, 'go.mod'))
          .writeAsStringSync('module slh_selectionrange\n\ngo 1.23\n');
      final source = File(p.join(root.path, 'main.go'));
      source.writeAsStringSync('''
package main

type Speaker interface {
	Speak() string
}

type Dog struct{}

func (d Dog) Speak() string { return "woof" }

type Cat struct{}

func (c Cat) Speak() string { return "meow" }

func main() {
	var s Speaker = Dog{}
	println(s.Speak())
	var c Speaker = Cat{}
	println(c.Speak())
}
''');
      final hash = sha256.convert(source.readAsBytesSync()).toString();
      final tools = _tools(root.path);
      final typeSelection = await tools['code_selection_range']!.call({
        'path': 'main.go',
        'line': 3,
        'column': 7,
      });
      expect(typeSelection.isError, isFalse, reason: typeSelection.text);
      expect(
        typeSelection.text,
        contains('Go selection ranges (LSP textDocument/selectionRange'),
      );
      expect(typeSelection.text, contains('source sha256: $hash'));
      expect(typeSelection.text, contains('- selection[0]: range=3:6-3:13'));
      expect(typeSelection.text, contains('- selection[1]: range=3:6-5:2'));
      expect(typeSelection.text, contains('- selection[2]: range=3:1-5:2'));
      expect(typeSelection.text, contains('- selection[3]: range=1:1-20:2'));
      expect(
        typeSelection.text,
        contains('Summary: 4 shown of 4 selection ranges (max_items 20).'),
      );
      expect(typeSelection.text, isNot(contains(root.path)));

      final chain = await tools['code_selection_range']!.call({
        'path': 'main.go',
        'line': 18,
        'column': 16,
      });
      expect(chain.isError, isFalse, reason: chain.text);
      expect(chain.text, contains('- selection[0]: range=18:6-18:23'));
      expect(chain.text, contains('- selection[3]: range=15:13-20:2'));
      expect(chain.text, contains('- selection[5]: range=1:1-20:2'));
      expect(
        chain.text,
        contains('Summary: 6 shown of 6 selection ranges (max_items 20).'),
      );

      final bounded = await tools['code_selection_range']!.call({
        'path': 'main.go',
        'line': 3,
        'column': 7,
        'max_items': 2,
      });
      expect(bounded.isError, isFalse, reason: bounded.text);
      expect(
        bounded.text,
        contains('Summary: 2 shown of 4 selection ranges (max_items 2).'),
      );
      expect(bounded.text, contains('- selection[1]: range=3:6-5:2'));
      expect(bounded.text, isNot(contains('- selection[2]')));
      expect(
        bounded.text,
        contains('Truncated: item budget 2 reached; 4 total selection ranges'),
      );
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'code_folding_range uses real gopls for bounded folding regions',
    () async {
      final gopls = Process.runSync('gopls', ['version']);
      if (gopls.exitCode != 0) return;
      final root = Directory.systemTemp.createTempSync('slh-foldingrange-');
      addTearDown(() => _deleteTempTree(root));
      File(p.join(root.path, 'go.mod'))
          .writeAsStringSync('module slh_foldingrange\n\ngo 1.23\n');
      final source = File(p.join(root.path, 'main.go'));
      source.writeAsStringSync('''
package main

type Speaker interface {
	Speak() string
}

type Dog struct{}

func (d Dog) Speak() string { return "woof" }

type Cat struct{}

func (c Cat) Speak() string { return "meow" }

func main() {
	var s Speaker = Dog{}
	println(s.Speak())
	var c Speaker = Cat{}
	println(c.Speak())
}
''');
      final hash = sha256.convert(source.readAsBytesSync()).toString();
      final tools = _tools(root.path);
      final folding = await tools['code_folding_range']!.call({
        'path': 'main.go',
      });
      expect(folding.isError, isFalse, reason: folding.text);
      expect(
        folding.text,
        contains('Go folding ranges (LSP textDocument/foldingRange'),
      );
      expect(folding.text, contains('source sha256: $hash'));
      expect(folding.text, contains('folding ranges: 8 shown of 8'));
      expect(
        folding.text,
        contains('- folding[0]: lines 3-5 start_column=25 end_column=1'),
      );
      expect(
        folding.text,
        contains('- folding[5]: lines 15-20 start_column=14 end_column=1'),
      );
      expect(
        folding.text,
        contains('- folding[7]: lines 19-19 start_column=10 end_column=19'),
      );
      expect(folding.text, isNot(contains(root.path)));

      final bounded = await tools['code_folding_range']!.call({
        'path': 'main.go',
        'max_items': 2,
      });
      expect(bounded.isError, isFalse, reason: bounded.text);
      expect(
        bounded.text,
        contains('folding ranges: 2 shown of 8 (max_items 2).'),
      );
      expect(
        bounded.text,
        contains('- folding[1]: lines 9-9 start_column=7 end_column=12'),
      );
      expect(bounded.text, isNot(contains('- folding[2]')));
      expect(
        bounded.text,
        contains('Truncated: item budget 2 reached; 8 total folding ranges'),
      );

      final missing = await tools['code_folding_range']!.call({
        'path': 'nope.go',
      });
      expect(missing.isError, isTrue);
      expect(missing.text, contains('does not exist'));
      final noPath = await tools['code_folding_range']!.call({});
      expect(noPath.isError, isTrue);
      expect(noPath.text, contains('path is required'));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'code_inlay_hints uses real gopls and honors range and item budgets',
    () async {
      final gopls = Process.runSync('gopls', ['version']);
      if (gopls.exitCode != 0) return;
      final root = Directory.systemTemp.createTempSync('slh-inlayhints-');
      addTearDown(() => _deleteTempTree(root));
      File(p.join(root.path, 'go.mod'))
          .writeAsStringSync('module slh_inlayhints\n\ngo 1.23\n');
      final source = File(p.join(root.path, 'main.go'));
      source.writeAsStringSync('''
package main

type Point struct {
	X int
	Y int
}

func add(a int, b int) int {
	return a + b
}

func main() {
	p := Point{X: 1, Y: 2}
	_ = p
	result := add(1, 2)
	println(result)
}
''');
      final hash = sha256.convert(source.readAsBytesSync()).toString();
      final tools = _tools(root.path);

      final hints = await tools['code_inlay_hints']!.call({'path': 'main.go'});
      expect(hints.isError, isFalse, reason: hints.text);
      expect(
        hints.text,
        contains('Go inlay hints (LSP textDocument/inlayHint'),
      );
      expect(hints.text, contains('source sha256: $hash'));
      expect(hints.text, contains('inlay hints: 4 shown of 4'));
      expect(
        hints.text,
        contains('- hint[0]: line 13 col 3 kind=type label=Point'),
      );
      expect(
        hints.text,
        contains('- hint[1]: line 15 col 8 kind=type label=int'),
      );
      expect(
        hints.text,
        contains('- hint[2]: line 15 col 16 kind=parameter label=a:'),
      );
      expect(
        hints.text,
        contains('- hint[3]: line 15 col 19 kind=parameter label=b:'),
      );
      expect(hints.text, isNot(contains(root.path)));

      final ranged = await tools['code_inlay_hints']!.call({
        'path': 'main.go',
        'start_line': 15,
        'end_line': 15,
      });
      expect(ranged.isError, isFalse, reason: ranged.text);
      expect(ranged.text, contains('source: main.go lines 15-15'));
      expect(ranged.text, contains('inlay hints: 3 shown of 3'));
      expect(ranged.text, contains('line 15 col 8 kind=type label=int'));
      expect(ranged.text, isNot(contains('label=Point')));

      final bounded = await tools['code_inlay_hints']!.call({
        'path': 'main.go',
        'max_items': 1,
      });
      expect(bounded.isError, isFalse, reason: bounded.text);
      expect(bounded.text, contains('inlay hints: 1 shown of 4'));
      expect(bounded.text, contains('label=Point'));
      expect(bounded.text, isNot(contains('- hint[1]')));
      expect(
        bounded.text,
        contains('Truncated: item budget 1 reached; 4 total inlay hints'),
      );

      final reversed = await tools['code_inlay_hints']!.call({
        'path': 'main.go',
        'start_line': 16,
        'end_line': 15,
      });
      expect(reversed.isError, isTrue);
      expect(reversed.text, contains('start_line must not exceed end_line'));
      final outside = await tools['code_inlay_hints']!.call({
        'path': 'main.go',
        'end_line': 99,
      });
      expect(outside.isError, isTrue);
      expect(outside.text, contains('end_line 99 is outside'));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'code_document_highlights uses real Dart LSP with text/read/write kinds',
    () async {
      if (resolveDartExecutable() == null) return;
      final root = Directory.systemTemp.createTempSync('slh-highlights-');
      addTearDown(() => _deleteTempTree(root));
      File(p.join(root.path, 'pubspec.yaml')).writeAsStringSync(
        'name: slh_highlight_fixture\n'
        'environment:\n  sdk: ">=3.14.0 <4.0.0"\n',
      );
      Directory(p.join(root.path, 'lib')).createSync();
      final source = File(p.join(root.path, 'lib', 'shapes.dart'));
      source.writeAsStringSync('''
abstract class Shape {
  double area();
}

class Square implements Shape {
  @override
  double area() => 16;
}

class Circle implements Shape {
  @override
  double area() => 3.14;
}

void main() {
  final Shape shape = Square();
  print(shape.area());
}
''');
      final hash = sha256.convert(source.readAsBytesSync()).toString();
      final tools = _tools(root.path);
      final method = await tools['code_document_highlights']!.call({
        'path': 'lib/shapes.dart',
        'line': 2,
        'column': 10,
      });
      expect(method.isError, isFalse, reason: method.text);
      expect(
        method.text,
        contains(
          'Dart document highlights (LSP textDocument/documentHighlight',
        ),
      );
      expect(method.text, contains('source sha256: $hash'));
      expect(
        method.text,
        contains('- highlight[0]: kind=write range=2:10-2:14'),
      );
      expect(
        method.text,
        contains('- highlight[1]: kind=write range=7:10-7:14'),
      );
      expect(
        method.text,
        contains('- highlight[2]: kind=write range=12:10-12:14'),
      );
      expect(
        method.text,
        contains('- highlight[3]: kind=read range=17:15-17:19'),
      );
      expect(method.text, contains('Summary: 4 shown of 4 highlights'));
      expect(method.text, isNot(contains(root.path)));

      final variable = await tools['code_document_highlights']!.call({
        'path': 'lib/shapes.dart',
        'line': 16,
        'column': 16,
      });
      expect(variable.isError, isFalse, reason: variable.text);
      expect(
        variable.text,
        contains('- highlight[0]: kind=write range=16:15-16:20'),
      );
      expect(
        variable.text,
        contains('- highlight[1]: kind=read range=17:9-17:14'),
      );
      expect(variable.text, contains('Summary: 2 shown of 2 highlights'));

      final bounded = await tools['code_document_highlights']!.call({
        'path': 'lib/shapes.dart',
        'line': 2,
        'column': 10,
        'max_items': 1,
      });
      expect(bounded.isError, isFalse, reason: bounded.text);
      expect(bounded.text, contains('Summary: 1 shown of 4 highlights'));
      expect(bounded.text, contains('Truncated: item budget 1 reached'));
      expect(
        bounded.text
            .split('\n')
            .where((line) => line.contains('- highlight['))
            .length,
        1,
      );
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test('code_references uses real Dart LSP, filters declarations and respects wire bounds', () async {
    if (resolveDartExecutable() == null) return;
    final root = _fixture();
    addTearDown(() => _deleteTempTree(root));
    final tools = _tools(root.path);

    final references = await tools['code_references']!.call({
      'path': 'lib/nav.dart',
      'line': 4,
      'column': 10,
    });
    expect(references.isError, isFalse, reason: references.text);
    expect(
      references.text,
      contains('Dart references (LSP textDocument/references'),
    );
    expect(references.text, contains('include_declarations: false'));
    expect(references.text, contains('range=12:'));
    expect(references.text, isNot(contains('range=4:')));
    expect(references.text, contains('source sha256:'));

    final withDeclaration = await tools['code_references']!.call({
      'path': 'lib/nav.dart',
      'line': 4,
      'column': 10,
      'include_declarations': true,
    });
    expect(withDeclaration.isError, isFalse, reason: withDeclaration.text);
    expect(withDeclaration.text, contains('include_declarations: true'));
    expect(withDeclaration.text, contains('range=4:'));
    expect(withDeclaration.text, contains('range=12:'));

    final bounded = await tools['code_references']!.call({
      'path': 'lib/nav.dart',
      'line': 4,
      'column': 10,
      'include_declarations': true,
      'max_items': 1,
    });
    expect(bounded.isError, isFalse, reason: bounded.text);
    expect(bounded.text, contains('Summary: 1 shown of '));
    expect(bounded.text, contains('Truncated: item budget 1 reached'));
    expect(
      bounded.text.split('\n').where((line) => line.contains(' range=')).length,
      1,
    );
    expect(bounded.text.length, lessThanOrEqualTo(12000));
  }, timeout: const Timeout(Duration(seconds: 120)));

  test(
    'navigation tools validate input/availability and stay edit-only',
    () async {
      final root = _fixture();
      addTearDown(() => _deleteTempTree(root));
      final readonly = createReadOnlyWorkspaceTools(root.path);
      expect(
        readonly.map((tool) => tool.spec.name),
        isNot(contains('code_definition')),
      );
      expect(
        readonly.map((tool) => tool.spec.name),
        isNot(contains('code_references')),
      );
      expect(
        readonly.map((tool) => tool.spec.name),
        isNot(contains('code_implementation')),
      );
      expect(
        readonly.map((tool) => tool.spec.name),
        isNot(contains('code_type_definition')),
      );
      expect(
        readonly.map((tool) => tool.spec.name),
        isNot(contains('code_signature_help')),
      );
      expect(
        readonly.map((tool) => tool.spec.name),
        isNot(contains('code_call_hierarchy')),
      );
      expect(
        readonly.map((tool) => tool.spec.name),
        isNot(contains('code_type_hierarchy')),
      );
      expect(
        readonly.map((tool) => tool.spec.name),
        isNot(contains('code_selection_range')),
      );
      expect(
        readonly.map((tool) => tool.spec.name),
        isNot(contains('code_folding_range')),
      );
      expect(
        readonly.map((tool) => tool.spec.name),
        isNot(contains('code_inlay_hints')),
      );
      expect(
        readonly.map((tool) => tool.spec.name),
        isNot(contains('code_document_highlights')),
      );
      final tools = _tools(root.path);
      expect(tools.keys, contains('code_definition'));
      expect(tools.keys, contains('code_references'));
      expect(tools.keys, contains('code_implementation'));
      expect(tools.keys, contains('code_type_definition'));
      expect(tools.keys, contains('code_signature_help'));
      expect(tools.keys, contains('code_call_hierarchy'));
      expect(tools.keys, contains('code_type_hierarchy'));
      expect(tools.keys, contains('code_selection_range'));
      expect(tools.keys, contains('code_folding_range'));
      expect(tools.keys, contains('code_inlay_hints'));
      expect(tools.keys, contains('code_document_highlights'));

      for (final name in [
        'code_definition',
        'code_references',
        'code_implementation',
        'code_type_definition',
        'code_signature_help',
        'code_call_hierarchy',
        'code_type_hierarchy',
        'code_selection_range',
        'code_document_highlights',
      ]) {
        final missing = await tools[name]!.call({
          'path': 'lib/nope.dart',
          'line': 1,
          'column': 1,
        });
        expect(missing.isError, isTrue);
        expect(missing.text, contains('does not exist'));
        final escape = await tools[name]!.call({
          'path': '../outside.dart',
          'line': 1,
          'column': 1,
        });
        expect(escape.isError, isTrue);
        expect(escape.text, contains('outside the workspace'));
        final dir = await tools[name]!.call({
          'path': 'lib',
          'line': 1,
          'column': 1,
        });
        expect(dir.isError, isTrue);
        expect(dir.text, contains('Not a file'));
        final nonDart = await tools[name]!.call({
          'path': 'notes.unknown',
          'line': 1,
          'column': 1,
        });
        expect(nonDart.isError, isTrue);
        expect(
          nonDart.text,
          contains('No language server is configured for ".unknown" files'),
        );
        final noPath = await tools[name]!.call({'line': 1, 'column': 1});
        expect(noPath.isError, isTrue);
        expect(noPath.text, contains('path is required'));
        final noLine = await tools[name]!.call({
          'path': 'lib/nav.dart',
          'line': 0,
          'column': 1,
        });
        expect(noLine.isError, isTrue);
        expect(noLine.text, contains('line must be a positive'));
        final noColumn = await tools[name]!.call({
          'path': 'lib/nav.dart',
          'line': 1,
          'column': 0,
        });
        expect(noColumn.isError, isTrue);
        expect(noColumn.text, contains('column must be a positive'));
        final outOfLine = await tools[name]!.call({
          'path': 'lib/nav.dart',
          'line': 999,
          'column': 1,
        });
        expect(outOfLine.isError, isTrue);
        expect(outOfLine.text, contains('outside'));
        final outOfColumn = await tools[name]!.call({
          'path': 'lib/nav.dart',
          'line': 1,
          'column': 999,
        });
        expect(outOfColumn.isError, isTrue);
        expect(outOfColumn.text, contains('columns allowed'));
      }

      final noDart = _tools(
        root.path,
        dartPath: p.join(root.path, 'missing-dart.exe'),
      );
      final noDartResult = await noDart['code_definition']!.call({
        'path': 'lib/nav.dart',
        'line': 10,
        'column': 13,
      });
      expect(noDartResult.isError, isTrue);
      expect(noDartResult.text, contains('Dart executable not found'));
    },
  );

  test('code_definition stops a hung language server on timeout', () async {
    if (!Platform.isWindows) return;
    final root = _fixture();
    addTearDown(() async {
      for (var attempt = 0; attempt < 20; attempt++) {
        try {
          if (root.existsSync()) root.deleteSync(recursive: true);
          return;
        } on FileSystemException {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
      }
    });
    final slow = File(p.join(root.path, 'slow-dart.bat'));
    slow.writeAsStringSync('@ping -n 4 127.0.0.1 >nul\r\n@exit /b 0\r\n');
    final tools = _tools(root.path, dartPath: slow.path);
    final stopwatch = Stopwatch()..start();
    final timedOut = await tools['code_definition']!.call({
      'path': 'lib/nav.dart',
      'line': 10,
      'column': 13,
      'timeout_ms': 1000,
    });
    stopwatch.stop();
    expect(timedOut.isError, isTrue);
    expect(timedOut.text, contains('timed out after 1000ms'));
    expect(stopwatch.elapsedMilliseconds, lessThan(6000));
  }, timeout: const Timeout(Duration(seconds: 30)));
}

/// Retries cleanup briefly when a just-failed real LSP assertion left a child
/// holding the fixture directory open; normal passes delete on first attempt.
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
