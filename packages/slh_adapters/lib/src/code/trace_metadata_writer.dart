import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:slh_domain/slh_domain.dart';

/// Writes a bounded metadata-only trace export to a NEW explicit local file.
///
/// This is a library primitive, not a model tool. It only runs on Windows for
/// now: it creates a unique sibling temp file, flushes it, then atomically
/// renames it without replacing an existing destination. Parent directories are
/// never created. It never captures events or replays/executes anything.
Future<void> writeNewTraceMetadataFile(
  String path,
  List<TraceRecord> records,
) async {
  if (!Platform.isWindows) {
    throw UnsupportedError(
      'Trace metadata export is currently verified on Windows only.',
    );
  }
  if (records.length > maxTraceRecordCount) {
    throw const FormatException('trace export exceeds the record count bound.');
  }
  final text = records.isEmpty
      ? ''
      : '${records.map(encodeTraceRecordJsonLine).join('\n')}\n';
  final bytes = utf8.encode(text);
  if (bytes.length > maxTraceRecordTotalBytes) {
    throw const FormatException('trace export exceeds the 1 MiB byte bound.');
  }
  if (FileSystemEntity.typeSync(path, followLinks: false) !=
      FileSystemEntityType.notFound) {
    throw const FormatException(
      'trace export destination already exists or is not absent.',
    );
  }
  final target = File(path);
  final parentType = FileSystemEntity.typeSync(
    target.parent.path,
    followLinks: true,
  );
  if (parentType != FileSystemEntityType.directory) {
    throw FileSystemException(
      'Trace export parent directory does not exist.',
      target.parent.path,
    );
  }
  final random = Random.secure().nextInt(0x7fffffff).toRadixString(16);
  final temp = File('${target.path}.slh-tmp-$pid-$random');
  await temp.create(exclusive: true);
  try {
    await temp.writeAsBytes(bytes, mode: FileMode.writeOnly, flush: true);
    if (FileSystemEntity.typeSync(path, followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw const FormatException(
        'trace export destination appeared before atomic rename.',
      );
    }
    // On Windows rename fails if the target exists; never replace user data.
    await temp.rename(target.path);
  } on Object {
    try {
      if (temp.existsSync()) await temp.delete();
    } on Object {
      // Preserve the original failure; a leftover uniquely named temp is not
      // reported as a successful export.
    }
    rethrow;
  }
}
