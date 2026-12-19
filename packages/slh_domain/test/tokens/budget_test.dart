import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

void main() {
  group('Budget', () {
    test('reserves output and safety margin from the context window', () {
      final budget = Budget(
        contextWindow: 8192,
        maxOutputTokens: 1024,
        safetyMarginTokens: 128,
      );

      expect(budget.availablePromptTokens, 7040);
      expect(
        budget,
        Budget(
          contextWindow: 8192,
          maxOutputTokens: 1024,
          safetyMarginTokens: 128,
        ),
      );
    });

    test('allows a zero output reservation when prompt room remains', () {
      final budget = Budget(contextWindow: 512, maxOutputTokens: 0);

      expect(budget.availablePromptTokens, 512);
    });

    test('rejects invalid windows and reservations', () {
      expect(
        () => Budget(contextWindow: 0, maxOutputTokens: 0),
        throwsArgumentError,
      );
      expect(
        () => Budget(contextWindow: 128, maxOutputTokens: -1),
        throwsArgumentError,
      );
      expect(
        () => Budget(
          contextWindow: 128,
          maxOutputTokens: 1,
          safetyMarginTokens: -1,
        ),
        throwsArgumentError,
      );
      expect(
        () => Budget(
          contextWindow: 128,
          maxOutputTokens: 100,
          safetyMarginTokens: 28,
        ),
        throwsArgumentError,
      );
    });
  });
}
