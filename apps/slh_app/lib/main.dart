import 'dart:io'
    show Directory, File, FileSystemEntity, FileSystemEntityType, Platform;

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_domain/slh_domain.dart';
import 'package:slh_ui/slh_ui.dart';

import 'src/app_settings_backend.dart';
import 'src/chat_bootstrap.dart';
import 'src/desktop_image_picker.dart';
import 'src/local_settings_store.dart';
import 'src/model_profiles.dart';
import 'src/prompt_assets.dart';
import 'src/secret_vault.dart';
import 'src/trace_viewer_loader.dart';
import 'src/capability_declaration_loader.dart';
import 'src/file_chat_session_store.dart';
import 'src/prompt_plugin_loader.dart';
import 'src/mcp_plugin_loader.dart';
import 'src/verification_check_loader.dart';

Future<void> main({bool enablePersistence = true}) async {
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
  if (enablePersistence) {
    try {
      final store = LocalSettingsStore.forPlatform();
      final promptPluginCatalog = loadPromptPlugins(
        Directory(
          '${store.file.parent.path}${Platform.pathSeparator}plugins${Platform.pathSeparator}skills',
        ),
      );
      final mcpCatalog = loadMcpPlugins(
        Directory(
          '${store.file.parent.path}${Platform.pathSeparator}plugins${Platform.pathSeparator}mcp',
        ),
      );
      final verificationCatalog = loadVerificationChecks(
        Directory(
          '${store.file.parent.path}${Platform.pathSeparator}plugins${Platform.pathSeparator}checks',
        ),
      );
      final backend = await PersistentAppSettingsBackend.load(
        store: store,
        vault: createPlatformSecretVault(store.file.parent),
        profiles: profiles,
        promptAssets: promptAssets,
        environment: Platform.environment,
      );
      final pluginApprovalBroker = SlhInputApprovalBroker();
      final mcpTools = <SlhAgentTool>[];
      for (final config in mcpCatalog.configs) {
        if (!config.enabled) continue;
        try {
          mcpTools.addAll(
            await discoverMcpStdioTools(
              config,
              approvalBroker: pluginApprovalBroker,
              workspaceRootProvider: () => backend.initialState.workspaceRoot,
            ),
          );
        } on Object {
          // Invalid or unavailable MCP servers stay disabled; other plugins
          // and the normal chat connection continue to work.
        }
      }
      final checkTools = createVerificationCheckTools(
        verificationCatalog.configs,
        approvalBroker: pluginApprovalBroker,
        workspaceRootProvider: () => backend.initialState.workspaceRoot,
      );
      final pluginTools = <SlhAgentTool>[...mcpTools, ...checkTools];
      if (pluginTools.isNotEmpty) {
        backend.attachPluginTools(
          tools: pluginTools,
          approvalBroker: pluginApprovalBroker,
        );
      }
      runApp(
        ProviderScope(
          overrides: [
            appSettingsBackendProvider.overrideWithValue(backend),
            chatImagePickerProvider.overrideWithValue(
              pickChatImagesWithPlatformDialog,
            ),
            traceMetadataLoaderProvider.overrideWithValue(
              loadLocalTraceMetadataView,
            ),
            capabilityDeclarationLoaderProvider.overrideWithValue(
              loadInstalledCapabilityDeclarations,
            ),
            chatSessionStoreProvider.overrideWithValue(
              FileChatSessionStore(
                File(
                  '${store.file.parent.path}${Platform.pathSeparator}chat_sessions.json',
                ),
              ),
            ),
            promptPluginCatalogProvider.overrideWithValue(promptPluginCatalog),
            workspaceFolderCreatorProvider.overrideWithValue(
              createWorkspaceFolder,
            ),
          ],
          child: const SlhApp(),
        ),
      );
      return;
    } on Object {
      // Desktops with an unwritable data directory still open in legacy env
      // mode below; no plaintext fallback persistence is invented.
    }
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
        chatImagePickerProvider.overrideWithValue(
          pickChatImagesWithPlatformDialog,
        ),
        traceMetadataLoaderProvider.overrideWithValue(
          loadLocalTraceMetadataView,
        ),
        capabilityDeclarationLoaderProvider.overrideWithValue(
          loadInstalledCapabilityDeclarations,
        ),
      ],
      child: const SlhApp(),
    ),
  );
}

Future<void> createWorkspaceFolder(String rawPath) async {
  final path = rawPath.trim();
  final absolute =
      RegExp(r'^[a-zA-Z]:[\\/]').hasMatch(path) ||
      path.startsWith(r'\\') ||
      path.startsWith('/');
  if (!absolute) {
    throw const FormatException('工作区路径必须是绝对路径');
  }
  final existing = FileSystemEntity.typeSync(path, followLinks: false);
  if (existing != FileSystemEntityType.notFound) {
    throw const FormatException('该路径已存在');
  }
  await Directory(path).create(recursive: true);
}
