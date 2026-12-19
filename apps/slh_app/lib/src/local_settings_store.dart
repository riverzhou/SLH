import 'dart:convert';
import 'dart:io';

/// Atomic JSON file for non-secret local SLH preferences.
///
/// No API key or authorization header is ever written here. Secrets live in
/// the platform vault (`SecretVault`).
final class LocalSettingsStore {
  LocalSettingsStore(this.file);

  final File file;

  factory LocalSettingsStore.forPlatform() {
    final env = Platform.environment;
    final String base;
    if (Platform.isWindows) {
      base =
          env['LOCALAPPDATA'] ??
          env['APPDATA'] ??
          '${env['USERPROFILE'] ?? Directory.current.path}\\AppData\\Local';
    } else if (Platform.isMacOS) {
      base =
          '${env['HOME'] ?? Directory.current.path}/Library/Application Support';
    } else if (Platform.isLinux) {
      base =
          env['XDG_CONFIG_HOME'] ??
          '${env['HOME'] ?? Directory.current.path}/.config';
    } else {
      throw UnsupportedError(
        'Local SLH settings currently require a desktop file system.',
      );
    }
    return LocalSettingsStore(
      File(
        '$base${Platform.pathSeparator}slh_app${Platform.pathSeparator}settings.json',
      ),
    );
  }

  Map<String, Object?> load() {
    try {
      if (!file.existsSync()) return <String, Object?>{};
      final decoded = jsonDecode(file.readAsStringSync());
      return decoded is Map<String, Object?> ? decoded : <String, Object?>{};
    } on Object {
      // A corrupt preferences file must not prevent the app from starting.
      return <String, Object?>{};
    }
  }

  void save(Map<String, Object?> value) {
    file.parent.createSync(recursive: true);
    final tmp = File('${file.path}.tmp');
    tmp.writeAsStringSync(jsonEncode(value), flush: true);
    if (Platform.isWindows && file.existsSync()) {
      // File.rename on Windows fails when the destination exists.
      final backup = File('${file.path}.bak');
      if (backup.existsSync()) backup.deleteSync();
      file.renameSync(backup.path);
      try {
        tmp.renameSync(file.path);
        if (backup.existsSync()) backup.deleteSync();
      } on FileSystemException {
        if (backup.existsSync()) backup.renameSync(file.path);
        rethrow;
      }
    } else {
      tmp.renameSync(file.path);
    }
  }
}
