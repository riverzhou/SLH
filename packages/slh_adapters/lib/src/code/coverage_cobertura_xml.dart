import 'package:path/path.dart' as p;

final class CoberturaFileCoverage {
  const CoberturaFileCoverage({
    required this.path,
    required this.linesFound,
    required this.linesHit,
    required this.branchesFound,
    required this.branchesHit,
    required this.uncoveredLines,
  });

  final String path;
  final int linesFound;
  final int linesHit;
  final int branchesFound;
  final int branchesHit;
  final List<int> uncoveredLines;
}

final class CoberturaCoverageSummary {
  const CoberturaCoverageSummary({
    required this.files,
    required this.linesFound,
    required this.linesHit,
    required this.branchesFound,
    required this.branchesHit,
  });

  final List<CoberturaFileCoverage> files;
  final int linesFound;
  final int linesHit;
  final int branchesFound;
  final int branchesHit;
}

final class _CoberturaAccumulator {
  _CoberturaAccumulator(this.path);

  final String path;
  final Map<int, int> lineHits = {};
  final Map<int, (int, int)> branchLines = {};

  void addLine(int line, int hits, (int, int)? branch) {
    final previous = lineHits[line];
    if (previous == null || hits > previous) lineHits[line] = hits;
    if (branch != null) {
      final old = branchLines[line];
      if (old == null ||
          branch.$2 > old.$2 ||
          (branch.$2 == old.$2 && branch.$1 > old.$1)) {
        branchLines[line] = branch;
      }
    }
  }

  CoberturaFileCoverage finish() {
    final uncovered =
        lineHits.entries
            .where((entry) => entry.value == 0)
            .map((entry) => entry.key)
            .toList()
          ..sort();
    return CoberturaFileCoverage(
      path: path,
      linesFound: lineHits.length,
      linesHit: lineHits.values.where((hits) => hits > 0).length,
      branchesFound: branchLines.values.fold(
        0,
        (total, branch) => total + branch.$2,
      ),
      branchesHit: branchLines.values.fold(
        0,
        (total, branch) => total + branch.$1,
      ),
      uncoveredLines: List.unmodifiable(uncovered),
    );
  }
}

/// Parses a bounded Cobertura XML report without an external XML dependency.
/// Only the coverage/class/line data used by this read-only summary is read.
/// DTD/DOCTYPE declarations and unknown entities are rejected; no referenced
/// source file is opened.
CoberturaCoverageSummary parseCoberturaXml(
  String text, {
  required String workspaceRoot,
}) {
  final files = <String, _CoberturaAccumulator>{};
  final stack = <String>[];
  String? rootName;
  String? currentFile;
  var i = 0;
  final conditionPattern = RegExp(
    r'^\s*([0-9]+(?:\.[0-9]+)?)%\s*\((\d+)/(\d+)\)\s*$',
  );
  while (i < text.length) {
    final lt = text.indexOf('<', i);
    if (lt < 0) break;
    if (text.startsWith('<!--', lt)) {
      final end = text.indexOf('-->', lt + 4);
      if (end < 0) {
        throw const FormatException('Unterminated XML comment.');
      }
      i = end + 3;
      continue;
    }
    if (text.startsWith('<![CDATA[', lt)) {
      final end = text.indexOf(']]>', lt + 9);
      if (end < 0) {
        throw const FormatException('Unterminated XML CDATA section.');
      }
      i = end + 3;
      continue;
    }
    if (text.startsWith('<?', lt)) {
      final end = text.indexOf('?>', lt + 2);
      if (end < 0) {
        throw const FormatException('Unterminated XML processing instruction.');
      }
      i = end + 2;
      continue;
    }
    if (text.startsWith('<!', lt)) {
      throw const FormatException(
        'DTD/DOCTYPE declarations are not supported in coverage XML.',
      );
    }
    i = lt + 1;
    final closing = i < text.length && text.codeUnitAt(i) == 0x2F;
    if (closing) i++;
    final nameStart = i;
    if (i >= text.length || !_xmlNameStart(text.codeUnitAt(i))) {
      throw const FormatException('Invalid XML tag name.');
    }
    i++;
    while (i < text.length && _xmlNamePart(text.codeUnitAt(i))) {
      i++;
    }
    final name = text.substring(nameStart, i);
    if (closing) {
      _skipXmlSpace(text, i, (next) => i = next);
      if (i >= text.length || text.codeUnitAt(i) != 0x3E) {
        throw FormatException('Malformed closing tag </$name>.');
      }
      i++;
      if (stack.isEmpty || stack.last != name) {
        throw FormatException('Mismatched XML closing tag </$name>.');
      }
      stack.removeLast();
      if (name == 'class') currentFile = null;
      continue;
    }
    final attrs = <String, String>{};
    var selfClosing = false;
    while (true) {
      i = _skipXmlSpaceValue(text, i);
      if (i >= text.length) {
        throw FormatException('Unterminated XML start tag <$name>.');
      }
      if (text.codeUnitAt(i) == 0x3E) {
        i++;
        break;
      }
      if (text.codeUnitAt(i) == 0x2F) {
        if (i + 1 >= text.length || text.codeUnitAt(i + 1) != 0x3E) {
          throw FormatException('Malformed self-closing tag <$name>.');
        }
        i += 2;
        selfClosing = true;
        break;
      }
      final attrStart = i;
      if (!_xmlNameStart(text.codeUnitAt(i))) {
        throw FormatException('Invalid XML attribute name in <$name>.');
      }
      i++;
      while (i < text.length && _xmlNamePart(text.codeUnitAt(i))) {
        i++;
      }
      final attrName = text.substring(attrStart, i);
      i = _skipXmlSpaceValue(text, i);
      if (i >= text.length || text.codeUnitAt(i) != 0x3D) {
        throw FormatException('Missing = after XML attribute $attrName.');
      }
      i = _skipXmlSpaceValue(text, i + 1);
      if (i >= text.length) {
        throw FormatException('Missing value for XML attribute $attrName.');
      }
      final quote = text.codeUnitAt(i);
      if (quote != 0x22 && quote != 0x27) {
        throw FormatException('XML attribute $attrName is not quoted.');
      }
      i++;
      final valueStart = i;
      while (i < text.length && text.codeUnitAt(i) != quote) {
        if (text.codeUnitAt(i) == 0x3C) {
          throw FormatException('Unescaped < in XML attribute $attrName.');
        }
        i++;
      }
      if (i >= text.length) {
        throw FormatException('Unterminated XML attribute $attrName.');
      }
      final rawValue = text.substring(valueStart, i);
      i++;
      if (attrs.containsKey(attrName)) {
        throw FormatException('Duplicate XML attribute $attrName.');
      }
      attrs[attrName] = _decodeXmlEntities(rawValue);
    }
    if (stack.isEmpty) {
      if (rootName != null) {
        throw const FormatException('XML report has more than one root.');
      }
      if (name != 'coverage') {
        throw FormatException(
          'XML root element is <$name>, expected <coverage>.',
        );
      }
      rootName = name;
    }
    if (name == 'class') {
      final filename = attrs['filename'];
      if (filename == null || filename.trim().isEmpty) {
        throw const FormatException('Cobertura class is missing filename.');
      }
      final display = _displayCoberturaSource(filename, workspaceRoot);
      files.putIfAbsent(display, () => _CoberturaAccumulator(display));
      currentFile = display;
    } else if (name == 'line') {
      if (currentFile == null) {
        throw const FormatException(
          'Cobertura <line> appears outside a <class>.',
        );
      }
      final number = int.tryParse(attrs['number'] ?? '');
      final hits = int.tryParse(attrs['hits'] ?? '');
      if (number == null || number < 1 || hits == null || hits < 0) {
        throw const FormatException(
          'Cobertura <line> has invalid number/hits.',
        );
      }
      (int, int)? branch;
      final conditionCoverage = attrs['condition-coverage'];
      if (conditionCoverage != null) {
        final match = conditionPattern.firstMatch(conditionCoverage);
        if (match == null) {
          throw const FormatException(
            'Cobertura condition-coverage is malformed.',
          );
        }
        final hit = int.tryParse(match.group(2)!);
        final found = int.tryParse(match.group(3)!);
        if (hit == null || found == null || hit > found) {
          throw const FormatException(
            'Cobertura condition-coverage counts are invalid.',
          );
        }
        branch = (hit, found);
      }
      files[currentFile]!.addLine(number, hits, branch);
    }
    if (!selfClosing) {
      if (stack.length >= 64) {
        throw const FormatException('XML nesting exceeds 64 elements.');
      }
      stack.add(name);
    } else if (name == 'class') {
      currentFile = null;
    }
  }
  if (stack.isNotEmpty) {
    throw FormatException('Unclosed XML element <${stack.last}>.');
  }
  if (rootName == null) {
    throw const FormatException(
      'XML report contains no <coverage> root element.',
    );
  }
  if (files.isEmpty) {
    throw const FormatException(
      'Cobertura report contains no class file records.',
    );
  }
  final result = [for (final file in files.values) file.finish()];
  return CoberturaCoverageSummary(
    files: List.unmodifiable(result),
    linesFound: result.fold(0, (total, file) => total + file.linesFound),
    linesHit: result.fold(0, (total, file) => total + file.linesHit),
    branchesFound: result.fold(0, (total, file) => total + file.branchesFound),
    branchesHit: result.fold(0, (total, file) => total + file.branchesHit),
  );
}

bool _xmlNameStart(int code) =>
    (code >= 0x41 && code <= 0x5A) ||
    (code >= 0x61 && code <= 0x7A) ||
    code == 0x5F ||
    code == 0x3A;

bool _xmlNamePart(int code) =>
    _xmlNameStart(code) ||
    (code >= 0x30 && code <= 0x39) ||
    code == 0x2D ||
    code == 0x2E;

int _skipXmlSpaceValue(String text, int index) {
  var i = index;
  while (i < text.length &&
      (text.codeUnitAt(i) == 0x20 ||
          text.codeUnitAt(i) == 0x09 ||
          text.codeUnitAt(i) == 0x0A ||
          text.codeUnitAt(i) == 0x0D)) {
    i++;
  }
  return i;
}

void _skipXmlSpace(String text, int index, void Function(int) setIndex) {
  setIndex(_skipXmlSpaceValue(text, index));
}

String _decodeXmlEntities(String raw) {
  if (!raw.contains('&')) return raw;
  final out = StringBuffer();
  var i = 0;
  while (i < raw.length) {
    final amp = raw.indexOf('&', i);
    if (amp < 0) {
      out.write(raw.substring(i));
      break;
    }
    out.write(raw.substring(i, amp));
    final semi = raw.indexOf(';', amp + 1);
    if (semi < 0 || semi - amp > 12) {
      throw const FormatException('Malformed XML entity reference.');
    }
    final entity = raw.substring(amp + 1, semi);
    switch (entity) {
      case 'amp':
        out.write('&');
      case 'lt':
        out.write('<');
      case 'gt':
        out.write('>');
      case 'quot':
        out.write('"');
      case 'apos':
        out.write("'");
      default:
        int? code;
        if (entity.startsWith('#x') || entity.startsWith('#X')) {
          code = int.tryParse(entity.substring(2), radix: 16);
        } else if (entity.startsWith('#')) {
          code = int.tryParse(entity.substring(1));
        }
        if (code == null ||
            code < 1 ||
            code > 0x10FFFF ||
            (code >= 0xD800 && code <= 0xDFFF)) {
          throw const FormatException('Unknown XML entity reference.');
        }
        out.write(String.fromCharCode(code));
    }
    i = semi + 1;
  }
  return out.toString();
}

String _displayCoberturaSource(String raw, String workspaceRoot) {
  final normalized = raw.replaceAll('\\', '/');
  final isAbsolute =
      normalized.startsWith('/') || RegExp(r'^[A-Za-z]:/').hasMatch(normalized);
  if (isAbsolute) {
    final native = p.normalize(raw);
    if (p.isWithin(workspaceRoot, native)) {
      return p.relative(native, from: workspaceRoot).replaceAll('\\', '/');
    }
    return '${p.basename(native)} [outside workspace]';
  }
  final relative = p.posix.normalize(normalized);
  if (relative == '..' || relative.startsWith('../')) {
    return '${p.posix.basename(relative)} [outside workspace]';
  }
  return relative;
}
