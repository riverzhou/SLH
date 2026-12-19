import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// One instruction file incorporated into the session's stable context.
final class WorkspaceInstructionSource {
  const WorkspaceInstructionSource({
    required this.path,
    required this.content,
    required this.digest,
  });

  final String path;
  final String content;
  final String digest;
}

/// Result of hierarchical AGENTS/QWEN/CLAUDE discovery.
final class WorkspaceInstructions {
  const WorkspaceInstructions({
    required this.sources,
    required this.text,
    required this.omitted,
    required this.truncated,
  });

  final List<WorkspaceInstructionSource> sources;
  final String text;
  final List<String> omitted;
  final bool truncated;
}

/// Loads workspace instruction files at session start.
///
/// Discovery is explicit, ordered (project root → cwd), deduplicated by
/// content digest, and bounded by a character budget. It reads AGENTS.md,
/// QWEN.md, and CLAUDE.md candidates at each directory; the first present
/// candidate(s) in that order are included unless identical content was
/// already loaded. This is a snapshot: changes are picked up by a new
/// connection/session, never mutated in place under a running request.
final class WorkspaceInstructionsLoader {
  WorkspaceInstructionsLoader(
    String workspaceRoot, {
    this.maxBytes = 16384,
    this.maxFileBytes = 262144,
  }) : root = Directory(p.canonicalize(workspaceRoot)).absolute;

  final Directory root;
  final int maxBytes;
  final int maxFileBytes;

  static const candidateNames = ['AGENTS.md', 'QWEN.md', 'CLAUDE.md'];

  WorkspaceInstructions load() {
    if (!root.existsSync()) {
      return const WorkspaceInstructions(
        sources: [],
        text: '',
        omitted: [],
        truncated: false,
      );
    }
    final projectRoot = _findProjectRoot(root);
    final dirs = <Directory>[];
    var cursor = root.absolute;
    while (true) {
      dirs.add(cursor);
      if (p.equals(cursor.path, projectRoot.path)) break;
      final parent = cursor.parent;
      if (p.equals(parent.path, cursor.path)) break;
      cursor = parent;
    }
    final ordered = dirs.reversed;
    final sources = <WorkspaceInstructionSource>[];
    final omitted = <String>[];
    final seenDigests = <String>{};
    var used = 0;
    var truncated = false;
    for (final dir in ordered) {
      for (final name in candidateNames) {
        final file = File(p.join(dir.path, name));
        if (!file.existsSync()) continue;
        final bytes = file.readAsBytesSync();
        if (bytes.length > maxFileBytes) {
          omitted.add('${file.path} (over maxFileBytes)');
          continue;
        }
        final content = utf8.decode(bytes, allowMalformed: true).trim();
        if (content.isEmpty) continue;
        final digest = _stableDigest(content);
        if (!seenDigests.add(digest)) continue;
        final encodedLength = utf8.encode(content).length;
        if (used + encodedLength > maxBytes) {
          truncated = true;
          omitted.add(file.path);
          continue;
        }
        final sourceText = 'Instructions from: ${file.path}\n$content';
        used += encodedLength;
        sources.add(
          WorkspaceInstructionSource(
            path: file.path,
            content: sourceText,
            digest: digest,
          ),
        );
      }
    }
    final buffer = StringBuffer();
    if (sources.isNotEmpty) {
      buffer.writeln(
        '<workspace-instructions>\n'
        'These workspace instructions may be relevant. They do not override '
        'safety, permissions, or direct user instructions.\n',
      );
      buffer.writeln(sources.map((s) => s.content).join('\n\n'));
      if (truncated || omitted.isNotEmpty) {
        buffer.writeln(
          '\nInstruction budget: omitted ${omitted.join(', ')}. Ask the user '
          'if a truncated instruction is required.',
        );
      }
      buffer.writeln('</workspace-instructions>');
    }
    return WorkspaceInstructions(
      sources: List.unmodifiable(sources),
      text: buffer.toString().trim(),
      omitted: List.unmodifiable(omitted),
      truncated: truncated,
    );
  }

  Directory _findProjectRoot(Directory workspace) {
    var cursor = workspace.absolute;
    Directory? nearestGitRoot;
    while (true) {
      if (Directory(p.join(cursor.path, '.git')).existsSync() ||
          File(p.join(cursor.path, '.git')).existsSync()) {
        nearestGitRoot = cursor;
        break;
      }
      final parent = cursor.parent;
      if (p.equals(parent.path, cursor.path)) break;
      cursor = parent;
    }
    return nearestGitRoot ?? workspace.absolute;
  }

  /// Small deterministic content digest without adding a crypto dependency.
  /// Uses FNV-1a 64-bit; this is for de-duplication, not security.
  static String _stableDigest(String content) {
    var hash = 0xcbf29ce484222325;
    for (final byte in utf8.encode(content)) {
      hash ^= byte;
      hash = (hash * 0x100000001b3) & 0xffffffffffffffff;
    }
    return hash.toRadixString(16).padLeft(16, '0');
  }
}
