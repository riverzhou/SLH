import 'dart:ffi';
import 'dart:io';

/// Posts bounded printable UTF-16 text as WM_CHAR messages to one window.
///
/// Does not use the clipboard, IME, a global hook, focus or activation.
/// Callers validate bounds/allowlist, ask for per-call approval and redact the
/// text from displayed prompts/evidence.
bool postWin32TextChars(int hwnd, String text) {
  if (!Platform.isWindows) {
    throw StateError('Windows text input is Windows-only.');
  }
  final units = text.codeUnits;
  if (units.isEmpty || units.length > 200) {
    throw ArgumentError.value(text.length, 'text', 'invalid length');
  }
  if (units.any((unit) => unit < 0x20 || unit == 0x7F)) {
    throw ArgumentError.value(text, 'text', 'ASCII control character');
  }
  final user32 = DynamicLibrary.open('user32.dll');
  final post = user32
      .lookupFunction<
        Int32 Function(Pointer<Void>, Uint32, UintPtr, IntPtr),
        int Function(Pointer<Void>, int, int, int)
      >('PostMessageW');
  final window = Pointer<Void>.fromAddress(hwnd);
  for (final unit in units) {
    if (post(window, 0x0102, unit, 1) == 0) return false;
  }
  return true;
}
