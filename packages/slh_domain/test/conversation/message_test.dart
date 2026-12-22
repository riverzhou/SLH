import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

void main() {
  group('Message', () {
    test('is a value object with a caller-provided stable id', () {
      final message = Message(id: 'm-1', role: MessageRole.user, content: 'hi');

      expect(message.isUser, isTrue);
      expect(message.isAssistant, isFalse);
      expect(message.isTool, isFalse);
      expect(
        message,
        Message(id: 'm-1', role: MessageRole.user, content: 'hi'),
      );
      expect(
        message.hashCode,
        Message(id: 'm-1', role: MessageRole.user, content: 'hi').hashCode,
      );
    });

    test('keeps tool content verbatim for later context handling', () {
      final message = Message(
        id: 'm-2',
        role: MessageRole.tool,
        content: '  path/to/file.dart:12  \n',
      );

      expect(message.isTool, isTrue);
      expect(message.content, '  path/to/file.dart:12  \n');
    });

    test('rejects an empty or whitespace-only id', () {
      expect(
        () => Message(id: '', role: MessageRole.assistant, content: 'x'),
        throwsArgumentError,
      );
      expect(
        () => Message(id: '  ', role: MessageRole.assistant, content: 'x'),
        throwsArgumentError,
      );
    });

    test('user messages carry bounded raster images in value equality', () {
      final image = MessageImage.fromBytes(const [
        0xFF,
        0xD8,
        0xFF,
        0xE0,
        1,
      ], name: 'shot.jpg');
      final message = Message(
        id: 'm-image',
        role: MessageRole.user,
        content: 'Inspect this screenshot',
        images: [image],
      );
      final same = Message(
        id: 'm-image',
        role: MessageRole.user,
        content: 'Inspect this screenshot',
        images: [
          MessageImage.fromBytes(const [
            0xFF,
            0xD8,
            0xFF,
            0xE0,
            1,
          ], name: 'shot.jpg'),
        ],
      );

      expect(message.images, [image]);
      expect(message, same);
      expect(message.hashCode, same.hashCode);
      expect(
        message,
        isNot(
          Message(
            id: 'm-image',
            role: MessageRole.user,
            content: 'Inspect this screenshot',
            images: [
              MessageImage.fromBytes(const [
                0xFF,
                0xD8,
                0xFF,
                0xE0,
                2,
              ], name: 'shot.jpg'),
            ],
          ),
        ),
      );
      expect(message.toString(), contains('images: 1'));
      expect(() => message.images.add(image), throwsUnsupportedError);
    });

    test('allows ten user images and rejects more than the limit or non-user images', () {
      final image = MessageImage.fromBytes(const [
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
      ]);
      for (final role in [MessageRole.assistant, MessageRole.tool]) {
        expect(
          () =>
              Message(id: 'm-image', role: role, content: 'x', images: [image]),
          throwsArgumentError,
        );
      }
      expect(
        Message(
          id: 'm-ten',
          role: MessageRole.user,
          content: 'x',
          images: List.filled(MessageImage.maxImagesPerMessage, image),
        ).images,
        hasLength(10),
      );
      expect(
        () => Message(
          id: 'm-many',
          role: MessageRole.user,
          content: 'x',
          images: List.filled(MessageImage.maxImagesPerMessage + 1, image),
        ),
        throwsArgumentError,
      );
    });
  });
}
