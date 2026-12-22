import 'dart:typed_data';

/// One binary image attached to a user message.
///
/// The domain keeps the original bytes and their detected media type; it never
/// decodes pixels or reads files. The supported types are the raster formats
/// accepted by the pinned model clients (PNG, JPEG, WebP and GIF). SVG and
/// other text formats are deliberately rejected.
final class MessageImage {
  factory MessageImage.fromBytes(List<int> bytes, {String? name}) {
    if (bytes.isEmpty) {
      throw ArgumentError.value(
        bytes,
        'bytes',
        'Image bytes must not be empty.',
      );
    }
    if (bytes.length > maxBytes) {
      throw ArgumentError.value(
        bytes.length,
        'bytes',
        'Image exceeds the $maxBytes byte limit.',
      );
    }
    final normalized = Uint8List.fromList(bytes).asUnmodifiableView();
    final mediaType = _detectMediaType(normalized);
    if (mediaType == null) {
      throw ArgumentError.value(
        bytes,
        'bytes',
        'Unsupported image bytes; PNG, JPEG, WebP or GIF expected.',
      );
    }
    final trimmedName = name?.trim();
    if (trimmedName != null &&
        (trimmedName.isEmpty ||
            trimmedName.length > 255 ||
            trimmedName.codeUnits.any((unit) => unit < 0x20 || unit == 0x7f))) {
      throw ArgumentError.value(
        name,
        'name',
        'Image name must be at most 255 single-line characters.',
      );
    }
    return MessageImage._(
      bytes: normalized,
      mediaType: mediaType,
      name: trimmedName,
    );
  }

  const MessageImage._({
    required this.bytes,
    required this.mediaType,
    required this.name,
  });

  /// Bounded, read-only image bytes.
  final Uint8List bytes;

  /// One of [supportedMediaTypes], detected from the bytes.
  final String mediaType;

  /// Optional display/provenance label; never used as a path.
  final String? name;

  static const int maxBytes = 16 * 1024 * 1024;
  static const int maxImagesPerMessage = 10;

  /// Coarse local budget allowance; not a provider tokenizer result.
  static const int estimatedTokens = 1200;
  static const Set<String> supportedMediaTypes = {
    'image/png',
    'image/jpeg',
    'image/webp',
    'image/gif',
  };

  static String? _detectMediaType(Uint8List bytes) {
    bool startsWith(List<int> signature) {
      if (bytes.length < signature.length) return false;
      for (var i = 0; i < signature.length; i++) {
        if (bytes[i] != signature[i]) return false;
      }
      return true;
    }

    if (startsWith(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
      return 'image/png';
    }
    if (startsWith(const [0xFF, 0xD8, 0xFF])) return 'image/jpeg';
    if (startsWith(const [0x47, 0x49, 0x46, 0x38])) {
      final gif87 = startsWith(const [0x47, 0x49, 0x46, 0x38, 0x37, 0x61]);
      final gif89 = startsWith(const [0x47, 0x49, 0x46, 0x38, 0x39, 0x61]);
      if (gif87 || gif89) return 'image/gif';
    }
    if (bytes.length >= 12 &&
        startsWith(const [0x52, 0x49, 0x46, 0x46]) &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'image/webp';
    }
    return null;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! MessageImage ||
        other.mediaType != mediaType ||
        other.name != name ||
        other.bytes.length != bytes.length) {
      return false;
    }
    for (var i = 0; i < bytes.length; i++) {
      if (bytes[i] != other.bytes[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(mediaType, name, Object.hashAll(bytes));
}
