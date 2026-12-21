import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Public metadata of one installed, disabled capability declaration.
class CapabilityDeclarationSummary {
  const CapabilityDeclarationSummary({
    required this.id,
    required this.version,
    required this.kind,
    required this.sha256Hex,
    required this.storedFileName,
    this.enabled = false,
    this.executed = false,
  });

  final String id;
  final int version;
  final String kind;
  final String sha256Hex;
  final String storedFileName;
  final bool enabled;
  final bool executed;
}

/// Composition-root supplied reader for an explicitly entered declaration store.
///
/// The UI never performs file IO. The app layer uses the bounded declaration
/// install store and returns only public metadata; entries stay disabled.
typedef CapabilityDeclarationLoader =
    Future<List<CapabilityDeclarationSummary>> Function(String storePath);

/// Null in tests/embeddings that do not provide a loader; the entry is hidden.
final capabilityDeclarationLoaderProvider =
    Provider<CapabilityDeclarationLoader?>((ref) => null);
