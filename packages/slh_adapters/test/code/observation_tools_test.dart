import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:path/path.dart' as p;
import 'package:slh_adapters/slh_adapters.dart';
import 'package:test/test.dart';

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
    workspace = Directory.systemTemp.createTempSync('slh-observe-');
  });
  tearDown(() async {
    for (var attempt = 0; attempt < 60; attempt++) {
      try {
        if (workspace.existsSync()) workspace.deleteSync(recursive: true);
        return;
      } on FileSystemException {
        // Windows can release a child process cwd handle just after exit.
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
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

  test('browser_screenshot rejects non-http URLs', () async {
    final tools = createObservationTools(workspace.path);
    final screenshot = tools.firstWhere(
      (t) => t.spec.name == 'browser_screenshot',
    );
    final result = await screenshot.call({'url': 'file:///C:/Windows/win.ini'});
    expect(result.isError, isTrue);
    expect(result.text, contains('http:// or https://'));
  });

  test(
    'browser observation clipping does not split UTF-16 surrogate pairs',
    () async {
      if (resolveBrowserExecutable() == null) return;
      final html =
          '<!doctype html><html><head><meta charset="utf-8"><title>Emoji boundary</title></head>'
          '<body><p>${'😀' * 2000}</p></body></html>';
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        request.response.headers.contentType = ContentType.html;
        request.response.add(utf8.encode(html));
        await request.response.close();
      });
      final tool = createObservationTools(workspace.path)
          .firstWhere((tool) => tool.spec.name == 'browser_snapshot');
      for (final maxChars in [1000, 1001, 1002, 1003]) {
        final result = await tool.call({
          'url': 'http://127.0.0.1:${server.port}/',
          'max_chars': maxChars,
        });
        expect(result.isError, isFalse, reason: result.text);
        expect(result.text, contains('truncated at'));
        expect(
          _hasUnpairedSurrogate(result.text),
          isFalse,
          reason: 'max_chars=$maxChars produced an unpaired UTF-16 surrogate',
        );
      }
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'browser observation tools reject oversized or control-character URLs',
    () async {
      final tools = createObservationTools(workspace.path);
      const names = [
        'browser_snapshot',
        'browser_diagnostics',
        'browser_screenshot',
        'browser_accessibility_tree',
      ];
      for (final name in names) {
        final tool = tools.firstWhere((tool) => tool.spec.name == name);
        for (final url in [
          'http://127.0.0.1/${'a' * 2048}',
          'http://127.0.0.1/\nspoofed',
        ]) {
          final result = await tool.call({'url': url});
          expect(result.isError, isTrue, reason: name);
          expect(
            result.text,
            contains('url must be at most 2048 characters'),
            reason: '$name: ${result.text}',
          );
        }
        final schema =
            tool.spec.inputSchema['properties']! as Map<String, Object?>;
        expect(
          (schema['url']! as Map<String, Object?>)['maxLength'],
          2048,
          reason: name,
        );
      }
    },
  );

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

  test(
    'browser_screenshot saves a bounded real PNG outside the workspace',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        request.response.headers.contentType = ContentType.html;
        request.response.write(
          '<!doctype html><html><head><title>SLH Screenshot</title>'
          '<style>html,body{min-height:1600px;margin:0}'
          'body{background:#1d4ed8;color:white;font-size:40px}</style>'
          '</head><body><h1>Screenshot heading</h1>'
          '<div id="box" style="width:300px;height:120px;background:#dc2626">'
          'Element box</div></body></html>',
        );
        await request.response.close();
      });
      final tools = createObservationTools(workspace.path);
      final screenshot = tools.firstWhere(
        (t) => t.spec.name == 'browser_screenshot',
      );
      Future<SlhToolResult> capture() => screenshot.call({
        'url': 'http://127.0.0.1:${server.port}/',
        'width': 640,
        'height': 480,
      });
      var result = await capture();
      if (result.isError && result.text.contains('timed out after 20s')) {
        // A loaded parallel suite can delay cold browser startup past the
        // production 20s bound; retry once and still require a real artifact.
        result = await capture();
      }
      expect(result.isError, isFalse, reason: result.text);
      expect(result.text, contains('Observed screenshot of'));
      expect(result.text, contains('read-only'));
      expect(result.text, contains('width: 640'));
      expect(result.text, contains('height: 480'));
      final pathMatch = RegExp(
        r'^screenshot: (.+)$',
        multiLine: true,
      ).firstMatch(result.text);
      expect(pathMatch, isNotNull, reason: result.text);
      final png = File(pathMatch!.group(1)!.trim());
      addTearDown(() {
        if (png.existsSync()) png.deleteSync();
      });
      expect(png.existsSync(), isTrue);
      expect(result.images, hasLength(1));
      expect(result.images.single.mediaType, 'image/png');
      expect(result.images.single.bytes, orderedEquals(png.readAsBytesSync()));
      expect(result.images.single.name, isNotEmpty);
      expect(result.text, contains('bytes: ${png.lengthSync()}'));
      expect(
        result.text,
        contains('sha256: ${sha256.convert(png.readAsBytesSync())}'),
      );
      expect(png.path.startsWith(workspace.path), isFalse);
      expect(workspace.listSync(), isEmpty);
      final header = png.readAsBytesSync().take(8).toList();
      expect(header, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);

      final fullPage = await screenshot.call({
        'url': 'http://127.0.0.1:${server.port}/',
        'width': 640,
        'height': 480,
        'full_page': true,
      });
      expect(fullPage.isError, isFalse, reason: fullPage.text);
      expect(fullPage.text, contains('Observed full-page screenshot of'));
      expect(fullPage.text, contains('full_page: true'));
      final fullPathMatch = RegExp(
        r'^screenshot: (.+)$',
        multiLine: true,
      ).firstMatch(fullPage.text);
      expect(fullPathMatch, isNotNull, reason: fullPage.text);
      final fullPng = File(fullPathMatch!.group(1)!.trim());
      addTearDown(() {
        if (fullPng.existsSync()) fullPng.deleteSync();
      });
      expect(fullPng.existsSync(), isTrue);
      expect(fullPage.text, contains('bytes: ${fullPng.lengthSync()}'));
      expect(fullPage.text, contains('width: 640'));
      final fullHeightMatch = RegExp(
        r'^height: (\d+)$',
        multiLine: true,
      ).firstMatch(fullPage.text);
      expect(fullHeightMatch, isNotNull, reason: fullPage.text);
      final fullHeight = int.parse(fullHeightMatch!.group(1)!);
      expect(fullHeight, greaterThanOrEqualTo(1600));
      expect(fullPage.text, contains('height: $fullHeight'));
      expect(
        fullPage.text,
        contains('sha256: ${sha256.convert(fullPng.readAsBytesSync())}'),
      );
      expect(fullPng.path.startsWith(workspace.path), isFalse);
      expect(workspace.listSync(), isEmpty);
      expect(fullPng.readAsBytesSync().take(8).toList(), [
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
      ]);

      final element = await screenshot.call({
        'url': 'http://127.0.0.1:${server.port}/',
        'width': 640,
        'height': 480,
        'selector': '#box',
      });
      expect(element.isError, isFalse, reason: element.text);
      expect(element.text, contains('Observed element screenshot of'));
      expect(element.text, contains('selector: "#box"'));
      expect(element.text, contains('width: 300'));
      expect(element.text, contains('height: 120'));
      final elementPathMatch = RegExp(
        r'^screenshot: (.+)$',
        multiLine: true,
      ).firstMatch(element.text);
      expect(elementPathMatch, isNotNull, reason: element.text);
      final elementPng = File(elementPathMatch!.group(1)!.trim());
      addTearDown(() {
        if (elementPng.existsSync()) elementPng.deleteSync();
      });
      expect(elementPng.existsSync(), isTrue);
      expect(element.text, contains('bytes: ${elementPng.lengthSync()}'));
      expect(
        element.text,
        contains('sha256: ${sha256.convert(elementPng.readAsBytesSync())}'),
      );
      expect(elementPng.path.startsWith(workspace.path), isFalse);
      expect(workspace.listSync(), isEmpty);

      final missingSelector = await screenshot.call({
        'url': 'http://127.0.0.1:${server.port}/',
        'selector': '#missing',
      });
      expect(missingSelector.isError, isTrue);
      expect(missingSelector.text, contains('No element matched selector'));

      final invalidSelector = await screenshot.call({
        'url': 'http://127.0.0.1:${server.port}/',
        'selector': '[',
      });
      expect(invalidSelector.isError, isTrue);
      expect(invalidSelector.text, contains('Invalid CSS selector "["'));
      expect(invalidSelector.text, isNot(contains('No element matched')));

      final conflicting = await screenshot.call({
        'url': 'http://127.0.0.1:${server.port}/',
        'selector': '#box',
        'full_page': true,
      });
      expect(conflicting.isError, isTrue);
      expect(conflicting.text, contains('cannot be combined'));
    },
    timeout: const Timeout(Duration(seconds: 60)),
  );

  test('browser_screenshot rejects ASCII control characters in selector before launch', () async {
    final workspace = Directory.systemTemp.createTempSync(
      'slh-screenshot-selector-',
    );
    addTearDown(() async {
      for (var attempt = 0; attempt < 60; attempt++) {
        try {
          if (workspace.existsSync()) workspace.deleteSync(recursive: true);
          return;
        } on FileSystemException {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
      }
    });
    final tools = createObservationTools(workspace.path);
    final screenshot = tools.singleWhere(
      (tool) => tool.spec.name == 'browser_screenshot',
    );
    for (final selector in ['#box\t', '#box\n', '#box\r']) {
      final result = await screenshot.call({
        'url': 'http://127.0.0.1:9/',
        'selector': selector,
      });
      expect(result.isError, isTrue, reason: result.text);
      expect(
        result.text,
        contains('selector must be a non-empty CSS selector'),
      );
      expect(result.text, contains('without ASCII control characters'));
    }
  });

  test('concurrent browser screenshots retain distinct artifacts', () async {
    if (resolveBrowserExecutable() == null) return;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      request.response.headers.contentType = ContentType.html;
      request.response.write(
        '<!doctype html><html><body style="background:#0ea5e9">'
        '<h1>Concurrent screenshots</h1></body></html>',
      );
      await request.response.close();
    });
    final tool = createObservationTools(workspace.path)
        .firstWhere((tool) => tool.spec.name == 'browser_screenshot');
    final results = await Future.wait([
      for (var i = 0; i < 4; i++)
        tool.call({
          'url': 'http://127.0.0.1:${server.port}/?i=$i',
          'width': 360,
          'height': 240,
        }),
    ]);
    final paths = <String>[];
    addTearDown(() {
      for (final path in paths) {
        final file = File(path);
        if (file.existsSync()) file.deleteSync();
      }
    });
    for (final result in results) {
      expect(result.isError, isFalse, reason: result.text);
      final match = RegExp(
        r'^screenshot: (.+)$',
        multiLine: true,
      ).firstMatch(result.text);
      expect(match, isNotNull, reason: result.text);
      final path = match!.group(1)!.trim();
      expect(File(path).existsSync(), isTrue, reason: path);
      expect(
        p.basename(path),
        matches(RegExp(r'^screenshot_.+_\d+_\d+\.png$')),
      );
      paths.add(path);
    }
    expect(paths.toSet(), hasLength(4));
  }, timeout: const Timeout(Duration(seconds: 120)));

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
    final process = await _startProbeWindow(title, workspace.path);
    addTearDown(() async {
      process.kill();
      await process.exitCode.timeout(
        const Duration(seconds: 5),
        onTimeout: () => -1,
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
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

Future<Process> _startProbeWindow(String title, String workingDirectory) async {
  final fixture = _findProbeFixture();
  final packageConfig = _findPackageConfig();
  return Process.start(Platform.resolvedExecutable, [
    '--packages=$packageConfig',
    fixture,
    title,
  ], workingDirectory: workingDirectory);
}

String _findProbeFixture() {
  final candidates = [
    'test/fixtures/win32_probe_window.dart',
    'packages/slh_adapters/test/fixtures/win32_probe_window.dart',
  ];
  for (final candidate in candidates) {
    final file = File(candidate);
    if (file.existsSync()) return file.absolute.path;
  }
  throw StateError('win32_probe_window.dart fixture not found.');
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
  throw StateError('package_config.json not found for the FFI probe window.');
}
