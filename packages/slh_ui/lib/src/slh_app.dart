import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'theme/slh_theme.dart';
import 'theme/theme_mode_controller.dart';
import 'workspace/workspace_shell.dart';

/// Root widget for Super Light Harness.
///
/// The executable shell owns the [ProviderScope], so this widget can be
/// embedded directly in widget tests and previews.
class SlhApp extends ConsumerWidget {
  const SlhApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      title: 'Super Light Harness',
      debugShowCheckedModeBanner: false,
      theme: SlhTheme.light(),
      darkTheme: SlhTheme.dark(),
      themeMode: themeMode,
      themeAnimationDuration: Duration.zero,
      home: const SlhWorkspaceShell(),
    );
  }
}
