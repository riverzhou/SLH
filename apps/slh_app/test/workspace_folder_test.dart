import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:slh_app/main.dart' as app;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'createWorkspaceFolder creates one new empty absolute directory',
    () async {
      final root = Directory.systemTemp.createTempSync('slh-new-workspace-');
      addTearDown(() => root.deleteSync(recursive: true));
      final target = '${root.path}${Platform.pathSeparator}new-project';
      expect(Directory(target).existsSync(), isFalse);
      await app.createWorkspaceFolder(target);
      expect(Directory(target).existsSync(), isTrue);
      expect(Directory(target).listSync(), isEmpty);
      await expectLater(
        app.createWorkspaceFolder(target),
        throwsA(isA<FormatException>()),
      );
      await expectLater(
        app.createWorkspaceFolder('relative/path'),
        throwsA(isA<FormatException>()),
      );
    },
  );
}
