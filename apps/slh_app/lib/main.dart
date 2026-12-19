import 'dart:io' show Platform;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slh_ui/slh_ui.dart';

import 'src/chat_bootstrap.dart';

void main() {
  final connection = chatConnectionFromEnvironment(Platform.environment);
  runApp(
    ProviderScope(
      overrides: [
        if (connection != null)
          chatConnectionProvider.overrideWithValue(connection),
      ],
      child: const SlhApp(),
    ),
  );
}
