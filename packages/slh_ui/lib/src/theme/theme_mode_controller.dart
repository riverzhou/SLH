import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings/app_settings.dart';

/// Appearance is part of the persistent app settings. Toggling goes through
/// [AppSettingsController.toggleTheme] so the choice survives restart.
final themeModeProvider = Provider<ThemeMode>(
  (ref) => ref.watch(appSettingsProvider.select((state) => state.themeMode)),
);
