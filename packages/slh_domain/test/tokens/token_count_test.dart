import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

void main() {
  group('TokenCount', () {
    test('keeps the value and its provenance', () {
      final local = TokenCount.localEstimate(10);
      final reported = TokenCount.providerReported(10);

      expect(local.value, 10);
      expect(local.source, TokenCountSource.localEstimate);
      expect(local.isLocalEstimate, isTrue);
      expect(local.isProviderReported, isFalse);
      expect(reported.source, TokenCountSource.providerReported);
      expect(reported.isProviderReported, isTrue);
      expect(TokenCount.zero.value, 0);
      expect(TokenCount.zero.isLocalEstimate, isTrue);
    });

    test('equality includes the source', () {
      final local = TokenCount.localEstimate(10);

      expect(local, TokenCount.localEstimate(10));
      expect(local.hashCode, TokenCount.localEstimate(10).hashCode);
      expect(local, isNot(TokenCount.providerReported(10)));
    });

    test('rejects negative counts for both sources', () {
      expect(() => TokenCount.localEstimate(-1), throwsArgumentError);
      expect(() => TokenCount.providerReported(-1), throwsArgumentError);
    });
  });
}
