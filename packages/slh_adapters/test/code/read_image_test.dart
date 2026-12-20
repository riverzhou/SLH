import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:test/test.dart';

void main() {
  late Directory workspace;
  final png = <int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3, 4];

  setUp(() {
    workspace = Directory.systemTemp.createTempSync('slh-read-image-');
    File('${workspace.path}/shot.png').writeAsBytesSync(png);
    File('${workspace.path}/notes.txt').writeAsStringSync('not an image');
  });
  tearDown(() {
    if (workspace.existsSync()) workspace.deleteSync(recursive: true);
  });

  SlhAgentTool tool(String name) =>
      createReadOnlyWorkspaceTools(workspace.path)
          .firstWhere((tool) => tool.spec.name == name);

  test(
    'read_image returns bounded metadata and the original image bytes',
    () async {
      final read = tool('read_image');
      expect(read.spec.readOnly, isTrue);
      final result = await read.call({'path': 'shot.png'});

      expect(result.isError, isFalse, reason: result.text);
      expect(result.images, hasLength(1));
      final image = result.images.single;
      expect(image.mediaType, 'image/png');
      expect(image.name, 'shot.png');
      expect(image.bytes, orderedEquals(png));
      expect(result.text, contains('shot.png · image/png'));
      expect(result.text, contains('bytes: ${png.length}'));
      expect(result.text, contains('sha256: ${sha256.convert(png)}'));
      expect(result.text, contains('read-only'));
    },
  );

  test(
    'read_image rejects non-images, missing paths, directories and escapes',
    () async {
      final read = tool('read_image');

      final textFile = await read.call({'path': 'notes.txt'});
      expect(textFile.isError, isTrue);
      expect(textFile.text, contains('Unsupported image bytes'));
      expect(textFile.images, isEmpty);

      final missing = await read.call({'path': 'missing.png'});
      expect(missing.isError, isTrue);
      expect(missing.text, contains('does not exist'));

      final directory = await read.call({'path': 'missing.png/..'});
      expect(directory.isError, isTrue);
      expect(directory.images, isEmpty);

      final escape = await read.call({'path': '../outside.png'});
      expect(escape.isError, isTrue);
      expect(escape.text, contains('outside the workspace'));
      expect(escape.images, isEmpty);
    },
  );

  test('read_image is in both read-only and coding tool sets', () {
    expect(
      createReadOnlyWorkspaceTools(workspace.path).map((t) => t.spec.name),
      contains('read_image'),
    );
    expect(
      createCodingWorkspaceTools(workspace.path).map((t) => t.spec.name),
      contains('read_image'),
    );
  });
}
