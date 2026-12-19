import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/slh_theme.dart';
import 'context_pane.dart';
import 'conversation_pane.dart';
import 'session_pane.dart';
import 'workspace_pane.dart';

/// Minimum width that can show all three panes without crowding.
const double slhWideWorkspaceBreakpoint = 1200;

const double _wideSessionWidth = 252;
const double _wideContextWidth = 308;

const _compactPanes = [
  SessionPane(showThemeToggle: true),
  ConversationPane(showHeaderBrand: true),
  ContextPane(showThemeToggle: true),
];

const _barDestinations = [
  NavigationDestination(
    icon: Icon(Icons.history_outlined),
    selectedIcon: Icon(Icons.history_rounded),
    label: '会话',
  ),
  NavigationDestination(
    icon: Icon(Icons.forum_outlined),
    selectedIcon: Icon(Icons.forum_rounded),
    label: '对话',
  ),
  NavigationDestination(
    icon: Icon(Icons.layers_outlined),
    selectedIcon: Icon(Icons.layers_rounded),
    label: '上下文',
  ),
];

/// Adaptive workspace shell with two layouts:
///
/// * wide (>= 1200): sessions, conversation, and context side by side;
/// * narrow (< 1200): one pane with a bottom NavigationBar.
///
/// There is no separate tablet layout: PC and phone are the two reference
/// form factors. A narrow desktop window simply falls back to the compact
/// navigation so all three destinations remain reachable.
class SlhWorkspaceShell extends ConsumerWidget {
  const SlhWorkspaceShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= slhWideWorkspaceBreakpoint) {
          return const _WideWorkspace();
        }
        return const _CompactWorkspace();
      },
    );
  }
}

class _WideWorkspace extends StatelessWidget {
  const _WideWorkspace();

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);

    return Scaffold(
      body: SafeArea(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(width: _wideSessionWidth, child: SessionPane()),
            VerticalDivider(width: 1, color: colors.line),
            const Expanded(child: ConversationPane()),
            VerticalDivider(width: 1, color: colors.line),
            const SizedBox(width: _wideContextWidth, child: ContextPane()),
          ],
        ),
      ),
    );
  }
}

class _CompactWorkspace extends ConsumerWidget {
  const _CompactWorkspace();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedPane = ref.watch(workspacePaneProvider);
    final colors = SlhColors.of(context);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(index: selectedPane.index, children: _compactPanes),
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.rail,
          border: Border(top: BorderSide(color: colors.line)),
        ),
        child: NavigationBar(
          selectedIndex: selectedPane.index,
          backgroundColor: colors.rail,
          indicatorColor: colors.railIndicator,
          elevation: 0,
          onDestinationSelected: (index) {
            ref
                .read(workspacePaneProvider.notifier)
                .show(WorkspacePane.values[index]);
          },
          destinations: _barDestinations,
        ),
      ),
    );
  }
}
