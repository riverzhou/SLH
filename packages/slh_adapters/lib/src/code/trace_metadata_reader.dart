import 'dart:convert';
import 'dart:io';

import 'package:slh_domain/slh_domain.dart';

/// Reads one explicitly chosen local metadata-only trace file (at most 1 MiB).
///
/// This is a library primitive, not a model tool. It never captures, writes,
/// installs, executes or replays anything and does not open referenced paths.
/// The file is untrusted input; malformed/oversized content is rejected.
Future<List<TraceRecord>> readTraceMetadataFile(String path) async {
  final file = File(path);
  final type = FileSystemEntity.typeSync(path, followLinks: true);
  if (type == FileSystemEntityType.notFound) {
    throw FileSystemException('Trace metadata file does not exist.', path);
  }
  if (type != FileSystemEntityType.file) {
    throw const FormatException('trace metadata path is not a regular file.');
  }
  final length = await file.length();
  if (length > maxTraceRecordTotalBytes) {
    throw const FormatException('trace file exceeds the 1 MiB byte bound.');
  }
  final bytes = await file.readAsBytes();
  if (bytes.length > maxTraceRecordTotalBytes) {
    throw const FormatException('trace file exceeds the 1 MiB byte bound.');
  }
  final String text;
  try {
    text = utf8.decode(bytes);
  } on FormatException {
    throw const FormatException('trace file is not valid UTF-8.');
  }
  final lines = const LineSplitter().convert(text);
  return decodeTraceRecordJsonLines(lines);
}
