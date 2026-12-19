import 'package:highlight_fork/highlight_core.dart' as hl;
import 'package:highlight_fork/languages/_all.dart' as languages;

/// Token categories rendered by SLH's code theme.
///
/// The grammar engine is highlight.js 11 (via the pinned highlight_fork
/// package). It resolves the detailed scope tree; SLH only maps scopes to a
/// small, consistent set of theme-aware colors.
enum CodeTokenKind {
  plain,
  keyword,
  builtIn,
  type,
  title,
  string,
  number,
  literal,
  comment,
  meta,
  attribute,
  tag,
  variable,
  operator,
  punctuation,
  inserted,
  deleted,
  emphasis,
  strong,
}

final class CodeToken {
  const CodeToken(this.text, this.kind);

  final String text;
  final CodeTokenKind kind;
}

final _engine = hl.Highlight();
var _registered = false;

void _ensureRegistered() {
  if (_registered) {
    return;
  }
  languages.registerAllLanguages(_engine);
  _registered = true;
}

/// Number of real highlight.js grammars registered in this engine (195 in
/// highlight_fork 1.1.0, including aliases).
int get registeredCodeLanguageCount {
  _ensureRegistered();
  return _engine.listLanguages().length;
}

bool isCodeLanguageSupported(String language) {
  _ensureRegistered();
  return _engine.hasLanguage(_normalizeLanguage(language));
}

String _normalizeLanguage(String language) {
  var value = language.trim().toLowerCase();
  if (value.startsWith('language-')) {
    value = value.substring('language-'.length);
  }
  if (value.contains(RegExp(r'\s'))) {
    value = value.split(RegExp(r'\s')).first;
  }
  return value.replaceFirst(RegExp(r'^\.'), '');
}

/// Highlights [code] using the full grammar registry.
///
/// Known fence languages are parsed directly (including aliases such as `py`,
/// `js` and `ts`). Unknown or missing labels fall back to highlight.js auto
/// detection with a plain-text fallback; the function never throws for code
/// input and always preserves every source character.
List<CodeToken> highlightCode(String code, {String language = ''}) {
  if (code.isEmpty) {
    return const [];
  }
  _ensureRegistered();
  final normalized = _normalizeLanguage(language);
  hl.HighlightResult? result;
  if (normalized.isNotEmpty && _engine.hasLanguage(normalized)) {
    result = _engine.highlight(code, language: normalized);
  } else {
    result = _engine.highlightAuto(code);
  }
  if (result.errorRaised != null) {
    return [CodeToken(code, CodeTokenKind.plain)];
  }
  final tokens = <CodeToken>[];
  void add(String text, CodeTokenKind kind) {
    if (text.isEmpty) {
      return;
    }
    if (tokens.isNotEmpty && tokens.last.kind == kind) {
      final last = tokens.removeLast();
      tokens.add(CodeToken(last.text + text, kind));
    } else {
      tokens.add(CodeToken(text, kind));
    }
  }

  void walk(dynamic node, CodeTokenKind inherited) {
    if (node is String) {
      add(node, inherited);
      return;
    }
    if (node is! hl.DataNode) {
      return;
    }
    final own = _kindForScope(node.scope);
    final active = own ?? inherited;
    for (final child in node.children) {
      walk(child, active);
    }
  }

  walk(result.emitter.root, CodeTokenKind.plain);
  if (tokens.isEmpty) {
    return [CodeToken(code, CodeTokenKind.plain)];
  }
  return tokens;
}

CodeTokenKind? _kindForScope(String? scope) {
  if (scope == null || scope.isEmpty || scope.startsWith('language:')) {
    return null;
  }
  final root = scope.split('.')..removeWhere((part) => part.isEmpty);
  if (root.isEmpty) {
    return null;
  }
  return switch (root.first) {
    'keyword' => CodeTokenKind.keyword,
    'built_in' => CodeTokenKind.builtIn,
    'type' || 'class' => CodeTokenKind.type,
    'title' || 'section' => CodeTokenKind.title,
    'string' || 'regexp' || 'char' || 'code' || 'link' => CodeTokenKind.string,
    'number' => CodeTokenKind.number,
    'literal' || 'symbol' => CodeTokenKind.literal,
    'comment' || 'quote' => CodeTokenKind.comment,
    'meta' || 'doctag' => CodeTokenKind.meta,
    'attr' || 'attribute' || 'property' => CodeTokenKind.attribute,
    'tag' ||
    'selector-tag' ||
    'selector-id' ||
    'selector-class' ||
    'selector-attr' ||
    'selector-pseudo' => CodeTokenKind.tag,
    'variable' || 'template-variable' || 'params' => CodeTokenKind.variable,
    'operator' => CodeTokenKind.operator,
    'punctuation' => CodeTokenKind.punctuation,
    'addition' => CodeTokenKind.inserted,
    'deletion' => CodeTokenKind.deleted,
    'emphasis' => CodeTokenKind.emphasis,
    'strong' => CodeTokenKind.strong,
    'bullet' => CodeTokenKind.keyword,
    _ => null,
  };
}
