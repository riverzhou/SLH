import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:slh_app/src/prompt_plugin_loader.dart';

void main() {
  test('loads valid workflow plugins in order and skips bad files safely', () {
    final dir = Directory.systemTemp.createTempSync('slh-prompt-plugins-');
    addTearDown(() => dir.deleteSync(recursive: true));
    void write(String name, Object value) {
      File('${dir.path}/$name').writeAsStringSync(jsonEncode(value));
    }

    write('a-review.json', {
      'schema': 'slh.skill.v1',
      'id': 'code-review',
      'name': '代码审查',
      'description': '先只读审查改动',
      'prompt': '请先只读审查这个工作区，不要修改文件。',
    });
    write('b-fix.json', {
      'schema': 'slh.skill.v1',
      'id': 'fix-bug',
      'name': '修 bug',
      'description': '复现、修复、验证',
      'prompt': '复现这个问题，定位根因，最小修改并运行测试。',
    });
    write('c-bad.json', {
      'schema': 'wrong.schema',
      'id': 'bad',
      'name': '坏插件',
      'description': '应被忽略',
      'prompt': 'SECRET_RAW_FIELD_SHOULD_NOT_LEAK',
    });
    write('d-extra.json', {
      'schema': 'slh.skill.v1',
      'id': 'extra',
      'name': '带未知字段',
      'description': '应被忽略',
      'prompt': 'SECRET_UNKNOWN_FIELD_SHOULD_NOT_LEAK',
      'unexpected': true,
    });
    File('${dir.path}/e-not-json.txt').writeAsStringSync('ignored');

    final catalog = loadPromptPlugins(dir);
    expect(catalog.plugins.map((plugin) => plugin.id), [
      'code-review',
      'fix-bug',
    ]);
    expect(catalog.plugins.first.name, '代码审查');
    expect(catalog.plugins.last.prompt, contains('运行测试'));
    expect(catalog.errors, hasLength(2));
    expect(catalog.errors.join('\n'), isNot(contains('SECRET_')));
    expect(catalog.errors.join('\n'), contains('c-bad.json'));
  });

  test('missing or oversized plugin entries fail closed', () {
    final dir = Directory.systemTemp.createTempSync('slh-prompt-big-');
    addTearDown(() => dir.deleteSync(recursive: true));
    expect(
      loadPromptPlugins(Directory('${dir.path}/missing')).plugins,
      isEmpty,
    );
    File('${dir.path}/big.json').writeAsStringSync('x' * (65 * 1024));
    File('${dir.path}/dupe1.json').writeAsStringSync(
      jsonEncode({
        'schema': 'slh.skill.v1',
        'id': 'same-id',
        'name': 'A',
        'description': 'A',
        'prompt': 'A',
      }),
    );
    File('${dir.path}/dupe2.json').writeAsStringSync(
      jsonEncode({
        'schema': 'slh.skill.v1',
        'id': 'same-id',
        'name': 'B',
        'description': 'B',
        'prompt': 'B',
      }),
    );
    final catalog = loadPromptPlugins(dir);
    expect(catalog.plugins.map((plugin) => plugin.id), ['same-id']);
    expect(catalog.errors.length, greaterThanOrEqualTo(2));
  });
}
