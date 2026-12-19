import 'dart:io' show Platform;

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slh_ui/slh_ui.dart';

import 'src/chat_bootstrap.dart';
import 'src/model_profiles.dart';
import 'src/prompt_assets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ModelProfileRegistry? profiles;
  PromptAssetRegistry? promptAssets;
  try {
    profiles = ModelProfileRegistry.parse(
      await rootBundle.loadString('assets/model_profiles.json'),
    );
  } on Object {
    // An absent/invalid registry keeps legacy env-only startup working.
    profiles = null;
  }
  try {
    promptAssets = PromptAssetRegistry.parse(
      await rootBundle.loadString('assets/prompts/prompt_profiles.json'),
    );
  } on Object {
    promptAssets = null;
  }
  final connection = chatConnectionFromEnvironment(
    Platform.environment,
    profiles: profiles,
    promptAssets: promptAssets,
  );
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
