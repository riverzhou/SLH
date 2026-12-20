/// Read-only Win32 desktop observation helpers used by `createObservationTools`.
///
/// This file lives in the ADR 0007 FFI exception directory. It exposes only
/// plain Dart data (window records / accessibility nodes); callers never see
/// native handles or COM pointers. It never clicks, types, focuses, activates,
/// screenshots or writes to the observed window.
library;

import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

/// A Win32 observation failure with enough detail to report truthfully.
final class Win32ObservationException implements Exception {
  const Win32ObservationException(this.message);

  final String message;

  @override
  String toString() => message;
}

final class Win32WindowInfo {
  const Win32WindowInfo({
    required this.hwnd,
    required this.processId,
    required this.processName,
    required this.title,
  });

  final int hwnd;
  final int processId;
  final String processName;
  final String title;
}

final class Win32UiaNode {
  const Win32UiaNode({
    required this.depth,
    required this.type,
    required this.name,
    required this.automationId,
    required this.className,
    required this.enabled,
    required this.offscreen,
  });

  final int depth;
  final String type;
  final String name;
  final String automationId;
  final String className;
  final bool enabled;
  final bool offscreen;
}

final class Win32UiaTree {
  const Win32UiaTree({
    required this.nodes,
    required this.nodeLimitReached,
    required this.depthLimitReached,
  });

  final List<Win32UiaNode> nodes;
  final bool nodeLimitReached;
  final bool depthLimitReached;
}

/// Lists visible top-level windows with a non-empty title, bounded to 500
/// candidates. No input is sent and no window is activated.
List<Win32WindowInfo> listWin32Windows() {
  final api = _win32;
  final rows = <Win32WindowInfo>[];
  final callback =
      NativeCallable<Int32 Function(Pointer<Void>, Pointer<Void>)>.isolateLocal(
        (Pointer<Void> hwnd, Pointer<Void> _) {
          try {
            if (rows.length >= 500) return 1;
            if (api.isWindowVisible(hwnd) == 0) return 1;
            final title = _windowTitle(api, hwnd);
            if (title.isEmpty) return 1;
            final pid = _windowProcessId(api, hwnd);
            if (pid == null || pid == 0) return 1;
            rows.add(
              Win32WindowInfo(
                hwnd: hwnd.address,
                processId: pid,
                processName: _processName(api, pid),
                title: title,
              ),
            );
          } on Object {
            // A window may disappear while it is being queried; skip it.
          }
          return 1;
        },
        exceptionalReturn: 0,
      );
  try {
    api.enumWindows(callback.nativeFunction, nullptr);
  } finally {
    callback.close();
  }
  rows.sort((a, b) {
    final byPid = a.processId.compareTo(b.processId);
    return byPid != 0 ? byPid : a.title.compareTo(b.title);
  });
  return rows;
}

/// True when [hwnd] is a currently visible top-level window.
bool isCurrentTopLevelWindow(int hwnd) {
  if (hwnd <= 0) return false;
  final api = _win32;
  final handle = Pointer<Void>.fromAddress(hwnd);
  if (api.isWindow(handle) == 0) return false;
  if (api.isWindowVisible(handle) == 0) return false;
  return api.getAncestor(handle, _gaRoot).address == hwnd;
}

/// Reads a bounded UI Automation Control View subtree for [hwnd].
///
/// The walk is iterative (depth-first, child order), emitting the root at
/// depth 0. [maxDepth] 0 means only the root. [maxNodes] counts emitted nodes.
/// No UIA pattern is invoked; only element properties and tree navigation.
Win32UiaTree readWin32UiaTree(
  int hwnd, {
  required int maxDepth,
  required int maxNodes,
}) {
  final api = _win32;
  final initHr = api.coInitializeEx(nullptr, _coinitMultithreaded);
  final ownsCom = initHr == 0 || initHr == 1;
  if (initHr < 0 && initHr != _rpcEChangedMode) {
    throw Win32ObservationException(
      'CoInitializeEx failed (HRESULT ${_hexHr(initHr)}).',
    );
  }
  Pointer<Void>? automation;
  Pointer<Void>? walker;
  final stack = <_UiaStackItem>[];
  final nodes = <Win32UiaNode>[];
  var nodeLimitReached = false;
  var depthLimitReached = false;
  try {
    final clsid = _guidPointer('ff48dba4-60ef-4201-aa87-54103eef594e');
    final iid = _guidPointer('30cbe57d-d9d0-452a-ab13-7ac5ac4825ee');
    final automationOut = calloc<Pointer<Void>>();
    try {
      final hr = api.coCreateInstance(
        clsid,
        nullptr,
        _clsctxInprocServer,
        iid,
        automationOut,
      );
      _checkHr(hr, 'CoCreateInstance(CUIAutomation)');
      automation = automationOut.value;
      if (automation == nullptr) {
        throw const Win32ObservationException(
          'CoCreateInstance(CUIAutomation) returned no object.',
        );
      }
    } finally {
      calloc.free(clsid);
      calloc.free(iid);
      calloc.free(automationOut);
    }

    final walkerOut = calloc<Pointer<Void>>();
    try {
      final hr = _comObjOut(automation, 14, walkerOut);
      _checkHr(hr, 'IUIAutomation.get_ControlViewWalker');
      walker = walkerOut.value;
      if (walker == nullptr) {
        throw const Win32ObservationException(
          'IUIAutomation.get_ControlViewWalker returned no walker.',
        );
      }
    } finally {
      calloc.free(walkerOut);
    }

    final elementOut = calloc<Pointer<Void>>();
    try {
      final hr = _elementFromHandle(
        automation,
        Pointer<Void>.fromAddress(hwnd),
        elementOut,
      );
      _checkHr(hr, 'IUIAutomation.ElementFromHandle');
      final root = elementOut.value;
      if (root == nullptr) {
        throw Win32ObservationException(
          'hwnd $hwnd has no UI Automation element.',
        );
      }
      stack.add(_UiaStackItem(root, 0));
    } finally {
      calloc.free(elementOut);
    }

    while (stack.isNotEmpty) {
      if (nodes.length >= maxNodes) {
        nodeLimitReached = true;
        break;
      }
      final item = stack.removeLast();
      final element = item.element;
      try {
        nodes.add(
          Win32UiaNode(
            depth: item.depth,
            type: _controlTypeName(_readIntProperty(element, 21)),
            name: _readStringProperty(api, element, 23, 'get_CurrentName'),
            automationId: _readStringProperty(
              api,
              element,
              29,
              'get_CurrentAutomationId',
            ),
            className: _readStringProperty(
              api,
              element,
              30,
              'get_CurrentClassName',
            ),
            enabled: _readIntProperty(element, 28) != 0,
            offscreen: _readIntProperty(element, 38) != 0,
          ),
        );
        if (item.depth < maxDepth) {
          final children = <Pointer<Void>>[];
          final firstOut = calloc<Pointer<Void>>();
          try {
            var child = _treeWalkerChild(walker, 4, element, firstOut);
            while (child.address != 0) {
              children.add(child);
              final nextOut = calloc<Pointer<Void>>();
              try {
                child = _treeWalkerChild(walker, 6, child, nextOut);
              } finally {
                calloc.free(nextOut);
              }
            }
          } finally {
            calloc.free(firstOut);
          }
          for (var i = children.length - 1; i >= 0; i--) {
            stack.add(_UiaStackItem(children[i], item.depth + 1));
          }
        } else {
          final firstOut = calloc<Pointer<Void>>();
          try {
            final child = _treeWalkerChild(walker, 4, element, firstOut);
            if (child.address != 0) {
              depthLimitReached = true;
              _releaseObject(child);
            }
          } finally {
            calloc.free(firstOut);
          }
        }
      } finally {
        _releaseObject(element);
      }
    }
    return Win32UiaTree(
      nodes: nodes,
      nodeLimitReached: nodeLimitReached,
      depthLimitReached: depthLimitReached,
    );
  } on Win32ObservationException {
    rethrow;
  } on Object catch (e) {
    throw Win32ObservationException(
      'Windows UI Automation observation failed: ${e.runtimeType}.',
    );
  } finally {
    for (final item in stack) {
      _releaseObject(item.element);
    }
    stack.clear();
    if (walker != null) _releaseObject(walker);
    if (automation != null) _releaseObject(automation);
    if (ownsCom) api.coUninitialize();
  }
}

final class _UiaStackItem {
  const _UiaStackItem(this.element, this.depth);

  final Pointer<Void> element;
  final int depth;
}

String _hexHr(int hr) =>
    '0x${hr.toUnsigned(32).toRadixString(16).padLeft(8, '0')}';

void _checkHr(int hr, String operation) {
  if (hr < 0) {
    throw Win32ObservationException(
      '$operation failed (HRESULT ${_hexHr(hr)}).',
    );
  }
}

Pointer<Void> _comSlot(Pointer<Void> object, int index) {
  final vtable = object.cast<Pointer<Void>>().value;
  return (vtable.cast<Pointer<Void>>() + index).value;
}

void _releaseObject(Pointer<Void> object) {
  _comSlot(object, 2)
      .cast<NativeFunction<Uint32 Function(Pointer<Void>)>>()
      .asFunction<int Function(Pointer<Void>)>()(object);
}

int _comObjOut(Pointer<Void> object, int index, Pointer<Pointer<Void>> out) {
  return _comSlot(object, index)
      .cast<
        NativeFunction<Int32 Function(Pointer<Void>, Pointer<Pointer<Void>>)>
      >()
      .asFunction<int Function(Pointer<Void>, Pointer<Pointer<Void>>)>()(
    object,
    out,
  );
}

int _elementFromHandle(
  Pointer<Void> automation,
  Pointer<Void> hwnd,
  Pointer<Pointer<Void>> out,
) {
  return _comSlot(automation, 6)
      .cast<
        NativeFunction<
          Int32 Function(Pointer<Void>, Pointer<Void>, Pointer<Pointer<Void>>)
        >
      >()
      .asFunction<
        int Function(Pointer<Void>, Pointer<Void>, Pointer<Pointer<Void>>)
      >()(automation, hwnd, out);
}

Pointer<Void> _treeWalkerChild(
  Pointer<Void> walker,
  int index,
  Pointer<Void> element,
  Pointer<Pointer<Void>> out,
) {
  final hr = _comSlot(walker, index)
      .cast<
        NativeFunction<
          Int32 Function(Pointer<Void>, Pointer<Void>, Pointer<Pointer<Void>>)
        >
      >()
      .asFunction<
        int Function(Pointer<Void>, Pointer<Void>, Pointer<Pointer<Void>>)
      >()(walker, element, out);
  _checkHr(hr, 'IUIAutomationTreeWalker method $index');
  return out.value;
}

int _readIntProperty(Pointer<Void> element, int index) {
  final out = calloc<Int32>();
  try {
    final hr = _comSlot(element, index)
        .cast<NativeFunction<Int32 Function(Pointer<Void>, Pointer<Int32>)>>()
        .asFunction<
          int Function(Pointer<Void>, Pointer<Int32>)
        >()(element, out);
    _checkHr(hr, 'IUIAutomationElement property $index');
    return out.value;
  } finally {
    calloc.free(out);
  }
}

String _readStringProperty(
  _Win32DesktopApi api,
  Pointer<Void> element,
  int index,
  String operation,
) {
  final out = calloc<Pointer<Uint16>>();
  try {
    final hr = _comSlot(element, index)
        .cast<
          NativeFunction<
            Int32 Function(Pointer<Void>, Pointer<Pointer<Uint16>>)
          >
        >()
        .asFunction<
          int Function(Pointer<Void>, Pointer<Pointer<Uint16>>)
        >()(element, out);
    _checkHr(hr, 'IUIAutomationElement.$operation');
    final bstr = out.value;
    if (bstr == nullptr) return '';
    try {
      return _readBoundedUtf16(bstr, 2048);
    } finally {
      api.sysFreeString(bstr);
    }
  } finally {
    calloc.free(out);
  }
}

String _readBoundedUtf16(Pointer<Uint16> pointer, int maxUnits) {
  final units = <int>[];
  for (var i = 0; i < maxUnits; i++) {
    final unit = (pointer + i).value;
    if (unit == 0) break;
    units.add(unit);
  }
  return String.fromCharCodes(units);
}

String _windowTitle(_Win32DesktopApi api, Pointer<Void> hwnd) {
  final length = api.getWindowTextLengthW(hwnd);
  if (length <= 0) return '';
  final capacity = length + 1 > 1024 ? 1024 : length + 1;
  final buffer = calloc<Uint16>(capacity);
  try {
    final copied = api.getWindowTextW(hwnd, buffer, capacity);
    if (copied <= 0) return '';
    final title = _readBoundedUtf16(buffer, copied);
    final oneLine = title.replaceAll(RegExp(r'\s+'), ' ').trim();
    return oneLine.length <= 300 ? oneLine : oneLine.substring(0, 300);
  } finally {
    calloc.free(buffer);
  }
}

int? _windowProcessId(_Win32DesktopApi api, Pointer<Void> hwnd) {
  final out = calloc<Uint32>();
  try {
    final threadId = api.getWindowThreadProcessId(hwnd, out);
    if (threadId == 0 || out.value == 0) return null;
    return out.value;
  } finally {
    calloc.free(out);
  }
}

String _processName(_Win32DesktopApi api, int processId) {
  final process = api.openProcess(
    _processQueryLimitedInformation,
    0,
    processId,
  );
  if (process == nullptr) return 'unknown';
  try {
    final buffer = calloc<Uint16>(1024);
    final size = calloc<Uint32>()..value = 1024;
    try {
      final ok = api.queryFullProcessImageNameW(process, 0, buffer, size);
      if (ok == 0) return 'unknown';
      final path = _readBoundedUtf16(buffer, size.value);
      final slash = path.lastIndexOf('\\');
      return slash >= 0 ? path.substring(slash + 1) : path;
    } finally {
      calloc.free(buffer);
      calloc.free(size);
    }
  } finally {
    api.closeHandle(process);
  }
}

String _controlTypeName(int id) =>
    _uiaControlTypeNames[id] ?? 'ControlType($id)';

const Map<int, String> _uiaControlTypeNames = {
  50000: 'Button',
  50001: 'Calendar',
  50002: 'CheckBox',
  50003: 'ComboBox',
  50004: 'Edit',
  50005: 'Hyperlink',
  50006: 'Image',
  50007: 'ListItem',
  50008: 'List',
  50009: 'Menu',
  50010: 'MenuBar',
  50011: 'MenuItem',
  50012: 'ProgressBar',
  50013: 'RadioButton',
  50014: 'ScrollBar',
  50015: 'Slider',
  50016: 'Spinner',
  50017: 'StatusBar',
  50018: 'Tab',
  50019: 'TabItem',
  50020: 'Text',
  50021: 'ToolBar',
  50022: 'ToolTip',
  50023: 'Tree',
  50024: 'TreeItem',
  50025: 'Custom',
  50026: 'Group',
  50027: 'Thumb',
  50028: 'DataGrid',
  50029: 'DataItem',
  50030: 'Document',
  50031: 'SplitButton',
  50032: 'Window',
  50033: 'Pane',
  50034: 'Header',
  50035: 'HeaderItem',
  50036: 'Table',
  50037: 'TitleBar',
  50038: 'Separator',
  50039: 'SemanticZoom',
  50040: 'AppBar',
};

const int _gaRoot = 2;
const int _processQueryLimitedInformation = 0x1000;
const int _coinitMultithreaded = 0x0;
const int _clsctxInprocServer = 0x1;
const int _rpcEChangedMode = -2147417850;

Pointer<Uint8> _guidPointer(String guid) {
  final parts = guid.split('-');
  if (parts.length != 5) {
    throw ArgumentError.value(guid, 'guid', 'Not a GUID');
  }
  final bytes = <int>[];
  final data1 = int.parse(parts[0], radix: 16);
  for (var i = 0; i < 4; i++) {
    bytes.add((data1 >> (8 * i)) & 0xff);
  }
  for (final part in [parts[1], parts[2]]) {
    final value = int.parse(part, radix: 16);
    bytes
      ..add(value & 0xff)
      ..add((value >> 8) & 0xff);
  }
  for (var i = 0; i < parts[3].length; i += 2) {
    bytes.add(int.parse(parts[3].substring(i, i + 2), radix: 16));
  }
  for (var i = 0; i < parts[4].length; i += 2) {
    bytes.add(int.parse(parts[4].substring(i, i + 2), radix: 16));
  }
  final pointer = calloc<Uint8>(16);
  pointer.asTypedList(16).setAll(0, bytes);
  return pointer;
}

_Win32DesktopApi? _cached;
_Win32DesktopApi get _win32 {
  if (!Platform.isWindows) {
    throw const Win32ObservationException(
      'Windows desktop observation is only available on Windows.',
    );
  }
  return _cached ??= _Win32DesktopApi();
}

final class _Win32DesktopApi {
  _Win32DesktopApi() {
    final user32 = DynamicLibrary.open('user32.dll');
    final kernel32 = DynamicLibrary.open('kernel32.dll');
    final ole32 = DynamicLibrary.open('ole32.dll');
    final oleaut32 = DynamicLibrary.open('oleaut32.dll');
    enumWindows = user32
        .lookupFunction<
          Int32 Function(
            Pointer<
              NativeFunction<Int32 Function(Pointer<Void>, Pointer<Void>)>
            >,
            Pointer<Void>,
          ),
          int Function(
            Pointer<
              NativeFunction<Int32 Function(Pointer<Void>, Pointer<Void>)>
            >,
            Pointer<Void>,
          )
        >('EnumWindows');
    isWindowVisible = user32
        .lookupFunction<
          Int32 Function(Pointer<Void>),
          int Function(Pointer<Void>)
        >('IsWindowVisible');
    isWindow = user32
        .lookupFunction<
          Int32 Function(Pointer<Void>),
          int Function(Pointer<Void>)
        >('IsWindow');
    getAncestor = user32
        .lookupFunction<
          Pointer<Void> Function(Pointer<Void>, Uint32),
          Pointer<Void> Function(Pointer<Void>, int)
        >('GetAncestor');
    getWindowTextLengthW = user32
        .lookupFunction<
          Int32 Function(Pointer<Void>),
          int Function(Pointer<Void>)
        >('GetWindowTextLengthW');
    getWindowTextW = user32
        .lookupFunction<
          Int32 Function(Pointer<Void>, Pointer<Uint16>, Int32),
          int Function(Pointer<Void>, Pointer<Uint16>, int)
        >('GetWindowTextW');
    getWindowThreadProcessId = user32
        .lookupFunction<
          Uint32 Function(Pointer<Void>, Pointer<Uint32>),
          int Function(Pointer<Void>, Pointer<Uint32>)
        >('GetWindowThreadProcessId');
    openProcess = kernel32
        .lookupFunction<
          Pointer<Void> Function(Uint32, Int32, Uint32),
          Pointer<Void> Function(int, int, int)
        >('OpenProcess');
    queryFullProcessImageNameW = kernel32
        .lookupFunction<
          Int32 Function(
            Pointer<Void>,
            Uint32,
            Pointer<Uint16>,
            Pointer<Uint32>,
          ),
          int Function(Pointer<Void>, int, Pointer<Uint16>, Pointer<Uint32>)
        >('QueryFullProcessImageNameW');
    closeHandle = kernel32
        .lookupFunction<
          Int32 Function(Pointer<Void>),
          int Function(Pointer<Void>)
        >('CloseHandle');
    coInitializeEx = ole32
        .lookupFunction<
          Int32 Function(Pointer<Void>, Uint32),
          int Function(Pointer<Void>, int)
        >('CoInitializeEx');
    coUninitialize = ole32.lookupFunction<Void Function(), void Function()>(
      'CoUninitialize',
    );
    coCreateInstance = ole32
        .lookupFunction<
          Int32 Function(
            Pointer<Uint8>,
            Pointer<Void>,
            Uint32,
            Pointer<Uint8>,
            Pointer<Pointer<Void>>,
          ),
          int Function(
            Pointer<Uint8>,
            Pointer<Void>,
            int,
            Pointer<Uint8>,
            Pointer<Pointer<Void>>,
          )
        >('CoCreateInstance');
    sysFreeString = oleaut32
        .lookupFunction<
          Void Function(Pointer<Uint16>),
          void Function(Pointer<Uint16>)
        >('SysFreeString');
  }

  late final int Function(
    Pointer<NativeFunction<Int32 Function(Pointer<Void>, Pointer<Void>)>>,
    Pointer<Void>,
  )
  enumWindows;
  late final int Function(Pointer<Void>) isWindowVisible;
  late final int Function(Pointer<Void>) isWindow;
  late final Pointer<Void> Function(Pointer<Void>, int) getAncestor;
  late final int Function(Pointer<Void>) getWindowTextLengthW;
  late final int Function(Pointer<Void>, Pointer<Uint16>, int) getWindowTextW;
  late final int Function(Pointer<Void>, Pointer<Uint32>)
  getWindowThreadProcessId;
  late final Pointer<Void> Function(int, int, int) openProcess;
  late final int Function(Pointer<Void>, int, Pointer<Uint16>, Pointer<Uint32>)
  queryFullProcessImageNameW;
  late final int Function(Pointer<Void>) closeHandle;
  late final int Function(Pointer<Void>, int) coInitializeEx;
  late final void Function() coUninitialize;
  late final int Function(
    Pointer<Uint8>,
    Pointer<Void>,
    int,
    Pointer<Uint8>,
    Pointer<Pointer<Void>>,
  )
  coCreateInstance;
  late final void Function(Pointer<Uint16>) sysFreeString;
}
