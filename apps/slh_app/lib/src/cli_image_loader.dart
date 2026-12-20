import 'dart:io';

import 'package:slh_domain/slh_domain.dart';

/// Loads user-selected raster images for a single CLI prompt.
///
/// Paths are explicit operator input (not model input) and may live anywhere
/// readable by the current user. The returned value contains only bounded,
/// immutable bytes and a safe display name; paths are never sent to a provider.
List<MessageImage> loadMessageImages(List<String> paths) {
  if (paths.length > MessageImage.maxImagesPerMessage) {
    throw FormatException(
      '最多支持 ${MessageImage.maxImagesPerMessage} 张图片（实际 ${paths.length} 张）。',
    );
  }
  return [for (final path in paths) _loadImage(path)];
}

MessageImage _loadImage(String rawPath) {
  final path = rawPath.trim();
  if (path.isEmpty) {
    throw const FormatException('--image 路径不能为空。');
  }
  try {
    final file = File(path);
    if (!file.existsSync()) {
      throw FormatException('图片不存在: $path');
    }
    if (file.lengthSync() > MessageImage.maxBytes) {
      throw FormatException(
        '图片超过 ${MessageImage.maxBytes ~/ (1024 * 1024)} MiB 限制: $path',
      );
    }
    return MessageImage.fromBytes(
      file.readAsBytesSync(),
      name: file.absolute.uri.pathSegments.last,
    );
  } on FileSystemException catch (error) {
    throw FormatException('无法读取图片 $path: ${error.message}');
  } on ArgumentError {
    throw FormatException('不支持的图片 $path；需要 PNG、JPEG、WebP 或 GIF（每张≤16 MiB）。');
  }
}
