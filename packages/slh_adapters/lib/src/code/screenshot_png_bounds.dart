/// Largest accepted raster width or height for browser screenshots.
const maxScreenshotDimension = 16384;

/// Checks the PNG signature plus a complete, structurally sane IHDR chunk.
///
/// The IHDR is 8 signature bytes + 4 length bytes + 4 type bytes + 13 data
/// bytes + 4 CRC bytes. The CRC and pixel payload are validated by the
/// downstream image decoder/provider; this guards the basic header shape
/// before recording dimensions or retaining a temporary artifact.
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
  return true;
}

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
