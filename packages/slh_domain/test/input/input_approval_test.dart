import 'dart:async';

import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

SlhInputApprovalRequest _request([String action = 'click #go']) {
  return SlhInputApprovalRequest(
    toolName: 'browser_interact',
    target: 'http://127.0.0.1/test',
    actions: [action],
  );
}

void main() {
  test(
    'broker fails closed without a surface and is single-use per request',
    () async {
      final broker = SlhInputApprovalBroker();
      expect((await broker.request(_request())).reason, 'no_approval_surface');
      var calls = 0;
      Future<SlhInputApprovalDecision> handler(
        SlhInputApprovalRequest request,
        CancelToken? cancel,
      ) async {
        calls++;
        expect(request.toolName, 'browser_interact');
        return const SlhInputApprovalDecision.approved();
      }

      broker.setHandler(handler);
      expect(broker.hasHandler, isTrue);
      final approved = await broker.request(_request());
      expect(approved.approved, isTrue);
      expect(calls, 1);
      expect((await broker.request(_request('press Tab'))).approved, isTrue);
      expect(calls, 2);
      broker.clearHandler(handler);
      expect(broker.hasHandler, isFalse);
      expect((await broker.request(_request())).reason, 'no_approval_surface');
      expect(calls, 2);
    },
  );

  test(
    'broker denies cancelled, overlapping, throwing and disposed requests',
    () async {
      final broker = SlhInputApprovalBroker();
      final pending = Completer<SlhInputApprovalDecision>();
      var calls = 0;
      Future<SlhInputApprovalDecision> handler(
        SlhInputApprovalRequest request,
        CancelToken? cancel,
      ) {
        calls++;
        return pending.future;
      }

      broker.setHandler(handler);
      final first = broker.request(_request());
      await Future<void>.delayed(Duration.zero);
      expect(broker.isActive, isTrue);
      final overlap = await broker.request(_request('fill #x'));
      expect(overlap.approved, isFalse);
      expect(overlap.reason, 'approval_in_progress');
      expect(calls, 1);
      pending.complete(const SlhInputApprovalDecision.denied('denied by user'));
      final denied = await first;
      expect(denied.approved, isFalse);
      expect(denied.reason, 'denied by user');
      expect(broker.isActive, isFalse);

      final cancelled = CancelToken()..cancel();
      expect(
        (await broker.request(_request(), cancel: cancelled)).reason,
        'cancelled',
      );
      expect(calls, 1);

      broker.setHandler((request, cancel) async {
        throw StateError('surface failed');
      });
      expect((await broker.request(_request())).reason, 'approval_failed');
      expect(broker.isActive, isFalse);

      broker.dispose();
      expect((await broker.request(_request())).reason, 'broker_disposed');
    },
  );

  test(
    'broker fails closed when disposed or cancelled while approval is pending',
    () async {
      final disposedBroker = SlhInputApprovalBroker();
      final disposedPending = Completer<SlhInputApprovalDecision>();
      disposedBroker.setHandler((request, cancel) => disposedPending.future);
      final disposedRequest = disposedBroker.request(_request());
      await Future<void>.delayed(Duration.zero);
      expect(disposedBroker.isActive, isTrue);
      disposedBroker.dispose();
      disposedPending.complete(const SlhInputApprovalDecision.approved());
      final disposedDecision = await disposedRequest;
      expect(disposedDecision.approved, isFalse);
      expect(disposedDecision.reason, 'broker_disposed');
      expect(disposedBroker.isActive, isFalse);
      expect(
        (await disposedBroker.request(_request())).reason,
        'broker_disposed',
      );

      final cancelledBroker = SlhInputApprovalBroker();
      final cancelledPending = Completer<SlhInputApprovalDecision>();
      cancelledBroker.setHandler((request, cancel) => cancelledPending.future);
      final cancel = CancelToken();
      final cancelledRequest = cancelledBroker.request(
        _request(),
        cancel: cancel,
      );
      await Future<void>.delayed(Duration.zero);
      expect(cancelledBroker.isActive, isTrue);
      cancel.cancel();
      cancelledPending.complete(const SlhInputApprovalDecision.approved());
      final cancelledDecision = await cancelledRequest;
      expect(cancelledDecision.approved, isFalse);
      expect(cancelledDecision.reason, 'cancelled');
      expect(cancelledBroker.isActive, isFalse);
    },
  );

  test(
    'broker rejects a late approval after its surface handler is cleared',
    () async {
      final broker = SlhInputApprovalBroker();
      final pending = Completer<SlhInputApprovalDecision>();
      Future<SlhInputApprovalDecision> handler(
        SlhInputApprovalRequest request,
        CancelToken? cancel,
      ) => pending.future;
      broker.setHandler(handler);
      final request = broker.request(_request());
      await Future<void>.delayed(Duration.zero);
      expect(broker.isActive, isTrue);
      broker.clearHandler(handler);
      pending.complete(const SlhInputApprovalDecision.approved());
      final decision = await request;
      expect(decision.approved, isFalse);
      expect(decision.reason, 'approval_surface_closed');
      expect(broker.isActive, isFalse);
      expect(broker.hasHandler, isFalse);
    },
  );

  test(
    'approval requests reject empty, control or unbounded display fields',
    () {
      void rejects(
        String toolName,
        String target,
        List<String> actions,
        String reason,
      ) {
        expect(
          () => SlhInputApprovalRequest(
            toolName: toolName,
            target: target,
            actions: actions,
          ),
          throwsArgumentError,
          reason: reason,
        );
      }

      const validTarget = 'http://127.0.0.1/test';
      const validActions = ['press Tab'];
      rejects('', validTarget, validActions, 'empty toolName');
      rejects('bad tool', validTarget, validActions, 'toolName whitespace');
      rejects('tool', '', validActions, 'empty target');
      rejects('tool', '   ', validActions, 'blank target');
      rejects('tool', 'line1\nline2', validActions, 'target newline');
      rejects('tool', 'x' * 4097, validActions, 'target too long');
      rejects('tool', validTarget, const [], 'no actions');
      rejects(
        'tool',
        validTarget,
        List.filled(33, 'press Tab'),
        'too many actions',
      );
      rejects('tool', validTarget, const [''], 'empty action');
      rejects('tool', validTarget, const ['click\u0007'], 'action control');
      rejects('tool', validTarget, ['x' * 4097], 'action too long');
      rejects(
        'tool',
        validTarget,
        List.filled(5, 'x' * 4000),
        'total plan too long',
      );
      // Valid boundary values remain accepted and immutable.
      final request = SlhInputApprovalRequest(
        toolName: 'browser_interact',
        target: validTarget,
        actions: List.filled(32, 'press Tab'),
      );
      expect(request.actions, hasLength(32));
      expect(() => request.actions.add('extra'), throwsUnsupportedError);
    },
  );
}
