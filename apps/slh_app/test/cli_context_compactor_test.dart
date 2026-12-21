import 'package:flutter_test/flutter_test.dart';
import 'package:slh_app/src/cli_context_compactor.dart';
import 'package:slh_contracts/slh_contracts.dart';
import 'package:slh_domain/slh_domain.dart';

final class _FakeContextManager implements ContextManager {
  _FakeContextManager(this._handler);

  final Future<CompressionResult> Function(List<Message>, Usage) _handler;
  final List<({List<Message> history, Usage usage})> calls = [];

  @override
  Future<CompressionResult> maybeCompress(List<Message> history, Usage usage) {
    calls.add((history: List<Message>.of(history), usage: usage));
    return _handler(history, usage);
  }
}

Message _message(String id, MessageRole role, String content) =>
    Message(id: id, role: role, content: content);

CompressionResult _result(
  List<Message> messages, {
  required bool compressed,
  int before = 10,
  int after = 10,
}) => CompressionResult(
  messages: messages,
  wasCompressed: compressed,
  beforeTokens: TokenCount.localEstimate(before),
  afterTokens: TokenCount.localEstimate(after),
);

void main() {
  test('CLI summary policy is opt-in and validates threshold/keep bounds', () {
    expect(
      cliSummaryStrategyFromEnvironment({}, hasCodeSession: false),
      isNull,
    );
    expect(
      cliSummaryStrategyFromEnvironment({
        'SLH_SUMMARY': '0',
      }, hasCodeSession: false),
      isNull,
    );
    expect(
      () => cliSummaryStrategyFromEnvironment({
        'SLH_SUMMARY': 'yes',
      }, hasCodeSession: false),
      throwsFormatException,
    );

    final strategy = cliSummaryStrategyFromEnvironment({
      'SLH_SUMMARY': '1',
      'SLH_SUMMARY_THRESHOLD': '0.7',
      'SLH_SUMMARY_KEEP': '3',
    }, hasCodeSession: true)!;
    expect(strategy.rollingSummaryEnabled, isTrue);
    expect(strategy.summaryThresholdRatio, 0.7);
    expect(strategy.keepRecentMessages, 3);
    expect(
      cliSummaryStrategyFromEnvironment({
        'SLH_SUMMARY': 'true',
      }, hasCodeSession: true)!.summaryThresholdRatio,
      1.0,
    );

    for (final value in ['0', '-0.1', '1.1', 'abc', 'NaN', 'Infinity']) {
      expect(
        () => cliSummaryStrategyFromEnvironment({
          'SLH_SUMMARY': '1',
          'SLH_SUMMARY_THRESHOLD': value,
        }, hasCodeSession: true),
        throwsFormatException,
        reason: 'threshold=$value',
      );
    }
    for (final value in ['0', '-1', '1001', '1.5', 'abc']) {
      expect(
        () => cliSummaryStrategyFromEnvironment({
          'SLH_SUMMARY': '1',
          'SLH_SUMMARY_KEEP': value,
        }, hasCodeSession: true),
        throwsFormatException,
        reason: 'keep=$value',
      );
    }
  });

  test('CLI tool truncation policy is opt-in and validates max characters', () {
    expect(cliToolTruncationPolicyFromEnvironment({}), isNull);
    expect(
      cliToolTruncationPolicyFromEnvironment({'SLH_TOOL_TRUNC': '0'}),
      isNull,
    );

    final defaults = cliToolTruncationPolicyFromEnvironment({
      'SLH_TOOL_TRUNC': '1',
    })!;
    expect(defaults.enabled, isTrue);
    expect(defaults.maxCharacters, 8000);

    final custom = cliToolTruncationPolicyFromEnvironment({
      'SLH_TOOL_TRUNC': 'yes',
      'SLH_TOOL_MAX_CHARS': '512',
    })!;
    expect(custom.enabled, isTrue);
    expect(custom.maxCharacters, 512);

    for (final value in ['0', '255', '24001', '-1', '1.5', 'abc']) {
      expect(
        () => cliToolTruncationPolicyFromEnvironment({
          'SLH_TOOL_TRUNC': '1',
          'SLH_TOOL_MAX_CHARS': value,
        }),
        throwsFormatException,
        reason: 'maxChars=$value',
      );
    }
  });

  test('profile strategy defaults apply unless explicitly overridden', () {
    const defaults = ContextStrategyConfig(
      rollingSummaryEnabled: true,
      summaryThresholdRatio: 0.8,
      keepRecentMessages: 4,
      toolOutputTruncation: ToolOutputTruncationPolicy(
        enabled: true,
        maxCharacters: 1200,
      ),
    );

    final inherited = cliSummaryStrategyFromEnvironment(
      {},
      hasCodeSession: true,
      defaults: defaults,
    )!;
    expect(inherited.rollingSummaryEnabled, isTrue);
    expect(inherited.summaryThresholdRatio, 0.8);
    expect(inherited.keepRecentMessages, 4);
    expect(
      cliSummaryStrategyFromEnvironment(
        {'SLH_SUMMARY': '0'},
        hasCodeSession: true,
        defaults: defaults,
      ),
      isNull,
    );
    final overridden = cliSummaryStrategyFromEnvironment(
      {'SLH_SUMMARY_THRESHOLD': '0.6', 'SLH_SUMMARY_KEEP': '2'},
      hasCodeSession: true,
      defaults: defaults,
    )!;
    expect(overridden.summaryThresholdRatio, 0.6);
    expect(overridden.keepRecentMessages, 2);

    final toolInherited = cliToolTruncationPolicyFromEnvironment(
      {},
      defaults: defaults.toolOutputTruncation,
    )!;
    expect(toolInherited.enabled, isTrue);
    expect(toolInherited.maxCharacters, 1200);
    expect(
      cliToolTruncationPolicyFromEnvironment({
        'SLH_TOOL_TRUNC': '0',
      }, defaults: defaults.toolOutputTruncation),
      isNull,
    );
    final toolOverride = cliToolTruncationPolicyFromEnvironment({
      'SLH_TOOL_TRUNC': '1',
      'SLH_TOOL_MAX_CHARS': '500',
    }, defaults: defaults.toolOutputTruncation)!;
    expect(toolOverride.maxCharacters, 500);
  });

  test(
    'env overrides profile switches and reasoning effort has flag priority',
    () {
      expect(
        cliEffectiveSwitch(
          explicitFlag: false,
          environmentValue: null,
          profileDefault: true,
        ),
        isTrue,
      );
      expect(
        cliEffectiveSwitch(
          explicitFlag: false,
          environmentValue: '0',
          profileDefault: true,
        ),
        isFalse,
      );
      expect(
        cliEffectiveSwitch(
          explicitFlag: false,
          environmentValue: 'yes',
          profileDefault: false,
        ),
        isTrue,
      );
      expect(
        cliEffectiveSwitch(
          explicitFlag: true,
          environmentValue: '0',
          profileDefault: false,
        ),
        isTrue,
      );

      expect(
        cliEffectiveReasoningEffort(
          explicitFlag: null,
          environmentValue: null,
          profileDefault: 'xhigh',
        ),
        'xhigh',
      );
      expect(
        cliEffectiveReasoningEffort(
          explicitFlag: null,
          environmentValue: 'MAX',
          profileDefault: 'low',
        ),
        'xhigh',
      );
      expect(
        cliEffectiveReasoningEffort(
          explicitFlag: null,
          environmentValue: 'off',
          profileDefault: 'xhigh',
        ),
        'none',
      );
      expect(
        cliEffectiveReasoningEffort(
          explicitFlag: 'Low',
          environmentValue: 'none',
          profileDefault: 'xhigh',
        ),
        'low',
      );
      expect(
        cliEffectiveReasoningEffort(
          explicitFlag: null,
          environmentValue: '   ',
          profileDefault: null,
        ),
        isNull,
      );
    },
  );

  test('integer env options use flag > env > profile/default priority', () {
    expect(
      cliEffectiveIntOption(
        explicitFlag: 321,
        environmentValue: '999',
        fallback: 1024,
        minimum: 0,
        envName: 'SLH_MAX_OUTPUT_TOKENS',
      ),
      321,
    );
    expect(
      cliEffectiveIntOption(
        explicitFlag: null,
        environmentValue: '333',
        fallback: 1024,
        minimum: 0,
        envName: 'SLH_MAX_OUTPUT_TOKENS',
      ),
      333,
    );
    expect(
      cliEffectiveIntOption(
        explicitFlag: null,
        environmentValue: '   ',
        fallback: 262144,
        minimum: 1,
        envName: 'SLH_CONTEXT_WINDOW',
      ),
      262144,
    );
    for (final value in ['abc', '1.5', '-1', '0']) {
      expect(
        () => cliEffectiveIntOption(
          explicitFlag: null,
          environmentValue: value,
          fallback: 1000,
          minimum: 1,
          envName: 'SLH_CONTEXT_WINDOW',
        ),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('SLH_CONTEXT_WINDOW'),
          ),
        ),
        reason: 'value=$value',
      );
    }
  });

  test(
    'provider resolves flag > env > profile with app-compatible aliases',
    () {
      expect(
        cliEffectiveProvider(
          explicitFlag: null,
          environmentValue: null,
          profileDefault: null,
        ),
        'openai',
      );
      expect(
        cliEffectiveProvider(
          explicitFlag: null,
          environmentValue: null,
          profileDefault: 'anthropic',
        ),
        'anthropic',
      );
      expect(
        cliEffectiveProvider(
          explicitFlag: null,
          environmentValue: 'openai-responses',
          profileDefault: 'anthropic',
        ),
        'openai',
      );
      expect(
        cliEffectiveProvider(
          explicitFlag: null,
          environmentValue: 'anthropic-messages',
          profileDefault: 'openai',
        ),
        'anthropic',
      );
      expect(
        cliEffectiveProvider(
          explicitFlag: ' OpenAI_Responses ',
          environmentValue: 'anthropic',
          profileDefault: 'anthropic',
        ),
        'openai',
      );
      expect(
        () => cliEffectiveProvider(
          explicitFlag: null,
          environmentValue: 'gemini',
          profileDefault: 'openai',
        ),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            contains('未知 provider "gemini"'),
          ),
        ),
      );
    },
  );

  test('profile flag wins over SLH_PROFILE and empty flag is controlled', () {
    expect(
      cliEffectiveProfileId(
        explicitFlag: ' cloud-deepseek-v4.1-flash ',
        environmentValue: 'local-qwen4-35b-a3b-strata',
      ),
      'cloud-deepseek-v4.1-flash',
    );
    expect(
      cliEffectiveProfileId(
        explicitFlag: null,
        environmentValue: ' local-qwen4-35b-a3b-strata ',
      ),
      'local-qwen4-35b-a3b-strata',
    );
    expect(
      cliEffectiveProfileId(explicitFlag: null, environmentValue: null),
      isNull,
    );
    expect(
      cliEffectiveProfileId(explicitFlag: null, environmentValue: '   '),
      isNull,
    );
    expect(
      () => cliEffectiveProfileId(explicitFlag: '   ', environmentValue: 'x'),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('--profile 不能为空'),
        ),
      ),
    );
  });

  test(
    'CLI budget rejects no-prompt-room combinations with FormatException',
    () {
      for (final maxOutput in [100, 101]) {
        expect(
          () => cliBudget(contextWindow: 100, maxOutputTokens: maxOutput),
          throwsA(
            isA<FormatException>().having(
              (error) => error.message,
              'message',
              contains('leave no prompt budget'),
            ),
          ),
        );
      }
      expect(
        () => cliBudget(contextWindow: 0, maxOutputTokens: 0),
        throwsFormatException,
      );

      final budget = cliBudget(contextWindow: 1000, maxOutputTokens: 200);
      expect(budget.availablePromptTokens, 800);
      expect(
        cliBudget(
          contextWindow: 1000,
          maxOutputTokens: 0,
        ).availablePromptTokens,
        1000,
      );
    },
  );

  test(
    'unchanged compression keeps original history and starts at zero usage',
    () async {
      final history = [
        _message('u1', MessageRole.user, 'first'),
        _message('a1', MessageRole.assistant, 'answer'),
        _message('u2', MessageRole.user, 'next'),
      ];
      final manager = _FakeContextManager(
        (messages, usage) async => _result(messages, compressed: false),
      );
      final compactor = CliContextCompactor(manager);

      final prepared = await compactor.prepare(history);

      expect(prepared.wasCompressed, isFalse);
      expect(prepared.history, same(history));
      expect(manager.calls, hasLength(1));
      expect(manager.calls.single.usage.promptTokens.value, 0);
      expect(manager.calls.single.usage.promptTokens.isLocalEstimate, isTrue);
      expect(manager.calls.single.history, history);
    },
  );

  test('compressed history replaces state and prior provider usage is consumed once', () async {
    final summary = _message(
      'summary',
      MessageRole.user,
      '[Summary of the earlier conversation]\nShort.',
    );
    final last = _message('u3', MessageRole.user, 'latest');
    var call = 0;
    final manager = _FakeContextManager((history, usage) async {
      call++;
      if (call == 1) {
        return _result(
          [summary, last],
          compressed: true,
          before: 100,
          after: 30,
        );
      }
      return _result(history, compressed: false, before: 40, after: 40);
    });
    final compactor = CliContextCompactor(manager);

    final first = await compactor.prepare([
      _message('u1', MessageRole.user, 'old'),
      _message('a1', MessageRole.assistant, 'old answer'),
      last,
    ]);
    expect(first.wasCompressed, isTrue);
    expect(first.compression.beforeTokens.value, 100);
    expect(first.compression.afterTokens.value, 30);
    expect(first.history.map((message) => message.id), ['summary', 'u3']);
    expect(() => first.history.add(last), throwsUnsupportedError);

    final reported = Usage(
      promptTokens: TokenCount.providerReported(321),
      completionTokens: TokenCount.providerReported(7),
    );
    compactor.recordCompletedUsage(reported);
    final second = await compactor.prepare(first.history);
    expect(second.wasCompressed, isFalse);
    expect(second.history, same(first.history));
    expect(manager.calls[1].usage, reported);

    await compactor.prepare(second.history);
    expect(manager.calls[2].usage.promptTokens.value, 0);
    expect(manager.calls[2].usage.promptTokens.isLocalEstimate, isTrue);
  });

  test(
    'failed compression propagates and does not reuse stale usage',
    () async {
      var fail = true;
      final manager = _FakeContextManager((history, usage) async {
        if (fail) {
          fail = false;
          throw StateError('summary unavailable');
        }
        return _result(history, compressed: false);
      });
      final compactor = CliContextCompactor(manager);
      compactor.recordCompletedUsage(
        Usage(
          promptTokens: TokenCount.providerReported(50),
          completionTokens: TokenCount.providerReported(5),
        ),
      );

      await expectLater(
        compactor.prepare([_message('u1', MessageRole.user, 'hello')]),
        throwsA(isA<StateError>()),
      );
      expect(manager.calls.single.usage.promptTokens.value, 50);

      await compactor.prepare([_message('u2', MessageRole.user, 'again')]);
      expect(manager.calls, hasLength(2));
      expect(manager.calls[1].usage.promptTokens.value, 0);
      expect(manager.calls[1].usage.promptTokens.isLocalEstimate, isTrue);

      compactor.recordCompletedUsage(null);
      await compactor.prepare([_message('u3', MessageRole.user, 'again')]);
      expect(manager.calls, hasLength(3));
      expect(manager.calls[2].usage.promptTokens.value, 0);
    },
  );
}
