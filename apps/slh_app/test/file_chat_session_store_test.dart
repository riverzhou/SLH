import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:slh_app/src/file_chat_session_store.dart';
import 'package:slh_ui/slh_ui.dart';

void main() {
  test('file session store persists/restores sessions per workspace', () async {
    final dir = Directory.systemTemp.createTempSync('slh-chat-store-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/chat_sessions.json');
    final store = FileChatSessionStore(file);
    final a = PersistedChatSession(
      id: 'session-a',
      title: '工作区 A 会话',
      createdAt: DateTime.utc(2026, 12, 22, 8),
      updatedAt: DateTime.utc(2026, 12, 22, 8, 1),
      entries: const [
        PersistedChatEntry(
          id: 'u-1',
          role: 'user',
          text: 'hello A',
          status: 'complete',
        ),
      ],
      history: const [
        PersistedChatMessage(id: 'u-1', role: 'user', content: 'hello A'),
      ],
    );
    await store.saveWorkspace(
      r'D:\workspace-a',
      PersistedChatWorkspace(activeSessionId: a.id, sessions: [a]),
    );
    await store.saveWorkspace(
      r'D:\workspace-b',
      const PersistedChatWorkspace(activeSessionId: null),
    );
    await store.saveWorkspace(
      r'D:\workspace-a',
      PersistedChatWorkspace(
        activeSessionId: a.id,
        sessions: [
          a,
          PersistedChatSession(
            id: 'session-a2',
            title: '第二个会话',
            createdAt: DateTime.utc(2026, 12, 22, 8, 2),
            updatedAt: DateTime.utc(2026, 12, 22, 8, 3),
          ),
        ],
      ),
    );

    final reopened = FileChatSessionStore(file);
    final restoredA = await reopened.loadWorkspace(r'D:\workspace-a');
    expect(restoredA!.activeSessionId, 'session-a');
    expect(restoredA.sessions, hasLength(2));
    expect(restoredA.sessions.first.entries.single.text, 'hello A');
    final restoredB = await reopened.loadWorkspace(r'D:\workspace-b');
    expect(restoredB, isNotNull);
    expect(restoredB!.sessions, isEmpty);
    final decoded = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    expect(decoded['version'], 1);
    expect(
      (decoded['workspaces'] as Map).keys,
      containsAll([r'D:\workspace-a', r'D:\workspace-b']),
    );
    expect(file.readAsStringSync(), isNot(contains('apiKey')));

    await file.writeAsString('{not valid json');
    await expectLater(
      reopened.loadWorkspace(r'D:\workspace-a'),
      throwsFormatException,
    );
    expect(file.readAsStringSync(), '{not valid json');
  });
}
