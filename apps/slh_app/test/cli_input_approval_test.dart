import 'package:flutter_test/flutter_test.dart';
import 'package:slh_app/src/cli_input_approval.dart';
import 'package:slh_domain/slh_domain.dart';

void main() {
  SlhInputApprovalRequest request() => SlhInputApprovalRequest(
    toolName: 'browser_interact',
    target: 'http://127.0.0.1/test',
    actions: const ['click selector="#go"'],
  );

  test('CLI approval accepts only explicit yes-like answers', () async {
    for (final answer in ['y', 'Y', 'yes', '批准', '同意', ' yes ']) {
      final written = <String>[];
      final decision = await promptCliInputApproval(
        request(),
        readLine: () => answer,
        write: written.add,
      );
      expect(decision.approved, isTrue, reason: answer);
      expect(written.join('\n'), contains('browser_interact'));
      expect(written.join('\n'), contains('click selector="#go"'));
      expect(written.join('\n'), contains('尚未执行'));
    }
  });

  test('CLI approval denies non-yes answers, EOF and cancellation', () async {
    for (final answer in ['n', 'no', '', 'ok', '1', 'yes please']) {
      final decision = await promptCliInputApproval(
        request(),
        readLine: () => answer,
        write: (_) {},
      );
      expect(decision.approved, isFalse, reason: answer);
      expect(decision.reason, 'denied by user');
    }
    final eof = await promptCliInputApproval(
      request(),
      readLine: () => null,
      write: (_) {},
    );
    expect(eof.reason, 'input_closed');
    var asked = false;
    final cancelled = CancelToken()..cancel();
    final noPrompt = await promptCliInputApproval(
      request(),
      readLine: () {
        asked = true;
        return 'y';
      },
      write: (_) {},
      cancel: cancelled,
    );
    expect(noPrompt.reason, 'cancelled');
    expect(asked, isFalse);
  });
}
