import 'dart:io';

import 'package:slh_app/src/capability_manifest_cli.dart';

Future<void> main(List<String> arguments) async {
  exitCode = await runCapabilityManifestCli(arguments);
}
