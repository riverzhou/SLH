import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';

import '../theme/slh_theme.dart';
import 'code_highlighter.dart';

TextStyle slhCodeStyle({
  Color? color,
  Color? backgroundColor,
  required double fontSize,
  double? height,
  FontWeight? fontWeight,
}) {
  return TextStyle(
    color: color,
    backgroundColor: backgroundColor,
    fontFamily: 'JetBrainsMono',
    package: 'slh_ui',
    fontFamilyFallback: slhFontFamilyFallback,
    fontSize: fontSize,
    fontWeight: fontWeight,
    height: height,
  );
}

TextStyle _uiStyle({
  Color? color,
  double? fontSize,
  FontWeight? fontWeight,
  double? height,
  double? letterSpacing,
  FontStyle? fontStyle,
  TextDecoration? decoration,
  Color? decorationColor,
}) {
  return TextStyle(
    color: color,
    fontFamily: 'NotoSans',
    package: 'slh_ui',
    fontFamilyFallback: slhFontFamilyFallback,
    fontSize: fontSize,
    fontWeight: fontWeight,
    height: height,
    letterSpacing: letterSpacing,
    fontStyle: fontStyle,
    decoration: decoration,
    decorationColor: decorationColor,
  );
}

/// Renders assistant/thinking prose with the maintained flutter_markdown_plus
/// GFM renderer (tables, quotes, task lists, nested lists, links, emphasis,
/// rules, footnotes, etc.). Code fences keep SLH's highlight_fork bridge,
/// theme colors and CJK fallback.
class SlhMarkdown extends StatelessWidget {
  const SlhMarkdown({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    final body = _uiStyle(
      color: colors.ink,
      fontSize: 13.6,
      fontWeight: FontWeight.w400,
      height: 1.64,
    );
    final style = MarkdownStyleSheet(
      p: body,
      pPadding: EdgeInsets.zero,
      a: _uiStyle(
        color: colors.accentDeep,
        fontWeight: FontWeight.w600,
        decoration: TextDecoration.underline,
        decorationColor: colors.accentDeep,
      ),
      em: _uiStyle(color: colors.ink, fontStyle: FontStyle.italic),
      strong: _uiStyle(fontWeight: FontWeight.w800),
      del: _uiStyle(
        color: colors.inkMuted,
        decoration: TextDecoration.lineThrough,
      ),
      code: slhCodeStyle(
        color: colors.accentDeep,
        backgroundColor: colors.lineSoft,
        fontSize: 12.3,
        height: 1.45,
      ),
      h1: _uiStyle(
        color: colors.ink,
        fontSize: 18,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.2,
        height: 1.35,
      ),
      h2: _uiStyle(
        color: colors.ink,
        fontSize: 16,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.15,
        height: 1.38,
      ),
      h3: _uiStyle(
        color: colors.ink,
        fontSize: 14.8,
        fontWeight: FontWeight.w800,
        height: 1.4,
      ),
      h4: _uiStyle(
        color: colors.ink,
        fontSize: 14,
        fontWeight: FontWeight.w800,
        height: 1.4,
      ),
      h5: _uiStyle(
        color: colors.ink,
        fontSize: 13.6,
        fontWeight: FontWeight.w800,
        height: 1.4,
      ),
      h6: _uiStyle(
        color: colors.inkMuted,
        fontSize: 13.2,
        fontWeight: FontWeight.w800,
        height: 1.4,
      ),
      h1Padding: const EdgeInsets.only(top: 2, bottom: 1),
      h2Padding: const EdgeInsets.only(top: 2, bottom: 1),
      h3Padding: const EdgeInsets.only(top: 2, bottom: 1),
      h4Padding: const EdgeInsets.only(top: 2, bottom: 1),
      h5Padding: const EdgeInsets.only(top: 2, bottom: 1),
      h6Padding: const EdgeInsets.only(top: 2, bottom: 1),
      blockSpacing: 8,
      listIndent: 22,
      listBullet: _uiStyle(
        color: colors.accent,
        fontSize: 13.4,
        fontWeight: FontWeight.w700,
        height: 1.64,
      ),
      listBulletPadding: const EdgeInsets.only(right: 6),
      blockquote: body.copyWith(color: colors.inkMuted),
      blockquotePadding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
      blockquoteDecoration: BoxDecoration(
        color: colors.lineSoft.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(8),
        border: Border(left: BorderSide(color: colors.accent, width: 3)),
      ),
      tableHead: body.copyWith(fontWeight: FontWeight.w800),
      tableBody: body.copyWith(fontSize: 12.8, height: 1.45),
      tableHeadAlign: TextAlign.left,
      tableBorder: TableBorder.all(color: colors.line, width: 1),
      tableColumnWidth: const FlexColumnWidth(),
      tablePadding: const EdgeInsets.only(top: 2, bottom: 6),
      tableCellsPadding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      tableHeadCellsPadding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 5,
      ),
      tableHeadCellsDecoration: BoxDecoration(color: colors.lineSoft),
      tableCellsDecoration: const BoxDecoration(),
      tableScrollbarThumbVisibility: true,
      checkbox: _uiStyle(color: colors.accent, fontSize: 16),
      img: body,
      codeblockPadding: EdgeInsets.zero,
      codeblockDecoration: const BoxDecoration(),
      horizontalRuleDecoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.line, width: 1)),
      ),
    );
    return MarkdownBody(
      data: text,
      selectable: true,
      softLineBreak: true,
      styleSheet: style,
      builders: {'pre': _HighlightedCodeBlockBuilder()},
    );
  }
}

final class _HighlightedCodeBlockBuilder extends MarkdownElementBuilder {
  @override
  bool isBlockElement() => true;

  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    md.Element? codeElement;
    for (final child in element.children ?? const <md.Node>[]) {
      if (child is md.Element && child.tag == 'code') {
        codeElement = child;
        break;
      }
    }
    final language = _languageFromClass(codeElement?.attributes['class']);
    return _CodeBlock(
      code: codeElement?.textContent ?? element.textContent,
      language: language,
    );
  }

  static String _languageFromClass(String? classes) {
    if (classes == null) return '';
    return RegExp(r'language-([A-Za-z0-9_+.-]+)')
            .firstMatch(classes)
            ?.group(1) ??
        '';
  }
}

class _CodeBlock extends StatelessWidget {
  const _CodeBlock({required this.code, required this.language});

  final String code;
  final String language;

  @override
  Widget build(BuildContext context) {
    final colors = SlhColors.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(11, 9, 11, 10),
      decoration: BoxDecoration(
        color: colors.lineSoft,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (language.isNotEmpty) ...[
            Text(
              language,
              style: TextStyle(
                color: colors.inkMuted,
                fontSize: 9.2,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 5),
          ],
          Text.rich(
            TextSpan(
              style: slhCodeStyle(
                color: colors.ink,
                fontSize: 11.8,
                height: 1.5,
              ),
              children: [
                for (final token in highlightCode(code, language: language))
                  TextSpan(
                    text: token.text,
                    style: _codeTokenStyle(colors, token.kind),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Color _codeTokenColor(SlhColors colors, CodeTokenKind kind) {
  return switch (kind) {
    CodeTokenKind.plain => colors.ink,
    CodeTokenKind.keyword => colors.syntaxKeyword,
    CodeTokenKind.builtIn => colors.syntaxBuiltIn,
    CodeTokenKind.type => colors.syntaxType,
    CodeTokenKind.title => colors.syntaxTitle,
    CodeTokenKind.string => colors.syntaxString,
    CodeTokenKind.number => colors.syntaxNumber,
    CodeTokenKind.literal => colors.syntaxLiteral,
    CodeTokenKind.comment => colors.inkMuted,
    CodeTokenKind.meta => colors.syntaxMeta,
    CodeTokenKind.attribute => colors.syntaxAttribute,
    CodeTokenKind.tag => colors.syntaxTag,
    CodeTokenKind.variable => colors.syntaxVariable,
    CodeTokenKind.operator => colors.syntaxOperator,
    CodeTokenKind.punctuation => colors.inkMuted,
    CodeTokenKind.inserted => colors.syntaxInserted,
    CodeTokenKind.deleted => colors.syntaxDeleted,
    CodeTokenKind.emphasis => colors.ink,
    CodeTokenKind.strong => colors.ink,
  };
}

TextStyle _codeTokenStyle(SlhColors colors, CodeTokenKind kind) {
  return TextStyle(
    color: _codeTokenColor(colors, kind),
    fontStyle: kind == CodeTokenKind.comment || kind == CodeTokenKind.emphasis
        ? FontStyle.italic
        : null,
    fontWeight:
        kind == CodeTokenKind.keyword ||
            kind == CodeTokenKind.strong ||
            kind == CodeTokenKind.title
        ? FontWeight.w700
        : kind == CodeTokenKind.builtIn || kind == CodeTokenKind.meta
        ? FontWeight.w600
        : null,
    decoration: kind == CodeTokenKind.deleted
        ? TextDecoration.lineThrough
        : null,
  );
}
