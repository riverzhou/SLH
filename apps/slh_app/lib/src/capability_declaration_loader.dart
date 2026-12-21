import 'dart:io';

import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_ui/slh_ui.dart';

/// Reads public metadata for installed declaration copies from an explicit store.
///
/// The composition root supplies this callback to the UI; it never installs,
/// upgrades, uninstalls, enables, injects or executes anything.
Future<List<CapabilityDeclarationSummary>> loadInstalledCapabilityDeclarations(
  String storePath,
) async {
  final records = CapabilityManifestInstallStore(Directory(storePath))
      .listInstalled();
  return [
    for (final record in records)
      CapabilityDeclarationSummary(
        id: record.id,
        version: record.version,
        kind: record.kind.name,
        sha256Hex: record.sha256Hex,
        storedFileName: record.storedFileName,
        enabled: false,
        executed: false,
      ),
  ];
}
