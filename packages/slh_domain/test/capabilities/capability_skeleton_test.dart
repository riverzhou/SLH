import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

CapabilityManifest _manifest({
  String id = 'sample.capability',
  int maxPromptTokens = 100,
  int maxToolSchemaTokens = 80,
  int maxPerTurnCalls = 2,
  int maxOutputTokens = 50,
  List<CapabilityScope> scopes = const [
    CapabilityScope.global,
    CapabilityScope.profile,
    CapabilityScope.session,
    CapabilityScope.task,
  ],
  List<CapabilityPromptFragment> fragments = const [],
}) {
  return CapabilityManifest(
    id: id,
    displayName: 'Sample capability',
    version: 1,
    kind: CapabilityKind.mcp,
    description: 'skeleton test only; not shipped',
    allowedScopes: scopes,
    requiredPermissions: const ['read:fixture'],
    maxPromptTokens: maxPromptTokens,
    maxToolSchemaTokens: maxToolSchemaTokens,
    maxPerTurnCalls: maxPerTurnCalls,
    maxConcurrentCalls: 1,
    maxOutputTokens: maxOutputTokens,
    promptFragments: fragments,
    knownLimitations: const ['not implemented'],
  );
}

void main() {
  test('manifest is safe by default and validates versioned prompt costs', () {
    final manifest = _manifest(
      fragments: [
        CapabilityPromptFragment(
          id: 'sample.prompt',
          version: 1,
          content: 'Example optional capability instructions.',
          tokenCost: 12,
        ),
      ],
    );
    expect(manifest.defaultEnabled, isFalse);
    expect(manifest.version, 1);
    expect(manifest.requiredPermissions, ['read:fixture']);
    expect(manifest.promptFragments.single.tokenCost, 12);
    expect(manifest.knownLimitations, ['not implemented']);

    expect(
      () => CapabilityManifest(
        id: 'bad.id',
        displayName: 'Bad',
        version: 1,
        kind: CapabilityKind.custom,
        description: 'bad prompt budget',
        allowedScopes: const [CapabilityScope.session],
        maxPromptTokens: 4,
        maxToolSchemaTokens: 0,
        maxPerTurnCalls: 0,
        maxConcurrentCalls: 0,
        promptFragments: [
          CapabilityPromptFragment(
            id: 'too.large',
            version: 1,
            content: 'x',
            tokenCost: 5,
          ),
        ],
      ),
      throwsArgumentError,
    );
  });

  test(
    'switch layers resolve task > session > profile > global, default off',
    () {
      final manifest = _manifest();
      expect(const CapabilitySwitchLayers().resolve(manifest), isFalse);
      expect(
        const CapabilitySwitchLayers(
          global: true,
          profile: false,
          session: true,
          task: false,
        ).resolve(manifest),
        isFalse,
      );
      expect(
        const CapabilitySwitchLayers(
          global: true,
          profile: false,
          session: true,
        ).resolve(manifest),
        isTrue,
      );
      final decision = const CapabilitySwitchLayers(
        global: true,
        profile: true,
        session: false,
      ).resolveDecision(manifest);
      expect(decision?.scope, CapabilityScope.session);
      expect(decision?.value, isFalse);

      final sessionOnly = _manifest(scopes: const [CapabilityScope.session]);
      expect(
        const CapabilitySwitchLayers(global: true).resolve(sessionOnly),
        isFalse,
      );
      expect(
        const CapabilitySwitchLayers(session: true).resolve(sessionOnly),
        isTrue,
      );
      expect(
        const CapabilitySwitchLayers(global: true).resolveDecision(sessionOnly),
        isNull,
      );
    },
  );

  test(
    'ledger enforces hard per-capability and overall budgets atomically',
    () {
      final manifest = _manifest();
      final ledger = CapabilityBudgetLedger(
        promptBudgetTokens: 150,
        toolSchemaBudgetTokens: 90,
      );
      expect(ledger.remainingPromptTokens, 150);
      expect(
        ledger
            .tryReserve(
              manifest: manifest,
              promptTokens: 60,
              toolSchemaTokens: 50,
              calls: 1,
              outputTokens: 10,
            )
            .allowed,
        isTrue,
      );
      expect(ledger.promptTokensFor(manifest.id), 60);
      expect(ledger.toolSchemaTokensFor(manifest.id), 50);
      expect(ledger.callsFor(manifest.id), 1);
      expect(ledger.outputTokensFor(manifest.id), 10);
      expect(ledger.remainingPromptTokens, 90);
      expect(ledger.remainingToolSchemaTokens, 40);

      // Per-capability prompt cap is 100; 60 + 41 exceeds it.
      final promptReject = ledger.tryReserve(
        manifest: manifest,
        promptTokens: 41,
      );
      expect(promptReject.allowed, isFalse);
      expect(
        promptReject.rejection,
        CapabilityBudgetRejection.manifestPromptLimit,
      );
      // Failed reservation leaves all counters unchanged.
      expect(ledger.promptTokensFor(manifest.id), 60);
      expect(ledger.callsFor(manifest.id), 1);

      final other = _manifest(id: 'second.capability');
      // Overall remaining prompt is 90; 91 is rejected.
      final overallReject = ledger.tryReserve(
        manifest: other,
        promptTokens: 91,
        toolSchemaTokens: 0,
      );
      expect(
        overallReject.rejection,
        CapabilityBudgetRejection.promptBudgetExceeded,
      );
      expect(ledger.usedPromptTokens, 60);
      // Schema overflow is rejected separately.
      final schemaReject = ledger.tryReserve(
        manifest: manifest,
        toolSchemaTokens: 31,
        calls: 1,
      );
      expect(
        schemaReject.rejection,
        CapabilityBudgetRejection.manifestToolSchemaLimit,
      );
      // Calls cap is per manifest per turn.
      expect(
        ledger
            .tryReserve(manifest: manifest, calls: 1, outputTokens: 10)
            .allowed,
        isTrue,
      );
      expect(
        ledger.tryReserve(manifest: manifest, calls: 1).rejection,
        CapabilityBudgetRejection.perTurnCallLimit,
      );

      ledger.resetTurn();
      expect(ledger.usedPromptTokens, 0);
      expect(ledger.usedToolSchemaTokens, 0);
      expect(ledger.callsFor(manifest.id), 0);
      expect(ledger.outputTokensFor(manifest.id), 0);
      expect(ledger.remainingPromptTokens, 150);
    },
  );

  test('invalid usage amounts are rejected without spending budget', () {
    final manifest = _manifest();
    final ledger = CapabilityBudgetLedger(
      promptBudgetTokens: 100,
      toolSchemaBudgetTokens: 100,
    );
    for (final decision in [
      ledger.tryReserve(manifest: manifest, promptTokens: -1),
      ledger.tryReserve(manifest: manifest, toolSchemaTokens: -1),
      ledger.tryReserve(manifest: manifest, calls: -1),
      ledger.tryReserve(manifest: manifest, outputTokens: -1),
    ]) {
      expect(decision.allowed, isFalse);
      expect(decision.rejection, CapabilityBudgetRejection.invalidAmount);
    }
    expect(ledger.usedPromptTokens, 0);
    expect(ledger.usedToolSchemaTokens, 0);
  });
}
