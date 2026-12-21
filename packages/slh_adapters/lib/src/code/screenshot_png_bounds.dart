/// Largest accepted raster width or height for browser screenshots.
const maxScreenshotDimension = 16384;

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
