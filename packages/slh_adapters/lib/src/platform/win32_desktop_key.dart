import 'dart:ffi';
import 'dart:io';

/// Posts one bounded virtual-key press to an explicit Windows window.
///
/// This does not move the cursor, inject characters, or use a global keyboard
/// hook. Callers own window validation/allowlisting and per-call user approval.
bool postWin32VirtualKey(int hwnd, String key) {
  if (!Platform.isWindows) {
    throw StateError('Windows key input is Windows-only.');
  }
  final virtualKey = switch (key) {
    'Enter' => 0x0D,
    'Tab' => 0x09,
    'Escape' => 0x1B,
    'Space' => 0x20,
    'PageUp' => 0x21,
    'PageDown' => 0x22,
    'Insert' => 0x2D,
    'Backspace' => 0x08,
    'Delete' => 0x2E,
    'Left' => 0x25,
    'Up' => 0x26,
    'Right' => 0x27,
    'Down' => 0x28,
    'Home' => 0x24,
    'End' => 0x23,
    _ => throw ArgumentError.value(key, 'key', 'unsupported key'),
  };
  final user32 = DynamicLibrary.open('user32.dll');
  final post = user32
      .lookupFunction<
        Int32 Function(Pointer<Void>, Uint32, UintPtr, IntPtr),
        int Function(Pointer<Void>, int, int, int)
      >('PostMessageW');
  final window = Pointer<Void>.fromAddress(hwnd);
  final down = post(window, 0x0100, virtualKey, 1);
  if (down == 0) return false;
  final up = post(window, 0x0101, virtualKey, 0xC0000001);
  return up != 0;
}
