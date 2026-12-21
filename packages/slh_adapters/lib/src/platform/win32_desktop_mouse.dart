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

final class _ClientPoint extends Struct {
  @Int32()
  external int x;
  @Int32()
  external int y;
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
bool postWin32ClientLeftClick(int hwnd, int x, int y) =>
    postWin32ClientButtonClick(hwnd, x, y, 'left');

/// Posts one bounded left/right/middle button click at explicit client pixels.
bool postWin32ClientButtonClick(int hwnd, int x, int y, String button) {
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
  final (int downMessage, int upMessage, int downWParam) = switch (button) {
    'left' => (0x0201, 0x0202, 1),
    'right' => (0x0204, 0x0205, 2),
    'middle' => (0x0207, 0x0208, 0x10),
    _ => throw ArgumentError.value(button, 'button', 'unsupported button'),
  };
  final moved = post(window, 0x0200, 0, point);
  final down = post(window, downMessage, downWParam, point);
  final up = post(window, upMessage, 0, point);
  return moved != 0 && down != 0 && up != 0;
}

/// Posts one bounded left-button double-click (down/up/dblclk/up) to a window.
bool postWin32ClientDoubleClick(int hwnd, int x, int y) {
  if (!Platform.isWindows) {
    throw StateError('Windows mouse input is Windows-only.');
  }
  if (x < 0 || y < 0 || x > 0xFFFF || y > 0xFFFF) {
    throw ArgumentError('Client coordinates are outside message range.');
  }
  final user32 = DynamicLibrary.open('user32.dll');
  final post = user32
      .lookupFunction<
        Int32 Function(Pointer<Void>, Uint32, UintPtr, IntPtr),
        int Function(Pointer<Void>, int, int, int)
      >('PostMessageW');
  final window = Pointer<Void>.fromAddress(hwnd);
  final point = (y << 16) | (x & 0xFFFF);
  return post(window, 0x0200, 0, point) != 0 &&
      post(window, 0x0201, 1, point) != 0 &&
      post(window, 0x0202, 0, point) != 0 &&
      post(window, 0x0203, 1, point) != 0 &&
      post(window, 0x0202, 0, point) != 0;
}

/// Posts one bounded left-button drag from client start to end.
bool postWin32ClientLeftDrag(int hwnd, int fromX, int fromY, int toX, int toY) {
  if (!Platform.isWindows) {
    throw StateError('Windows mouse input is Windows-only.');
  }
  for (final value in [fromX, fromY, toX, toY]) {
    if (value < 0 || value > 0xFFFF) {
      throw ArgumentError('Client coordinates are outside message range.');
    }
  }
  final user32 = DynamicLibrary.open('user32.dll');
  final post = user32
      .lookupFunction<
        Int32 Function(Pointer<Void>, Uint32, UintPtr, IntPtr),
        int Function(Pointer<Void>, int, int, int)
      >('PostMessageW');
  final window = Pointer<Void>.fromAddress(hwnd);
  final start = (fromY << 16) | (fromX & 0xFFFF);
  final end = (toY << 16) | (toX & 0xFFFF);
  return post(window, 0x0200, 0, start) != 0 &&
      post(window, 0x0201, 1, start) != 0 &&
      post(window, 0x0200, 1, end) != 0 &&
      post(window, 0x0202, 0, end) != 0;
}

/// Posts one wheel notch at a client-area point.
///
/// direction up/down uses WM_MOUSEWHEEL; right/left uses WM_MOUSEHWHEEL.
bool postWin32ClientWheel(int hwnd, int x, int y, {required String direction}) {
  if (!Platform.isWindows) {
    throw StateError('Windows mouse input is Windows-only.');
  }
  if (x < 0 || y < 0 || x > 0xFFFF || y > 0xFFFF) {
    throw ArgumentError('Client coordinates are outside message range.');
  }
  final user32 = DynamicLibrary.open('user32.dll');
  final point = calloc<_ClientPoint>()
    ..ref.x = x
    ..ref.y = y;
  try {
    final clientToScreen = user32
        .lookupFunction<
          Int32 Function(Pointer<Void>, Pointer<_ClientPoint>),
          int Function(Pointer<Void>, Pointer<_ClientPoint>)
        >('ClientToScreen');
    if (clientToScreen(Pointer<Void>.fromAddress(hwnd), point) == 0) {
      return false;
    }
    final screenX = point.ref.x & 0xFFFF;
    final screenY = point.ref.y & 0xFFFF;
    final (message, delta) = switch (direction) {
      'up' => (0x020A, 120),
      'down' => (0x020A, -120),
      'right' => (0x020E, 120),
      'left' => (0x020E, -120),
      _ => throw ArgumentError.value(direction, 'direction', 'unsupported'),
    };
    final wheelParam = (delta & 0xFFFF) << 16;
    final screenParam = (screenY << 16) | screenX;
    final post = user32
        .lookupFunction<
          Int32 Function(Pointer<Void>, Uint32, UintPtr, IntPtr),
          int Function(Pointer<Void>, int, int, int)
        >('PostMessageW');
    return post(
          Pointer<Void>.fromAddress(hwnd),
          message,
          wheelParam,
          screenParam,
        ) !=
        0;
  } finally {
    calloc.free(point);
  }
}
