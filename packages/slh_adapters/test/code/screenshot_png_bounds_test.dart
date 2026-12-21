import 'package:slh_adapters/src/code/screenshot_png_bounds.dart';
import 'package:test/test.dart';

List<int> _header(int width, int height) => [
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0,
  0,
  0,
  13,
  0x49,
  0x48,
  0x44,
  0x52,
  (width >> 24) & 0xFF,
  (width >> 16) & 0xFF,
  (width >> 8) & 0xFF,
  width & 0xFF,
  (height >> 24) & 0xFF,
  (height >> 16) & 0xFF,
  (height >> 8) & 0xFF,
  height & 0xFF,
];

void main() {
  test('PNG screenshot dimensions are positive and bounded', () {
    expect(hasBoundedPngDimensions(_header(1, 1)), isTrue);
    expect(hasBoundedPngDimensions(_header(16384, 16384)), isTrue);
    expect(hasBoundedPngDimensions(_header(0, 1)), isFalse);
    expect(hasBoundedPngDimensions(_header(1, 0)), isFalse);
    expect(hasBoundedPngDimensions(_header(16385, 1)), isFalse);
    expect(hasBoundedPngDimensions(_header(1, 16385)), isFalse);
    expect(hasBoundedPngDimensions(_header(0x7FFFFFFF, 1)), isFalse);
    expect(hasBoundedPngDimensions(const [0x89, 0x50, 0x4E, 0x47]), isFalse);
  });
}
