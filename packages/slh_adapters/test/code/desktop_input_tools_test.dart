import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;
import 'package:ffi/ffi.dart';
import 'package:path/path.dart' as p;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_adapters/src/platform/win32_desktop.dart' as win32;
import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

/// Windows UIA cross-process tree updates can lag under a loaded suite. These
/// real-input tests poll up to 10s (200 x 50ms) for the expected final tree
/// state while keeping every assertion strict; they never skip a missing change.
const int _uiaTreeConvergenceAttempts = 200;

final DynamicLibrary _user32 = DynamicLibrary.open('user32.dll');
int _showWindow(int hwnd, int command) {
  return _user32.lookupFunction<
    Int32 Function(Pointer<Void>, Int32),
    int Function(Pointer<Void>, int)
  >('ShowWindow')(Pointer<Void>.fromAddress(hwnd), command);
}

void _moveWindow(int hwnd, int x, int y) {
  _user32.lookupFunction<
    Int32 Function(
      Pointer<Void>,
      Pointer<Void>,
      Int32,
      Int32,
      Int32,
      Int32,
      Uint32,
    ),
    int Function(Pointer<Void>, Pointer<Void>, int, int, int, int, int)
  >('SetWindowPos')(
    Pointer<Void>.fromAddress(hwnd),
    nullptr,
    x,
    y,
    0,
    0,
    0x0001 | 0x0004,
  );
}

void _setWindowText(int hwnd, String text) {
  final buffer = text.toNativeUtf16();
  try {
    _user32.lookupFunction<
      Int32 Function(Pointer<Void>, Pointer<Uint16>),
      int Function(Pointer<Void>, Pointer<Uint16>)
    >('SetWindowTextW')(Pointer<Void>.fromAddress(hwnd), buffer.cast<Uint16>());
  } finally {
    calloc.free(buffer);
  }
}

int _listSelectedCount(int hwnd) {
  final className = 'LISTBOX'.toNativeUtf16();
  try {
    final list =
        _user32.lookupFunction<
          Pointer<Void> Function(
            Pointer<Void>,
            Pointer<Void>,
            Pointer<Uint16>,
            Pointer<Uint16>,
          ),
          Pointer<Void> Function(
            Pointer<Void>,
            Pointer<Void>,
            Pointer<Uint16>,
            Pointer<Uint16>,
          )
        >('FindWindowExW')(
          Pointer<Void>.fromAddress(hwnd),
          nullptr,
          className.cast<Uint16>(),
          nullptr,
        );
    if (list == nullptr) return -1;
    return _user32.lookupFunction<
      IntPtr Function(Pointer<Void>, Uint32, UintPtr, IntPtr),
      int Function(Pointer<Void>, int, int, int)
    >('SendMessageW')(list, 0x0190, 0, 0);
  } finally {
    calloc.free(className);
  }
}

bool _hasUnpairedSurrogate(String text) {
  for (var i = 0; i < text.length; i++) {
    final unit = text.codeUnitAt(i);
    if (unit >= 0xD800 && unit <= 0xDBFF) {
      if (i + 1 >= text.length) return true;
      final next = text.codeUnitAt(i + 1);
      if (next < 0xDC00 || next > 0xDFFF) return true;
      i++;
    } else if (unit >= 0xDC00 && unit <= 0xDFFF) {
      return true;
    }
  }
  return false;
}

void main() {
  late Directory workspace;
  setUp(() {
    workspace = Directory.systemTemp.createTempSync('slh-desktop-input-');
  });
  tearDown(() async {
    for (var attempt = 0; attempt < 10; attempt++) {
      try {
        if (workspace.existsSync()) workspace.deleteSync(recursive: true);
        return;
      } on FileSystemException {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
  });

  test(
    'parseDesktopInputAllowlist accepts only bounded names and fails closed',
    () {
      expect(
        parseDesktopInputAllowlist(' Notepad.EXE, code.exe ,NOTEPAD.exe '),
        {'notepad.exe', 'code.exe'},
      );
      for (final invalid in [
        '',
        'notepad.exe,',
        ',notepad.exe',
        'notepad.exe,code.exe,,',
        'bad name.exe',
        '../notepad.exe',
        r'C:\Windows\notepad.exe',
        'a' * 121,
        List.generate(65, (i) => 'p$i.exe').join(','),
      ]) {
        expect(parseDesktopInputAllowlist(invalid), isEmpty, reason: invalid);
      }
    },
  );

  test(
    'probe teardown terminates the real fixture process and window',
    () async {
      if (!Platform.isWindows) return;
      final probe = await _startInputProbe();
      var stopped = false;
      addTearDown(() async {
        if (!stopped) await _stopProbe(probe);
      });
      final hwnd = await probe.hwnd;
      expect(win32.isCurrentTopLevelWindow(hwnd), isTrue);
      await _stopProbe(probe);
      stopped = true;
      final exitCode = await probe.process.exitCode.timeout(
        const Duration(seconds: 5),
      );
      expect(exitCode, isNotNull);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(win32.isCurrentTopLevelWindow(hwnd), isFalse);
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test('desktop_interact validates input before approval', () async {
    final broker = SlhInputApprovalBroker();
    var approvals = 0;
    broker.setHandler((request, cancel) async {
      approvals++;
      return const SlhInputApprovalDecision.approved();
    });
    final tool = createControlledInputTools(
      workspace.path,
      approvalBroker: broker,
      browserInteract: false,
      desktopInteract: true,
      desktopProcessAllowlist: const {'notepad.exe'},
    ).single;
    expect(tool.spec.name, 'desktop_interact');
    expect(tool.spec.readOnly, isFalse);
    expect(tool.spec.description, contains('explicit per-call user approval'));
    final cases = <(Map<String, Object?>, String)>[
      ({'hwnd': 0, 'action': 'invoke', 'name': 'x'}, 'positive integer'),
      (
        {'hwnd': 1, 'action': 'click', 'name': 'x'},
        'action must be "invoke", "set_value", "toggle", "select", '
            '"add_to_selection", "remove_from_selection", "expand" or '
            '"collapse"',
      ),
      ({'hwnd': 1, 'action': 'invoke'}, 'Provide at least one exact selector'),
      (
        {'hwnd': 1, 'action': 'invoke', 'name': 'x', 'value': 'nope'},
        'invoke does not accept a value',
      ),
      (
        {'hwnd': 1, 'action': 'set_value', 'name': 'x'},
        'requires a string value',
      ),
      (
        {'hwnd': 1, 'action': 'toggle', 'name': 'x', 'value': 'nope'},
        'toggle does not accept a value',
      ),
      (
        {'hwnd': 1, 'action': 'select', 'name': 'x', 'value': 'nope'},
        'select does not accept a value',
      ),
      (
        {'hwnd': 1, 'action': 'expand', 'name': 'x', 'value': 'nope'},
        'expand does not accept a value',
      ),
      (
        {'hwnd': 1, 'action': 'collapse', 'name': 'x', 'value': 'nope'},
        'collapse does not accept a value',
      ),
      (
        {'hwnd': 1, 'action': 'add_to_selection', 'name': 'x', 'value': 'nope'},
        'add_to_selection does not accept a value',
      ),
      (
        {
          'hwnd': 1,
          'action': 'remove_from_selection',
          'name': 'x',
          'value': 'nope',
        },
        'remove_from_selection does not accept a value',
      ),
      (
        {'hwnd': 1, 'action': 'set_value', 'name': 'x', 'value': 'a\u0000b'},
        'requires a string value',
      ),
      (
        {'hwnd': 1, 'action': 'invoke', 'name': 'a\nb'},
        'name must be a non-empty single-line',
      ),
      (
        {'hwnd': 1, 'action': 'invoke', 'name': 'a\tb'},
        'name must be a non-empty single-line',
      ),
    ];
    for (final entry in cases) {
      final result = await tool.call(entry.$1);
      expect(result.isError, isTrue, reason: '${entry.$1}');
      expect(result.text, contains(entry.$2), reason: result.text);
    }
    expect(approvals, 0);
    if (Platform.isWindows) {
      final notWindow = await tool.call({
        'hwnd': 2147483000,
        'action': 'invoke',
        'name': 'x',
      });
      expect(notWindow.isError, isTrue);
      expect(notWindow.text, contains('not a current visible top-level'));
    }
  });

  test(
    'desktop_interact performs real approved UIA invoke and set_value',
    () async {
      if (!Platform.isWindows) return;
      final probe = await _startInputProbe();
      addTearDown(() => _stopProbe(probe));
      final hwnd = await probe.hwnd;
      final row = win32.listWin32Windows().firstWhere(
        (entry) => entry.hwnd == hwnd,
      );
      final budgeted = win32.findWin32UiaTargets(
        hwnd,
        name: 'Disabled action',
        controlType: 'Button',
        maxDepth: 1,
        maxNodes: 3,
      );
      expect(budgeted.truncated, isTrue);
      expect(budgeted.matches, isEmpty);
      final broker = SlhInputApprovalBroker();
      final requests = <SlhInputApprovalRequest>[];
      broker.setHandler((request, cancel) async {
        requests.add(request);
        return const SlhInputApprovalDecision.approved();
      });
      final tool = createControlledInputTools(
        workspace.path,
        approvalBroker: broker,
        browserInteract: false,
        desktopInteract: true,
        desktopProcessAllowlist: {row.processName.toLowerCase()},
      ).single;

      final invoked = await tool.call({
        'hwnd': hwnd,
        'name': 'Probe invoke',
        'control_type': 'Button',
        'action': 'invoke',
      });
      expect(invoked.isError, isFalse, reason: invoked.text);
      expect(invoked.text, contains('per-call user approval'));
      expect(invoked.text, contains('action: invoke'));
      expect(invoked.text, contains('UIA returned success'));
      expect(
        win32
            .readWin32UiaTree(hwnd, maxDepth: 8, maxNodes: 100)
            .nodes
            .any((node) => node.name == 'Invoked 1'),
        isTrue,
      );

      final setValue = await tool.call({
        'hwnd': hwnd,
        'automation_id': '102',
        'action': 'set_value',
        'value': 'UIA hello',
      });
      expect(setValue.isError, isFalse, reason: setValue.text);
      expect(setValue.text, contains('action: set_value'));
      expect(setValue.text, contains('<redacted: 9 chars>'));
      expect(setValue.text, isNot(contains('UIA hello')));
      var names = <String>[];
      for (var attempt = 0; attempt < _uiaTreeConvergenceAttempts; attempt++) {
        names = win32
            .readWin32UiaTree(hwnd, maxDepth: 8, maxNodes: 100)
            .nodes
            .map((node) => node.name)
            .toList();
        if (names.contains('Edit=UIA hello')) break;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(names, contains('Edit=UIA hello'));
      expect(requests, hasLength(2));
      expect(requests.first.toolName, 'desktop_interact');
      expect(requests.first.target, contains('hwnd $hwnd'));
      expect(requests.first.target, contains(row.processName));
      final firstActions = requests.first.actions.join('\n');
      expect(firstActions, contains('invoke'));
      expect(firstActions, contains('control_type="Button"'));
      expect(firstActions, contains('Probe invoke'));
      final secondActions = requests.last.actions.join('\n');
      expect(secondActions, contains('set_value'));
      expect(secondActions, contains('value=<redacted: 9 chars>'));
      expect(secondActions, isNot(contains('UIA hello')));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'desktop_interact performs real approved UIA toggle without value',
    () async {
      if (!Platform.isWindows) return;
      final probe = await _startInputProbe();
      addTearDown(() => _stopProbe(probe));
      final hwnd = await probe.hwnd;
      final row = win32.listWin32Windows().firstWhere(
        (entry) => entry.hwnd == hwnd,
      );
      final broker = SlhInputApprovalBroker();
      final requests = <SlhInputApprovalRequest>[];
      broker.setHandler((request, cancel) async {
        requests.add(request);
        return const SlhInputApprovalDecision.approved();
      });
      final tool = createControlledInputTools(
        workspace.path,
        approvalBroker: broker,
        browserInteract: false,
        desktopInteract: true,
        desktopProcessAllowlist: {row.processName.toLowerCase()},
      ).single;

      final invalid = await tool.call({
        'hwnd': hwnd,
        'automation_id': '110',
        'action': 'toggle',
        'value': 'forbidden',
      });
      expect(invalid.isError, isTrue);
      expect(invalid.text, contains('toggle does not accept a value'));
      expect(requests, isEmpty);

      for (var count = 1; count <= 2; count++) {
        final toggled = await tool.call({
          'hwnd': hwnd,
          'automation_id': '110',
          'action': 'toggle',
        });
        expect(toggled.isError, isFalse, reason: toggled.text);
        expect(toggled.text, contains('action: toggle'));
        expect(toggled.text, contains('UIA returned success'));
        expect(toggled.text, isNot(contains('value=')));
        var names = <String>[];
        for (
          var attempt = 0;
          attempt < _uiaTreeConvergenceAttempts;
          attempt++
        ) {
          names = win32
              .readWin32UiaTree(hwnd, maxDepth: 8, maxNodes: 100)
              .nodes
              .map((node) => node.name)
              .toList();
          if (names.contains('Toggled $count')) break;
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
        expect(names, contains('Toggled $count'));
      }
      expect(requests, hasLength(2));
      final actions = requests.last.actions.join('\n');
      expect(actions, contains('toggle'));
      expect(actions, contains('automation_id="110"'));
      expect(actions, isNot(contains('value=')));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'desktop_interact performs real approved UIA selection item select',
    () async {
      if (!Platform.isWindows) return;
      final probe = await _startInputProbe();
      addTearDown(() => _stopProbe(probe));
      final hwnd = await probe.hwnd;
      final row = win32.listWin32Windows().firstWhere(
        (entry) => entry.hwnd == hwnd,
      );
      final broker = SlhInputApprovalBroker();
      final requests = <SlhInputApprovalRequest>[];
      broker.setHandler((request, cancel) async {
        requests.add(request);
        return const SlhInputApprovalDecision.approved();
      });
      final tool = createControlledInputTools(
        workspace.path,
        approvalBroker: broker,
        browserInteract: false,
        desktopInteract: true,
        desktopProcessAllowlist: {row.processName.toLowerCase()},
      ).single;

      final invalid = await tool.call({
        'hwnd': hwnd,
        'automation_id': '111',
        'action': 'select',
        'value': 'forbidden',
      });
      expect(invalid.isError, isTrue);
      expect(invalid.text, contains('select does not accept a value'));
      expect(requests, isEmpty);

      final selected = await tool.call({
        'hwnd': hwnd,
        'automation_id': '111',
        'action': 'select',
      });
      expect(selected.isError, isFalse, reason: selected.text);
      expect(selected.text, contains('action: select'));
      expect(selected.text, contains('UIA returned success'));
      expect(selected.text, isNot(contains('value=')));
      var names = <String>[];
      for (var attempt = 0; attempt < _uiaTreeConvergenceAttempts; attempt++) {
        names = win32
            .readWin32UiaTree(hwnd, maxDepth: 8, maxNodes: 100)
            .nodes
            .map((node) => node.name)
            .toList();
        if (names.any((name) => name.startsWith('Selected yes'))) break;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(names.any((name) => name.startsWith('Selected yes')), isTrue);
      expect(requests, hasLength(1));
      final actions = requests.single.actions.join('\n');
      expect(actions, contains('select'));
      expect(actions, contains('automation_id="111"'));
      expect(actions, isNot(contains('value=')));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test('desktop_interact performs real approved UIA expand and collapse without value', () async {
    if (!Platform.isWindows) return;
    final probe = await _startInputProbe();
    addTearDown(() => _stopProbe(probe));
    final hwnd = await probe.hwnd;
    final row = win32.listWin32Windows().firstWhere(
      (entry) => entry.hwnd == hwnd,
    );
    final broker = SlhInputApprovalBroker();
    final requests = <SlhInputApprovalRequest>[];
    broker.setHandler((request, cancel) async {
      requests.add(request);
      return const SlhInputApprovalDecision.approved();
    });
    final tool = createControlledInputTools(
      workspace.path,
      approvalBroker: broker,
      browserInteract: false,
      desktopInteract: true,
      desktopProcessAllowlist: {row.processName.toLowerCase()},
    ).single;

    for (final action in ['expand', 'collapse']) {
      final invalid = await tool.call({
        'hwnd': hwnd,
        'automation_id': '112',
        'class_name': 'ComboBox',
        'action': action,
        'value': 'forbidden',
      });
      expect(invalid.isError, isTrue);
      expect(invalid.text, contains('$action does not accept a value'));
    }
    expect(requests, isEmpty);

    for (final entry in [('collapse', null), ('expand', 'Dropdown open')]) {
      final result = await tool.call({
        'hwnd': hwnd,
        'automation_id': '112',
        'class_name': 'ComboBox',
        'action': entry.$1,
      });
      expect(result.isError, isFalse, reason: result.text);
      expect(result.text, contains('action: ${entry.$1}'));
      expect(result.text, contains('UIA returned success'));
      expect(result.text, isNot(contains('value=')));
      final expectedName = entry.$2;
      if (expectedName != null) {
        var names = <String>[];
        for (
          var attempt = 0;
          attempt < _uiaTreeConvergenceAttempts;
          attempt++
        ) {
          names = win32
              .readWin32UiaTree(hwnd, maxDepth: 8, maxNodes: 100)
              .nodes
              .map((node) => node.name)
              .toList();
          if (names.contains(expectedName)) break;
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
        expect(names, contains(expectedName));
      }
    }
    expect(requests, hasLength(2));
    final firstActions = requests.first.actions.join('\n');
    expect(firstActions, contains('collapse'));
    expect(firstActions, contains('automation_id="112"'));
    expect(firstActions, isNot(contains('value=')));
    final secondActions = requests.last.actions.join('\n');
    expect(secondActions, contains('expand'));
    expect(secondActions, contains('automation_id="112"'));
    expect(secondActions, isNot(contains('value=')));
  }, timeout: const Timeout(Duration(seconds: 120)));

  test(
    'desktop_interact performs real approved UIA multiselect add and remove',
    () async {
      if (!Platform.isWindows) return;
      final probe = await _startInputProbe();
      addTearDown(() => _stopProbe(probe));
      final hwnd = await probe.hwnd;
      final row = win32.listWin32Windows().firstWhere(
        (entry) => entry.hwnd == hwnd,
      );
      final broker = SlhInputApprovalBroker();
      final requests = <SlhInputApprovalRequest>[];
      broker.setHandler((request, cancel) async {
        requests.add(request);
        return const SlhInputApprovalDecision.approved();
      });
      final tool = createControlledInputTools(
        workspace.path,
        approvalBroker: broker,
        browserInteract: false,
        desktopInteract: true,
        desktopProcessAllowlist: {row.processName.toLowerCase()},
      ).single;

      for (final action in ['add_to_selection', 'remove_from_selection']) {
        final invalid = await tool.call({
          'hwnd': hwnd,
          'name': 'Probe Beta',
          'control_type': 'ListItem',
          'action': action,
          'value': 'forbidden',
        });
        expect(invalid.isError, isTrue);
        expect(invalid.text, contains('$action does not accept a value'));
      }
      expect(requests, isEmpty);

      for (final entry in [
        ('add_to_selection', 'Probe Beta', 1),
        ('add_to_selection', 'Probe Gamma', 2),
        ('remove_from_selection', 'Probe Beta', 1),
      ]) {
        final result = await tool.call({
          'hwnd': hwnd,
          'name': entry.$2,
          'control_type': 'ListItem',
          'action': entry.$1,
        });
        expect(result.isError, isFalse, reason: result.text);
        expect(result.text, contains('action: ${entry.$1}'));
        expect(result.text, contains('UIA returned success'));
        expect(result.text, isNot(contains('value=')));
        var selected = -1;
        for (
          var attempt = 0;
          attempt < _uiaTreeConvergenceAttempts;
          attempt++
        ) {
          selected = _listSelectedCount(hwnd);
          if (selected == entry.$3) break;
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
        expect(selected, entry.$3);
      }
      expect(requests, hasLength(3));
      expect(requests.first.actions.join('\n'), contains('add_to_selection'));
      expect(requests.first.actions.join('\n'), contains('Probe Beta'));
      expect(
        requests.last.actions.join('\n'),
        contains('remove_from_selection'),
      );
      expect(requests.last.actions.join('\n'), contains('Probe Beta'));
      for (final request in requests) {
        expect(request.actions.join('\n'), isNot(contains('value=')));
      }
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'desktop_screenshot captures a real bounded Windows window PNG artifact',
    () async {
      if (!Platform.isWindows) return;
      final probe = await _startInputProbe();
      addTearDown(() => _stopProbe(probe));
      final hwnd = await probe.hwnd;
      final tools = createObservationTools(workspace.path);
      final screenshot = tools.singleWhere(
        (tool) => tool.spec.name == 'desktop_screenshot',
      );
      final invalid = await screenshot.call({'hwnd': 0});
      expect(invalid.isError, isTrue);
      expect(invalid.text, contains('positive integer'));

      final result = await screenshot.call({'hwnd': hwnd});
      expect(result.isError, isFalse, reason: result.text);
      expect(result.text, contains('Observed Windows window screenshot'));
      expect(result.text, contains('width: 480'));
      expect(result.text, contains('height: 460'));
      expect(result.text, contains('read-only'));
      expect(result.images, hasLength(1));
      final pathMatch = RegExp(
        r'^screenshot: (.+)$',
        multiLine: true,
      ).firstMatch(result.text);
      expect(pathMatch, isNotNull, reason: result.text);
      final artifact = File(pathMatch!.group(1)!.trim());
      addTearDown(() {
        if (artifact.existsSync()) artifact.deleteSync();
      });
      expect(artifact.existsSync(), isTrue);
      expect(artifact.path.startsWith(workspace.path), isFalse);
      final bytes = artifact.readAsBytesSync();
      expect(bytes.take(8).toList(), [
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
      ]);
      expect(result.images.single.bytes, orderedEquals(bytes));
      expect(result.images.single.mediaType, 'image/png');
      expect(result.text, contains('bytes: ${bytes.length}'));
      expect(result.text, contains('sha256: ${sha256.convert(bytes)}'));
      expect(result.text.length, lessThanOrEqualTo(4000));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'desktop_screenshot PNG carries varied opaque pixels from the real window',
    () async {
      if (!Platform.isWindows) return;
      final probe = await _startInputProbe();
      addTearDown(() => _stopProbe(probe));
      final hwnd = await probe.hwnd;
      final screenshot = createObservationTools(workspace.path)
          .singleWhere((tool) => tool.spec.name == 'desktop_screenshot');
      expect(screenshot.spec.readOnly, isTrue);
      expect((screenshot.spec.inputSchema['properties'] as Map).keys.toList(), [
        'hwnd',
      ]);
      final result = await screenshot.call({'hwnd': hwnd});
      expect(result.isError, isFalse, reason: result.text);
      final artifact = File(
        RegExp(
          r'^screenshot: (.+)$',
          multiLine: true,
        ).firstMatch(result.text)!.group(1)!.trim(),
      );
      addTearDown(() {
        if (artifact.existsSync()) artifact.deleteSync();
      });
      final png = artifact.readAsBytesSync();
      final idat = BytesBuilder(copy: false);
      var offset = 8;
      while (offset + 12 <= png.length) {
        final length =
            (png[offset] << 24) |
            (png[offset + 1] << 16) |
            (png[offset + 2] << 8) |
            png[offset + 3];
        final type = String.fromCharCodes(png.sublist(offset + 4, offset + 8));
        if (type == 'IDAT') {
          idat.add(png.sublist(offset + 8, offset + 8 + length));
        }
        offset += 12 + length;
      }
      final raw = ZLibDecoder().convert(idat.takeBytes());
      const width = 480;
      const height = 460;
      expect(raw.length, (width * 4 + 1) * height);
      final colors = <int>{};
      for (var y = 0; y < height; y += 4) {
        final row = y * (width * 4 + 1);
        expect(raw[row], 0);
        for (var x = 0; x < width; x += 4) {
          final p = row + 1 + x * 4;
          expect(raw[p + 3], 255);
          colors.add((raw[p] << 16) | (raw[p + 1] << 8) | raw[p + 2]);
        }
      }
      expect(colors.length, greaterThan(5));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'desktop_scroll posts approved single up and down wheel notches',
    () async {
      if (!Platform.isWindows) return;
      final probe = await _startInputProbe();
      addTearDown(() => _stopProbe(probe));
      final hwnd = await probe.hwnd;
      final row = win32.listWin32Windows().firstWhere(
        (entry) => entry.hwnd == hwnd,
      );
      final broker = SlhInputApprovalBroker();
      final requests = <SlhInputApprovalRequest>[];
      broker.setHandler((request, cancel) async {
        requests.add(request);
        return const SlhInputApprovalDecision.approved();
      });
      final wheelTool = createControlledInputTools(
        workspace.path,
        approvalBroker: broker,
        browserInteract: false,
        desktopInteract: true,
        desktopRawMouse: true,
        desktopProcessAllowlist: {row.processName.toLowerCase()},
      ).singleWhere((tool) => tool.spec.name == 'desktop_scroll');
      final invalid = await wheelTool.call({
        'hwnd': hwnd,
        'x': 100,
        'y': 100,
        'direction': 'sideways',
      });
      expect(invalid.isError, isTrue);
      expect(
        invalid.text,
        contains('direction must be up, down, left or right'),
      );
      expect(requests, isEmpty);
      for (final entry in [
        ('up', 'Wheel up 1'),
        ('down', 'Wheel down 2'),
        ('left', 'Hwheel left 1'),
        ('right', 'Hwheel right 2'),
      ]) {
        final result = await wheelTool.call({
          'hwnd': hwnd,
          'x': 100,
          'y': 100,
          'direction': entry.$1,
        });
        expect(result.isError, isFalse, reason: result.text);
        expect(result.text, contains('direction: ${entry.$1}'));
        var names = <String>[];
        for (
          var attempt = 0;
          attempt < _uiaTreeConvergenceAttempts;
          attempt++
        ) {
          names = win32
              .readWin32UiaTree(hwnd, maxDepth: 8, maxNodes: 100)
              .nodes
              .map((node) => node.name)
              .toList();
          if (names.contains(entry.$2)) break;
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
        expect(names, contains(entry.$2));
      }
      expect(requests, hasLength(4));
      expect(requests.first.toolName, 'desktop_scroll');
      expect(requests.first.actions.join('\n'), contains('120'));
      expect(
        requests.last.actions.join('\n'),
        contains('mouse wheel right (120)'),
      );
      expect(requests.last.actions.join('\n'), contains('WM_MOUSEHWHEEL'));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'desktop_drag sends approved held-button movement between client points',
    () async {
      if (!Platform.isWindows) return;
      final probe = await _startInputProbe();
      addTearDown(() => _stopProbe(probe));
      final hwnd = await probe.hwnd;
      final row = win32.listWin32Windows().firstWhere(
        (entry) => entry.hwnd == hwnd,
      );
      final broker = SlhInputApprovalBroker();
      final requests = <SlhInputApprovalRequest>[];
      broker.setHandler((request, cancel) async {
        requests.add(request);
        return const SlhInputApprovalDecision.approved();
      });
      final dragTool = createControlledInputTools(
        workspace.path,
        approvalBroker: broker,
        browserInteract: false,
        desktopInteract: true,
        desktopRawMouse: true,
        desktopProcessAllowlist: {row.processName.toLowerCase()},
      ).singleWhere((tool) => tool.spec.name == 'desktop_drag');
      final invalid = await dragTool.call({
        'hwnd': hwnd,
        'from_x': -1,
        'from_y': 10,
        'to_x': 20,
        'to_y': 20,
      });
      expect(invalid.isError, isTrue);
      expect(invalid.text, contains('0..4095'));
      expect(requests, isEmpty);
      final result = await dragTool.call({
        'hwnd': hwnd,
        'from_x': 100,
        'from_y': 100,
        'to_x': 160,
        'to_y': 140,
      });
      expect(result.isError, isFalse, reason: result.text);
      expect(result.text, contains('left drag completed'));
      expect(result.text, contains('(100, 100) -> (160, 140)'));
      expect(requests, hasLength(1));
      expect(requests.single.toolName, 'desktop_drag');
      expect(
        requests.single.actions.join('\n'),
        contains('left drag from client (100, 100) to (160, 140)'),
      );
      var names = <String>[];
      for (var attempt = 0; attempt < _uiaTreeConvergenceAttempts; attempt++) {
        names = win32
            .readWin32UiaTree(hwnd, maxDepth: 8, maxNodes: 100)
            .nodes
            .map((node) => node.name)
            .toList();
        if (names.contains('Dragged 100,100->160,140 1')) break;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(names, contains('Dragged 100,100->160,140 1'));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'desktop_type_text sends approved printable chars and redacts the payload',
    () async {
      if (!Platform.isWindows) return;
      final probe = await _startInputProbe();
      addTearDown(() => _stopProbe(probe));
      final hwnd = await probe.hwnd;
      final row = win32.listWin32Windows().firstWhere(
        (entry) => entry.hwnd == hwnd,
      );
      final broker = SlhInputApprovalBroker();
      final requests = <SlhInputApprovalRequest>[];
      broker.setHandler((request, cancel) async {
        requests.add(request);
        return const SlhInputApprovalDecision.approved();
      });
      final tools = createControlledInputTools(
        workspace.path,
        approvalBroker: broker,
        browserInteract: false,
        desktopInteract: true,
        desktopRawText: true,
        desktopProcessAllowlist: {row.processName.toLowerCase()},
      );
      final typeTool = tools.singleWhere(
        (tool) => tool.spec.name == 'desktop_type_text',
      );
      for (final invalid in ['', 'a\nb', 'a\u0000b']) {
        final result = await typeTool.call({'hwnd': hwnd, 'text': invalid});
        expect(result.isError, isTrue, reason: result.text);
        expect(result.text, contains('printable characters'));
      }
      expect(requests, isEmpty);

      final result = await typeTool.call({'hwnd': hwnd, 'text': 'Az9'});
      expect(result.isError, isFalse, reason: result.text);
      expect(result.text, contains('<redacted: 3 chars>'));
      expect(result.text, isNot(contains('Az9')));
      expect(requests, hasLength(1));
      expect(requests.single.toolName, 'desktop_type_text');
      final actions = requests.single.actions.join('\n');
      expect(actions, contains('<redacted: 3 chars>'));
      expect(actions, isNot(contains('Az9')));
      var names = <String>[];
      for (var attempt = 0; attempt < _uiaTreeConvergenceAttempts; attempt++) {
        names = win32
            .readWin32UiaTree(hwnd, maxDepth: 8, maxNodes: 100)
            .nodes
            .map((node) => node.name)
            .toList();
        if (names.contains('Typed Az9 3')) break;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(names, contains('Typed Az9 3'));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'desktop_click posts approved client clicks only inside the window bounds',
    () async {
      if (!Platform.isWindows) return;
      final probe = await _startInputProbe();
      addTearDown(() => _stopProbe(probe));
      final hwnd = await probe.hwnd;
      final row = win32.listWin32Windows().firstWhere(
        (entry) => entry.hwnd == hwnd,
      );
      final broker = SlhInputApprovalBroker();
      final requests = <SlhInputApprovalRequest>[];
      broker.setHandler((request, cancel) async {
        requests.add(request);
        return const SlhInputApprovalDecision.approved();
      });
      final tools = createControlledInputTools(
        workspace.path,
        approvalBroker: broker,
        browserInteract: false,
        desktopInteract: true,
        desktopRawMouse: true,
        desktopProcessAllowlist: {row.processName.toLowerCase()},
      );
      final clickTool = tools.singleWhere(
        (tool) => tool.spec.name == 'desktop_click',
      );
      for (final invalid in [
        {'hwnd': hwnd, 'x': -1, 'y': 1},
        {'hwnd': hwnd, 'x': 1, 'y': 5000},
        {'hwnd': hwnd, 'x': 400, 'y': 459},
      ]) {
        final result = await clickTool.call(invalid);
        expect(result.isError, isTrue, reason: '$invalid ${result.text}');
      }
      expect(requests, isEmpty);
      for (final entry in [
        (100, 100, 'Clicked 100,100 1'),
        (120, 130, 'Clicked 120,130 2'),
      ]) {
        final result = await clickTool.call({
          'hwnd': hwnd,
          'x': entry.$1,
          'y': entry.$2,
        });
        expect(result.isError, isFalse, reason: result.text);
        expect(result.text, contains('client: (${entry.$1}, ${entry.$2})'));
        var names = <String>[];
        for (
          var attempt = 0;
          attempt < _uiaTreeConvergenceAttempts;
          attempt++
        ) {
          names = win32
              .readWin32UiaTree(hwnd, maxDepth: 8, maxNodes: 100)
              .nodes
              .map((node) => node.name)
              .toList();
          if (names.contains(entry.$3)) break;
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
        expect(names, contains(entry.$3));
      }
      expect(requests, hasLength(2));
      expect(requests.first.toolName, 'desktop_click');
      expect(
        requests.first.actions.join('\n'),
        contains('left click at client (100, 100)'),
      );
      expect(requests.first.target, contains('hwnd $hwnd'));
      expect(requests.last.actions.join('\n'), contains('(120, 130)'));
      final invalidButton = await clickTool.call({
        'hwnd': hwnd,
        'x': 100,
        'y': 100,
        'button': 'back',
      });
      expect(invalidButton.isError, isTrue);
      expect(invalidButton.text, contains('left, right or middle'));
      expect(requests, hasLength(2));
      for (final entry in [
        ('right', 'RightClicked 150,140 3'),
        ('middle', 'MiddleClicked 160,150 4'),
      ]) {
        final result = await clickTool.call({
          'hwnd': hwnd,
          'x': entry.$1 == 'right' ? 150 : 160,
          'y': entry.$1 == 'right' ? 140 : 150,
          'button': entry.$1,
        });
        expect(result.isError, isFalse, reason: result.text);
        expect(result.text, contains('button: ${entry.$1}'));
        var names = <String>[];
        for (
          var attempt = 0;
          attempt < _uiaTreeConvergenceAttempts;
          attempt++
        ) {
          names = win32
              .readWin32UiaTree(hwnd, maxDepth: 8, maxNodes: 100)
              .nodes
              .map((node) => node.name)
              .toList();
          if (names.contains(entry.$2)) break;
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
        expect(names, contains(entry.$2));
      }
      expect(requests, hasLength(4));
      expect(
        requests[2].actions.join('\n'),
        contains('right click at client (150, 140)'),
      );
      expect(
        requests[3].actions.join('\n'),
        contains('middle click at client (160, 150)'),
      );
      final invalidDouble = await clickTool.call({
        'hwnd': hwnd,
        'x': 100,
        'y': 100,
        'button': 'right',
        'double_click': true,
      });
      expect(invalidDouble.isError, isTrue);
      expect(invalidDouble.text, contains('only supported for the left'));
      expect(requests, hasLength(4));
      final doubled = await clickTool.call({
        'hwnd': hwnd,
        'x': 170,
        'y': 160,
        'double_click': true,
      });
      expect(doubled.isError, isFalse, reason: doubled.text);
      expect(doubled.text, contains('double_click: true'));
      var names = <String>[];
      for (var attempt = 0; attempt < _uiaTreeConvergenceAttempts; attempt++) {
        names = win32
            .readWin32UiaTree(hwnd, maxDepth: 8, maxNodes: 100)
            .nodes
            .map((node) => node.name)
            .toList();
        if (names.contains('DoubleClicked 170,160 1')) break;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(names, contains('DoubleClicked 170,160 1'));
      expect(requests, hasLength(5));
      expect(
        requests.last.actions.join('\n'),
        contains('left double-click at client (170, 160)'),
      );
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'desktop_send_key supports approved editing and navigation keys',
    () async {
      if (!Platform.isWindows) return;
      final probe = await _startInputProbe();
      addTearDown(() => _stopProbe(probe));
      final hwnd = await probe.hwnd;
      final row = win32.listWin32Windows().firstWhere(
        (entry) => entry.hwnd == hwnd,
      );
      final broker = SlhInputApprovalBroker();
      final requests = <SlhInputApprovalRequest>[];
      broker.setHandler((request, cancel) async {
        requests.add(request);
        return const SlhInputApprovalDecision.approved();
      });
      final keyTool = createControlledInputTools(
        workspace.path,
        approvalBroker: broker,
        browserInteract: false,
        desktopInteract: true,
        desktopRawKeys: true,
        desktopProcessAllowlist: {row.processName.toLowerCase()},
      ).singleWhere((tool) => tool.spec.name == 'desktop_send_key');
      var count = 0;
      for (final key in [
        'Backspace',
        'Delete',
        'Down',
        'Home',
        'Space',
        'PageUp',
        'PageDown',
        'Insert',
      ]) {
        count++;
        final result = await keyTool.call({'hwnd': hwnd, 'key': key});
        expect(result.isError, isFalse, reason: result.text);
        expect(result.text, contains('key: $key'));
        final expectedStatus = key == 'Space' ? 'Typed   1' : 'Key $key $count';
        var names = <String>[];
        for (
          var attempt = 0;
          attempt < _uiaTreeConvergenceAttempts;
          attempt++
        ) {
          names = win32
              .readWin32UiaTree(hwnd, maxDepth: 8, maxNodes: 100)
              .nodes
              .map((node) => node.name)
              .toList();
          if (names.contains(expectedStatus)) break;
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
        expect(names, contains(expectedStatus));
      }
      expect(requests, hasLength(8));
      expect(requests.last.actions.join('\n'), contains('press key Insert'));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test('desktop_send_key sends approved Enter and Tab to the allowlisted window only', () async {
    if (!Platform.isWindows) return;
    final probe = await _startInputProbe();
    addTearDown(() => _stopProbe(probe));
    final hwnd = await probe.hwnd;
    final row = win32.listWin32Windows().firstWhere(
      (entry) => entry.hwnd == hwnd,
    );
    final broker = SlhInputApprovalBroker();
    final requests = <SlhInputApprovalRequest>[];
    broker.setHandler((request, cancel) async {
      requests.add(request);
      return const SlhInputApprovalDecision.approved();
    });
    final tools = createControlledInputTools(
      workspace.path,
      approvalBroker: broker,
      browserInteract: false,
      desktopInteract: true,
      desktopRawKeys: true,
      desktopProcessAllowlist: {row.processName.toLowerCase()},
    );
    expect(tools.map((tool) => tool.spec.name).toSet(), {
      'desktop_interact',
      'desktop_send_key',
    });
    final keyTool = tools.singleWhere(
      (tool) => tool.spec.name == 'desktop_send_key',
    );
    final invalid = await keyTool.call({'hwnd': hwnd, 'key': 'F5'});
    expect(invalid.isError, isTrue);
    expect(invalid.text, contains('not an allowed single key'));
    expect(requests, isEmpty);

    for (final entry in [('Enter', 'Key Enter 1'), ('Tab', 'Key Tab 2')]) {
      final result = await keyTool.call({'hwnd': hwnd, 'key': entry.$1});
      expect(result.isError, isFalse, reason: result.text);
      expect(result.text, contains('key: ${entry.$1}'));
      var names = <String>[];
      for (var attempt = 0; attempt < _uiaTreeConvergenceAttempts; attempt++) {
        names = win32
            .readWin32UiaTree(hwnd, maxDepth: 8, maxNodes: 100)
            .nodes
            .map((node) => node.name)
            .toList();
        if (names.contains(entry.$2)) break;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(names, contains(entry.$2));
    }
    expect(requests, hasLength(2));
    expect(requests.first.toolName, 'desktop_send_key');
    expect(requests.first.actions.join('\n'), contains('press key Enter'));
    expect(requests.last.actions.join('\n'), contains('press key Tab'));
    expect(requests.first.target, contains('hwnd $hwnd'));
    expect(requests.first.target, contains(row.processName));
  }, timeout: const Timeout(Duration(seconds: 120)));

  test(
    'concurrent desktop screenshots retain four distinct temp artifacts',
    () async {
      if (!Platform.isWindows) return;
      final probe = await _startInputProbe();
      addTearDown(() => _stopProbe(probe));
      final hwnd = await probe.hwnd;
      final screenshot = createObservationTools(workspace.path)
          .singleWhere((tool) => tool.spec.name == 'desktop_screenshot');
      final results = await Future.wait([
        for (var i = 0; i < 4; i++) screenshot.call({'hwnd': hwnd}),
      ]);
      final paths = <String>{};
      for (final result in results) {
        expect(result.isError, isFalse, reason: result.text);
        final pathMatch = RegExp(
          r'^screenshot: (.+)$',
          multiLine: true,
        ).firstMatch(result.text);
        expect(pathMatch, isNotNull, reason: result.text);
        final artifact = File(pathMatch!.group(1)!.trim());
        addTearDown(() {
          if (artifact.existsSync()) artifact.deleteSync();
        });
        expect(artifact.existsSync(), isTrue);
        expect(artifact.readAsBytesSync().take(8).toList(), [
          0x89,
          0x50,
          0x4E,
          0x47,
          0x0D,
          0x0A,
          0x1A,
          0x0A,
        ]);
        paths.add(artifact.path);
      }
      expect(paths, hasLength(4));
      expect(
        paths.every(
          (path) => path.contains('window_') && path.endsWith('.png'),
        ),
        isTrue,
      );
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'desktop_screenshot handles a window positioned at negative coordinates',
    () async {
      if (!Platform.isWindows) return;
      final probe = await _startInputProbe();
      addTearDown(() => _stopProbe(probe));
      final hwnd = await probe.hwnd;
      _moveWindow(hwnd, -120, 120);
      final screenshot = createObservationTools(workspace.path)
          .singleWhere((tool) => tool.spec.name == 'desktop_screenshot');
      final result = await screenshot.call({'hwnd': hwnd});
      expect(result.isError, isFalse, reason: result.text);
      expect(result.text, contains('width: 480'));
      expect(result.text, contains('height: 460'));
      final pathMatch = RegExp(
        r'^screenshot: (.+)$',
        multiLine: true,
      ).firstMatch(result.text);
      expect(pathMatch, isNotNull, reason: result.text);
      final artifact = File(pathMatch!.group(1)!.trim());
      addTearDown(() {
        if (artifact.existsSync()) artifact.deleteSync();
      });
      expect(artifact.existsSync(), isTrue);
      expect(artifact.lengthSync(), greaterThan(100));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test('desktop_screenshot refuses minimized or stale hwnd without retaining artifacts', () async {
    if (!Platform.isWindows) return;
    final probe = await _startInputProbe(minimized: true);
    addTearDown(() => _stopProbe(probe));
    final hwnd = await probe.hwnd;
    final screenshot = createObservationTools(workspace.path)
        .singleWhere((tool) => tool.spec.name == 'desktop_screenshot');
    final directory = Directory(
      p.join(Directory.systemTemp.path, 'slh_desktop_screenshots'),
    );
    Set<String> existing() => directory.existsSync()
        ? directory.listSync().map((entry) => entry.path).toSet()
        : <String>{};
    final before = existing();
    final minimized = await screenshot.call({'hwnd': hwnd});
    expect(minimized.isError, isTrue);
    expect(minimized.text, contains('minimized'));
    expect(minimized.text, contains('no capture was performed'));
    final stale = await screenshot.call({'hwnd': 2147483000});
    expect(stale.isError, isTrue);
    expect(stale.text, contains('not a current visible top-level window'));
    expect(existing().difference(before), isEmpty);
  }, timeout: const Timeout(Duration(seconds: 120)));

  test(
    'desktop_interact deny and allowlist failures perform no UIA action',
    () async {
      if (!Platform.isWindows) return;
      final probe = await _startInputProbe();
      addTearDown(() => _stopProbe(probe));
      final hwnd = await probe.hwnd;
      final row = win32.listWin32Windows().firstWhere(
        (entry) => entry.hwnd == hwnd,
      );
      final broker = SlhInputApprovalBroker();
      var approved = 0;
      broker.setHandler((request, cancel) async {
        approved++;
        return const SlhInputApprovalDecision.denied('denied by user');
      });
      final tool = createControlledInputTools(
        workspace.path,
        approvalBroker: broker,
        browserInteract: false,
        desktopInteract: true,
        desktopProcessAllowlist: {row.processName.toLowerCase()},
      ).single;
      final denied = await tool.call({
        'hwnd': hwnd,
        'name': 'Probe invoke',
        'control_type': 'Button',
        'action': 'invoke',
      });
      expect(denied.isError, isTrue);
      expect(denied.text, contains('Input approval denied (denied by user)'));
      expect(denied.text, contains('no desktop action was performed'));
      expect(approved, 1);
      final ambiguous = await tool.call({
        'hwnd': hwnd,
        'control_type': 'Button',
        'action': 'invoke',
      });
      expect(ambiguous.isError, isTrue);
      expect(ambiguous.text, contains('exactly one matching UIA element'));
      expect(ambiguous.text, contains('found 2'));
      final missing = await tool.call({
        'hwnd': hwnd,
        'name': 'No such element',
        'action': 'invoke',
      });
      expect(missing.isError, isTrue);
      expect(missing.text, contains('found 0'));
      expect(approved, 1);
      final names = win32
          .readWin32UiaTree(hwnd, maxDepth: 8, maxNodes: 100)
          .nodes
          .map((node) => node.name);
      expect(names, isNot(contains('Invoked 1')));

      final blockedBroker = SlhInputApprovalBroker();
      var blockedApprovals = 0;
      blockedBroker.setHandler((request, cancel) async {
        blockedApprovals++;
        return const SlhInputApprovalDecision.approved();
      });
      final blockedTool = createControlledInputTools(
        workspace.path,
        approvalBroker: blockedBroker,
        browserInteract: false,
        desktopInteract: true,
        desktopProcessAllowlist: const {'some-other-process.exe'},
      ).single;
      final blocked = await blockedTool.call({
        'hwnd': hwnd,
        'name': 'Probe invoke',
        'control_type': 'Button',
        'action': 'invoke',
      });
      expect(blocked.isError, isTrue);
      expect(blocked.text, contains('is not in the desktop input allowlist'));
      expect(blockedApprovals, 0);
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test('desktop_interact refuses minimized windows before approval', () async {
    if (!Platform.isWindows) return;
    final probe = await _startInputProbe(minimized: true);
    addTearDown(() => _stopProbe(probe));
    final hwnd = await probe.hwnd;
    final row = win32.listWin32Windows().firstWhere(
      (entry) => entry.hwnd == hwnd,
    );
    final broker = SlhInputApprovalBroker();
    var approvals = 0;
    broker.setHandler((request, cancel) async {
      approvals++;
      return const SlhInputApprovalDecision.approved();
    });
    final tool = createControlledInputTools(
      workspace.path,
      approvalBroker: broker,
      browserInteract: false,
      desktopInteract: true,
      desktopProcessAllowlist: {row.processName.toLowerCase()},
    ).single;
    final result = await tool.call({
      'hwnd': hwnd,
      'name': 'Probe invoke',
      'control_type': 'Button',
      'action': 'invoke',
    });
    expect(result.isError, isTrue);
    expect(result.text, contains('is minimized'));
    expect(result.text, contains('no action was performed'));
    expect(approvals, 0);
  }, timeout: const Timeout(Duration(seconds: 120)));

  test(
    'performWin32UiaAction refuses a minimized window at the platform boundary',
    () async {
      if (!Platform.isWindows) return;
      final probe = await _startInputProbe(minimized: true);
      addTearDown(() => _stopProbe(probe));
      final hwnd = await probe.hwnd;
      expect(
        () => win32.performWin32UiaAction(
          hwnd,
          name: 'Probe invoke',
          controlType: 'Button',
          action: 'invoke',
        ),
        throwsA(
          isA<win32.Win32ObservationException>().having(
            (error) => error.message,
            'message',
            contains('minimized'),
          ),
        ),
      );
      final tree = win32.readWin32UiaTree(hwnd, maxDepth: 8, maxNodes: 100);
      expect(tree.nodes.any((node) => node.name.contains('Invoked')), isFalse);
    },
  );

  test('desktop_interact refuses a window minimized after approval', () async {
    if (!Platform.isWindows) return;
    final probe = await _startInputProbe();
    addTearDown(() => _stopProbe(probe));
    final hwnd = await probe.hwnd;
    final row = win32.listWin32Windows().firstWhere(
      (entry) => entry.hwnd == hwnd,
    );
    final broker = SlhInputApprovalBroker();
    var approvals = 0;
    broker.setHandler((request, cancel) async {
      approvals++;
      _showWindow(hwnd, 6);
      return const SlhInputApprovalDecision.approved();
    });
    final tool = createControlledInputTools(
      workspace.path,
      approvalBroker: broker,
      browserInteract: false,
      desktopInteract: true,
      desktopProcessAllowlist: {row.processName.toLowerCase()},
    ).single;
    final result = await tool.call({
      'hwnd': hwnd,
      'name': 'Probe invoke',
      'control_type': 'Button',
      'action': 'invoke',
    });
    expect(result.isError, isTrue);
    expect(result.text, contains('minimized after approval'));
    expect(result.text, contains('no action was performed'));
    expect(approvals, 1);
    final tree = win32.readWin32UiaTree(hwnd, maxDepth: 8, maxNodes: 100);
    expect(tree.nodes.any((node) => node.name.contains('Invoked')), isFalse);
  }, timeout: const Timeout(Duration(seconds: 120)));

  test(
    'desktop_interact refuses a window whose title changes after approval',
    () async {
      if (!Platform.isWindows) return;
      final probe = await _startInputProbe();
      addTearDown(() => _stopProbe(probe));
      final hwnd = await probe.hwnd;
      final row = win32.listWin32Windows().firstWhere(
        (entry) => entry.hwnd == hwnd,
      );
      final broker = SlhInputApprovalBroker();
      var approvals = 0;
      broker.setHandler((request, cancel) async {
        approvals++;
        _setWindowText(hwnd, 'Changed title after approval');
        return const SlhInputApprovalDecision.approved();
      });
      final tool = createControlledInputTools(
        workspace.path,
        approvalBroker: broker,
        browserInteract: false,
        desktopInteract: true,
        desktopProcessAllowlist: {row.processName.toLowerCase()},
      ).single;
      final result = await tool.call({
        'hwnd': hwnd,
        'name': 'Probe invoke',
        'control_type': 'Button',
        'action': 'invoke',
      });
      expect(result.isError, isTrue);
      expect(result.text, contains('changed identity after approval'));
      expect(result.text, contains('no action was performed'));
      expect(approvals, 1);
      final tree = win32.readWin32UiaTree(hwnd, maxDepth: 8, maxNodes: 100);
      expect(tree.nodes.any((node) => node.name.contains('Invoked')), isFalse);
    },
  );

  test(
    'desktop window title truncation keeps UTF-16 surrogate pairs intact',
    () async {
      if (!Platform.isWindows) return;
      final probe = await _startInputProbe();
      addTearDown(() => _stopProbe(probe));
      final hwnd = await probe.hwnd;
      _setWindowText(hwnd, 'A${'😀' * 250}');
      final title = win32
          .listWin32Windows()
          .firstWhere((entry) => entry.hwnd == hwnd)
          .title;
      expect(title.length, lessThanOrEqualTo(300));
      expect(_hasUnpairedSurrogate(title), isFalse);
      expect(title.startsWith('A😀'), isTrue);
      expect(title.endsWith('😀'), isTrue);
      expect(title.runes.length, 150);
    },
  );

  test(
    'desktop_interact bounds long window titles in approval requests',
    () async {
      if (!Platform.isWindows) return;
      final probe = await _startInputProbe();
      addTearDown(() => _stopProbe(probe));
      final hwnd = await probe.hwnd;
      final row = win32.listWin32Windows().firstWhere(
        (entry) => entry.hwnd == hwnd,
      );
      _setWindowText(hwnd, 'T' * 5000);
      final broker = SlhInputApprovalBroker();
      SlhInputApprovalRequest? captured;
      broker.setHandler((request, cancel) async {
        captured = request;
        return const SlhInputApprovalDecision.denied('test denied');
      });
      final tool = createControlledInputTools(
        workspace.path,
        approvalBroker: broker,
        browserInteract: false,
        desktopInteract: true,
        desktopProcessAllowlist: {row.processName.toLowerCase()},
      ).single;
      final result = await tool.call({
        'hwnd': hwnd,
        'name': 'Probe invoke',
        'control_type': 'Button',
        'action': 'invoke',
      });
      expect(result.isError, isTrue);
      expect(result.text, contains('Input approval denied'));
      final request = captured!;
      expect(request.target.length, lessThan(400));
      expect(request.target, contains('T' * 200));
      expect(request.target, isNot(contains('T' * 201)));
      final tree = win32.readWin32UiaTree(hwnd, maxDepth: 8, maxNodes: 100);
      expect(tree.nodes.any((node) => node.name.contains('Invoked')), isFalse);
    },
  );

  test(
    'desktop_interact refuses an offscreen UIA target before approval',
    () async {
      if (!Platform.isWindows) return;
      final probe = await _startInputProbe();
      addTearDown(() => _stopProbe(probe));
      final hwnd = await probe.hwnd;
      final row = win32.listWin32Windows().firstWhere(
        (entry) => entry.hwnd == hwnd,
      );
      final broker = SlhInputApprovalBroker();
      var approvals = 0;
      broker.setHandler((request, cancel) async {
        approvals++;
        return const SlhInputApprovalDecision.approved();
      });
      final tool = createControlledInputTools(
        workspace.path,
        approvalBroker: broker,
        browserInteract: false,
        desktopInteract: true,
        desktopProcessAllowlist: {row.processName.toLowerCase()},
      ).single;
      final result = await tool.call({
        'hwnd': hwnd,
        'automation_id': 'UpPageButton',
        'action': 'invoke',
      });
      expect(result.isError, isTrue);
      expect(result.text, contains('offscreen; no action was performed'));
      expect(approvals, 0);
    },
  );

  test('desktop_interact fails closed for password, read-only and disabled targets', () async {
    if (!Platform.isWindows) return;
    final probe = await _startInputProbe();
    addTearDown(() => _stopProbe(probe));
    final hwnd = await probe.hwnd;
    final row = win32.listWin32Windows().firstWhere(
      (entry) => entry.hwnd == hwnd,
    );
    final broker = SlhInputApprovalBroker();
    var approvals = 0;
    broker.setHandler((request, cancel) async {
      approvals++;
      return const SlhInputApprovalDecision.approved();
    });
    final tool = createControlledInputTools(
      workspace.path,
      approvalBroker: broker,
      browserInteract: false,
      desktopInteract: true,
      desktopProcessAllowlist: {row.processName.toLowerCase()},
    ).single;

    final password = await tool.call({
      'hwnd': hwnd,
      'automation_id': '105',
      'action': 'set_value',
      'value': 'new password',
    });
    expect(password.isError, isTrue);
    expect(password.text, contains('Password fields are refused'));
    expect(approvals, 0);

    final readOnly = await tool.call({
      'hwnd': hwnd,
      'automation_id': '106',
      'action': 'set_value',
      'value': 'change locked',
    });
    expect(readOnly.isError, isTrue);
    expect(readOnly.text, contains('read-only; no action was performed'));
    expect(approvals, 1);

    final disabled = await tool.call({
      'hwnd': hwnd,
      'name': 'Disabled action',
      'control_type': 'Button',
      'action': 'invoke',
    });
    expect(disabled.isError, isTrue);
    expect(disabled.text, contains('disabled; no action was performed'));
    expect(approvals, 1);
  }, timeout: const Timeout(Duration(seconds: 120)));
}

final class _Probe {
  _Probe(this.process, this._hwndFuture);

  final Process process;
  final Future<int> _hwndFuture;
  Future<int> get hwnd => _hwndFuture;
}

Future<_Probe> _startInputProbe({bool minimized = false}) async {
  final fixture = _findFixture();
  final packageConfig = _findPackageConfig();
  final title = 'SLH UIA input probe ${DateTime.now().microsecondsSinceEpoch}';
  final process = await Process.start(Platform.resolvedExecutable, [
    '--packages=$packageConfig',
    fixture,
    title,
    if (minimized) 'minimized',
  ], workingDirectory: Directory.current.path);
  process.stderr.drain<void>();
  final hwndFuture = process.stdout
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .first
      .then((line) => int.parse(line.trim()));
  hwndFuture.ignore();
  return _Probe(process, hwndFuture);
}

Future<void> _stopProbe(_Probe probe) async {
  if (Platform.isWindows) {
    try {
      await Process.run('taskkill.exe', [
        '/PID',
        '${probe.process.pid}',
        '/T',
        '/F',
      ]).timeout(const Duration(seconds: 5));
    } on Object {
      // The process may already have exited; exitCode below is authoritative.
    }
  } else {
    probe.process.kill();
  }
  await probe.process.exitCode.timeout(
    const Duration(seconds: 5),
    onTimeout: () => -1,
  );
  await Future<void>.delayed(const Duration(milliseconds: 100));
}

String _findFixture() {
  final candidates = [
    'test/fixtures/win32_input_probe_window.dart',
    'packages/slh_adapters/test/fixtures/win32_input_probe_window.dart',
  ];
  for (final candidate in candidates) {
    final file = File(candidate);
    if (file.existsSync()) return file.absolute.path;
  }
  throw StateError('win32_input_probe_window.dart fixture not found.');
}

String _findPackageConfig() {
  var directory = Directory.current.absolute;
  for (var depth = 0; depth < 6; depth++) {
    final file = File(
      '${directory.path}${Platform.pathSeparator}.dart_tool'
      '${Platform.pathSeparator}package_config.json',
    );
    if (file.existsSync()) return file.path;
    final parent = directory.parent;
    if (parent.path == directory.path) break;
    directory = parent;
  }
  throw StateError('package_config.json not found.');
}
