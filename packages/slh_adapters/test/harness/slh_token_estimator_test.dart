import 'package:slh_adapters/src/harness/slh_token_estimator.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

void main() {
  group('SlhTokenEstimator', () {
    test('is deterministic, local-only, and transparently coarse', () {
      const estimator = SlhTokenEstimator();

      expect(estimator.countTokens(''), TokenCount.zero);
      expect(estimator.countTokens('abcd'), TokenCount.localEstimate(1));
      expect(estimator.countTokens('abcde'), TokenCount.localEstimate(2));
      expect(estimator.countTokens('你好'), TokenCount.localEstimate(2));
      expect(estimator.countTokens('Hi, 你好!'), TokenCount.localEstimate(5));
      expect(estimator.countTokens('abcd\n1234'), TokenCount.localEstimate(2));
      expect(estimator.countTokens('abc'), estimator.countTokens('abc'));
      expect(estimator.countTokens('abc').isLocalEstimate, isTrue);
    });

    test('adds a fixed framing allowance per message', () {
      const estimator = SlhTokenEstimator();
      final messages = [
        Message(id: 'm-1', role: MessageRole.user, content: 'abcd'),
        Message(id: 'm-2', role: MessageRole.assistant, content: ''),
      ];

      expect(estimator.countMessages(messages), TokenCount.localEstimate(9));
      expect(
        estimator.countPrompt(systemPrompt: 'abcd', messages: [messages.last]),
        TokenCount.localEstimate(5),
      );
      expect(estimator.countMessages(const []), TokenCount.zero);
    });

    test('charges a fixed coarse allowance for every image', () {
      const estimator = SlhTokenEstimator();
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
      final message = Message(
        id: 'm-image',
        role: MessageRole.user,
        content: 'abcd',
        images: [image, image],
      );

      expect(
        estimator.countMessages([message]),
        TokenCount.localEstimate(4 + 1 + 2 * 1200),
      );
      expect(estimator.countMessages([message]).isLocalEstimate, isTrue);
    });
  });
}
