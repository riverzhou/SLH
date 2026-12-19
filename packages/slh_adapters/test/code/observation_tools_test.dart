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
    } else {
      expect(result.isError, isTrue);
      expect(result.text, contains('Windows only'));
    }
  });
}
