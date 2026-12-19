import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

void main() {
  group('Usage', () {
    test('keeps local estimates and unknown cache usage distinct', () {
      final usage = Usage(
        promptTokens: TokenCount.localEstimate(100),
        completionTokens: TokenCount.localEstimate(20),
      );

      expect(usage.promptTokens.value, 100);
      expect(usage.completionTokens.value, 20);
      expect(usage.cachedPromptTokens, isNull);
      expect(usage.hasProviderReportedPrompt, isFalse);
    });

    test('allows provider-reported cached prompt tokens', () {
      final usage = Usage(
        promptTokens: TokenCount.providerReported(100),
        completionTokens: TokenCount.providerReported(20),
        cachedPromptTokens: TokenCount.providerReported(40),
      );

      expect(usage.cachedPromptTokens?.value, 40);
      expect(usage.hasProviderReportedPrompt, isTrue);
      expect(
        usage,
        Usage(
          promptTokens: TokenCount.providerReported(100),
          completionTokens: TokenCount.providerReported(20),
          cachedPromptTokens: TokenCount.providerReported(40),
        ),
      );
    });

    test('rejects cache counts that mix sources or exceed prompt tokens', () {
      expect(
        () => Usage(
          promptTokens: TokenCount.localEstimate(100),
          completionTokens: TokenCount.localEstimate(20),
          cachedPromptTokens: TokenCount.providerReported(40),
        ),
        throwsArgumentError,
      );
      expect(
        () => Usage(
          promptTokens: TokenCount.providerReported(100),
          completionTokens: TokenCount.providerReported(20),
          cachedPromptTokens: TokenCount.localEstimate(40),
        ),
        throwsArgumentError,
      );
      expect(
        () => Usage(
          promptTokens: TokenCount.providerReported(100),
          completionTokens: TokenCount.providerReported(20),
          cachedPromptTokens: TokenCount.providerReported(101),
        ),
        throwsArgumentError,
      );
    });
  });
}
