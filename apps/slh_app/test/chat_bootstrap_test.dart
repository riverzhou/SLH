import 'package:flutter_test/flutter_test.dart';
import 'package:slh_app/src/chat_bootstrap.dart';

void main() {
  test('bootstrap uses the user-approved strategy defaults', () async {
    final connection = chatConnectionFromEnvironment({
      'SLH_PROVIDER': 'openai',
      'SLH_MODEL': 'test-model',
      'SLH_BASE_URL': 'http://127.0.0.1:8080/v1',
    });
    expect(connection, isNotNull);
    addTearDown(connection!.close);
    final config = connection.strategyConfig;
    expect(config.rollingSummaryEnabled, isTrue);
    expect(config.toolOutputTruncation.enabled, isTrue);
    expect(config.summaryThresholdRatio, 1.0);
    expect(config.keepRecentMessages, 6);
    expect(config.toolOutputTruncation.maxCharacters, 8000);
    expect(connection.subagentsEnabled, isFalse);
    expect(connection.thinkingEnabled, isFalse);
    expect(connection.contextManagerFactory, isNotNull);
    expect(connection.applyStrategyConfig, isNotNull);
    // The default budget uses the tested model's 1M window; output reservation
    // is the only subtraction from the prompt budget.
    expect(connection.budget.contextWindow, 1000000);
    expect(connection.budget.maxOutputTokens, 1024);
    expect(connection.budget.availablePromptTokens, 1000000 - 1024);
    final optedOut = chatConnectionFromEnvironment({
      'SLH_PROVIDER': 'openai',
      'SLH_MODEL': 'test-model',
      'SLH_BASE_URL': 'http://127.0.0.1:8080/v1',
      'SLH_TOOL_TRUNC': '0',
    });
    expect(optedOut, isNotNull);
    addTearDown(optedOut!.close);
    expect(optedOut.strategyConfig.toolOutputTruncation.enabled, isFalse);
    final summaryOptedOut = chatConnectionFromEnvironment({
      'SLH_PROVIDER': 'openai',
      'SLH_MODEL': 'test-model',
      'SLH_BASE_URL': 'http://127.0.0.1:8080/v1',
      'SLH_SUMMARY': '0',
    });
    expect(summaryOptedOut, isNotNull);
    addTearDown(summaryOptedOut!.close);
    expect(summaryOptedOut.strategyConfig.rollingSummaryEnabled, isFalse);
  });

  test('bootstrap parses explicit strategy switches and thresholds', () async {
    final connection = chatConnectionFromEnvironment({
      'SLH_PROVIDER': 'openai',
      'SLH_MODEL': 'test-model',
      'SLH_BASE_URL': 'http://127.0.0.1:8080/v1',
      'SLH_SUMMARY': 'on',
      'SLH_SUMMARY_THRESHOLD': '0.7',
      'SLH_SUMMARY_KEEP': '4',
      'SLH_TOOL_TRUNC': '1',
      'SLH_TOOL_MAX_CHARS': '2000',
    });
    expect(connection, isNotNull);
    addTearDown(connection!.close);
    final config = connection.strategyConfig;
    expect(config.rollingSummaryEnabled, isTrue);
    expect(config.toolOutputTruncation.enabled, isTrue);
    expect(config.summaryThresholdRatio, 0.7);
    expect(config.keepRecentMessages, 4);
    expect(config.toolOutputTruncation.maxCharacters, 2000);
    expect(connection.contextManagerFactory, isNotNull);
    expect(connection.applyStrategyConfig, isNotNull);
  });

  test(
    'bootstrap opts into trusted LAN Strata with reasoning and key env',
    () async {
      final base = <String, String>{
        'SLH_PROVIDER': 'openai',
        'SLH_MODEL': 'qwen4-35b-a3b-ud-iq4_xs',
        'SLH_BASE_URL': 'http://192.168.10.20:8080/v1',
        'SLH_CONTEXT_WINDOW': '262144',
        'SLH_MAX_OUTPUT_TOKENS': '1024',
        'SLH_SUMMARY': '0',
        'SLH_REASONING_EFFORT': 'max',
        'STRATA_API_KEY': 'test-only-strata-key',
      };

      // Plain HTTP outside loopback is still rejected unless the trusted LAN
      // opt-in is present.
      expect(chatConnectionFromEnvironment(base), isNull);

      final connection = chatConnectionFromEnvironment({
        ...base,
        'SLH_ALLOW_PRIVATE_HTTP': '1',
      });
      expect(connection, isNotNull);
      addTearDown(connection!.close);
      expect(connection.budget.contextWindow, 262144);
      expect(connection.budget.maxOutputTokens, 1024);
      expect(connection.providerLabel, 'Strata · Responses');
      expect(connection.thinkingEnabled, isTrue);
      expect(connection.subagentsEnabled, isFalse);
      expect(connection.strategyConfig.rollingSummaryEnabled, isFalse);
    },
  );
}
