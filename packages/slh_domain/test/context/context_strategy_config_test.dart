import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

void main() {
  test('strategy defaults are safe: risky strategies are off', () {
    const config = ContextStrategyConfig();
    expect(config.rollingSummaryEnabled, isFalse);
    expect(config.summaryThresholdRatio, 1.0);
    expect(config.keepRecentMessages, 6);
    expect(config.toolOutputTruncation.enabled, isFalse);
    expect(config.toolOutputTruncation.maxCharacters, 8000);
    expect(
      config,
      const ContextStrategyConfig(
        rollingSummaryEnabled: false,
        summaryThresholdRatio: 1.0,
        keepRecentMessages: 6,
        toolOutputTruncation: ToolOutputTruncationPolicy(),
      ),
    );
  });

  test('copyWith and value equality cover switches, thresholds and limits', () {
    const base = ContextStrategyConfig();
    final changed = base.copyWith(
      rollingSummaryEnabled: true,
      summaryThresholdRatio: 0.7,
      keepRecentMessages: 4,
      toolOutputTruncation: const ToolOutputTruncationPolicy(
        enabled: true,
        maxCharacters: 1200,
      ),
    );
    expect(changed.rollingSummaryEnabled, isTrue);
    expect(changed.summaryThresholdRatio, 0.7);
    expect(changed.keepRecentMessages, 4);
    expect(
      changed.toolOutputTruncation,
      const ToolOutputTruncationPolicy(enabled: true, maxCharacters: 1200),
    );
    expect(changed, isNot(base));
    expect(changed.copyWith(), changed);
    expect(changed.hashCode, changed.copyWith().hashCode);
  });

  test('invalid thresholds and limits are rejected in checked mode', () {
    expect(
      () => ContextStrategyConfig(summaryThresholdRatio: 0),
      throwsA(isA<AssertionError>()),
    );
    expect(
      () => ContextStrategyConfig(keepRecentMessages: 0),
      throwsA(isA<AssertionError>()),
    );
    expect(
      () => ToolOutputTruncationPolicy(maxCharacters: 100),
      throwsA(isA<AssertionError>()),
    );
  });
}
