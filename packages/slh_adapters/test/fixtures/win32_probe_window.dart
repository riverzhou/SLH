// PowerShell-free real window fixture for the Windows desktop observation
// tests. It creates one visible WIN32 top-level window with built-in static
// controls, prints its hwnd and pumps messages until the parent kills it.
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

typedef _CreateWindowExWNative = Pointer<Void> Function(
  Uint32,
  Pointer<Uint16>,
  Pointer<Uint16>,
  Uint32,
  Int32,
  Int32,
  Int32,
  Int32,
  Pointer<Void>,
  Pointer<Void>,
  Pointer<Void>,
  Pointer<Void>,
);

typedef _CreateWindowExWDart = Pointer<Void> Function(
  int,
  Pointer<Uint16>,
  Pointer<Uint16>,
  int,
  int,
  int,
  int,
  int,
  Pointer<Void>,
  Pointer<Void>,
  Pointer<Void>,
  Pointer<Void>,
);

void main(List<String> arguments) {
  if (!Platform.isWindows) {
    stderr.writeln('Win32 probe window is Windows-only.');
    exitCode = 65;
    return;
  }
  final title = arguments.isEmpty ? 'SLH UIA probe' : arguments.first;
  final user32 = DynamicLibrary.open('user32.dll');
  final createWindowEx = user32
      .lookupFunction<_CreateWindowExWNative, _CreateWindowExWDart>(
        'CreateWindowExW',
      );
  final showWindow = user32
      .lookupFunction<
        Int32 Function(Pointer<Void>, Int32),
        int Function(Pointer<Void>, int)
      >('ShowWindow');
  final updateWindow = user32
      .lookupFunction<
        Int32 Function(Pointer<Void>),
        int Function(Pointer<Void>)
      >('UpdateWindow');
  final getMessage = user32
      .lookupFunction<
        Int32 Function(Pointer<Uint8>, Pointer<Void>, Uint32, Uint32),
        int Function(Pointer<Uint8>, Pointer<Void>, int, int)
      >('GetMessageW');
  final translateMessage = user32
      .lookupFunction<
        Int32 Function(Pointer<Uint8>),
        int Function(Pointer<Uint8>)
      >('TranslateMessage');
  final dispatchMessage = user32
      .lookupFunction<
        IntPtr Function(Pointer<Uint8>),
        int Function(Pointer<Uint8>)
      >('DispatchMessageW');

  const wsOverlappedWindow = 0x00CF0000;
  const wsVisible = 0x10000000;

  final className = _utf16('STATIC');
  final titlePtr = _utf16(title);
  final window = createWindowEx(
    0,
    className,
    titlePtr,
    wsOverlappedWindow | wsVisible,
    120,
    120,
    460,
    280,
    nullptr,
    nullptr,
    nullptr,
    nullptr,
  );
  calloc.free(className);
  calloc.free(titlePtr);
  if (window.address == 0) {
    stderr.writeln('CreateWindowExW failed (error ${_getLastError()}).');
    exitCode = 70;
    return;
  }
  _child(
    createWindowEx,
    window,
    'STATIC',
    'Read-only accessibility probe label',
    20,
    20,
    400,
    24,
  );
  _child(createWindowEx, window, 'BUTTON', 'Probe action', 20, 55, 160, 32);
  _child(createWindowEx, window, 'STATIC', 'Probe group', 20, 100, 400, 24);
  _child(
    createWindowEx,
    window,
    'STATIC',
    'Nested probe text',
    40,
    130,
    360,
    24,
  );
  showWindow(window, 5);
  updateWindow(window);
  stdout.writeln(window.address);
  stdout.flush();
  final message = calloc<Uint8>(256);
  try {
    while (getMessage(message, nullptr, 0, 0) > 0) {
      translateMessage(message);
      dispatchMessage(message);
    }
  } finally {
    calloc.free(message);
  }
}

void _child(
  _CreateWindowExWDart createWindowEx,
  Pointer<Void> parent,
  String className,
  String text,
  int x,
  int y,
  int width,
  int height,
) {
  const wsVisible = 0x10000000;
  const wsChild = 0x40000000;
  final cls = _utf16(className);
  final label = _utf16(text);
  final child = createWindowEx(
    0,
    cls,
    label,
    wsChild | wsVisible,
    x,
    y,
    width,
    height,
    parent,
    nullptr,
    nullptr,
    nullptr,
  );
  calloc.free(cls);
  calloc.free(label);
  if (child.address == 0) {
    throw StateError('CreateWindowExW child failed (${_getLastError()}).');
  }
}

Pointer<Uint16> _utf16(String value) {
  final units = value.codeUnits;
  final pointer = calloc<Uint16>(units.length + 1);
  for (var i = 0; i < units.length; i++) {
    (pointer + i).value = units[i];
  }
  (pointer + units.length).value = 0;
  return pointer;
}

int _getLastError() {
  final kernel32 = DynamicLibrary.open('kernel32.dll');
  final getLastError = kernel32
      .lookupFunction<Uint32 Function(), int Function()>('GetLastError');
  return getLastError();
}
