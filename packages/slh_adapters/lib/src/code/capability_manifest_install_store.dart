import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart' show sha256;
import 'package:path/path.dart' as p;
import 'package:slh_domain/slh_domain.dart';

const int maxCapabilityManifestInstallBytes = 65536;
const int maxInstalledCapabilityManifests = 32;

final class _WorkspaceManifestSource {
  const _WorkspaceManifestSource({
    required this.bytes,
    required this.manifest,
    required this.relativePath,
    required this.sha256Hex,
  });

  final List<int> bytes;
  final CapabilityManifest manifest;
  final String relativePath;
  final String sha256Hex;
}

/// Metadata-only record of one persistently installed manifest declaration.
///
/// The installed declaration is disabled by definition in this slice: this
/// store never loads, enables, executes or injects plugin content.
final class InstalledCapabilityManifestRecord {
  const InstalledCapabilityManifestRecord({
    required this.id,
    required this.version,
    required this.kind,
    required this.sha256Hex,
    required this.sourceRelativePath,
    required this.storedFileName,
  });

  final String id;
  final int version;
  final CapabilityKind kind;
  final String sha256Hex;
  final String sourceRelativePath;
  final String storedFileName;
}

/// Persistent, declaration-only install store for explicitly supplied local
/// capability manifests (ADR 0014).
///
/// This is a trusted library primitive, not a model tool. The composition root
/// supplies the store directory. Installing copies the exact validated bytes
/// atomically into that directory and never writes the workspace, enables a
/// plugin, injects prompts/tools, executes code or contacts the network.
final class CapabilityManifestInstallStore {
  CapabilityManifestInstallStore(this.root);

  final Directory root;

  File _storedFileForId(String id) {
    final name = '${sha256.convert(utf8.encode(id))}.json';
    return File(p.join(p.normalize(root.absolute.path), name));
  }

  /// Installs one validated workspace manifest as a new stored declaration.
  ///
  /// Existing ids and existing destination files are never overwritten.
  InstalledCapabilityManifestRecord installFromWorkspace({
    required String workspaceRoot,
    required String relativePath,
  }) {
    final source = _readWorkspaceManifest(workspaceRoot, relativePath);
    final manifest = source.manifest;
    final bytes = source.bytes;
    final directory = Directory(p.normalize(root.absolute.path));
    if (directory.existsSync() &&
        FileSystemEntity.typeSync(directory.path, followLinks: false) !=
            FileSystemEntityType.directory) {
      throw const FormatException(
        'Capability manifest store path is not a directory.',
      );
    }
    if (!directory.existsSync()) directory.createSync(recursive: true);
    final installed = listInstalled();
    if (installed.any((item) => item.id == manifest.id)) {
      throw const FormatException(
        'Capability manifest id is already installed.',
      );
    }
    if (installed.length >= maxInstalledCapabilityManifests) {
      throw const FormatException(
        'Capability manifest install limit of 32 reached.',
      );
    }
    final target = _storedFileForId(manifest.id);
    if (target.existsSync() ||
        FileSystemEntity.typeSync(target.path, followLinks: false) !=
            FileSystemEntityType.notFound) {
      throw const FormatException(
        'Capability manifest store destination already exists.',
      );
    }
    final suffix = Random.secure().nextInt(0x7fffffff).toRadixString(16);
    final temp = File('${target.path}.slh-tmp-$pid-$suffix');
    try {
      temp.writeAsBytesSync(bytes, flush: true);
      if (FileSystemEntity.typeSync(target.path, followLinks: false) !=
          FileSystemEntityType.notFound) {
        throw const FormatException(
          'Capability manifest destination appeared before atomic rename.',
        );
      }
      temp.renameSync(target.path);
    } on Object {
      try {
        if (temp.existsSync()) temp.deleteSync();
      } on Object {
        // Preserve the original failure; a leftover unique temp is never
        // reported as a successful install.
      }
      rethrow;
    }
    return InstalledCapabilityManifestRecord(
      id: manifest.id,
      version: manifest.version,
      kind: manifest.kind,
      sha256Hex: source.sha256Hex,
      sourceRelativePath: source.relativePath,
      storedFileName: p.basename(target.path),
    );
  }

  _WorkspaceManifestSource _readWorkspaceManifest(
    String workspaceRoot,
    String relativePath,
  ) {
    if (relativePath.trim().isEmpty || p.isAbsolute(relativePath)) {
      throw const FormatException(
        'Capability manifest source must be a non-empty workspace-relative path.',
      );
    }
    final workspace = Directory(workspaceRoot).absolute;
    if (!workspace.existsSync()) {
      throw FileSystemException(
        'Capability manifest workspace does not exist.',
        workspace.path,
      );
    }
    final canonicalWorkspace = workspace.resolveSymbolicLinksSync();
    final candidatePath = p.normalize(p.join(canonicalWorkspace, relativePath));
    if (!p.isWithin(canonicalWorkspace, candidatePath)) {
      throw const FormatException(
        'Capability manifest source must be inside the workspace.',
      );
    }
    final candidate = File(candidatePath);
    if (!candidate.existsSync()) {
      throw const FormatException('Capability manifest source does not exist.');
    }
    final canonicalFile = candidate.resolveSymbolicLinksSync();
    if (!p.isWithin(canonicalWorkspace, canonicalFile)) {
      throw const FormatException(
        'Capability manifest source must be inside the workspace.',
      );
    }
    final source = File(canonicalFile);
    final size = source.lengthSync();
    if (size > maxCapabilityManifestInstallBytes) {
      throw const FormatException(
        'Capability manifest exceeds the 64 KiB bound.',
      );
    }
    final bytes = source.readAsBytesSync();
    final CapabilityManifest manifest;
    try {
      manifest = decodeCapabilityManifestJson(utf8.decode(bytes));
    } on FormatException catch (error) {
      throw FormatException('Capability manifest rejected: ${error.message}');
    }
    return _WorkspaceManifestSource(
      bytes: bytes,
      manifest: manifest,
      relativePath: p
          .relative(canonicalFile, from: canonicalWorkspace)
          .replaceAll('\\', '/'),
      sha256Hex: sha256.convert(bytes).toString(),
    );
  }

  /// Upgrades an already installed manifest id to a strictly higher version.
  ///
  /// The old declaration is kept aside until the new bytes are atomically
  /// renamed and read back successfully. Any failure restores the old bytes.
  /// Like install, this only manages disabled declaration copies.
  InstalledCapabilityManifestRecord upgradeFromWorkspace({
    required String workspaceRoot,
    required String relativePath,
  }) {
    final source = _readWorkspaceManifest(workspaceRoot, relativePath);
    final manifest = source.manifest;
    final directory = Directory(p.normalize(root.absolute.path));
    if (!directory.existsSync()) {
      throw const FormatException('Capability manifest id is not installed.');
    }
    if (FileSystemEntity.typeSync(directory.path, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw const FormatException(
        'Capability manifest store path is not a directory.',
      );
    }
    final installed = listInstalled();
    final matches = installed.where((item) => item.id == manifest.id);
    if (matches.isEmpty) {
      throw const FormatException('Capability manifest id is not installed.');
    }
    final old = matches.single;
    if (manifest.version <= old.version) {
      throw const FormatException(
        'Capability manifest upgrade requires a higher version.',
      );
    }
    final target = _storedFileForId(manifest.id);
    final suffix = Random.secure().nextInt(0x7fffffff).toRadixString(16);
    final temp = File('${target.path}.slh-new-$pid-$suffix');
    final backup = File('${target.path}.slh-old-$pid-$suffix');
    var movedOld = false;
    try {
      temp.writeAsBytesSync(source.bytes, flush: true);
      target.renameSync(backup.path);
      movedOld = true;
      temp.renameSync(target.path);
      final readBack = sha256.convert(target.readAsBytesSync()).toString();
      if (readBack != source.sha256Hex) {
        throw const FormatException(
          'Capability manifest upgrade read-back did not match.',
        );
      }
      if (backup.existsSync()) backup.deleteSync();
      movedOld = false;
    } on Object {
      try {
        if (temp.existsSync()) temp.deleteSync();
        if (movedOld && backup.existsSync()) {
          if (target.existsSync()) target.deleteSync();
          backup.renameSync(target.path);
        }
      } on Object {
        // Preserve the original failure; the backup is not silently removed.
      }
      rethrow;
    }
    return InstalledCapabilityManifestRecord(
      id: manifest.id,
      version: manifest.version,
      kind: manifest.kind,
      sha256Hex: source.sha256Hex,
      sourceRelativePath: source.relativePath,
      storedFileName: p.basename(target.path),
    );
  }

  /// Lists stored metadata only; all entries remain disabled declarations.
  List<InstalledCapabilityManifestRecord> listInstalled() {
    final directory = Directory(p.normalize(root.absolute.path));
    if (!directory.existsSync()) return const [];
    if (FileSystemEntity.typeSync(directory.path, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw const FormatException(
        'Capability manifest store path is not a directory.',
      );
    }
    final recordName = RegExp(r'^[a-f0-9]{64}\.json$');
    final entries = directory
        .listSync(followLinks: false)
        .whereType<File>()
        .where((file) => recordName.hasMatch(p.basename(file.path)))
        .toList();
    if (entries.length > maxInstalledCapabilityManifests) {
      throw const FormatException(
        'Capability manifest store exceeds the install limit.',
      );
    }
    final records = <InstalledCapabilityManifestRecord>[];
    for (final entry in entries) {
      final bytes = entry.readAsBytesSync();
      if (bytes.length > maxCapabilityManifestInstallBytes) {
        throw const FormatException(
          'Stored capability manifest exceeds the 64 KiB bound.',
        );
      }
      final CapabilityManifest manifest;
      try {
        manifest = decodeCapabilityManifestJson(utf8.decode(bytes));
      } on FormatException {
        throw const FormatException('Stored capability manifest is invalid.');
      }
      final expectedName = '${sha256.convert(utf8.encode(manifest.id))}.json';
      if (p.basename(entry.path) != expectedName) {
        throw const FormatException(
          'Stored capability manifest id does not match its record name.',
        );
      }
      records.add(
        InstalledCapabilityManifestRecord(
          id: manifest.id,
          version: manifest.version,
          kind: manifest.kind,
          sha256Hex: sha256.convert(bytes).toString(),
          sourceRelativePath: '',
          storedFileName: p.basename(entry.path),
        ),
      );
    }
    records.sort((a, b) => a.id.compareTo(b.id));
    return List.unmodifiable(records);
  }

  /// Reads one installed declaration as a validated manifest for a trusted host.
  ///
  /// Returns null for a missing store or absent id. The stored file must be a
  /// regular file within the 64 KiB bound, strictly decode as a manifest and
  /// have an id matching [id] and its derived record name; otherwise this
  /// throws without returning any untrusted partial manifest. This read does
  /// not enable, inject or execute the declaration.
  CapabilityManifest? readInstalledManifest(String id) {
    if (id.isEmpty) return null;
    final directory = Directory(p.normalize(root.absolute.path));
    if (!directory.existsSync()) return null;
    if (FileSystemEntity.typeSync(directory.path, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw const FormatException(
        'Capability manifest store path is not a directory.',
      );
    }
    final target = _storedFileForId(id);
    final type = FileSystemEntity.typeSync(target.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return null;
    if (type != FileSystemEntityType.file) {
      throw const FormatException(
        'Stored capability manifest is not a regular file.',
      );
    }
    final bytes = target.readAsBytesSync();
    if (bytes.length > maxCapabilityManifestInstallBytes) {
      throw const FormatException(
        'Stored capability manifest exceeds the 64 KiB bound.',
      );
    }
    final CapabilityManifest manifest;
    try {
      manifest = decodeCapabilityManifestJson(utf8.decode(bytes));
    } on FormatException {
      throw const FormatException('Stored capability manifest is invalid.');
    }
    if (manifest.id != id) {
      throw const FormatException(
        'Stored capability manifest id does not match its record name.',
      );
    }
    return manifest;
  }

  /// Removes only this store's own declaration copy for [id].
  ///
  /// The source workspace manifest and other files are never touched. A
  /// missing id returns false; a damaged or tampered stored record throws and
  /// is not deleted. This slice does not enable or execute anything.
  bool uninstall(String id) {
    if (id.isEmpty) return false;
    final directory = Directory(p.normalize(root.absolute.path));
    if (!directory.existsSync()) return false;
    if (FileSystemEntity.typeSync(directory.path, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw const FormatException(
        'Capability manifest store path is not a directory.',
      );
    }
    final target = _storedFileForId(id);
    final type = FileSystemEntity.typeSync(target.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return false;
    if (type != FileSystemEntityType.file) {
      throw const FormatException(
        'Stored capability manifest is not a regular file.',
      );
    }
    final bytes = target.readAsBytesSync();
    if (bytes.length > maxCapabilityManifestInstallBytes) {
      throw const FormatException(
        'Stored capability manifest exceeds the 64 KiB bound.',
      );
    }
    final CapabilityManifest manifest;
    try {
      manifest = decodeCapabilityManifestJson(utf8.decode(bytes));
    } on FormatException {
      throw const FormatException('Stored capability manifest is invalid.');
    }
    if (manifest.id != id) {
      throw const FormatException(
        'Stored capability manifest id does not match its record name.',
      );
    }
    target.deleteSync();
    return true;
  }
}
