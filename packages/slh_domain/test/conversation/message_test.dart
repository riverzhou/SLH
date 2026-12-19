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
  });
}
