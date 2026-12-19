import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Top-level destinations in the SLH workspace.
enum WorkspacePane { sessions, conversation, context }

/// Owns the selected pane on compact layouts.
///
/// Wide layouts show every pane at once and ignore this selection.
final workspacePaneProvider =
    NotifierProvider<WorkspacePaneController, WorkspacePane>(
      WorkspacePaneController.new,
    );

/// Selects which pane is visible when the workspace uses its compact layout.
class WorkspacePaneController extends Notifier<WorkspacePane> {
  @override
  WorkspacePane build() => WorkspacePane.conversation;

  void show(WorkspacePane pane) {
    state = pane;
  }
}
