import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';

/// Local secret storage boundary. Secrets are keyed by profile id and are
/// never part of the settings JSON or logs.
abstract interface class SecretVault {
  bool get persistent;
  String get storageLabel;
  Future<String?> read(String key);
  Future<void> write(String key, String secret);
  Future<void> delete(String key);
}

/// Honest fallback where no OS-backed vault adapter is available yet. It keeps
/// nothing on disk and reports unavailable instead of silently writing plaintext.
final class UnavailableSecretVault implements SecretVault {
  const UnavailableSecretVault();

  @override
  bool get persistent => false;

  @override
  String get storageLabel => '当前平台安全存储不可用（仅可用环境变量）';

  @override
  Future<String?> read(String key) async => null;

  @override
  Future<void> write(String key, String secret) async {
    throw UnsupportedError(
      'No OS-backed secret vault adapter is available on this platform. '
      'Use environment variables; plaintext secret files are never written.',
    );
  }

  @override
  Future<void> delete(String key) async {}
}

SecretVault createPlatformSecretVault(Directory directory) {
  if (Platform.isWindows) {
    return WindowsDpapiSecretVault(
      File('${directory.path}${Platform.pathSeparator}secrets.vault'),
    );
  }
  return const UnavailableSecretVault();
}

/// Windows vault using per-user DPAPI (CryptProtectData). The on-disk value is
/// ciphertext bound to the current Windows user; plaintext never touches disk.
/// This is a deliberately dependency-light adapter until a verified keychain
/// plugin/backend is selected for every platform.
final class WindowsDpapiSecretVault implements SecretVault {
  WindowsDpapiSecretVault(this.file);

  final File file;
  Map<String, String>? _cache;

  @override
  bool get persistent => true;

  @override
  String get storageLabel => 'Windows DPAPI（当前用户）';

  @override
  Future<String?> read(String key) async => _load()[key];

  @override
  Future<void> write(String key, String secret) async {
    final map = _load();
    map[key] = secret;
    _cache = map;
    _save(map);
  }

  @override
  Future<void> delete(String key) async {
    final map = _load();
    if (map.remove(key) == null) return;
    _cache = map;
    _save(map);
    if (map.isEmpty && file.existsSync()) file.deleteSync();
  }

  Map<String, String> _load() {
    final existing = _cache;
    if (existing != null) return existing;
    final loaded = <String, String>{};
    try {
      if (file.existsSync()) {
        final decoded = jsonDecode(file.readAsStringSync());
        if (decoded is Map<String, Object?>) {
          for (final entry in decoded.entries) {
            final value = entry.value;
            if (value is String) {
              loaded[entry.key] = utf8.decode(_unprotect(base64Decode(value)));
            }
          }
        }
      }
    } on Object {
      // Never log ciphertext/secret material; an unreadable vault behaves as
      // empty so the UI can request a new key from the user.
      loaded.clear();
    }
    _cache = loaded;
    return loaded;
  }

  void _save(Map<String, String> plaintext) {
    file.parent.createSync(recursive: true);
    final encrypted = <String, String>{
      for (final entry in plaintext.entries)
        entry.key: base64Encode(_protect(utf8.encode(entry.value))),
    };
    final tmp = File('${file.path}.tmp');
    tmp.writeAsStringSync(jsonEncode(encrypted), flush: true);
    if (Platform.isWindows && file.existsSync()) {
      file.deleteSync();
    }
    tmp.renameSync(file.path);
  }

  static Uint8List _protect(List<int> plain) => _dpapi(plain, protect: true);
  static Uint8List _unprotect(List<int> cipher) =>
      _dpapi(cipher, protect: false);

  static Uint8List _dpapi(List<int> input, {required bool protect}) {
    final inBytes = calloc<Uint8>(input.isEmpty ? 1 : input.length);
    if (input.isNotEmpty) inBytes.asTypedList(input.length).setAll(0, input);
    final inBlob = calloc<CRYPT_INTEGER_BLOB>();
    final outBlob = calloc<CRYPT_INTEGER_BLOB>();
    inBlob.ref
      ..cbData = input.length
      ..pbData = inBytes;
    try {
      final Win32Result<bool> result;
      if (protect) {
        result = CryptProtectData(inBlob, null, null, null, 0x1, outBlob);
      } else {
        result = CryptUnprotectData(inBlob, null, null, null, 0x1, outBlob);
      }
      if (!result.value) {
        throw StateError(
          'Windows DPAPI ${protect ? 'protect' : 'unprotect'} failed '
          '(${result.error})',
        );
      }
      return Uint8List.fromList(
        outBlob.ref.pbData.asTypedList(outBlob.ref.cbData),
      );
    } finally {
      if (outBlob.ref.pbData != nullptr) {
        LocalFree(HLOCAL(outBlob.ref.pbData.cast()));
      }
      free(outBlob);
      free(inBlob);
      free(inBytes);
    }
  }
}
