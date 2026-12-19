import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

void main() {
  group('CancelToken', () {
    test('notifies listeners once and completes whenCancelled', () async {
      final token = CancelToken();
      var calls = 0;
      token.addListener(() => calls += 1);

      token.cancel();
      token.cancel();
      await token.whenCancelled;

      expect(token.isCancelled, isTrue);
      expect(calls, 1);
    });

    test('calls a listener added after cancellation immediately', () {
      final token = CancelToken()..cancel();
      var calls = 0;

      token.addListener(() => calls += 1);

      expect(calls, 1);
      expect(token.isCancelled, isTrue);
    });

    test('stops notifying a listener that was removed before cancel', () {
      final token = CancelToken();
      var calls = 0;
      void listener() => calls += 1;
      token.addListener(listener);
      token.removeListener(listener);

      token.cancel();

      expect(calls, 0);
    });
  });
}
