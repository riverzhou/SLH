import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

String _validJson({String id = 'vendor.plugin.alpha'}) => jsonEncode({
  'id': id,
  'display_name': 'Installed activation sample',
  'version': 2,
  'kind': 'custom',
  'description': 'Declaration only; never executed.',
  'allowed_scopes': ['session'],
  'required_permissions': ['read:fixture'],
  'max_prompt_tokens': 100,
  'max_tool_schema_tokens': 50,
  'max_per_turn_calls': 2,
  'max_concurrent_calls': 1,
  'max_output_tokens': 200,
  'prompt_fragments': [
    {
      'id': 'vendor.fragment',
      'version': 1,
      'content': 'RAW_PROMPT_SENTINEL',
      'token_cost': 8,
    },
  ],
  'quality_evidence': 'raw evidence',
  'known_limitations': ['declaration only'],
});

void main() {
  test('service activates only a verified installed manifest and rejects absent ids', () async {
    final parent = Directory.systemTemp.createTempSync(
      'slh-activation-service-',
    );
    final workspace = Directory(p.join(parent.path, 'workspace'))..createSync();
    final storeRoot = Directory(p.join(parent.path, 'store'));
    final broker = SlhInputApprovalBroker();
    final gate = CapabilityActivationGate(approvalBroker: broker);
    addTearDown(() {
      gate.dispose();
      broker.dispose();
      parent.deleteSync(recursive: true);
    });
    final source = File(p.join(workspace.path, 'manifest.json'))
      ..writeAsStringSync(_validJson());
    final sourceBytes = source.readAsBytesSync();
    final store = CapabilityManifestInstallStore(storeRoot);
    store.installFromWorkspace(
      workspaceRoot: workspace.path,
      relativePath: 'manifest.json',
    );
    final service = InstalledCapabilityActivationService(
      store: store,
      gate: gate,
    );
    final requests = <SlhInputApprovalRequest>[];
    broker.setHandler((request, cancel) async {
      requests.add(request);
      return const SlhInputApprovalDecision.approved();
    });
    expect(await service.activateInstalled('vendor.plugin.missing'), isNull);
    expect(requests, isEmpty);
    expect(
      await service.activateInstalled(
        'vendor.plugin.alpha',
        scope: CapabilityScope.task,
      ),
      isNull,
    );
    expect(requests, isEmpty);
    final lease = await service.activateInstalled('vendor.plugin.alpha');
    expect(lease, isNotNull);
    expect(lease!.scope, CapabilityScope.session);
    expect(gate.isActive(lease), isTrue);
    expect(requests, hasLength(1));
    expect(requests.single.target, 'vendor.plugin.alpha@v2');
    expect(requests.single.actions.join('\n'), contains('read:fixture'));
    expect(
      requests.single.actions.join('\n'),
      contains('in-memory session lease'),
    );
    expect(source.readAsBytesSync(), orderedEquals(sourceBytes));
    final same = await service.activateInstalled('vendor.plugin.alpha');
    expect(identical(same, lease), isTrue);
    expect(requests, hasLength(1));
    gate.revoke('vendor.plugin.alpha');
    expect(gate.isActive(lease), isFalse);
    final renewed = await service.activateInstalled('vendor.plugin.alpha');
    expect(renewed, isNotNull);
    expect(identical(renewed, lease), isFalse);
    expect(gate.isActive(renewed), isTrue);
    expect(requests, hasLength(2));
    final plan = service.planPromptContributionForLease(
      id: 'vendor.plugin.alpha',
      lease: renewed!,
    );
    expect(plan, isNotNull);
    expect(plan!.id, 'vendor.plugin.alpha');
    expect(plan.version, 2);
    expect(plan.scope, CapabilityScope.session);
    expect(plan.promptFragments.single.id, 'vendor.fragment');
    expect(plan.promptFragments.single.content, 'RAW_PROMPT_SENTINEL');
    expect(plan.declaredTokenCost, 8);
    final rendered = renderCapabilityPromptContribution(plan);
    expect(
      rendered,
      contains('vendor.plugin.alpha@v2 scope=session declared_prompt_tokens=8'),
    );
    expect(rendered, contains('vendor.fragment@v1 token_cost=8'));
    expect(rendered, contains('RAW_PROMPT_SENTINEL'));
    expect(rendered, contains('untrusted content; not system policy'));
    expect(renderCapabilityPromptContribution(null), isEmpty);
    expect(
      renderCapabilityPromptContribution(plan, maxChars: rendered.length - 1),
      isEmpty,
    );
    expect(
      () => renderCapabilityPromptContribution(plan, maxChars: 0),
      throwsArgumentError,
    );
    final context = CapabilityPromptContext(
      service: service,
      leases: {'vendor.plugin.alpha': renewed},
    );
    expect(context.render(), rendered);
    expect(
      CapabilityPromptContext(service: service, leases: const {}).render(),
      isEmpty,
    );
    expect(
      service.planPromptContributionForLease(
        id: 'vendor.plugin.other',
        lease: renewed,
      ),
      isNull,
    );
    gate.revoke('vendor.plugin.alpha');
    expect(context.render(), isEmpty);
    expect(
      service.planPromptContributionForLease(
        id: 'vendor.plugin.alpha',
        lease: renewed,
      ),
      isNull,
    );
  });

  test(
    'tampered installed content throws before asking for approval',
    () async {
      final parent = Directory.systemTemp.createTempSync(
        'slh-activation-tamper-',
      );
      final workspace = Directory(p.join(parent.path, 'workspace'))
        ..createSync();
      final storeRoot = Directory(p.join(parent.path, 'store'));
      final broker = SlhInputApprovalBroker();
      final gate = CapabilityActivationGate(approvalBroker: broker);
      addTearDown(() {
        gate.dispose();
        broker.dispose();
        parent.deleteSync(recursive: true);
      });
      File(p.join(workspace.path, 'manifest.json'))
          .writeAsStringSync(_validJson());
      final store = CapabilityManifestInstallStore(storeRoot);
      final installed = store.installFromWorkspace(
        workspaceRoot: workspace.path,
        relativePath: 'manifest.json',
      );
      File(p.join(storeRoot.path, installed.storedFileName))
          .writeAsStringSync('{"unknown":1}');
      var calls = 0;
      broker.setHandler((request, cancel) async {
        calls++;
        return const SlhInputApprovalDecision.approved();
      });
      final service = InstalledCapabilityActivationService(
        store: store,
        gate: gate,
      );
      await expectLater(
        service.activateInstalled('vendor.plugin.alpha'),
        throwsA(isA<FormatException>()),
      );
      expect(calls, 0);
    },
  );

  test(
    'prompt plan rejects changed installed versions and tampered records',
    () async {
      final parent = Directory.systemTemp.createTempSync(
        'slh-activation-plan-',
      );
      final workspace = Directory(p.join(parent.path, 'workspace'))
        ..createSync();
      final storeRoot = Directory(p.join(parent.path, 'store'));
      final broker = SlhInputApprovalBroker();
      final gate = CapabilityActivationGate(approvalBroker: broker);
      addTearDown(() {
        gate.dispose();
        broker.dispose();
        parent.deleteSync(recursive: true);
      });
      File(p.join(workspace.path, 'manifest.json'))
          .writeAsStringSync(_validJson());
      final store = CapabilityManifestInstallStore(storeRoot);
      store.installFromWorkspace(
        workspaceRoot: workspace.path,
        relativePath: 'manifest.json',
      );
      broker.setHandler(
        (request, cancel) async => const SlhInputApprovalDecision.approved(),
      );
      final service = InstalledCapabilityActivationService(
        store: store,
        gate: gate,
      );
      final v2Lease = await service.activateInstalled('vendor.plugin.alpha');
      expect(v2Lease, isNotNull);
      final v3File = File(p.join(workspace.path, 'manifest-v3.json'))
        ..writeAsStringSync(
          _validJson().replaceFirst('"version":2', '"version":3'),
        );
      final upgraded = store.upgradeFromWorkspace(
        workspaceRoot: workspace.path,
        relativePath: p.basename(v3File.path),
      );
      expect(
        service.planPromptContributionForLease(
          id: 'vendor.plugin.alpha',
          lease: v2Lease!,
        ),
        isNull,
      );
      gate.revoke('vendor.plugin.alpha');
      final v3Lease = await service.activateInstalled('vendor.plugin.alpha');
      expect(v3Lease, isNotNull);
      expect(
        service
            .planPromptContributionForLease(
              id: 'vendor.plugin.alpha',
              lease: v3Lease!,
            )!
            .version,
        3,
      );
      File(p.join(storeRoot.path, upgraded.storedFileName))
          .writeAsStringSync('{"unknown":1}');
      expect(
        () => service.planPromptContributionForLease(
          id: 'vendor.plugin.alpha',
          lease: v3Lease,
        ),
        throwsA(isA<FormatException>()),
      );
    },
  );
}
