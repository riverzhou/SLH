import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_adapters/src/harness/slh_token_estimator.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

bool _hasUnpairedSurrogate(String text) {
  for (var i = 0; i < text.length; i++) {
    final unit = text.codeUnitAt(i);
    if (unit >= 0xD800 && unit <= 0xDBFF) {
      if (i + 1 >= text.length) return true;
      final next = text.codeUnitAt(i + 1);
      if (next < 0xDC00 || next > 0xDFFF) return true;
      i++;
    } else if (unit >= 0xDC00 && unit <= 0xDFFF) {
      return true;
    }
  }
  return false;
}

void main() {
  const truncator = ToolOutputTruncator();
  const estimator = SlhTokenEstimator();

  test('disabled policy returns the original output byte for byte', () {
    const text = ' \x1B[31mred\x1B[0m   \r\n\r\n\r\n\r\npath=/a/b.dart  \n';
    expect(truncator.truncate(text, const ToolOutputTruncationPolicy()), text);
  });

  test(
    'enabled cleaning removes ANSI, trailing spaces and excess blank lines',
    () {
      const text = '\x1B[31mred\x1B[0m   \r\n\r\n\r\n\r\npath=/a/b.dart  \n\n';
      final out = truncator.truncate(
        text,
        const ToolOutputTruncationPolicy(enabled: true, maxCharacters: 256),
      );
      expect(out, 'red\n\n\npath=/a/b.dart');
      expect(out, isNot(contains('\x1B')));
      expect(out, contains('path=/a/b.dart'));
    },
  );

  test('oversize output keeps head and tail inside the configured limit', () {
    final text =
        'HEAD path=/project/src/main.dart '
        '${'middle-data ' * 220}'
        'ERROR E_TRACE_MISSING format=json at tail END';
    final before = estimator.countTokens(text);
    final out = truncator.truncate(
      text,
      const ToolOutputTruncationPolicy(enabled: true, maxCharacters: 300),
    );
    final after = estimator.countTokens(out);
    expect(out.length, lessThanOrEqualTo(300));
    expect(out, startsWith('HEAD path=/project/src/main.dart'));
    expect(out, endsWith('ERROR E_TRACE_MISSING format=json at tail END'));
    expect(out, contains('已截断'));
    expect(out, contains('保留头部与尾部信息'));
    expect(out, isNot(contains('middle-data ' * 30)));
    expect(after.value, lessThan(before.value));
  });

  test('short enabled output is cleaned but not marked as truncated', () {
    final out = truncator.truncate(
      '  short output\x1B[0m  ',
      const ToolOutputTruncationPolicy(enabled: true, maxCharacters: 256),
    );
    expect(out, 'short output');
    expect(out, isNot(contains('已截断')));
  });

  test(
    'emoji output truncation keeps head and tail surrogate pairs intact',
    () {
      final out = truncator.truncate(
        '😀' * 300,
        const ToolOutputTruncationPolicy(enabled: true, maxCharacters: 300),
      );
      expect(out.length, lessThanOrEqualTo(300));
      expect(out, contains('已截断'));
      expect(_hasUnpairedSurrogate(out), isFalse);
      expect(out.startsWith('😀'), isTrue);
      expect(out.endsWith('😀'), isTrue);
    },
  );
}
