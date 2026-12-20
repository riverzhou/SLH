import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:slh_app/src/cli_image_loader.dart';
import 'package:slh_domain/slh_domain.dart';

void main() {
  late Directory temp;
  final png = <int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3];

  setUp(() {
    temp = Directory.systemTemp.createTempSync('slh-image-loader-');
    File('${temp.path}/screen.png').writeAsBytesSync(png);
  });
  tearDown(() {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  test('loads one or several explicit image paths with safe names', () {
    final images = loadMessageImages([
      '${temp.path}/screen.png',
      '${temp.path}/screen.png',
    ]);

    expect(images, hasLength(2));
    expect(images.first.mediaType, 'image/png');
    expect(images.first.name, 'screen.png');
    expect(images.first.bytes, orderedEquals(png));
  });

  test('rejects missing, unsupported, too many and oversized images', () {
    expect(
      () => loadMessageImages(['${temp.path}/missing.png']),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('图片不存在'),
        ),
      ),
    );
    final text = File('${temp.path}/text.txt')..writeAsStringSync('not image');
    expect(
      () => loadMessageImages([text.path]),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('不支持的图片'),
        ),
      ),
    );
    expect(
      () => loadMessageImages(
        List.filled(
          MessageImage.maxImagesPerMessage + 1,
          '${temp.path}/screen.png',
        ),
      ),
      throwsFormatException,
    );
    final oversized = File('${temp.path}/huge.png')
      ..writeAsBytesSync([
        ...png,
        ...List<int>.filled(MessageImage.maxBytes, 0),
      ]);
    expect(
      () => loadMessageImages([oversized.path]),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('MiB'),
        ),
      ),
    );
  });
}
