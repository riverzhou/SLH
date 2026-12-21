import 'dart:async';

import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

CapabilityManifest _manifest({
  String id = 'activation.sample',
  int version = 1,
  List<CapabilityScope> scopes = const [CapabilityScope.session],
}) => CapabilityManifest(
  id: id,
  displayName: 'Activation sample',
  version: version,
  kind: CapabilityKind.custom,
  description: 'Declaration only.',
  allowedScopes: scopes,
  requiredPermissions: const ['read:fixture'],
  maxPromptTokens: 100,
  maxToolSchemaTokens: 50,
  maxPerTurnCalls: 2,
  maxConcurrentCalls: 1,
  maxOutputTokens: 200,
);

void main() {
  test(
    'activation requires approval and returns a non-forgeable session lease',
    () async {
      final broker = SlhInputApprovalBroker();
      final gate = CapabilityActivationGate(approvalBroker: broker);
      addTearDown(gate.dispose);
      addTearDown(broker.dispose);
      final requests = <SlhInputApprovalRequest>[];
      broker.setHandler((request, cancel) async {
        requests.add(request);
        return const SlhInputApprovalDecision.approved();
      });

      final lease = await gate.activate(_manifest());
      expect(lease, isNotNull);
      expect(gate.isActive(lease), isTrue);
      expect(requests, hasLength(1));
      expect(requests.single.toolName, 'capability_activate');
      expect(requests.single.target, 'activation.sample@v1');
      expect(requests.single.actions.join('\n'), contains('read:fixture'));
      expect(requests.single.actions.join('\n'), contains('session'));
      expect(
        requests.single.actions.join('\n'),
        contains('does not execute plugin code'),
      );

      final same = await gate.activate(_manifest());
      expect(identical(same, lease), isTrue);
      expect(requests, hasLength(1));
      expect(await gate.activate(_manifest(version: 2)), isNull);
      expect(requests, hasLength(1));
      expect(gate.isActive(lease), isTrue);

      gate.revoke('activation.sample');
      expect(gate.isActive(lease), isFalse);
      final renewed = await gate.activate(_manifest());
      expect(renewed, isNotNull);
      expect(identical(renewed, lease), isFalse);
      expect(requests, hasLength(2));
      expect(gate.isActive(lease), isFalse);
      expect(gate.isActive(renewed), isTrue);
    },
  );

  test('activation fails closed for no surface denial cancel and unsupported scope', () async {
    final broker = SlhInputApprovalBroker();
    final gate = CapabilityActivationGate(approvalBroker: broker);
    addTearDown(gate.dispose);
    addTearDown(broker.dispose);
    expect(await gate.activate(_manifest()), isNull);
    expect(gate.isActive(null), isFalse);

    var calls = 0;
    broker.setHandler((request, cancel) async {
      calls++;
      return const SlhInputApprovalDecision.denied('test-denied');
    });
    expect(await gate.activate(_manifest()), isNull);
    expect(calls, 1);
    final cancelled = CancelToken()..cancel();
    expect(await gate.activate(_manifest(), cancel: cancelled), isNull);
    expect(calls, 1);
    final taskOnly = _manifest(scopes: const [CapabilityScope.task]);
    expect(await gate.activate(taskOnly), isNull);
    expect(calls, 1);
  });

  test(
    'task scope needs task approval and cannot reuse a session lease',
    () async {
      final broker = SlhInputApprovalBroker();
      final gate = CapabilityActivationGate(approvalBroker: broker);
      addTearDown(gate.dispose);
      addTearDown(broker.dispose);
      var calls = 0;
      final requests = <SlhInputApprovalRequest>[];
      broker.setHandler((request, cancel) async {
        calls++;
        requests.add(request);
        return const SlhInputApprovalDecision.approved();
      });
      final manifest = _manifest(
        scopes: const [CapabilityScope.session, CapabilityScope.task],
      );
      expect(
        await gate.activate(manifest, scope: CapabilityScope.global),
        isNull,
      );
      expect(calls, 0);
      final taskLease = await gate.activate(
        manifest,
        scope: CapabilityScope.task,
      );
      expect(taskLease, isNotNull);
      expect(taskLease!.scope, CapabilityScope.task);
      expect(calls, 1);
      expect(
        requests.single.actions.join('\n'),
        contains('for this task only'),
      );
      expect(
        requests.single.actions.join('\n'),
        contains('in-memory task lease'),
      );
      expect(await gate.activate(manifest), isNull);
      expect(calls, 1);
      expect(gate.isActive(taskLease), isTrue);
      gate.revoke(manifest.id);
      expect(gate.isActive(taskLease), isFalse);
      final sessionLease = await gate.activate(manifest);
      expect(sessionLease, isNotNull);
      expect(sessionLease!.scope, CapabilityScope.session);
      expect(calls, 2);
    },
  );

  test(
    'overlapping activation approvals cannot create concurrent leases',
    () async {
      final broker = SlhInputApprovalBroker();
      final gate = CapabilityActivationGate(approvalBroker: broker);
      addTearDown(gate.dispose);
      addTearDown(broker.dispose);
      final pending = Completer<SlhInputApprovalDecision>();
      final targets = <String>[];
      broker.setHandler((request, cancel) {
        targets.add(request.target);
        return pending.future;
      });
      final first = gate.activate(_manifest());
      await Future<void>.delayed(Duration.zero);
      final second = await gate.activate(_manifest(id: 'activation.other'));
      expect(second, isNull);
      expect(targets, ['activation.sample@v1']);
      pending.complete(const SlhInputApprovalDecision.approved());
      final lease = await first;
      expect(lease, isNotNull);
      expect(gate.isActive(lease), isTrue);
      expect(targets, hasLength(1));
      gate.revokeAll();
      expect(gate.isActive(lease), isFalse);
    },
  );

  test('disposal during a pending approval discards the late lease', () async {
    final broker = SlhInputApprovalBroker();
    final gate = CapabilityActivationGate(approvalBroker: broker);
    final pending = Completer<SlhInputApprovalDecision>();
    broker.setHandler((request, cancel) => pending.future);
    final activation = gate.activate(_manifest());
    await Future<void>.delayed(Duration.zero);
    gate.dispose();
    pending.complete(const SlhInputApprovalDecision.approved());
    final lease = await activation;
    expect(lease, isNull);
    expect(gate.isActive(lease), isFalse);
    broker.dispose();
  });
}
