import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

final class _ClientRect extends Struct {
  @Int32()
  external int left;
  @Int32()
  external int top;
  @Int32()
  external int right;
  @Int32()
  external int bottom;
}

({int width, int height})? win32ClientSize(int hwnd) {
  if (!Platform.isWindows) return null;
  final user32 = DynamicLibrary.open('user32.dll');
  final getClientRect = user32
      .lookupFunction<
        Int32 Function(Pointer<Void>, Pointer<_ClientRect>),
        int Function(Pointer<Void>, Pointer<_ClientRect>)
      >('GetClientRect');
  final rect = calloc<_ClientRect>();
  try {
    if (getClientRect(Pointer<Void>.fromAddress(hwnd), rect) == 0) return null;
    final width = rect.ref.right - rect.ref.left;
    final height = rect.ref.bottom - rect.ref.top;
    return width > 0 && height > 0 ? (width: width, height: height) : null;
  } finally {
    calloc.free(rect);
  }
}

/// Posts one bounded left-button click at explicit client coordinates.
///
/// Uses PostMessageW to the supplied window only: no cursor movement, global
/// hook, activation, focus call or arbitrary coordinates outside the caller's
/// validated client rectangle. Callers own allowlist/approval and revalidation.
bool postWin32ClientLeftClick(int hwnd, int x, int y) {
  if (!Platform.isWindows) {
    throw StateError('Windows mouse input is Windows-only.');
  }
  if (x < 0 || y < 0 || x > 0xFFFF || y > 0xFFFF) {
    throw ArgumentError('Client coordinates are outside the message range.');
  }
  final user32 = DynamicLibrary.open('user32.dll');
  final post = user32
      .lookupFunction<
        Int32 Function(Pointer<Void>, Uint32, UintPtr, IntPtr),
        int Function(Pointer<Void>, int, int, int)
      >('PostMessageW');
  final window = Pointer<Void>.fromAddress(hwnd);
  final point = (y << 16) | (x & 0xFFFF);
  final moved = post(window, 0x0200, 0, point);
  final down = post(window, 0x0201, 1, point);
  final up = post(window, 0x0202, 0, point);
  return moved != 0 && down != 0 && up != 0;
}
