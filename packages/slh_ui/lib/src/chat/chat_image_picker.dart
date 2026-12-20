import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:slh_domain/slh_domain.dart';

/// Composition-root supplied image picker. The UI never reads files itself;
/// the app layer opens the OS dialog, validates bytes and returns bounded
/// [MessageImage] values. Returning an empty list means the user cancelled.
typedef ChatImagePicker = Future<List<MessageImage>> Function();

/// Null in tests/embeddings that do not provide a platform picker. A picker
/// only exposes its button when the active connection also advertises vision.
final chatImagePickerProvider = Provider<ChatImagePicker?>((ref) => null);
