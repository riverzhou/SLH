import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

void main() {
  Message message(String id, [String content = 'hello']) {
    return Message(id: id, role: MessageRole.user, content: content);
  }

  group('SessionState', () {
    test('defensively copies history and reports emptiness honestly', () {
      final history = [message('m-1')];
      final session = SessionState(id: 's-1', history: history);
      history.add(message('m-2'));

      expect(session.history, hasLength(1));
      expect(() => session.history.add(message('m-3')), throwsUnsupportedError);
      expect(session.isEmpty, isFalse);
      expect(SessionState(id: 's-empty').isEmpty, isTrue);
    });

    test('copyWith supports replacing history and clearing a summary', () {
      final original = SessionState(
        id: 's-1',
        history: [message('m-1')],
        rollingSummary: 'Earlier decisions.',
      );

      final updated = original.copyWith(
        history: [message('m-2')],
        rollingSummary: 'New summary.',
      );
      final cleared = original.copyWith(clearRollingSummary: true);

      expect(updated.history.single.id, 'm-2');
      expect(updated.rollingSummary, 'New summary.');
      expect(original.history.single.id, 'm-1');
      expect(original.rollingSummary, 'Earlier decisions.');
      expect(cleared.rollingSummary, isNull);
    });

    test('rejects invalid ids, blank summaries, and duplicate message ids', () {
      expect(() => SessionState(id: ''), throwsArgumentError);
      expect(
        () => SessionState(id: 's-1', rollingSummary: '  '),
        throwsArgumentError,
      );
      expect(
        () =>
            SessionState(id: 's-1', history: [message('m-1'), message('m-1')]),
        throwsArgumentError,
      );
    });
  });
}
