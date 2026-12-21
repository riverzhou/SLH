/// Largest accepted raster width or height for browser screenshots.
const maxScreenshotDimension = 16384;

/// Checks the PNG signature plus a complete, structurally sane IHDR chunk.
///
/// The IHDR is 8 signature bytes + 4 length bytes + 4 type bytes + 13 data
/// bytes + 4 CRC bytes. This checks the IHDR chunk CRC; the pixel payload is
/// validated by the downstream image decoder/provider, so this only guards
/// the header before recording dimensions or retaining an artifact.
bool hasValidPngIhdrHeader(List<int> bytes) {
  const signature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  const ihdr = [0x49, 0x48, 0x44, 0x52];
  if (bytes.length < 33) return false;
  for (var i = 0; i < signature.length; i++) {
    if (bytes[i] != signature[i]) return false;
  }
  if (bytes[8] != 0 || bytes[9] != 0 || bytes[10] != 0 || bytes[11] != 13) {
    return false;
  }
  for (var i = 0; i < ihdr.length; i++) {
    if (bytes[12 + i] != ihdr[i]) return false;
  }
  final expected =
      (bytes[29] << 24) | (bytes[30] << 16) | (bytes[31] << 8) | bytes[32];
  return _pngCrc32(bytes, 12, 29) == expected;
}

int _pngCrc32(List<int> bytes, int start, int end) {
  var crc = 0xFFFFFFFF;
  for (var i = start; i < end; i++) {
    crc = _pngCrcTable[(crc ^ bytes[i]) & 0xFF] ^ (crc >> 8);
  }
  return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}

final List<int> _pngCrcTable = List<int>.generate(256, (n) {
  var c = n;
  for (var i = 0; i < 8; i++) {
    c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});

/// Checks IHDR width/height are positive and within the accepted pixel budget.
///
/// Callers must first validate the PNG signature and IHDR type with their
/// parser-specific header check; this helper only reads the two dimensions.
bool hasBoundedPngDimensions(List<int> bytes) {
  if (bytes.length < 24) return false;
  final width =
      (bytes[16] << 24) | (bytes[17] << 16) | (bytes[18] << 8) | bytes[19];
  final height =
      (bytes[20] << 24) | (bytes[21] << 16) | (bytes[22] << 8) | bytes[23];
  return width > 0 &&
      height > 0 &&
      width <= maxScreenshotDimension &&
      height <= maxScreenshotDimension;
}
