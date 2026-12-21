import 'package:flutter_riverpod/flutter_riverpod.dart';

/// One local workflow prompt pack. It is data only: selecting it inserts the
/// visible prompt text into the composer for the user to edit and send.
final class PromptPlugin {
  const PromptPlugin({
    required this.id,
    required this.name,
    required this.description,
    required this.prompt,
  });

  final String id;
  final String name;
  final String description;
  final String prompt;
}

/// Loaded prompt-plugin catalog plus skipped-file diagnostics. Errors never
/// include raw file contents.
final class PromptPluginCatalog {
  const PromptPluginCatalog({
    this.plugins = const [],
    this.errors = const [],
    this.sourceLabel = '',
  });

  final List<PromptPlugin> plugins;
  final List<String> errors;
  final String sourceLabel;
}

/// UI-only seam. The app composition root loads local files; tests and the
/// legacy in-memory mode see an empty catalog.
final promptPluginCatalogProvider = Provider<PromptPluginCatalog>(
  (ref) => const PromptPluginCatalog(),
);
