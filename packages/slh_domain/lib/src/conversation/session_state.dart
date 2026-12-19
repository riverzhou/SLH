import 'message.dart';

/// Immutable state a PromptAssembler needs from one conversation.
///
/// [history] is ordered oldest to newest and contains no system text.
/// [rollingSummary] is the latest summary produced by the ContextManager; it
/// lives in the dynamic region, never in the stable system prefix.
final class SessionState {
  SessionState({
    required this.id,
    List<Message> history = const [],
    this.rollingSummary,
  }) : history = List.unmodifiable(history) {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'Session id must not be empty.');
    }
    if (rollingSummary != null && rollingSummary!.trim().isEmpty) {
      throw ArgumentError.value(
        rollingSummary,
        'rollingSummary',
        'A rolling summary must be null or non-empty.',
      );
    }
    final ids = <String>{};
    for (final message in this.history) {
      if (!ids.add(message.id)) {
        throw ArgumentError.value(
          message.id,
          'history',
          'History contains duplicate message ids.',
        );
      }
    }
  }

  final String id;
  final List<Message> history;
  final String? rollingSummary;

  bool get isEmpty => history.isEmpty && rollingSummary == null;

  SessionState copyWith({
    List<Message>? history,
    String? rollingSummary,
    bool clearRollingSummary = false,
  }) {
    return SessionState(
      id: id,
      history: history ?? this.history,
      rollingSummary: clearRollingSummary
          ? null
          : rollingSummary ?? this.rollingSummary,
    );
  }

  @override
  String toString() {
    return 'SessionState(id: $id, messages: ${history.length}, '
        'hasRollingSummary: ${rollingSummary != null})';
  }
}
