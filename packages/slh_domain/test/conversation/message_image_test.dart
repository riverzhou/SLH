import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

void main() {
  const png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3];
  const jpeg = [0xFF, 0xD8, 0xFF, 0xE0, 1, 2];
  const gif87 = [0x47, 0x49, 0x46, 0x38, 0x37, 0x61, 1];
  const gif89 = [0x47, 0x49, 0x46, 0x38, 0x39, 0x61, 1];
  const webp = [0x52, 0x49, 0x46, 0x46, 0, 0, 0, 0, 0x57, 0x45, 0x42, 0x50, 1];

  group('MessageImage', () {
    test('detects supported raster media types from bytes', () {
      expect(MessageImage.fromBytes(png).mediaType, 'image/png');
      expect(MessageImage.fromBytes(jpeg).mediaType, 'image/jpeg');
      expect(MessageImage.fromBytes(gif87).mediaType, 'image/gif');
      expect(MessageImage.fromBytes(gif89).mediaType, 'image/gif');
      expect(MessageImage.fromBytes(webp).mediaType, 'image/webp');
    });

    test('is immutable, value-equal and keeps an optional safe name', () {
      final source = List<int>.of(png);
      final image = MessageImage.fromBytes(source, name: ' screen.png ');
      source[0] = 0;
      expect(image.mediaType, 'image/png');
      expect(image.name, 'screen.png');
      expect(image.bytes.first, 0x89);
      expect(image, MessageImage.fromBytes(png, name: 'screen.png'));
      expect(
        image.hashCode,
        MessageImage.fromBytes(png, name: 'screen.png').hashCode,
      );
      expect(image, isNot(MessageImage.fromBytes(png, name: 'other.png')));
      expect(() => image.bytes[0] = 0, throwsUnsupportedError);
    });

    test('rejects empty, unknown, SVG and oversized image data', () {
      expect(() => MessageImage.fromBytes(const []), throwsArgumentError);
      expect(
        () => MessageImage.fromBytes('<svg></svg>'.codeUnits),
        throwsArgumentError,
      );
      expect(
        () => MessageImage.fromBytes([
          0x89,
          0x50,
          0x4E,
          0x47,
          0x0D,
          0x0A,
          0x1A,
          0x0A,
          ...List<int>.filled(MessageImage.maxBytes, 0),
        ]),
        throwsArgumentError,
      );
      expect(
        () => MessageImage.fromBytes(png, name: 'bad\nname.png'),
        throwsArgumentError,
      );
      expect(
        () => MessageImage.fromBytes(png, name: 'x' * 256),
        throwsArgumentError,
      );
    });
  });
}
