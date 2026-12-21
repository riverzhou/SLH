import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

/// Conservative single-window capture bounds (4K fits; huge windows rejected).
const maxDesktopScreenshotDimension = 4096;
const maxDesktopScreenshotPixels = 16 * 1024 * 1024;

final class _Rect extends Struct {
  @Uint32()
  external int left;
  @Uint32()
  external int top;
  @Uint32()
  external int right;
  @Uint32()
  external int bottom;
}

final class _BitmapInfoHeader extends Struct {
  @Uint32()
  external int biSize;
  @Int32()
  external int biWidth;
  @Int32()
  external int biHeight;
  @Uint16()
  external int biPlanes;
  @Uint16()
  external int biBitCount;
  @Uint32()
  external int biCompression;
  @Uint32()
  external int biSizeImage;
  @Int32()
  external int biXPelsPerMeter;
  @Int32()
  external int biYPelsPerMeter;
  @Uint32()
  external int biClrUsed;
  @Uint32()
  external int biClrImportant;
}

/// Captures one visible window as an opaque RGB PNG entirely in memory.
///
/// Uses PrintWindow first (including occluded content the window chooses to
/// render), falling back to a BitBlt from the window DC. The caller validates
/// hwnd visibility/identity and retains the returned bytes as a bounded temp
/// artifact. Pixel content is untrusted observed data.
({Uint8List bytes, int width, int height}) captureWin32WindowPng(int hwnd) {
  if (!Platform.isWindows) {
    throw StateError('Windows desktop screenshots are Windows-only.');
  }
  final user32 = DynamicLibrary.open('user32.dll');
  final gdi32 = DynamicLibrary.open('gdi32.dll');
  final getWindowRect = user32
      .lookupFunction<
        Int32 Function(Pointer<Void>, Pointer<_Rect>),
        int Function(Pointer<Void>, Pointer<_Rect>)
      >('GetWindowRect');
  final getWindowDc = user32
      .lookupFunction<
        Pointer<Void> Function(Pointer<Void>),
        Pointer<Void> Function(Pointer<Void>)
      >('GetWindowDC');
  final releaseDc = user32
      .lookupFunction<
        Int32 Function(Pointer<Void>, Pointer<Void>),
        int Function(Pointer<Void>, Pointer<Void>)
      >('ReleaseDC');
  final printWindow = user32
      .lookupFunction<
        Int32 Function(Pointer<Void>, Pointer<Void>, Uint32),
        int Function(Pointer<Void>, Pointer<Void>, int)
      >('PrintWindow');
  final createCompatibleDc = gdi32
      .lookupFunction<
        Pointer<Void> Function(Pointer<Void>),
        Pointer<Void> Function(Pointer<Void>)
      >('CreateCompatibleDC');
  final createCompatibleBitmap = gdi32
      .lookupFunction<
        Pointer<Void> Function(Pointer<Void>, Int32, Int32),
        Pointer<Void> Function(Pointer<Void>, int, int)
      >('CreateCompatibleBitmap');
  final selectObject = gdi32
      .lookupFunction<
        Pointer<Void> Function(Pointer<Void>, Pointer<Void>),
        Pointer<Void> Function(Pointer<Void>, Pointer<Void>)
      >('SelectObject');
  final bitBlt = gdi32
      .lookupFunction<
        Int32 Function(
          Pointer<Void>,
          Int32,
          Int32,
          Int32,
          Int32,
          Pointer<Void>,
          Int32,
          Int32,
          Uint32,
        ),
        int Function(
          Pointer<Void>,
          int,
          int,
          int,
          int,
          Pointer<Void>,
          int,
          int,
          int,
        )
      >('BitBlt');
  final getDIBits = gdi32
      .lookupFunction<
        Int32 Function(
          Pointer<Void>,
          Pointer<Void>,
          Uint32,
          Uint32,
          Pointer<Uint8>,
          Pointer<_BitmapInfoHeader>,
          Uint32,
        ),
        int Function(
          Pointer<Void>,
          Pointer<Void>,
          int,
          int,
          Pointer<Uint8>,
          Pointer<_BitmapInfoHeader>,
          int,
        )
      >('GetDIBits');
  final deleteObject = gdi32
      .lookupFunction<
        Int32 Function(Pointer<Void>),
        int Function(Pointer<Void>)
      >('DeleteObject');
  final deleteDc = gdi32
      .lookupFunction<
        Int32 Function(Pointer<Void>),
        int Function(Pointer<Void>)
      >('DeleteDC');

  final window = Pointer<Void>.fromAddress(hwnd);
  final rect = calloc<_Rect>();
  Pointer<Void> windowDc = nullptr;
  Pointer<Void> memoryDc = nullptr;
  Pointer<Void> bitmap = nullptr;
  Pointer<Void> oldBitmap = nullptr;
  Pointer<Uint8> pixels = nullptr;
  final info = calloc<_BitmapInfoHeader>();
  try {
    if (getWindowRect(window, rect) == 0) {
      throw StateError('Could not read the window bounds.');
    }
    final width = rect.ref.right - rect.ref.left;
    final height = rect.ref.bottom - rect.ref.top;
    if (width <= 0 ||
        height <= 0 ||
        width > maxDesktopScreenshotDimension ||
        height > maxDesktopScreenshotDimension ||
        width * height > maxDesktopScreenshotPixels) {
      throw StateError(
        'Window dimensions are outside the positive bounded screenshot '
        'limits.',
      );
    }
    windowDc = getWindowDc(window);
    if (windowDc == nullptr) {
      throw StateError('Could not obtain the window device context.');
    }
    memoryDc = createCompatibleDc(windowDc);
    if (memoryDc == nullptr) {
      throw StateError('Could not create a capture device context.');
    }
    bitmap = createCompatibleBitmap(windowDc, width, height);
    if (bitmap == nullptr) {
      throw StateError('Could not allocate the capture bitmap.');
    }
    oldBitmap = selectObject(memoryDc, bitmap);
    var captured = printWindow(window, memoryDc, 2) != 0;
    if (!captured) {
      captured =
          bitBlt(memoryDc, 0, 0, width, height, windowDc, 0, 0, 0x00CC0020) !=
          0;
    }
    if (!captured) {
      throw StateError('Window capture failed.');
    }
    selectObject(memoryDc, oldBitmap);
    oldBitmap = nullptr;
    info.ref
      ..biSize = sizeOf<_BitmapInfoHeader>()
      ..biWidth = width
      ..biHeight = -height
      ..biPlanes = 1
      ..biBitCount = 32
      ..biCompression = 0
      ..biSizeImage = 0
      ..biXPelsPerMeter = 0
      ..biYPelsPerMeter = 0
      ..biClrUsed = 0
      ..biClrImportant = 0;
    pixels = calloc<Uint8>(width * height * 4);
    final scanned = getDIBits(memoryDc, bitmap, 0, height, pixels, info, 0);
    if (scanned != height) {
      throw StateError('Could not read captured window pixels.');
    }
    final bgra = pixels.asTypedList(width * height * 4);
    final rgba = Uint8List(width * height * 4);
    for (var i = 0; i < bgra.length; i += 4) {
      rgba[i] = bgra[i + 2];
      rgba[i + 1] = bgra[i + 1];
      rgba[i + 2] = bgra[i];
      rgba[i + 3] = 0xFF;
    }
    final png = _encodeRgbPng(rgba, width, height);
    if (png.length > 16 * 1024 * 1024) {
      throw StateError('Window screenshot exceeds the 16 MiB artifact limit.');
    }
    return (bytes: png, width: width, height: height);
  } finally {
    if (oldBitmap != nullptr) selectObject(memoryDc, oldBitmap);
    if (bitmap != nullptr) deleteObject(bitmap);
    if (memoryDc != nullptr) deleteDc(memoryDc);
    if (windowDc != nullptr) releaseDc(window, windowDc);
    if (pixels != nullptr) calloc.free(pixels);
    calloc.free(info);
    calloc.free(rect);
  }
}

Uint8List _encodeRgbPng(Uint8List rgba, int width, int height) {
  final raw = Uint8List((width * 4 + 1) * height);
  for (var y = 0; y < height; y++) {
    final outOffset = y * (width * 4 + 1);
    raw[outOffset] = 0;
    raw.setRange(outOffset + 1, outOffset + 1 + width * 4, rgba, y * width * 4);
  }
  final compressed = ZLibEncoder(level: 6).convert(raw);
  final out = BytesBuilder(copy: false);
  out.add(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  final ihdr = ByteData(13)
    ..setUint32(0, width)
    ..setUint32(4, height)
    ..setUint8(8, 8)
    ..setUint8(9, 6)
    ..setUint8(10, 0)
    ..setUint8(11, 0)
    ..setUint8(12, 0);
  _addPngChunk(out, 'IHDR', ihdr.buffer.asUint8List());
  _addPngChunk(out, 'IDAT', compressed);
  _addPngChunk(out, 'IEND', const []);
  return out.takeBytes();
}

void _addPngChunk(BytesBuilder out, String type, List<int> data) {
  final typeBytes = type.codeUnits;
  final length = ByteData(4)..setUint32(0, data.length);
  out.add(length.buffer.asUint8List());
  out.add(typeBytes);
  out.add(data);
  var crc = 0xFFFFFFFF;
  for (final value in [...typeBytes, ...data]) {
    crc = _crcTable[(crc ^ value) & 0xFF] ^ (crc >> 8);
  }
  final crcBytes = ByteData(4)..setUint32(0, (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF);
  out.add(crcBytes.buffer.asUint8List());
}

final List<int> _crcTable = List<int>.generate(256, (n) {
  var c = n;
  for (var i = 0; i < 8; i++) {
    c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});
