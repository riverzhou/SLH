import 'package:flutter_test/flutter_test.dart';
import 'package:slh_ui/src/workspace/code_highlighter.dart';

void main() {
  test(
    'full grammar registry highlights Dart and preserves every character',
    () {
      expect(registeredCodeLanguageCount, greaterThanOrEqualTo(190));
      expect(isCodeLanguageSupported('dart'), isTrue);
      expect(isCodeLanguageSupported('py'), isTrue);
      expect(isCodeLanguageSupported('bash'), isTrue);
      expect(isCodeLanguageSupported('rust'), isTrue);
      const code =
          'void main() {\n  final Map<String, int> data = {"n": 42};\n'
          '  // note\n  print("hi");\n}';
      final tokens = highlightCode(code, language: 'dart');
      expect(tokens.map((token) => token.text).join(), code);
      expect(
        tokens.any((token) => token.kind == CodeTokenKind.keyword),
        isTrue,
      );
      expect(
        tokens.any((token) => token.kind == CodeTokenKind.builtIn),
        isTrue,
      );
      expect(tokens.any((token) => token.kind == CodeTokenKind.number), isTrue);
      expect(tokens.any((token) => token.kind == CodeTokenKind.string), isTrue);
      expect(
        tokens.any((token) => token.kind == CodeTokenKind.comment),
        isTrue,
      );
    },
  );

  test('covers non-Dart grammars and falls back without throwing', () {
    final python = highlightCode(
      'def add(a, b):\n    return a + b  # sum',
      language: 'python',
    );
    expect(python.map((token) => token.text).join(), contains('def add'));
    expect(python.any((token) => token.kind == CodeTokenKind.keyword), isTrue);
    expect(python.any((token) => token.kind == CodeTokenKind.comment), isTrue);

    const source = 'not a known language: 42';
    final unknown = highlightCode(source, language: 'definitely-unknown');
    expect(unknown.map((token) => token.text).join(), source);
    final auto = highlightCode('SELECT * FROM users WHERE id = 42;');
    expect(
      auto.map((token) => token.text).join(),
      'SELECT * FROM users WHERE id = 42;',
    );
    expect(highlightCode('', language: 'dart'), isEmpty);
  });
}
