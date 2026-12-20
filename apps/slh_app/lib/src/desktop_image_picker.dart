import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:slh_app/src/cli_image_loader.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:win32/win32.dart';

/// Opens the platform image chooser and validates the chosen files.
///
/// This is supplied by the composition root to the UI through
/// `chatImagePickerProvider`. The dialog itself does not read pixels; only
/// [loadMessageImages] turns the selected paths into bounded domain values.
/// An empty list means the user cancelled.
Future<List<MessageImage>> pickChatImagesWithPlatformDialog() async {
  final paths = await _pickImagePaths();
  if (paths.isEmpty) return const <MessageImage>[];
  return loadMessageImages(paths);
}

Future<List<String>> _pickImagePaths() async {
  if (Platform.isWindows) return _pickWindowsImages();
  if (Platform.isLinux) return _pickLinuxImages();
  if (Platform.isMacOS) return _pickMacImages();
  throw const FormatException('当前平台未提供图片选择器。');
}

List<String> _pickWindowsImages() {
  final arena = Arena();
  try {
    const bufferChars = 32768;
    final ofn = arena<OPENFILENAME>();
    final fileBuffer = arena<WCHAR>(bufferChars);
    final filePtr = PWSTR(fileBuffer.cast<Utf16>());
    final filter =
        '图片 (*.png;*.jpg;*.jpeg;*.webp;*.gif)\u0000'
        '*.png;*.jpg;*.jpeg;*.webp;*.gif\u0000'
        '所有文件 (*.*)\u0000*.*\u0000\u0000';
    final filterBuffer = arena<WCHAR>(filter.length + 1);
    PWSTR(filterBuffer.cast<Utf16>()).setString(filter);
    const title = '选择图片（最多 4 张）';
    final titleBuffer = arena<WCHAR>(title.length + 1);
    final titlePtr = PWSTR(titleBuffer.cast<Utf16>())..setString(title);

    ofn.ref
      ..lStructSize = sizeOf<OPENFILENAME>()
      ..lpstrFilter = PWSTR(filterBuffer.cast<Utf16>())
      ..lpstrFile = filePtr
      ..nMaxFile = bufferChars
      ..lpstrTitle = titlePtr
      ..nFilterIndex = 1
      ..Flags =
          OFN_ALLOWMULTISELECT |
          OFN_EXPLORER |
          OFN_FILEMUSTEXIST |
          OFN_PATHMUSTEXIST |
          OFN_NOCHANGEDIR;
    final ok = GetOpenFileName(ofn);
    if (!ok) return const <String>[];
    return parseWindowsOpenFileBuffer(
      filePtr.toDartString(length: bufferChars),
    );
  } finally {
    arena.releaseAll();
  }
}

/// Parses the double-NUL-separated buffer returned by `GetOpenFileNameW`.
///
/// A single selection is one full path. With `OFN_ALLOWMULTISELECT` the first
/// entry is the directory and the following non-empty entries are file names.
List<String> parseWindowsOpenFileBuffer(String buffer) {
  final entries = buffer
      .split('\u0000')
      .where((entry) => entry.isNotEmpty)
      .toList(growable: false);
  if (entries.isEmpty) return const <String>[];
  if (entries.length == 1) return [entries.single];
  final directory = entries.first;
  final separator = Platform.pathSeparator;
  return [
    for (final name in entries.skip(1))
      name.contains(RegExp(r'[\\/]')) || name.contains(':')
          ? name
          : '$directory$separator$name',
  ];
}

Future<List<String>> _pickLinuxImages() async {
  try {
    final result = await Process.run('zenity', [
      '--file-selection',
      '--multiple',
      '--separator=\n',
      '--title=选择图片（最多 4 张）',
      '--file-filter=图片文件 | *.png *.jpg *.jpeg *.webp *.gif',
    ]);
    if (result.exitCode == 1) return const <String>[];
    if (result.exitCode != 0) {
      throw FormatException('无法打开图片选择器（zenity 退出 ${result.exitCode}）。');
    }
    return result.stdout
        .toString()
        .split('\n')
        .map((path) => path.trim())
        .where((path) => path.isNotEmpty)
        .toList(growable: false);
  } on ProcessException catch (error) {
    throw FormatException('无法打开图片选择器：${error.message}');
  }
}

Future<List<String>> _pickMacImages() async {
  const script = '''
set chosenFiles to choose file with prompt "选择图片（最多 4 张）" of type {"public.image"} with multiple selections allowed
set output to ""
repeat with chosenFile in chosenFiles
  set output to output & (POSIX path of chosenFile) & linefeed
end repeat
return output
''';
  try {
    final result = await Process.run('osascript', ['-e', script]);
    if (result.exitCode != 0) {
      final error = result.stderr.toString();
      if (error.contains('User canceled') || error.contains('-128')) {
        return const <String>[];
      }
      throw const FormatException('无法打开图片选择器。');
    }
    return result.stdout
        .toString()
        .split('\n')
        .map((path) => path.trim())
        .where((path) => path.isNotEmpty)
        .toList(growable: false);
  } on ProcessException catch (error) {
    throw FormatException('无法打开图片选择器：${error.message}');
  }
}
