import 'dart:io';

import 'package:slh_app/src/trace_replay_cli.dart';

Future<void> main(List<String> arguments) async {
  exitCode = await runTraceReplayCli(arguments);
}
