import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:slh_adapters/src/code/screenshot_artifact_tracker.dart';
import 'package:test/test.dart';

void main() {
  late Directory root;
  setUp(() {
    root = Directory.systemTemp.createTempSync('slh-screenshot-cleanup-');
  });
  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  File artifact(String name) =>
      File(p.join(root.path, name))..writeAsStringSync('not-a-real-png');

  test('successful cleanup tracking keeps its artifact', () {
    final tracker = ScreenshotArtifactTracker();
    final file = artifact('success.png');
    tracker.record(file.path);
    expect(file.existsSync(), isTrue);
    expect(tracker.isFailed, isFalse);
  });

  test('failed cleanup tracking removes pending and late artifacts', () {
    final tracker = ScreenshotArtifactTracker();
    final pending = artifact('pending.png');
    tracker.record(pending.path);
    tracker.markFailed();
    expect(tracker.isFailed, isTrue);
    expect(pending.existsSync(), isFalse);

    final late = artifact('late.png');
    tracker.record(late.path);
    expect(late.existsSync(), isFalse);

    // Missing paths and repeated failure marks are harmless.
    tracker.record(p.join(root.path, 'never-created.png'));
    tracker.markFailed();
    expect(root.listSync(), isEmpty);
  });
}
