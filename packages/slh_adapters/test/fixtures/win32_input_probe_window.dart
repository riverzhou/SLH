// Windows-only fixture for controlled UIA input tests. It creates a visible
// top-level window with a push button, an EDIT field and a status STATIC
// control. A small WndProc subclass records button/EDIT events in the status
// text so tests can verify real UIA Invoke/ValuePattern effects.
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

typedef _WndProcNative = IntPtr Function(
  Pointer<Void>,
  Uint32,
  UintPtr,
  IntPtr,
);

late Pointer<Void> _status;
late Pointer<Void> _edit;
late Pointer<Void> _select;
late Pointer<Void> _combo;
late Pointer<Void> _list;
late _CreateWindowExWDart _createWindowEx;
late int Function(Pointer<Void>, Pointer<Uint16>) _setWindowText;
late String Function(Pointer<Void>) _getWindowText;
late int Function(Pointer<Void>, int, int, int) _sendMessage;
late int Function(Pointer<Void>, int, int, int) _postMessage;
late int Function(int, Pointer<Void>, int, int, int) _callWindowProc;
late int _previousProc;
var _invocations = 0;
var _toggles = 0;
var _selections = 0;
var _keyPresses = 0;
var _clicks = 0;
var _typed = '';
var _buttonDown = false;
var _dragging = false;
var _drags = 0;
var _dragStartX = 0;
var _dragStartY = 0;
var _dragMoveX = 0;
var _dragMoveY = 0;
var _wheels = 0;
var _doubleClicks = 0;
var _hwheels = 0;

void main(List<String> arguments) {
  if (!Platform.isWindows) {
    stderr.writeln('Win32 input probe is Windows-only.');
    exitCode = 65;
    return;
  }
  final title = arguments.isEmpty ? 'SLH UIA input probe' : arguments.first;
  final minimized = arguments.length > 1 && arguments[1] == 'minimized';
  final user32 = DynamicLibrary.open('user32.dll');
  final createWindowEx = user32
      .lookupFunction<_CreateWindowExWNative, _CreateWindowExWDart>(
        'CreateWindowExW',
      );
  _createWindowEx = createWindowEx;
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
  final setWindowLongPtr = user32
      .lookupFunction<
        IntPtr Function(Pointer<Void>, Int32, IntPtr),
        int Function(Pointer<Void>, int, int)
      >('SetWindowLongPtrW');
  final callWindowProc = user32
      .lookupFunction<
        IntPtr Function(IntPtr, Pointer<Void>, Uint32, UintPtr, IntPtr),
        int Function(int, Pointer<Void>, int, int, int)
      >('CallWindowProcW');
  _sendMessage = user32
      .lookupFunction<
        IntPtr Function(Pointer<Void>, Uint32, UintPtr, IntPtr),
        int Function(Pointer<Void>, int, int, int)
      >('SendMessageW');
  _postMessage = user32
      .lookupFunction<
        Int32 Function(Pointer<Void>, Uint32, UintPtr, IntPtr),
        int Function(Pointer<Void>, int, int, int)
      >('PostMessageW');
  _callWindowProc = callWindowProc;
  _setWindowText = user32
      .lookupFunction<
        Int32 Function(Pointer<Void>, Pointer<Uint16>),
        int Function(Pointer<Void>, Pointer<Uint16>)
      >('SetWindowTextW');
  _getWindowText = (hwnd) {
    final length = user32
        .lookupFunction<
          Int32 Function(Pointer<Void>),
          int Function(Pointer<Void>)
        >('GetWindowTextLengthW')(hwnd);
    final capacity = length <= 0 ? 1 : length + 2;
    final buffer = calloc<Uint16>(capacity);
    try {
      final copied = user32
          .lookupFunction<
            Int32 Function(Pointer<Void>, Pointer<Uint16>, Int32),
            int Function(Pointer<Void>, Pointer<Uint16>, int)
          >('GetWindowTextW')(hwnd, buffer, capacity);
      if (copied <= 0) return '';
      return String.fromCharCodes([
        for (var i = 0; i < copied; i++) (buffer + i).value,
      ]);
    } finally {
      calloc.free(buffer);
    }
  };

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
    480,
    460,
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
  _child(window, 'STATIC', 'Input probe status label', 20, 20, 420, 24, 0);
  _child(window, 'BUTTON', 'Probe invoke', 20, 55, 160, 32, 101);
  _child(window, 'BUTTON', 'Probe other', 210, 55, 170, 32, 104);
  _child(window, 'STATIC', 'Probe field', 20, 100, 420, 24, 0);
  _edit = _child(window, 'EDIT', 'initial', 20, 130, 400, 28, 102);
  _status = _child(window, 'STATIC', 'Idle', 20, 175, 420, 24, 103);
  _child(window, 'STATIC', 'Probe password label', 20, 205, 420, 20, 0);
  _child(window, 'EDIT', 'pw-secret', 20, 225, 400, 26, 105, 0x20);
  _child(window, 'STATIC', 'Probe locked label', 20, 255, 420, 20, 0);
  _child(window, 'EDIT', 'locked', 20, 275, 400, 26, 106, 0x0800);
  _child(
    window,
    'BUTTON',
    'Disabled action',
    20,
    310,
    160,
    32,
    107,
    0x08000000,
  );
  _child(window, 'BUTTON', 'Probe toggle', 210, 310, 170, 32, 110, 0x03);
  _select = _child(
    window,
    'BUTTON',
    'Probe select',
    20,
    350,
    160,
    32,
    111,
    0x09 | 0x00020000,
  );
  _combo = _child(window, 'COMBOBOX', '', 210, 350, 170, 100, 112, 0x03);
  for (final item in ['Probe one', 'Probe two']) {
    final label = _utf16(item);
    try {
      _sendMessage(_combo, 0x0143, 0, label.address);
    } finally {
      calloc.free(label);
    }
  }
  _sendMessage(_combo, 0x014E, 0, 0);
  _list = _child(window, 'LISTBOX', '', 350, 310, 95, 140, 113, 0x00210008);
  for (final item in ['Probe Alpha', 'Probe Beta', 'Probe Gamma']) {
    final label = _utf16(item);
    try {
      _sendMessage(_list, 0x0180, 0, label.address);
    } finally {
      calloc.free(label);
    }
  }
  _child(window, 'SCROLLBAR', '', 450, 70, 20, 120, 109, 1);

  final wndProc = NativeCallable<_WndProcNative>.isolateLocal((
    Pointer<Void> hwnd,
    int msg,
    int wParam,
    int lParam,
  ) {
    if (msg == 0x8001) {
      final open = _sendMessage(_combo, 0x0157, 0, 0) != 0;
      _writeStatus('Dropdown ${open ? 'open' : 'closed'}');
      return 0;
    }
    if (msg == 0x0100) {
      _keyPresses++;
      final key = switch (wParam) {
        0x0D => 'Enter',
        0x09 => 'Tab',
        0x1B => 'Escape',
        0x08 => 'Backspace',
        0x2E => 'Delete',
        0x25 => 'Left',
        0x26 => 'Up',
        0x27 => 'Right',
        0x28 => 'Down',
        0x24 => 'Home',
        0x23 => 'End',
        0x20 => 'Space',
        0x21 => 'PageUp',
        0x22 => 'PageDown',
        0x2D => 'Insert',
        _ => 'Other',
      };
      _writeStatus('Key $key $_keyPresses');
      return 0;
    }
    if (msg == 0x0200 && (wParam & 1) != 0 && _buttonDown) {
      _dragging = true;
      _dragMoveX = lParam & 0xFFFF;
      _dragMoveY = (lParam >> 16) & 0xFFFF;
      return 0;
    }
    if (msg == 0x0201) {
      _clicks++;
      final x = lParam & 0xFFFF;
      final y = (lParam >> 16) & 0xFFFF;
      _buttonDown = true;
      _dragging = false;
      _dragStartX = x;
      _dragStartY = y;
      _writeStatus('Clicked $x,$y $_clicks');
      return 0;
    }
    if (msg == 0x0202) {
      _buttonDown = false;
      if (_dragging) {
        _drags++;
        _dragging = false;
        _writeStatus(
          'Dragged $_dragStartX,$_dragStartY->$_dragMoveX,$_dragMoveY $_drags',
        );
      }
      return 0;
    }
    if (msg == 0x020A) {
      _wheels++;
      final raw = (wParam >> 16) & 0xFFFF;
      final delta = raw >= 0x8000 ? raw - 0x10000 : raw;
      _writeStatus('Wheel ${delta > 0 ? 'up' : 'down'} $_wheels');
      return 0;
    }
    if (msg == 0x020E) {
      _hwheels++;
      final raw = (wParam >> 16) & 0xFFFF;
      final delta = raw >= 0x8000 ? raw - 0x10000 : raw;
      _writeStatus('Hwheel ${delta > 0 ? 'right' : 'left'} $_hwheels');
      return 0;
    }
    if (msg == 0x0204 || msg == 0x0207) {
      _clicks++;
      final x = lParam & 0xFFFF;
      final y = (lParam >> 16) & 0xFFFF;
      _writeStatus(
        '${msg == 0x0204 ? 'Right' : 'Middle'}Clicked $x,$y $_clicks',
      );
      return 0;
    }
    if (msg == 0x0203) {
      _doubleClicks++;
      final x = lParam & 0xFFFF;
      final y = (lParam >> 16) & 0xFFFF;
      _buttonDown = true;
      _dragging = false;
      _writeStatus('DoubleClicked $x,$y $_doubleClicks');
      return 0;
    }
    if (msg == 0x0102) {
      if (wParam >= 0x20 && wParam != 0x7F) {
        _typed += String.fromCharCode(wParam);
        _writeStatus('Typed $_typed ${_typed.length}');
      }
      return 0;
    }
    if (msg == 0x0111) {
      final id = wParam & 0xffff;
      final notification = (wParam >> 16) & 0xffff;
      if (id == 101) {
        _invocations++;
        _writeStatus('Invoked $_invocations');
        return 0;
      }
      if (id == 102 && notification == 0x0300) {
        _writeStatus('Edit=${_getWindowText(_edit)}');
      }
      if (id == 110) {
        _toggles++;
        _writeStatus('Toggled $_toggles');
        return 0;
      }
      if (id == 111) {
        _selections++;
        final selected = _sendMessage(_select, 0x00F0, 0, 0) != 0;
        _writeStatus('Selected ${selected ? 'yes' : 'no'} $_selections');
        return 0;
      }
      if (id == 112 && (notification == 7 || notification == 8)) {
        _postMessage(hwnd, 0x8001, 0, 0);
        return 0;
      }
      if (id == 113 && notification == 1) {
        final count = _sendMessage(_list, 0x0190, 0, 0);
        _writeStatus('List selected $count');
        return 0;
      }
    }
    return _callWindowProc(_previousProc, hwnd, msg, wParam, lParam);
  }, exceptionalReturn: 0);
  _previousProc = setWindowLongPtr(window, -4, wndProc.nativeFunction.address);
  showWindow(window, minimized ? 6 : 5);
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

Pointer<Void> _child(
  Pointer<Void> parent,
  String className,
  String text,
  int x,
  int y,
  int width,
  int height,
  int id, [
  int extraStyle = 0,
]) {
  const wsVisible = 0x10000000;
  const wsChild = 0x40000000;
  const wsTabStop = 0x00010000;
  final baseStyle = className == 'EDIT'
      ? wsChild | wsVisible | wsTabStop | 0x80
      : wsChild | wsVisible | (className == 'BUTTON' ? wsTabStop : 0);
  final style = baseStyle | extraStyle;
  final cls = _utf16(className);
  final label = _utf16(text);
  final child = _createWindowEx(
    0,
    cls,
    label,
    style,
    x,
    y,
    width,
    height,
    parent,
    Pointer<Void>.fromAddress(id),
    nullptr,
    nullptr,
  );
  calloc.free(cls);
  calloc.free(label);
  if (child.address == 0) {
    throw StateError('CreateWindowExW child failed (${_getLastError()}).');
  }
  return child;
}

void _writeStatus(String text) {
  final pointer = _utf16(text);
  try {
    _setWindowText(_status, pointer);
  } finally {
    calloc.free(pointer);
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
