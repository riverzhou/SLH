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

/// One UIA element that matched the explicit desktop input selector.
final class Win32UiaTarget {
  const Win32UiaTarget({
    required this.type,
    required this.name,
    required this.automationId,
    required this.className,
    required this.enabled,
    required this.offscreen,
    required this.isPassword,
  });

  final String type;
  final String name;
  final String automationId;
  final String className;
  final bool enabled;
  final bool offscreen;
  final bool isPassword;
}

/// Bounded lookup result for a desktop input selector.
final class Win32UiaLookup {
  const Win32UiaLookup({required this.matches, required this.truncated});

  /// At most two matches are returned; two is enough to prove ambiguity.
  final List<Win32UiaTarget> matches;

  /// True when traversal stopped at the node/depth budget before a full scan.
  final bool truncated;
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

/// True when [hwnd] is an existing Win32 window currently minimized.
bool isWin32WindowMinimized(int hwnd) {
  if (hwnd <= 0) return false;
  final handle = Pointer<Void>.fromAddress(hwnd);
  if (_win32.isWindow(handle) == 0) return false;
  return _win32.isIconic(handle) != 0;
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

/// Finds up to two UIA elements below visible top-level [hwnd] whose
/// properties exactly match every non-null selector field. Read-only lookup;
/// no pattern is invoked.
Win32UiaLookup findWin32UiaTargets(
  int hwnd, {
  String? automationId,
  String? name,
  String? className,
  String? controlType,
  int maxDepth = 10,
  int maxNodes = 500,
}) {
  final session = _openWin32UiaSession(hwnd);
  try {
    return session.lookup(
      automationId: automationId,
      name: name,
      className: className,
      controlType: controlType,
      maxDepth: maxDepth,
      maxNodes: maxNodes,
    );
  } finally {
    session.dispose();
  }
}

/// Performs exactly one semantic UIA action on the unique matching element.
///
/// [action] is `invoke` (IUIAutomationInvokePattern.Invoke), `set_value`
/// (IUIAutomationValuePattern.SetValue), `toggle`
/// (IUIAutomationTogglePattern.Toggle), `select`/`add_to_selection`/
/// `remove_from_selection` (IUIAutomationSelectionItemPattern methods),
/// `expand` or `collapse` (IUIAutomationExpandCollapsePattern.Expand/Collapse).
/// No raw keyboard/mouse input, focus
/// activation or coordinate injection is performed. Ambiguous/missing or
/// truncated matches, disabled/offscreen elements, password fields, read-only
/// value fields and unsupported patterns fail closed. Returns the target
/// properties observed before the action; the action itself is not retried.
Win32UiaTarget performWin32UiaAction(
  int hwnd, {
  required String action,
  String? automationId,
  String? name,
  String? className,
  String? controlType,
  String? value,
  int maxDepth = 10,
  int maxNodes = 500,
}) {
  if (action != 'invoke' &&
      action != 'set_value' &&
      action != 'toggle' &&
      action != 'select' &&
      action != 'add_to_selection' &&
      action != 'remove_from_selection' &&
      action != 'expand' &&
      action != 'collapse') {
    throw const Win32ObservationException(
      'Desktop input action must be invoke, set_value, toggle, select, '
      'add_to_selection, remove_from_selection, expand or collapse.',
    );
  }
  if (action == 'set_value' && value == null) {
    throw const Win32ObservationException(
      'Desktop set_value requires a value.',
    );
  }
  if (action == 'toggle' && value != null) {
    throw const Win32ObservationException(
      'Desktop toggle does not accept a value.',
    );
  }
  if ((action == 'select' ||
          action == 'add_to_selection' ||
          action == 'remove_from_selection') &&
      value != null) {
    throw Win32ObservationException('Desktop $action does not accept a value.');
  }
  if ((action == 'expand' || action == 'collapse') && value != null) {
    throw Win32ObservationException('Desktop $action does not accept a value.');
  }
  if (isWin32WindowMinimized(hwnd)) {
    throw const Win32ObservationException(
      'Window is minimized; no desktop action was performed.',
    );
  }
  final session = _openWin32UiaSession(hwnd);
  try {
    final lookup = session.lookup(
      automationId: automationId,
      name: name,
      className: className,
      controlType: controlType,
      maxDepth: maxDepth,
      maxNodes: maxNodes,
    );
    if (lookup.truncated || lookup.matches.length != 1) {
      throw Win32ObservationException(
        lookup.truncated
            ? 'Selector matches cannot be proven unique within the UIA '
                  'traversal budget; no action was performed.'
            : 'Expected exactly one matching UIA element, found '
                  '${lookup.matches.length}; no action was performed.',
      );
    }
    final targetLookup = session._lastMatchedPointers;
    if (targetLookup == null || targetLookup.isEmpty) {
      throw const Win32ObservationException(
        'Matched UIA element is no longer available; no action was performed.',
      );
    }
    final element = targetLookup.single;
    final target = lookup.matches.single;
    if (isWin32WindowMinimized(hwnd)) {
      throw const Win32ObservationException(
        'Window was minimized during lookup; no desktop action was performed.',
      );
    }
    if (!target.enabled) {
      throw const Win32ObservationException(
        'Matched UIA element is disabled; no action was performed.',
      );
    }
    if (target.offscreen) {
      throw const Win32ObservationException(
        'Matched UIA element is offscreen; no action was performed.',
      );
    }
    if (action == 'set_value') {
      if (target.isPassword) {
        throw const Win32ObservationException(
          'Password fields are refused for desktop set_value; no action was '
          'performed.',
        );
      }
      final patternId = 10002; // UIA_ValuePatternId
      final pattern = session.getPattern(element, patternId, 'ValuePattern');
      try {
        if (_readIntProperty(pattern, 5) != 0) {
          throw const Win32ObservationException(
            'Matched value field is read-only; no action was performed.',
          );
        }
        final api = _win32;
        final units = value!.codeUnits;
        final buffer = calloc<Uint16>(units.length + 1);
        try {
          for (var i = 0; i < units.length; i++) {
            (buffer + i).value = units[i];
          }
          (buffer + units.length).value = 0;
          final bstr = api.sysAllocString(buffer);
          if (bstr == nullptr) {
            throw const Win32ObservationException(
              'Could not allocate BSTR for SetValue.',
            );
          }
          try {
            final hr = _comSlot(pattern, 3)
                .cast<
                  NativeFunction<Int32 Function(Pointer<Void>, Pointer<Uint16>)>
                >()
                .asFunction<
                  int Function(Pointer<Void>, Pointer<Uint16>)
                >()(pattern, bstr);
            _checkHr(hr, 'IUIAutomationValuePattern.SetValue');
          } finally {
            api.sysFreeString(bstr);
          }
        } finally {
          calloc.free(buffer);
        }
      } finally {
        _releaseObject(pattern);
      }
    } else if (action == 'invoke') {
      final patternId = 10000; // UIA_InvokePatternId
      final pattern = session.getPattern(element, patternId, 'InvokePattern');
      try {
        final hr = _comSlot(pattern, 3)
            .cast<NativeFunction<Int32 Function(Pointer<Void>)>>()
            .asFunction<int Function(Pointer<Void>)>()(pattern);
        _checkHr(hr, 'IUIAutomationInvokePattern.Invoke');
      } finally {
        _releaseObject(pattern);
      }
    } else if (action == 'toggle') {
      final patternId = 10015; // UIA_TogglePatternId
      final pattern = session.getPattern(element, patternId, 'TogglePattern');
      try {
        final hr = _comSlot(pattern, 3)
            .cast<NativeFunction<Int32 Function(Pointer<Void>)>>()
            .asFunction<int Function(Pointer<Void>)>()(pattern);
        _checkHr(hr, 'IUIAutomationTogglePattern.Toggle');
      } finally {
        _releaseObject(pattern);
      }
    } else if (action == 'select' ||
        action == 'add_to_selection' ||
        action == 'remove_from_selection') {
      final patternId = 10010; // UIA_SelectionItemPatternId
      final pattern = session.getPattern(
        element,
        patternId,
        'SelectionItemPattern',
      );
      try {
        final slot = switch (action) {
          'select' => 3,
          'add_to_selection' => 4,
          _ => 5,
        };
        final label = switch (action) {
          'select' => 'IUIAutomationSelectionItemPattern.Select',
          'add_to_selection' =>
            'IUIAutomationSelectionItemPattern.AddToSelection',
          _ => 'IUIAutomationSelectionItemPattern.RemoveFromSelection',
        };
        final hr = _comSlot(pattern, slot)
            .cast<NativeFunction<Int32 Function(Pointer<Void>)>>()
            .asFunction<int Function(Pointer<Void>)>()(pattern);
        _checkHr(hr, label);
      } finally {
        _releaseObject(pattern);
      }
    } else {
      final patternId = 10005; // UIA_ExpandCollapsePatternId
      final pattern = session.getPattern(
        element,
        patternId,
        'ExpandCollapsePattern',
      );
      try {
        final slot = action == 'expand' ? 3 : 4;
        final label = action == 'expand'
            ? 'IUIAutomationExpandCollapsePattern.Expand'
            : 'IUIAutomationExpandCollapsePattern.Collapse';
        final hr = _comSlot(pattern, slot)
            .cast<NativeFunction<Int32 Function(Pointer<Void>)>>()
            .asFunction<int Function(Pointer<Void>)>()(pattern);
        _checkHr(hr, label);
      } finally {
        _releaseObject(pattern);
      }
    }
    return target;
  } on Win32ObservationException {
    rethrow;
  } on Object catch (e) {
    throw Win32ObservationException(
      'Windows UI Automation input action failed: ${e.runtimeType}.',
    );
  } finally {
    session.dispose();
  }
}

final class _Win32UiaSession {
  _Win32UiaSession._(
    this._api,
    this._ownsCom,
    this._automation,
    this._walker,
    this._root,
  );

  final _Win32DesktopApi _api;
  final bool _ownsCom;
  final Pointer<Void> _automation;
  final Pointer<Void> _walker;
  final Pointer<Void> _root;
  List<Pointer<Void>>? _lastMatchedPointers;
  bool _disposed = false;

  Pointer<Void> getPattern(Pointer<Void> element, int patternId, String label) {
    final out = calloc<Pointer<Void>>();
    try {
      final hr = _comSlot(element, 16)
          .cast<
            NativeFunction<
              Int32 Function(Pointer<Void>, Int32, Pointer<Pointer<Void>>)
            >
          >()
          .asFunction<
            int Function(Pointer<Void>, int, Pointer<Pointer<Void>>)
          >()(element, patternId, out);
      if (hr < 0 || out.value == nullptr) {
        throw Win32ObservationException(
          'Matched UIA element does not expose $label '
          '(HRESULT ${_hexHr(hr)}); no action was performed.',
        );
      }
      return out.value;
    } finally {
      calloc.free(out);
    }
  }

  Win32UiaLookup lookup({
    required String? automationId,
    required String? name,
    required String? className,
    required String? controlType,
    required int maxDepth,
    required int maxNodes,
  }) {
    final matches = <Win32UiaTarget>[];
    final matchedPointers = <Pointer<Void>>[];
    final stack = <_UiaStackItem>[_UiaStackItem(_root, 0)];
    var truncated = false;
    var visited = 0;
    while (stack.isNotEmpty) {
      if (matches.length >= 2) break;
      if (visited >= maxNodes) {
        truncated = true;
        break;
      }
      final item = stack.removeLast();
      visited++;
      final element = item.element;
      // Root is owned by the session; child pointers are owned by this walk.
      final isRoot = element.address == _root.address;
      var keepElement = false;
      try {
        final type = _controlTypeName(_readIntProperty(element, 21));
        final currentName = _readStringProperty(
          _api,
          element,
          23,
          'get_CurrentName',
        );
        final currentId = _readStringProperty(
          _api,
          element,
          29,
          'get_CurrentAutomationId',
        );
        final currentClass = _readStringProperty(
          _api,
          element,
          30,
          'get_CurrentClassName',
        );
        final matchesSelector =
            (automationId == null || currentId == automationId) &&
            (name == null || currentName == name) &&
            (className == null || currentClass == className) &&
            (controlType == null ||
                type.toLowerCase() == controlType.toLowerCase());
        if (matchesSelector) {
          matches.add(
            Win32UiaTarget(
              type: type,
              name: currentName,
              automationId: currentId,
              className: currentClass,
              enabled: _readIntProperty(element, 28) != 0,
              offscreen: _readIntProperty(element, 38) != 0,
              isPassword: _readIntProperty(element, 35) != 0,
            ),
          );
          if (isRoot) {
            // The session owns the root; record it without releasing it.
            matchedPointers.add(element);
          } else {
            matchedPointers.add(element);
            keepElement = true;
          }
          _lastMatchedPointers = matchedPointers;
          if (matches.length >= 2) break;
        }
        if (item.depth < maxDepth) {
          final children = <Pointer<Void>>[];
          final childBudget = maxNodes - visited;
          final firstOut = calloc<Pointer<Void>>();
          try {
            var child = _treeWalkerChild(_walker, 4, element, firstOut);
            while (child.address != 0) {
              final keep = children.length < childBudget;
              if (keep) children.add(child);
              final nextOut = calloc<Pointer<Void>>();
              final Pointer<Void> nextChild;
              try {
                nextChild = _treeWalkerChild(_walker, 6, child, nextOut);
              } finally {
                calloc.free(nextOut);
              }
              if (!keep) {
                truncated = true;
                _releaseObject(child);
              }
              child = nextChild;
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
            final child = _treeWalkerChild(_walker, 4, element, firstOut);
            if (child.address != 0) {
              truncated = true;
              _releaseObject(child);
            }
          } finally {
            calloc.free(firstOut);
          }
        }
      } finally {
        if (!isRoot && !keepElement) _releaseObject(element);
      }
    }
    for (final item in stack) {
      if (item.element.address != _root.address) _releaseObject(item.element);
    }
    _lastMatchedPointers = matchedPointers;
    return Win32UiaLookup(
      matches: List.unmodifiable(matches),
      truncated: truncated,
    );
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    final matched = _lastMatchedPointers ?? const <Pointer<Void>>[];
    for (final element in matched) {
      if (element.address != _root.address) _releaseObject(element);
    }
    _lastMatchedPointers = null;
    _releaseObject(_root);
    _releaseObject(_walker);
    _releaseObject(_automation);
    if (_ownsCom) _api.coUninitialize();
  }
}

_Win32UiaSession _openWin32UiaSession(int hwnd) {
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
  Pointer<Void>? root;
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
      root = elementOut.value;
      if (root == nullptr) {
        throw Win32ObservationException(
          'hwnd $hwnd has no UI Automation element.',
        );
      }
    } finally {
      calloc.free(elementOut);
    }
    return _Win32UiaSession._(api, ownsCom, automation, walker, root);
  } on Object {
    if (walker != null) _releaseObject(walker);
    if (automation != null) _releaseObject(automation);
    if (ownsCom) api.coUninitialize();
    rethrow;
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
    if (oneLine.length <= 300) return oneLine;
    var end = 300;
    final lastUnit = oneLine.codeUnitAt(end - 1);
    if (lastUnit >= 0xD800 && lastUnit <= 0xDBFF) end--;
    return oneLine.substring(0, end);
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
    isIconic = user32
        .lookupFunction<
          Int32 Function(Pointer<Void>),
          int Function(Pointer<Void>)
        >('IsIconic');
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
    sysAllocString = oleaut32
        .lookupFunction<
          Pointer<Uint16> Function(Pointer<Uint16>),
          Pointer<Uint16> Function(Pointer<Uint16>)
        >('SysAllocString');
  }

  late final int Function(
    Pointer<NativeFunction<Int32 Function(Pointer<Void>, Pointer<Void>)>>,
    Pointer<Void>,
  )
  enumWindows;
  late final int Function(Pointer<Void>) isWindowVisible;
  late final int Function(Pointer<Void>) isIconic;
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
  late final Pointer<Uint16> Function(Pointer<Uint16>) sysAllocString;
}
