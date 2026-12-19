import 'package:flutter_test/flutter_test.dart';
import 'package:slh_app/main.dart' as app;
import 'package:slh_ui/slh_ui.dart';

void main() {
  testWidgets('entry point mounts the SLH workspace shell', (tester) async {
    await app.main(enablePersistence: false);
    await tester.pumpAndSettle();

    expect(find.byType(SlhWorkspaceShell), findsOneWidget);
    expect(find.text('新会话'), findsOneWidget);
  });
}
