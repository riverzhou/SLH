import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'slh_theme.dart';
import '../settings/app_settings.dart';
import 'theme_mode_controller.dart';

/// A real, dismissible-free theme switch for the current app session.
class SlhThemeToggleButton extends ConsumerWidget {
  const SlhThemeToggleButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = SlhColors.of(context);
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final tooltip = isDark ? '切换到浅色主题' : '切换到深色主题';

    return IconButton(
      key: const Key('theme-toggle'),
      tooltip: tooltip,
      onPressed: () => ref.read(appSettingsProvider.notifier).toggleTheme(),
      icon: Icon(
        isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
        size: 18,
      ),
      style: IconButton.styleFrom(
        backgroundColor: colors.mintWash,
        foregroundColor: colors.accent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        minimumSize: const Size(44, 44),
        maximumSize: const Size(44, 44),
        padding: EdgeInsets.zero,
      ),
    );
  }
}
