import 'package:path/path.dart' as p;

final class JacocoFileCoverage {
  const JacocoFileCoverage({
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

final class JacocoCoverageSummary {
  const JacocoCoverageSummary({
    required this.files,
    required this.linesFound,
    required this.linesHit,
    required this.branchesFound,
    required this.branchesHit,
  });

  final List<JacocoFileCoverage> files;
  final int linesFound;
  final int linesHit;
  final int branchesFound;
  final int branchesHit;
}

final class _JacocoFileAccumulator {
  _JacocoFileAccumulator(this.path);

  final String path;
  final Map<int, ({int covered, int missed, int cb, int mb})> lines = {};

  void addLine(int nr, int covered, int missed, int cb, int mb) {
    if (lines.containsKey(nr)) {
      throw FormatException('JaCoCo <line> repeats nr=$nr in $path.');
    }
    lines[nr] = (covered: covered, missed: missed, cb: cb, mb: mb);
  }

  JacocoFileCoverage finish() {
    final coveredLines = lines.entries
        .where((entry) => entry.value.covered > 0)
        .length;
    final uncovered =
        lines.entries
            .where((entry) => entry.value.covered <= 0)
            .map((entry) => entry.key)
            .toList()
          ..sort();
    var branchesFound = 0;
    var branchesHit = 0;
    for (final line in lines.values) {
      branchesFound += line.cb + line.mb;
      branchesHit += line.cb;
    }
    return JacocoFileCoverage(
      path: path,
      linesFound: lines.length,
      linesHit: coveredLines,
      branchesFound: branchesFound,
      branchesHit: branchesHit,
      uncoveredLines: List.unmodifiable(uncovered),
    );
  }
}

/// Parses a bounded JaCoCo XML line/branch report without an external XML
/// dependency. It reads only sourcefile `<line>` attributes; source references
/// are never opened. Only the standard JaCoCo report DOCTYPE is skipped (never
/// resolved); other DTD/DOCTYPE declarations and unknown entities fail closed.
JacocoCoverageSummary parseJacocoXml(
  String input, {
  required String workspaceRoot,
}) {
  var text = input.startsWith('\ufeff') ? input.substring(1) : input;
  text = text.trimLeft();
  while (text.startsWith('<?') || text.startsWith('<!--')) {
    final closing = text.startsWith('<?') ? '?>' : '-->';
    final end = text.indexOf(closing);
    if (end < 0) {
      throw const FormatException('Unterminated JaCoCo XML prolog.');
    }
    text = text.substring(end + closing.length).trimLeft();
  }
  if (text.startsWith('<!DOCTYPE')) {
    final end = text.indexOf('>');
    if (end < 0) {
      throw const FormatException('Unterminated JaCoCo DOCTYPE declaration.');
    }
    final declaration = text.substring(0, end + 1);
    final standard = RegExp(
      r'''^<!DOCTYPE\s+report\s+PUBLIC\s+(?:"-//JACOCO//DTD Report [0-9.]+//EN"|'-//JACOCO//DTD Report [0-9.]+//EN')\s+(?:"report\.dtd"|'report\.dtd')\s*>$''',
      caseSensitive: false,
    ).hasMatch(declaration);
    if (!standard) {
      throw const FormatException(
        'Invalid JaCoCo DOCTYPE; expected the standard JaCoCo report DTD.',
      );
    }
    text = text.substring(end + 1);
  }
  final files = <String, _JacocoFileAccumulator>{};
  final stack = <String>[];
  String? rootName;
  String? currentPackage;
  String? currentFile;
  var i = 0;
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
        'DTD/DOCTYPE declarations are not supported in JaCoCo XML.',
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
      i = _skipXmlSpaceValue(text, i);
      if (i >= text.length || text.codeUnitAt(i) != 0x3E) {
        throw FormatException('Malformed closing tag </$name>.');
      }
      i++;
      if (stack.isEmpty || stack.last != name) {
        throw FormatException('Mismatched XML closing tag </$name>.');
      }
      stack.removeLast();
      if (name == 'sourcefile') currentFile = null;
      if (name == 'package') {
        currentPackage = null;
        currentFile = null;
      }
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
      if (name != 'report') {
        throw FormatException(
          'XML root element is <$name>, expected <report> for JaCoCo.',
        );
      }
      rootName = name;
    }
    if (name == 'package') {
      currentPackage = attrs['name'] ?? '';
      currentFile = null;
    } else if (name == 'sourcefile') {
      if (currentPackage == null) {
        throw const FormatException(
          'JaCoCo <sourcefile> appears outside a <package>.',
        );
      }
      final filename = attrs['name'];
      if (filename == null || filename.trim().isEmpty) {
        throw const FormatException('JaCoCo sourcefile is missing name.');
      }
      final combined = currentPackage.isEmpty
          ? filename
          : '$currentPackage/$filename';
      final display = _displayJacocoSource(combined, workspaceRoot);
      files.putIfAbsent(display, () => _JacocoFileAccumulator(display));
      currentFile = display;
    } else if (name == 'line') {
      if (currentFile == null) {
        throw const FormatException(
          'JaCoCo <line> appears outside a <sourcefile>.',
        );
      }
      final nr = int.tryParse(attrs['nr'] ?? '');
      final covered = int.tryParse(attrs['ci'] ?? '');
      final missed = int.tryParse(attrs['mi'] ?? '');
      if (nr == null ||
          nr < 1 ||
          covered == null ||
          missed == null ||
          covered < 0 ||
          missed < 0) {
        throw const FormatException(
          'JaCoCo <line> has invalid nr/ci/mi attributes.',
        );
      }
      final cbRaw = attrs['cb'];
      final mbRaw = attrs['mb'];
      final cb = cbRaw == null ? 0 : int.tryParse(cbRaw);
      final mb = mbRaw == null ? 0 : int.tryParse(mbRaw);
      if (cb == null || mb == null || cb < 0 || mb < 0) {
        throw const FormatException(
          'JaCoCo <line> has invalid cb/mb branch attributes.',
        );
      }
      files[currentFile]!.addLine(nr, covered, missed, cb, mb);
    }
    if (!selfClosing) {
      if (stack.length >= 64) {
        throw const FormatException('XML nesting exceeds 64 elements.');
      }
      stack.add(name);
    } else if (name == 'sourcefile') {
      currentFile = null;
    } else if (name == 'package') {
      currentPackage = null;
      currentFile = null;
    }
  }
  if (stack.isNotEmpty) {
    throw FormatException('Unclosed XML element <${stack.last}>.');
  }
  if (rootName == null) {
    throw const FormatException(
      'XML report contains no <report> root element.',
    );
  }
  if (files.isEmpty) {
    throw const FormatException(
      'JaCoCo report contains no sourcefile records.',
    );
  }
  final result = [for (final file in files.values) file.finish()];
  return JacocoCoverageSummary(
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

String _displayJacocoSource(String raw, String workspaceRoot) {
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
