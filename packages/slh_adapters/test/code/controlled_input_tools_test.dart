import 'dart:async';
import 'dart:io';

import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:test/test.dart';

Future<void> _deleteTemp(Directory root) async {
  for (var attempt = 0; attempt < 10; attempt++) {
    try {
      if (root.existsSync()) root.deleteSync(recursive: true);
      return;
    } on FileSystemException {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }
}

String _controlledPage(String otherOrigin) =>
    '''
<!doctype html><html><head><title>Controlled</title></head><body onmouseup="if(window.dragDown){window.dragDown=false;document.getElementById('dragout').textContent='dragged '+(++window.dragN)}">
<button id="inc" onclick="document.getElementById('out').textContent='clicked '+(++window.n)">Increment</button>
<button id="dbl" ondblclick="document.getElementById('dblout').textContent='double '+(++window.d)">Double</button>
<p id="dblout">not doubled</p>
<button id="ctx" oncontextmenu="event.preventDefault();document.getElementById('ctxout').textContent='context '+(++window.c)">Context</button>
<p id="ctxout">no context</p>
<button id="hov" onmouseover="document.getElementById('hovout').textContent='hovered '+(++window.h)">Hover</button>
<p id="hovout">not hovered</p>
<input id="keyfocus" aria-label="Key focus" onkeydown="window.keys=window.keys||[];window.keys.push(event.key===' '?'Space':event.key);document.getElementById('keyout').textContent=window.keys.join(',')">
<p id="keyout">no key</p>
<div id="scrollbox" style="height:60px;width:60px;overflow:auto" onscroll="document.getElementById('scrollout').textContent='scroll '+this.scrollTop+' '+this.scrollLeft"><div style="height:240px;width:240px">Scrolly</div></div>
<p id="scrollout">scroll 0</p>
<div id="dragme" style="width:90px;height:30px;background:#ccc" onmousedown="if(event.button===0)window.dragDown=true">Drag source</div>
<div id="drop" style="width:90px;height:30px;background:#eee">Drop target</div>
<p id="dragout">not dragged</p>
<label for="name">Your name</label><input id="name" aria-label="Your name" value="old" oninput="document.getElementById('clearout').textContent='value:'+this.value">
<p id="clearout">value:old</p>
<label for="secret">Secret</label><input id="secret" type="password" aria-label="Secret">
<button id="save" onclick="document.title=document.getElementById('name').value;document.getElementById('out').textContent='saved '+document.getElementById('name').value">Save</button>
<button id="hang" onclick="while(true){}">Hang</button>
<a id="leave" href="$otherOrigin/elsewhere">Leave site</a>
<p id="out">idle</p>
<script>window.n=0;window.d=0;window.c=0;window.h=0;window.dragN=0;window.dragDown=false;</script>
</body></html>
''';

const _searchPage = '''
<!doctype html><html><head><title>Search form</title></head><body>
<form action="/search" method="get">
<label for="q">Query</label><input id="q" name="q">
<button id="go" type="submit">Go</button>
</form></body></html>
''';

void main() {
  late Directory workspace;
  setUp(() {
    workspace = Directory.systemTemp.createTempSync('slh-input-');
  });
  tearDown(() => _deleteTemp(workspace));

  test('browser_interact requires approval before launch and sends approved actions', () async {
    if (resolveBrowserExecutable() == null) return;
    final other = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => other.close(force: true));
    other.listen((request) async {
      request.response.headers.contentType = ContentType.html;
      request.response.write('<title>Other origin</title><p>elsewhere</p>');
      await request.response.close();
    });
    final otherOrigin = 'http://127.0.0.1:${other.port}';
    var requests = 0;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      if (request.uri.path == '/favicon.ico') {
        request.response.statusCode = 404;
        await request.response.close();
        return;
      }
      requests++;
      request.response.headers.contentType = ContentType.html;
      request.response.write(_controlledPage(otherOrigin));
      await request.response.close();
    });
    final broker = SlhInputApprovalBroker();
    final requestsSeen = <SlhInputApprovalRequest>[];
    broker.setHandler((request, cancel) async {
      requestsSeen.add(request);
      return const SlhInputApprovalDecision.approved();
    });
    final tool = createControlledInputTools(
      workspace.path,
      approvalBroker: broker,
    ).single;
    expect(tool.spec.name, 'browser_interact');
    expect(tool.spec.readOnly, isFalse);
    expect(tool.spec.description, contains('per-call user approval'));
    final url = 'http://127.0.0.1:${server.port}/';
    final result = await tool.call({
      'url': url,
      'actions': [
        {'type': 'double_click', 'selector': '#dbl'},
        {'type': 'click', 'selector': '#keyfocus'},
        {'type': 'press', 'key': 'Right'},
        {'type': 'press', 'key': 'Backspace'},
        {'type': 'scroll_down', 'selector': '#scrollbox'},
        {'type': 'fill', 'selector': '#name', 'text': 'Ada Lovelace'},
        {'type': 'press', 'key': 'Tab'},
        {'type': 'click', 'selector': '#save'},
      ],
    });
    expect(result.isError, isFalse, reason: result.text);
    expect(result.text, contains('per-call user approval; 8/8 actions'));
    expect(result.text, contains('ArrowRight,Backspace'));
    expect(result.text, contains('double 1'));
    expect(
      RegExp(r'"scroll [1-9][0-9]* [0-9]+"').hasMatch(result.text),
      isTrue,
    );
    expect(result.text, contains('final URL: $url'));
    expect(result.text, contains('title: <redacted>'));
    expect(result.text, contains('saved <redacted>'));
    expect(result.text, isNot(contains('Ada Lovelace')));
    expect(result.text, contains('no screenshot was taken'));
    expect(result.images, isEmpty);
    expect(requestsSeen, hasLength(1));
    expect(requestsSeen.single.toolName, 'browser_interact');
    expect(requestsSeen.single.target, url);
    final joined = requestsSeen.single.actions.join('\n');
    expect(joined, contains('double_click selector="#dbl"'));
    expect(joined, contains('press key=Right'));
    expect(joined, contains('press key=Backspace'));
    expect(joined, contains('scroll_down selector="#scrollbox"'));
    expect(joined, contains('fill selector="#name" text=<redacted: 12 chars>'));
    expect(joined, contains('press key=Tab'));
    expect(joined, isNot(contains('Ada Lovelace')));
    expect(joined, contains('isolated temporary headless browser'));
    expect(joined, isNot(contains('screenshot')));
    expect(requests, 1);
    expect(workspace.listSync(), isEmpty);
  }, timeout: const Timeout(Duration(seconds: 120)));

  test('browser_interact fill empty clears an editable field without exposing text', () async {
    if (resolveBrowserExecutable() == null) return;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      if (request.uri.path == '/favicon.ico') {
        request.response.statusCode = 404;
        await request.response.close();
        return;
      }
      request.response.headers.contentType = ContentType.html;
      request.response.write(_controlledPage('https://other.invalid'));
      await request.response.close();
    });
    final broker = SlhInputApprovalBroker();
    final requests = <SlhInputApprovalRequest>[];
    broker.setHandler((request, cancel) async {
      requests.add(request);
      return const SlhInputApprovalDecision.approved();
    });
    final tool = createControlledInputTools(
      workspace.path,
      approvalBroker: broker,
    ).single;
    final result = await tool.call({
      'url': 'http://127.0.0.1:${server.port}/',
      'actions': [
        {'type': 'click', 'selector': '#keyfocus'},
        {'type': 'press', 'key': 'Space'},
        {'type': 'press', 'key': 'PageDown'},
        {'type': 'scroll_right', 'selector': '#scrollbox'},
        {'type': 'right_click', 'selector': '#ctx'},
        {'type': 'hover', 'selector': '#hov'},
        {'type': 'drag', 'selector': '#dragme', 'to_selector': '#drop'},
        {'type': 'fill', 'selector': '#name', 'text': ''},
      ],
    });
    expect(result.isError, isFalse, reason: result.text);
    expect(result.text, contains('8/8 actions'));
    expect(result.text, contains('StaticText "dragged 1"'));
    expect(result.text, contains('StaticText "context 1"'));
    expect(result.text, contains('StaticText "hovered 1"'));
    expect(result.text, contains('StaticText "Space,PageDown"'));
    expect(
      RegExp(r'"scroll [0-9]+ [1-9][0-9]*"').hasMatch(result.text),
      isTrue,
    );
    expect(result.text, contains('value:'));
    expect(result.text, isNot(contains('value:old')));
    expect(requests, hasLength(1));
    final actions = requests.single.actions.join('\n');
    expect(actions, contains('click selector="#keyfocus"'));
    expect(actions, contains('press key=Space'));
    expect(actions, contains('press key=PageDown'));
    expect(actions, contains('scroll_right selector="#scrollbox"'));
    expect(actions, contains('right_click selector="#ctx"'));
    expect(actions, contains('hover selector="#hov"'));
    expect(actions, contains('drag selector="#dragme" to_selector="#drop"'));
    expect(actions, contains('fill selector="#name" text=<redacted: 0 chars>'));
  }, timeout: const Timeout(Duration(seconds: 120)));

  test(
    'browser_interact captures an approved screenshot without fill actions',
    () async {
      if (resolveBrowserExecutable() == null) return;
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        if (request.uri.path == '/favicon.ico') {
          request.response.statusCode = 404;
          await request.response.close();
          return;
        }
        request.response.headers.contentType = ContentType.html;
        request.response.write(_controlledPage('http://127.0.0.1:9/'));
        await request.response.close();
      });
      final broker = SlhInputApprovalBroker();
      SlhInputApprovalRequest? captured;
      broker.setHandler((request, cancel) async {
        captured = request;
        return const SlhInputApprovalDecision.approved();
      });
      final tool = createControlledInputTools(
        workspace.path,
        approvalBroker: broker,
      ).single;
      final result = await tool.call({
        'url': 'http://127.0.0.1:${server.port}/',
        'actions': [
          {'type': 'click', 'selector': '#inc'},
        ],
        'screenshot': true,
      });
      expect(result.isError, isFalse, reason: result.text);
      expect(result.text, contains('per-call user approval; 1/1 actions'));
      expect(result.text, contains('screenshot bytes: '));
      expect(result.text, contains('screenshot sha256: '));
      expect(
        result.text,
        contains(
          'Only the approved actions and screenshot capture were performed',
        ),
      );
      expect(result.text, isNot(contains('no screenshot was taken')));
      expect(
        captured!.actions.join('\n'),
        contains('capture one PNG screenshot'),
      );
      final path = result.text
          .split('\n')
          .firstWhere((line) => line.startsWith('screenshot: '))
          .substring('screenshot: '.length);
      final artifact = File(path);
      addTearDown(() {
        if (artifact.existsSync()) artifact.deleteSync();
      });
      expect(artifact.existsSync(), isTrue);
      final bytes = artifact.readAsBytesSync();
      expect(result.images, hasLength(1));
      final image = result.images.single;
      expect(image.mediaType, 'image/png');
      expect(image.name, startsWith('interact_'));
      expect(image.name, endsWith('.png'));
      expect(image.bytes, orderedEquals(bytes));
      expect(
        image.bytes.sublist(0, 8),
        orderedEquals([137, 80, 78, 71, 13, 10, 26, 10]),
      );
      expect(result.text, contains('screenshot bytes: ${bytes.length}'));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test('browser_interact redacts filled text from same-origin results URL and page', () async {
    if (resolveBrowserExecutable() == null) return;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    String? submittedQuery;
    server.listen((request) async {
      if (request.uri.path == '/favicon.ico') {
        request.response.statusCode = 404;
        await request.response.close();
        return;
      }
      request.response.headers.contentType = ContentType.html;
      if (request.uri.path == '/search') {
        submittedQuery = request.uri.queryParameters['q'];
        final query = submittedQuery ?? '';
        request.response.write(
          '<title>Results for $query</title>'
          '<p id="result">results for $query</p>',
        );
      } else {
        request.response.write(_searchPage);
      }
      await request.response.close();
    });
    final broker = SlhInputApprovalBroker();
    broker.setHandler(
      (request, cancel) async => const SlhInputApprovalDecision.approved(),
    );
    final tool = createControlledInputTools(
      workspace.path,
      approvalBroker: broker,
    ).single;
    final result = await tool.call({
      'url': 'http://127.0.0.1:${server.port}/',
      'actions': [
        {'type': 'fill', 'selector': '#q', 'text': 'Ada Lovelace'},
        {'type': 'click', 'selector': '#go'},
      ],
    });
    expect(result.isError, isFalse, reason: result.text);
    expect(submittedQuery, 'Ada Lovelace');
    expect(result.text, contains('final URL: http://127.0.0.1:'));
    expect(result.text, contains('/search?q=<redacted>'));
    expect(result.text, contains('title: Results for <redacted>'));
    expect(result.text, contains('results for <redacted>'));
    expect(result.text, isNot(contains('Ada Lovelace')));
    expect(result.text, isNot(contains('Ada+Lovelace')));
    expect(result.text, isNot(contains('Ada%20Lovelace')));
    expect(result.text, contains('per-call user approval; 2/2 actions'));
  }, timeout: const Timeout(Duration(seconds: 120)));

  test(
    'browser_interact rejects bad selectors and bounds a hung page',
    () async {
      if (resolveBrowserExecutable() == null) return;
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        if (request.uri.path == '/favicon.ico') {
          request.response.statusCode = 404;
          await request.response.close();
          return;
        }
        request.response.headers.contentType = ContentType.html;
        request.response.write(_controlledPage('http://127.0.0.1:9'));
        await request.response.close();
      });
      final broker = SlhInputApprovalBroker();
      broker.setHandler(
        (request, cancel) async => const SlhInputApprovalDecision.approved(),
      );
      final tool = createControlledInputTools(
        workspace.path,
        approvalBroker: broker,
      ).single;
      final url = 'http://127.0.0.1:${server.port}/';

      final badSelector = await tool.call({
        'url': url,
        'actions': [
          {'type': 'click', 'selector': '#bad['},
          {'type': 'press', 'key': 'Tab'},
        ],
      });
      expect(badSelector.isError, isTrue);
      expect(badSelector.text, contains('browser_interact failed'));
      expect(badSelector.text, contains('page evaluation raised an exception'));
      expect(badSelector.text, isNot(contains('completed')));

      final missingSelector = await tool.call({
        'url': url,
        'actions': [
          {'type': 'click', 'selector': '#missing'},
        ],
      });
      expect(missingSelector.isError, isTrue);
      expect(missingSelector.text, contains('selector matched no element'));

      final stopwatch = Stopwatch()..start();
      final hung = await tool.call({
        'url': url,
        'timeout_ms': 1000,
        'actions': [
          {'type': 'click', 'selector': '#hang'},
        ],
      });
      stopwatch.stop();
      expect(hung.isError, isTrue);
      expect(hung.text, contains('browser_interact timed out after 1000ms'));
      expect(hung.text, contains('temporary browser was closed'));
      expect(stopwatch.elapsed, lessThan(const Duration(seconds: 8)));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );

  test(
    'denied or surface-less browser_interact never starts a browser',
    () async {
      var requests = 0;
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        requests++;
        request.response.write('<title>Should not load</title>');
        await request.response.close();
      });
      final url = 'http://127.0.0.1:${server.port}/';
      final broker = SlhInputApprovalBroker();
      var decided = 0;
      broker.setHandler((request, cancel) async {
        decided++;
        return const SlhInputApprovalDecision.denied('denied by user');
      });
      final tool = createControlledInputTools(
        workspace.path,
        approvalBroker: broker,
      ).single;
      final denied = await tool.call({
        'url': url,
        'actions': [
          {'type': 'click', 'selector': '#inc'},
        ],
      });
      expect(denied.isError, isTrue);
      expect(denied.text, contains('Input approval denied (denied by user)'));
      expect(denied.text, contains('no browser was launched'));
      expect(decided, 1);
      expect(requests, 0);

      final noSurface = SlhInputApprovalBroker();
      final noSurfaceTool = createControlledInputTools(
        workspace.path,
        approvalBroker: noSurface,
      ).single;
      final deniedNoSurface = await noSurfaceTool.call({
        'url': url,
        'actions': [
          {'type': 'press', 'key': 'Tab'},
        ],
      });
      expect(deniedNoSurface.isError, isTrue);
      expect(
        deniedNoSurface.text,
        contains('Input approval denied (no_approval_surface)'),
      );
      expect(requests, 0);
    },
    timeout: const Timeout(Duration(seconds: 60)),
  );

  test(
    'browser_interact checks browser availability before approval',
    () async {
      final broker = SlhInputApprovalBroker();
      var approvals = 0;
      broker.setHandler((request, cancel) async {
        approvals++;
        return const SlhInputApprovalDecision.approved();
      });
      final tool = createControlledInputTools(
        workspace.path,
        approvalBroker: broker,
        browserPath:
            '${workspace.path}${Platform.pathSeparator}missing-browser.exe',
      ).single;
      final result = await tool.call({
        'url': 'http://127.0.0.1:9/',
        'actions': [
          {'type': 'press', 'key': 'Tab'},
        ],
      });
      expect(result.isError, isTrue);
      expect(
        result.text,
        contains(
          'No Chrome/Edge executable was found for controlled browser input',
        ),
      );
      expect(result.text, contains('no approval or input was requested'));
      expect(approvals, 0);
    },
  );

  test('browser_interact validates plan and refuses sensitive actions before approval', () async {
    final broker = SlhInputApprovalBroker();
    var approvals = 0;
    broker.setHandler((request, cancel) async {
      approvals++;
      return const SlhInputApprovalDecision.approved();
    });
    final tool = createControlledInputTools(
      workspace.path,
      approvalBroker: broker,
    ).single;
    const url = 'http://127.0.0.1:9/';
    final cases = <(Map<String, Object?>, String)>[
      (
        {
          'url': 'file:///C:/Windows/win.ini',
          'actions': [
            {'type': 'press', 'key': 'Tab'},
          ],
        },
        'only explicit http:// or https://',
      ),
      (
        {
          'url': 'http://127.0.0.1/${'a' * 2048}',
          'actions': [
            {'type': 'press', 'key': 'Tab'},
          ],
        },
        'url must be at most 2048 characters',
      ),
      (
        {
          'url': 'http://127.0.0.1/\nspoofed',
          'actions': [
            {'type': 'press', 'key': 'Tab'},
          ],
        },
        'url must be at most 2048 characters',
      ),
      (
        {
          'url': url,
          'actions': [
            {'type': 'click', 'selector': '#inc\t'},
          ],
        },
        'selector must be a non-empty single-line',
      ),
      (
        {
          'url': url,
          'actions': [
            {'type': 'fill', 'selector': '#inc\n', 'text': 'x'},
          ],
        },
        'selector must be a non-empty single-line',
      ),
      ({'url': url, 'actions': <Object?>[]}, 'actions must be a list of 1..8'),
      (
        {
          'url': url,
          'actions': [
            for (var i = 0; i < 9; i++) {'type': 'press', 'key': 'Tab'},
          ],
        },
        'actions must be a list of 1..8',
      ),
      (
        {
          'url': url,
          'actions': [
            {'type': 'press', 'key': 'F5'},
          ],
        },
        'press key must be Enter, Tab or Escape',
      ),
      (
        {
          'url': url,
          'actions': [
            {'type': 'fill', 'selector': '#password', 'text': 'x'},
          ],
        },
        'Sensitive action refused',
      ),
      (
        {
          'url': url,
          'actions': [
            {'type': 'click', 'selector': '#inc', 'extra': true},
          ],
        },
        'does not allow field "extra"',
      ),
      (
        {
          'url': url,
          'actions': [
            {'type': 'fill', 'selector': '#name'},
          ],
        },
        'fill text must be a string',
      ),
      (
        {
          'url': url,
          'actions': [
            {'type': 'click', 'selector': '#inc'},
          ],
          'screenshot': 'yes',
        },
        'screenshot must be a boolean',
      ),
      (
        {
          'url': url,
          'actions': [
            {'type': 'fill', 'selector': '#name', 'text': 'x'},
          ],
          'screenshot': true,
        },
        'screenshot cannot be combined with fill actions',
      ),
    ];
    for (final entry in cases) {
      final result = await tool.call(entry.$1);
      expect(result.isError, isTrue, reason: '${entry.$1}');
      expect(result.text, contains(entry.$2), reason: result.text);
    }
    expect(approvals, 0);
  });

  test(
    'browser_interact stops remaining actions after a cross-origin navigation',
    () async {
      if (resolveBrowserExecutable() == null) return;
      final other = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => other.close(force: true));
      other.listen((request) async {
        request.response.headers.contentType = ContentType.html;
        request.response.write('<title>Other origin</title><p>elsewhere</p>');
        await request.response.close();
      });
      final otherOrigin = 'http://127.0.0.1:${other.port}';
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        request.response.headers.contentType = ContentType.html;
        request.response.write(
          '<!doctype html><title>Leave test</title>'
          '<a id="leave" href="$otherOrigin/elsewhere">Leave site</a>',
        );
        await request.response.close();
      });
      final broker = SlhInputApprovalBroker();
      broker.setHandler(
        (request, cancel) async => const SlhInputApprovalDecision.approved(),
      );
      final tool = createControlledInputTools(
        workspace.path,
        approvalBroker: broker,
      ).single;
      final result = await tool.call({
        'url': 'http://127.0.0.1:${server.port}/',
        'actions': [
          {'type': 'click', 'selector': '#leave'},
          {'type': 'click', 'selector': '#inc'},
        ],
      });
      expect(result.isError, isTrue);
      expect(result.text, contains('stopped after action 1/2'));
      expect(result.text, contains('left the approved origin'));
      expect(result.text, contains('Remaining actions were not executed'));
      expect(result.text, isNot(contains('final URL')));
    },
    timeout: const Timeout(Duration(seconds: 120)),
  );
}
