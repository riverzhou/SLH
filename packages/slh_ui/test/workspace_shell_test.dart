import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slh_ui/slh_ui.dart';

const _sessionsPane = Key('sessions-pane');
const _conversationPane = Key('conversation-pane');
const _contextPane = Key('context-pane');
const _themeToggle = Key('theme-toggle');

Future<void> _pumpWorkspace(
  WidgetTester tester, {
  required Size surfaceSize,
}) async {
  tester.view.physicalSize = surfaceSize;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(const ProviderScope(child: SlhApp()));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('wide workspace shows all three panes together', (tester) async {
    await _pumpWorkspace(tester, surfaceSize: const Size(1440, 900));

    expect(find.byKey(_sessionsPane), findsOneWidget);
    expect(find.byKey(_conversationPane), findsOneWidget);
    expect(find.byKey(_contextPane), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('Super Light'), findsOneWidget);
    expect(find.text('上下文，刚刚好。'), findsOneWidget);
    expect(find.text('尚未估算'), findsOneWidget);
    expect(find.text('后台任务'), findsOneWidget);
    expect(find.text('还没有后台任务'), findsOneWidget);
    expect(find.byKey(_themeToggle), findsOneWidget);
  });

  testWidgets('compact workspace switches panes through bottom navigation', (
    tester,
  ) async {
    await _pumpWorkspace(tester, surfaceSize: const Size(360, 720));

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byKey(_sessionsPane), findsNothing);
    expect(find.byKey(_conversationPane), findsOneWidget);
    expect(find.byKey(_contextPane), findsNothing);
    expect(find.byKey(_themeToggle), findsOneWidget);

    await tester.tap(find.byIcon(Icons.history_outlined));
    await tester.pumpAndSettle();

    expect(find.byKey(_sessionsPane), findsOneWidget);
    expect(find.byKey(_conversationPane), findsNothing);
    expect(find.byKey(_contextPane), findsNothing);
    expect(find.byKey(_themeToggle), findsOneWidget);

    await tester.tap(find.byIcon(Icons.layers_outlined));
    await tester.pumpAndSettle();

    expect(find.byKey(_sessionsPane), findsNothing);
    expect(find.byKey(_conversationPane), findsNothing);
    expect(find.byKey(_contextPane), findsOneWidget);
    expect(find.text('后台任务'), findsOneWidget);
    expect(find.text('还没有后台任务'), findsOneWidget);
    expect(find.byKey(_themeToggle), findsOneWidget);
  });

  testWidgets('widths below the desktop breakpoint use compact navigation', (
    tester,
  ) async {
    await _pumpWorkspace(tester, surfaceSize: const Size(1199, 900));

    expect(find.byType(NavigationRail), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byKey(_sessionsPane), findsNothing);
    expect(find.byKey(_conversationPane), findsOneWidget);
    expect(find.byKey(_contextPane), findsNothing);

    await tester.tap(find.byIcon(Icons.history_outlined));
    await tester.pumpAndSettle();

    expect(find.byKey(_sessionsPane), findsOneWidget);
    expect(find.byKey(_conversationPane), findsNothing);
    expect(find.byKey(_contextPane), findsNothing);
  });

  testWidgets('wide workspace remains scrollable at short heights', (
    tester,
  ) async {
    await _pumpWorkspace(tester, surfaceSize: const Size(1200, 520));

    expect(find.byKey(_sessionsPane), findsOneWidget);
    expect(find.byKey(_conversationPane), findsOneWidget);
    expect(find.byKey(_contextPane), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(_sessionsPane),
        matching: find.byType(Scrollable),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(_conversationPane),
        matching: find.byType(Scrollable),
      ),
      findsAtLeastNWidgets(1),
    );
    expect(find.byKey(const Key('conversation-empty-scroll')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(_contextPane),
        matching: find.byType(Scrollable),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('composer-input')), findsOneWidget);
    expect(find.byKey(const Key('new-session-button')), findsOneWidget);
  });

  testWidgets('theme toggle switches between Iris and Midnight Iris', (
    tester,
  ) async {
    await _pumpWorkspace(tester, surfaceSize: const Size(1440, 900));

    expect(tester.getSize(find.byKey(_themeToggle)), const Size(48, 48));
    var context = tester.element(find.byKey(_conversationPane));
    expect(Theme.of(context).brightness, Brightness.light);
    expect(Theme.of(context).extension<SlhColors>(), SlhColors.light);

    await tester.tap(find.byKey(_themeToggle));
    await tester.pumpAndSettle();

    context = tester.element(find.byKey(_conversationPane));
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(Theme.of(context).extension<SlhColors>(), SlhColors.dark);
    expect(Theme.of(context).scaffoldBackgroundColor, SlhColors.dark.canvas);

    await tester.tap(find.byKey(_themeToggle));
    await tester.pumpAndSettle();

    context = tester.element(find.byKey(_conversationPane));
    expect(Theme.of(context).brightness, Brightness.light);
    expect(Theme.of(context).extension<SlhColors>(), SlhColors.light);
  });
}
