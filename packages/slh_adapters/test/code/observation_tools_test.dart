import 'dart:convert';
import 'dart:io';

import 'package:slh_adapters/slh_adapters.dart';
import 'package:test/test.dart';

void main() {
  late Directory workspace;
  setUp(() {
    workspace = Directory.systemTemp.createTempSync('slh-observe-');
  });
  tearDown(() {
    if (workspace.existsSync()) workspace.deleteSync(recursive: true);
  });

  test('rejects non-http browser URLs', () async {
    final tools = createObservationTools(workspace.path);
    final browser = tools.firstWhere((t) => t.spec.name == 'browser_snapshot');
    final result = await browser.call({'url': 'file:///C:/Windows/win.ini'});
    expect(result.isError, isTrue);
    expect(result.text, contains('http:// or https://'));
  });

  test('browser_diagnostics rejects non-http URLs', () async {
    final tools = createObservationTools(workspace.path);
    final diagnostics = tools.firstWhere(
      (t) => t.spec.name == 'browser_diagnostics',
    );
    final result = await diagnostics.call({
      'url': 'file:///C:/Windows/win.ini',
    });
    expect(result.isError, isTrue);
    expect(result.text, contains('http:// or https://'));
  });

  test('browser_diagnostics reports real console, exception and network errors', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      if (request.uri.path == '/missing') {
        request.response.statusCode = 404;
        request.response.write('missing');
      } else {
        request.response.headers.contentType = ContentType.html;
        request.response.write(
          '<!doctype html><html><head><title>SLH Diagnostics probe</title>'
          '</head><body><h1>Diagnostics probe</h1><script>'
          "console.error('probe console error');"
          "console.warn('probe warning');"
          "fetch('/missing').catch(function () {});"
          "setTimeout(function () { throw new Error('probe uncaught'); }, 10);"
          "for (var i = 0; i < 12; i++) {"
          "console.error('probe flood ' + i + ' 0123456789'); }"
          '</script></body></html>',
        );
      }
      await request.response.close();
    });
    final tools = createObservationTools(workspace.path);
    final diagnostics = tools.firstWhere(
      (t) => t.spec.name == 'browser_diagnostics',
    );
    final result = await diagnostics.call({
      'url': 'http://127.0.0.1:${server.port}/',
      'max_chars': 8000,
    });
    expect(result.isError, isFalse, reason: result.text);
    expect(result.text, contains('Read-only browser diagnostics'));
    expect(result.text, contains('SLH Diagnostics probe'));
    expect(result.text, contains('probe console error'));
    expect(result.text, contains('probe warning'));
    expect(result.text, contains('probe uncaught'));
    expect(result.text, contains('Failed network requests'));
    expect(result.text, contains('HTTP >= 400 responses'));
    expect(result.text, contains('404'));
    expect(result.text, contains('/missing'));
    expect(result.text, contains('untrusted'));
    expect(result.text, contains('no request/response bodies'));
    expect(result.text.length, lessThanOrEqualTo(8000));

    final clipped = await diagnostics.call({
      'url': 'http://127.0.0.1:${server.port}/',
      'max_chars': 1000,
    });
    expect(clipped.isError, isFalse, reason: clipped.text);
    expect(clipped.text.length, lessThanOrEqualTo(1000));
    expect(
      clipped.text,
      contains('browser diagnostics output truncated at 1000'),
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  test('browser_diagnostics reports a navigation error truthfully', () async {
    final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = socket.port;
    await socket.close();
    final tools = createObservationTools(workspace.path);
    final diagnostics = tools.firstWhere(
      (t) => t.spec.name == 'browser_diagnostics',
    );
    final result = await diagnostics.call({'url': 'http://127.0.0.1:$port/'});
    expect(result.isError, isTrue);
    expect(result.text, contains('Read-only browser diagnostics'));
    expect(result.text, contains('Navigation error:'));
    expect(result.text, contains('ERR_CONNECTION_REFUSED'));
  }, timeout: const Timeout(Duration(seconds: 90)));

  test('browser_accessibility_tree rejects non-http URLs', () async {
    final tools = createObservationTools(workspace.path);
    final tree = tools.firstWhere(
      (t) => t.spec.name == 'browser_accessibility_tree',
    );
    final result = await tree.call({'url': 'file:///C:/Windows/win.ini'});
    expect(result.isError, isTrue);
    expect(result.text, contains('http:// or https://'));
  });

  test('browser_accessibility_tree returns a bounded semantic outline from a real page', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      request.response.headers.contentType = ContentType.html;
      request.response.write(
        '<!doctype html><html><head><title>SLH Accessibility probe</title>'
        '</head><body><main><h1>Accessible heading</h1>'
        '<p>Plain paragraph text</p>'
        '<h2>Secondary heading</h2>'
        '<p>Additional paragraph text for a longer outline</p>'
        '<p>Region one: extra named text content for accessibility outline padding</p>'
        '<p>Region two: more named text content for accessibility outline padding</p>'
        '<p>Region three: final named text content for accessibility outline padding</p>'
        '<label for="q">Search label</label>'
        '<input id="q" type="text" value="prefilled">'
        '<button>Probe button</button><a href="#details">Probe link</a>'
        '<img src="data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7" alt="Probe image">'
        '<ul><li>First item</li><li>Second item</li></ul>'
        '<input type="checkbox" id="c" checked>'
        '<label for="c">Probe checkbox</label></main></body></html>',
      );
      await request.response.close();
    });
    final tools = createObservationTools(workspace.path);
    final tree = tools.firstWhere(
      (t) => t.spec.name == 'browser_accessibility_tree',
    );
    final url = 'http://127.0.0.1:${server.port}/';
    final result = await tree.call({
      'url': url,
      'max_depth': 4,
      'max_nodes': 120,
    });
    expect(result.isError, isFalse, reason: result.text);
    expect(result.text, contains('Read-only browser accessibility outline'));
    expect(result.text, contains('RootWebArea "SLH Accessibility probe"'));
    expect(result.text, contains('heading "Accessible heading"'));
    expect(result.text, contains('button "Probe button"'));
    expect(result.text, contains('link "Probe link"'));
    expect(result.text, contains('image "Probe image"'));
    expect(result.text, contains('textbox "Search label"'));
    expect(result.text, contains('checkbox "Probe checkbox"'));
    expect(result.text, contains('StaticText "Plain paragraph text"'));
    expect(result.text, contains('Secondary heading'));
    expect(result.text, contains('StaticText "First item"'));
    expect(result.text, isNot(contains('InlineTextBox')));
    expect(result.text, isNot(contains('Truncated:')));
    expect(result.text, contains('untrusted'));
    expect(result.text, contains('No click/input'));
    expect(
      RegExp('Accessible heading').allMatches(result.text).length,
      1,
      reason: result.text,
    );
    expect(result.text.length, lessThanOrEqualTo(12000));

    final shallow = await tree.call({'url': url, 'max_depth': 1});
    expect(shallow.isError, isFalse, reason: shallow.text);
    expect(shallow.text, contains('1 main'));
    expect(shallow.text, contains('depth limit 1 reached'));
    expect(shallow.text, isNot(contains('Accessible heading')));

    final one = await tree.call({'url': url, 'max_nodes': 1});
    expect(one.isError, isFalse, reason: one.text);
    expect(one.text, contains('RootWebArea'));
    expect(one.text, contains('node budget 1 reached'));
    expect(one.text, isNot(contains('1 main')));

    final clipped = await tree.call({'url': url, 'max_chars': 1000});
    expect(clipped.isError, isFalse, reason: clipped.text);
    expect(clipped.text.length, lessThanOrEqualTo(1000));
    expect(
      clipped.text,
      contains('browser accessibility outline output truncated at 1000'),
    );
  }, timeout: const Timeout(Duration(seconds: 120)));

  test(
    'browser_snapshot observes a real local page through headless browser',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        request.response.headers.contentType = ContentType.html;
        request.response.write(
          '<!doctype html><html><head><title>SLH Observe</title></head>'
          '<body><h1>Observation heading</h1><p>本地观察中文</p></body></html>',
        );
        await request.response.close();
      });
      final tools = createObservationTools(workspace.path);
      final browser = tools.firstWhere(
        (t) => t.spec.name == 'browser_snapshot',
      );
      final result = await browser.call({
        'url': 'http://127.0.0.1:${server.port}/',
        'max_chars': 4000,
      });
      expect(result.isError, isFalse, reason: result.text);
      expect(result.text, contains('Observation heading'));
      expect(result.text, contains('本地观察中文'));
      expect(result.text, contains('read-only'));
    },
    timeout: const Timeout(Duration(seconds: 60)),
  );

  test('desktop_list_windows is read-only and works or reports truthful availability', () async {
    final tools = createObservationTools(workspace.path);
    final desktop = tools.firstWhere(
      (t) => t.spec.name == 'desktop_list_windows',
    );
    final result = await desktop.call({});
    if (Platform.isWindows) {
      expect(result.isError, isFalse, reason: result.text);
      expect(result.text, contains('Read-only visible process windows'));
      expect(result.text, contains('hwnd '));
    } else {
      expect(result.isError, isTrue);
      expect(result.text, contains('Windows only'));
    }
  });

  test('desktop_accessibility_tree validates input and availability', () async {
    final tools = createObservationTools(workspace.path);
    final tree = tools.firstWhere(
      (t) => t.spec.name == 'desktop_accessibility_tree',
    );
    final invalid = await tree.call({'hwnd': 0});
    expect(invalid.isError, isTrue);
    expect(invalid.text, contains('positive integer'));
    final wrongType = await tree.call({'hwnd': '123'});
    expect(wrongType.isError, isTrue);
    expect(wrongType.text, contains('positive integer'));
    if (!Platform.isWindows) {
      final unavailable = await tree.call({'hwnd': 1});
      expect(unavailable.isError, isTrue);
      expect(unavailable.text, contains('Windows only'));
    }
  });

  test('desktop_accessibility_tree observes a real Windows window read-only within bounds', () async {
    if (!Platform.isWindows) {
      final tools = createObservationTools(workspace.path);
      final tree = tools.firstWhere(
        (t) => t.spec.name == 'desktop_accessibility_tree',
      );
      final result = await tree.call({'hwnd': 1});
      expect(result.isError, isTrue);
      expect(result.text, contains('Windows only'));
      return;
    }
    final tools = createObservationTools(workspace.path);
    final listWindows = tools.firstWhere(
      (t) => t.spec.name == 'desktop_list_windows',
    );
    final tree = tools.firstWhere(
      (t) => t.spec.name == 'desktop_accessibility_tree',
    );
    final title = 'SLH UIA probe ${DateTime.now().microsecondsSinceEpoch}';
    final process = await Process.start('powershell.exe', [
      '-NoProfile',
      '-STA',
      '-EncodedCommand',
      _encodePowerShell(_probeWindowScript.replaceAll('__TITLE__', title)),
    ], workingDirectory: workspace.path);
    addTearDown(() async {
      process.kill();
      await process.exitCode.timeout(
        const Duration(seconds: 5),
        onTimeout: () => -1,
      );
    });
    process.stderr.drain<void>();
    final firstLine = await process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .first
        .timeout(const Duration(seconds: 20));
    final hwnd = int.tryParse(firstLine.trim());
    expect(hwnd, isNotNull, reason: 'probe window did not report its hwnd');

    final listed = await listWindows.call({});
    expect(listed.isError, isFalse, reason: listed.text);
    expect(listed.text, contains('hwnd $hwnd'));
    expect(listed.text, contains(title));

    final result = await tree.call({
      'hwnd': hwnd,
      'max_depth': 3,
      'max_nodes': 50,
      'max_chars': 12000,
    });
    expect(result.isError, isFalse, reason: result.text);
    expect(result.text, contains('UI Automation control tree'));
    expect(result.text, contains(title));
    expect(result.text, contains('Probe action'));
    expect(result.text, contains('Probe group'));
    expect(result.text, contains('Nested probe text'));
    expect(result.text, contains('untrusted'));
    expect(result.text, contains('No click, input, focus change'));
    expect(result.text.length, lessThanOrEqualTo(12000));

    final shallow = await tree.call({'hwnd': hwnd, 'max_depth': 0});
    expect(shallow.isError, isFalse, reason: shallow.text);
    expect(shallow.text, contains('depth limit 0 reached'));
    expect(shallow.text, isNot(contains('Probe action')));

    final oneNode = await tree.call({'hwnd': hwnd, 'max_nodes': 1});
    expect(oneNode.isError, isFalse, reason: oneNode.text);
    expect(oneNode.text, contains('node budget 1 reached'));
    expect(oneNode.text, isNot(contains('Probe action')));

    final stale = await tree.call({'hwnd': 2147483000});
    expect(stale.isError, isTrue);
    expect(stale.text, contains('not a current visible top-level window'));
    expect(
      tools.map((t) => t.spec.name),
      contains('desktop_accessibility_tree'),
    );
  }, timeout: const Timeout(Duration(seconds: 120)));
}

String _encodePowerShell(String script) {
  final bytes = <int>[];
  for (final unit in script.codeUnits) {
    bytes
      ..add(unit & 0xff)
      ..add((unit >> 8) & 0xff);
  }
  return base64Encode(bytes);
}

const _probeWindowScript = r'''
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
$form = New-Object System.Windows.Forms.Form
$form.Text = '__TITLE__'
$form.Width = 460
$form.Height = 280
$label = New-Object System.Windows.Forms.Label
$label.Text = 'Read-only accessibility probe label'
$label.Location = New-Object System.Drawing.Point(20, 20)
$label.Size = New-Object System.Drawing.Size(400, 30)
$form.Controls.Add($label)
$button = New-Object System.Windows.Forms.Button
$button.Text = 'Probe action'
$button.Location = New-Object System.Drawing.Point(20, 70)
$button.Size = New-Object System.Drawing.Size(160, 32)
$form.Controls.Add($button)
$group = New-Object System.Windows.Forms.GroupBox
$group.Text = 'Probe group'
$group.Location = New-Object System.Drawing.Point(20, 120)
$group.Size = New-Object System.Drawing.Size(400, 90)
$inner = New-Object System.Windows.Forms.Label
$inner.Text = 'Nested probe text'
$inner.Location = New-Object System.Drawing.Point(12, 24)
$inner.Size = New-Object System.Drawing.Size(320, 24)
$group.Controls.Add($inner)
$form.Controls.Add($group)
$form.add_Shown({
  [Console]::Out.WriteLine($form.Handle.ToInt64())
  [Console]::Out.Flush()
})
[System.Windows.Forms.Application]::EnableVisualStyles()
[System.Windows.Forms.Application]::Run($form)
''';
