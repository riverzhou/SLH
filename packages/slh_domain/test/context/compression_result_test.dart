import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

void main() {
  Message message(String id) =>
      Message(id: id, role: MessageRole.tool, content: 'tool output for $id');

  CompressionResult result({
    List<Message>? messages,
    bool wasCompressed = true,
    TokenCount? beforeTokens,
    TokenCount? afterTokens,
    String? summary,
  }) {
    return CompressionResult(
      messages: messages ?? [message('m-2')],
      wasCompressed: wasCompressed,
      beforeTokens: beforeTokens ?? TokenCount.localEstimate(100),
      afterTokens: afterTokens ?? TokenCount.localEstimate(40),
      summary: summary,
    );
  }

  group('CompressionResult', () {
    test('reports local before/after measurements and token delta', () {
      final compressed = result(summary: 'Current task state.');

      expect(compressed.wasCompressed, isTrue);
      expect(compressed.beforeTokens, TokenCount.localEstimate(100));
      expect(compressed.afterTokens, TokenCount.localEstimate(40));
      expect(compressed.tokenDelta, 60);
      expect(compressed.summary, 'Current task state.');
      expect(() => compressed.messages.clear(), throwsUnsupportedError);
    });

    test('models an unchanged history with a null summary', () {
      final unchanged = result(
        messages: [message('m-1'), message('m-2')],
        wasCompressed: false,
        beforeTokens: TokenCount.localEstimate(100),
        afterTokens: TokenCount.localEstimate(100),
      );

      expect(unchanged.wasCompressed, isFalse);
      expect(unchanged.summary, isNull);
      expect(unchanged.tokenDelta, 0);
      expect(unchanged.messages, hasLength(2));
    });

    test('rejects reported measurements and inconsistent summary state', () {
      expect(
        () => result(beforeTokens: TokenCount.providerReported(100)),
        throwsArgumentError,
      );
      expect(
        () => result(afterTokens: TokenCount.providerReported(40)),
        throwsArgumentError,
      );
      expect(() => result(summary: '  '), throwsArgumentError);
      expect(
        () => result(
          wasCompressed: false,
          beforeTokens: TokenCount.localEstimate(100),
          afterTokens: TokenCount.localEstimate(100),
          summary: 'Should not exist.',
        ),
        throwsArgumentError,
      );
    });
  });
}
