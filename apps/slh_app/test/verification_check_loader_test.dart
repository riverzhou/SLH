import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:slh_app/src/verification_check_loader.dart';

void main() {
  test('loads enabled verification checks strictly and ignores bad files', () {
    final dir = Directory.systemTemp.createTempSync('slh-check-config-');
    addTearDown(() => dir.deleteSync(recursive: true));
    File('${dir.path}/a.json').writeAsStringSync(
      jsonEncode({
        'schema': 'slh.check.v1',
        'id': 'unit-tests',
        'name': '单元测试',
        'description': '运行项目测试',
        'command': 'dart',
        'args': ['test'],
        'enabled': true,
        'timeout_seconds': 30,
      }),
    );
    File('${dir.path}/b.json').writeAsStringSync(
      jsonEncode({
        'schema': 'slh.check.v1',
        'id': 'disabled',
        'name': 'Disabled',
        'description': 'off',
        'command': 'dart',
      }),
    );
    File('${dir.path}/c.json').writeAsStringSync(
      jsonEncode({
        'schema': 'slh.check.v1',
        'id': 'bad',
        'name': 'Bad',
        'description': 'SECRET_BAD',
        'command': 'dart',
        'enabled': true,
        'unexpected': true,
      }),
    );
    final catalog = loadVerificationChecks(dir);
    expect(catalog.configs.map((config) => config.id), [
      'unit-tests',
      'disabled',
    ]);
    expect(catalog.configs.first.enabled, true);
    expect(catalog.configs.first.timeoutSeconds, 30);
    expect(catalog.configs.last.enabled, false);
    expect(catalog.errors, hasLength(1));
    expect(catalog.errors.join('\n'), isNot(contains('SECRET_')));
  });
}
