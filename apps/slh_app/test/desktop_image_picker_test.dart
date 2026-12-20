import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:slh_app/src/desktop_image_picker.dart';

void main() {
  test('parses a single Windows OpenFileName buffer as one absolute path', () {
    expect(
      parseWindowsOpenFileBuffer(
        'C:\\Users\\river\\Pictures\\screen.png\u0000\u0000',
      ),
      ['C:\\Users\\river\\Pictures\\screen.png'],
    );
    expect(parseWindowsOpenFileBuffer('\u0000\u0000'), isEmpty);
  });

  test('joins multi-select Windows file names under the chosen directory', () {
    final separator = Platform.pathSeparator;
    expect(
      parseWindowsOpenFileBuffer(
        'C:\\Pictures\u0000shot-1.png\u0000shot-2.jpg\u0000\u0000',
      ),
      [
        'C:\\Pictures${separator}shot-1.png',
        'C:\\Pictures${separator}shot-2.jpg',
      ],
    );
    expect(
      parseWindowsOpenFileBuffer(
        'C:\\Pictures\u0000D:\\Other\\shot.png\u0000\u0000',
      ),
      ['D:\\Other\\shot.png'],
    );
  });
}
