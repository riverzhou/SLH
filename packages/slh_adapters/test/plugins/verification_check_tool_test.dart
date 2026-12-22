import 'dart:io';

import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

String _script(String marker) =>
    r'''
import 'dart:io';
Future<void> main(List<String> args) async {
  const marker = MARKER;
  File(marker).writeAsStringSync(args.join(','));
  if (args.contains('slow')) {
    await Future<void>.delayed(const Duration(seconds: 10));
    return;
  }
  if (args.contains('fail')) {
    stderr.writeln('bad-check');
    exitCode = 3;
    return;
  }
  print('check ok');
}
'''
        .replaceFirst('MARKER', "'${marker.replaceAll(r'\', r'\\')}'");

void main() {
  test(
    'verification check executes only after approval and is bounded',
    () async {
      final dir = Directory.systemTemp.createTempSync('slh-verify-check-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final marker = '${dir.path}${Platform.pathSeparator}ran';
      final script = File('${dir.path}${Platform.pathSeparator}check.dart')
        ..writeAsStringSync(_script(marker));
      final broker = SlhInputApprovalBroker();
      addTearDown(broker.dispose);
      VerificationCheckConfig config(String id, List<String> args) =>
          VerificationCheckConfig(
            id: id,
            name: 'check $id',
            description: 'fixed test check',
            command: Platform.resolvedExecutable,
            args: [script.path, ...args],
            enabled: true,
            timeoutSeconds: 1,
          );
      final tools = createVerificationCheckTools(
        [
          config('ok', []),
          config('fail', ['fail']),
          config('slow', ['slow']),
        ],
        approvalBroker: broker,
        workspaceRootProvider: () => dir.path,
      );
      expect(tools.map((tool) => tool.spec.name), [
        'verify_ok',
        'verify_fail',
        'verify_slow',
      ]);
      final ok = tools[0];
      final unapproved = await ok.call(const {});
      expect(unapproved.isError, isTrue);
      expect(unapproved.text, contains('未获批准'));
      expect(File(marker).existsSync(), isFalse);

      final requests = <SlhInputApprovalRequest>[];
      broker.setHandler((request, cancel) async {
        requests.add(request);
        return const SlhInputApprovalDecision.approved();
      });
      final success = await ok.call(const {});
      expect(success.isError, isFalse);
      expect(success.text, contains('退出码：0'));
      expect(success.text, contains('check ok'));
      expect(File(marker).existsSync(), isTrue);
      expect(requests.single.toolName, 'plugin_check');
      expect(requests.single.actions.join('\n'), contains('check.dart'));

      final failed = await tools[1].call(const {});
      expect(failed.isError, isTrue);
      expect(failed.text, contains('退出码：3'));
      expect(failed.text, contains('bad-check'));

      final stopwatch = Stopwatch()..start();
      final timed = await tools[2].call(const {});
      expect(timed.isError, isTrue);
      expect(timed.text, contains('超时'));
      expect(stopwatch.elapsed.inSeconds, lessThan(6));
    },
    timeout: const Timeout(Duration(seconds: 25)),
  );
}
