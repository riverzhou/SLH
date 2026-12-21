import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slh_ui/slh_ui.dart';

const _record = CapabilityDeclarationSummary(
  id: 'ui.plugin.sample',
  version: 3,
  kind: 'custom',
  sha256Hex: 'abc123',
  storedFileName: 'abc123.json',
);

Widget _host({CapabilityDeclarationLoader? loader}) {
  return ProviderScope(
    overrides: [
      if (loader != null)
        capabilityDeclarationLoaderProvider.overrideWithValue(loader),
    ],
    child: MaterialApp(
      theme: SlhTheme.light(),
      home: const Scaffold(
        body: Center(child: SlhCapabilityDeclarationsButton()),
      ),
    ),
  );
}

void main() {
  testWidgets('capability declaration entry is hidden without a loader', (
    tester,
  ) async {
    await tester.pumpWidget(_host());
    expect(find.byKey(const Key('capability-viewer-button')), findsNothing);
  });

  testWidgets(
    'capability declaration viewer shows metadata only at narrow width',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final requested = <String>[];
      await tester.pumpWidget(
        _host(
          loader: (path) async {
            requested.add(path);
            return const [_record];
          },
        ),
      );
      await tester.tap(find.byKey(const Key('capability-viewer-button')));
      await tester.pumpAndSettle();
      expect(find.text('只读能力声明'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('capability-viewer-path-field')),
        'C:\\local\\capabilities',
      );
      await tester.tap(find.byKey(const Key('capability-viewer-load-button')));
      await tester.pumpAndSettle();
      expect(requested, ['C:\\local\\capabilities']);
      expect(
        find.byKey(const Key('capability-row-ui.plugin.sample')),
        findsOneWidget,
      );
      expect(find.text('ui.plugin.sample · v3 · custom'), findsOneWidget);
      expect(find.text('sha256: abc123'), findsOneWidget);
      expect(find.textContaining('enabled=false'), findsOneWidget);
      expect(find.textContaining('executed=false'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'capability declaration viewer rejects blanks and suppresses loader errors',
    (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        _host(
          loader: (path) async {
            calls++;
            throw StateError('RAW_DECLARATION_FAILURE');
          },
        ),
      );
      await tester.tap(find.byKey(const Key('capability-viewer-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('capability-viewer-load-button')));
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(find.text('请输入能力声明 store 目录路径。'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('capability-viewer-path-field')),
        'missing-store',
      );
      await tester.tap(find.byKey(const Key('capability-viewer-load-button')));
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(find.byKey(const Key('capability-viewer-error')), findsOneWidget);
      expect(find.textContaining('RAW_DECLARATION_FAILURE'), findsNothing);
      expect(find.byKey(const Key('capability-viewer-count')), findsNothing);
    },
  );
}
