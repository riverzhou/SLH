import 'package:path/path.dart' as p;

final class CloverFileCoverage {
  const CloverFileCoverage({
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

final class CloverCoverageSummary {
  const CloverCoverageSummary({
    required this.files,
    required this.linesFound,
    required this.linesHit,
    required this.branchesFound,
    required this.branchesHit,
  });

  final List<CloverFileCoverage> files;
  final int linesFound;
  final int linesHit;
  final int branchesFound;
  final int branchesHit;
}

final class _CloverFileAccumulator {
  _CloverFileAccumulator(this.path);

  final String path;
  final Map<int, int> statements = {};
  int branchesFound = 0;
  int branchesHit = 0;

  void addStatement(int line, int count) {
    if (statements.containsKey(line)) {
      throw FormatException('Clover <line> repeats num=$line in $path.');
    }
    statements[line] = count;
  }

  void setBranches(int found, int hit) {
    branchesFound = found;
    branchesHit = hit;
  }

  CloverFileCoverage finish() {
    final uncovered =
        statements.entries
            .where((entry) => entry.value == 0)
            .map((entry) => entry.key)
            .toList()
          ..sort();
    return CloverFileCoverage(
      path: path,
      linesFound: statements.length,
      linesHit: statements.values.where((count) => count > 0).length,
      branchesFound: branchesFound,
      branchesHit: branchesHit,
      uncoveredLines: List.unmodifiable(uncovered),
    );
  }
}

/// Parses a bounded Clover XML statement/branch report without an external XML
/// dependency. It reads only project/file/line and file-level metrics fields;
/// referenced source files are never opened. DTD/DOCTYPE declarations and
/// unknown entities fail closed.
CloverCoverageSummary parseCloverXml(
  String text, {
  required String workspaceRoot,
}) {
  final files = <String, _CloverFileAccumulator>{};
  final stack = <String>[];
  String? rootName;
  String? currentFile;
  var inProject = false;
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
        'DTD/DOCTYPE declarations are not supported in Clover XML.',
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
      i = _skipXmlSpace(text, i);
      if (i >= text.length || text.codeUnitAt(i) != 0x3E) {
        throw FormatException('Malformed closing tag </$name>.');
      }
      i++;
      if (stack.isEmpty || stack.last != name) {
        throw FormatException('Mismatched XML closing tag </$name>.');
      }
      stack.removeLast();
      if (name == 'file') currentFile = null;
      if (name == 'project') {
        inProject = false;
        currentFile = null;
      }
      continue;
    }
    final attrs = <String, String>{};
    var selfClosing = false;
    while (true) {
      i = _skipXmlSpace(text, i);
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
      i = _skipXmlSpace(text, i);
      if (i >= text.length || text.codeUnitAt(i) != 0x3D) {
        throw FormatException('Missing = after XML attribute $attrName.');
      }
      i = _skipXmlSpace(text, i + 1);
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
          'XML root element is <$name>, expected <coverage> for Clover.',
        );
      }
      rootName = name;
    }
    if (name == 'project') {
      inProject = true;
      currentFile = null;
    } else if (name == 'file') {
      if (!inProject) {
        throw const FormatException(
          'Clover <file> appears outside a <project>.',
        );
      }
      final filename = attrs['name'] ?? attrs['path'];
      if (filename == null || filename.trim().isEmpty) {
        throw const FormatException('Clover file is missing name/path.');
      }
      final display = _displayCloverSource(filename, workspaceRoot);
      files.putIfAbsent(display, () => _CloverFileAccumulator(display));
      currentFile = display;
    } else if (name == 'line') {
      if (currentFile == null) {
        throw const FormatException('Clover <line> appears outside a <file>.');
      }
      final type = (attrs['type'] ?? 'stmt').toLowerCase();
      if (type == 'stmt') {
        final line = int.tryParse(attrs['num'] ?? '');
        final count = int.tryParse(attrs['count'] ?? '');
        if (line == null || line < 1 || count == null || count < 0) {
          throw const FormatException(
            'Clover stmt <line> has invalid num/count attributes.',
          );
        }
        files[currentFile]!.addStatement(line, count);
      } else if (type != 'method' && type != 'cond') {
        throw FormatException('Clover <line> has unknown type "$type".');
      }
    } else if (name == 'metrics' &&
        stack.isNotEmpty &&
        stack.last == 'file' &&
        currentFile != null) {
      final foundRaw = attrs['conditionals'];
      final hitRaw = attrs['coveredconditionals'];
      if (foundRaw == null && hitRaw == null) {
        // Older/simpler Clover files may omit branch metrics.
      } else {
        final found = int.tryParse(foundRaw ?? '');
        final hit = int.tryParse(hitRaw ?? '');
        if (found == null ||
            hit == null ||
            found < 0 ||
            hit < 0 ||
            hit > found) {
          throw const FormatException(
            'Clover file metrics has invalid conditionals/coveredconditionals.',
          );
        }
        files[currentFile]!.setBranches(found, hit);
      }
    }
    if (!selfClosing) {
      if (stack.length >= 64) {
        throw const FormatException('XML nesting exceeds 64 elements.');
      }
      stack.add(name);
    } else if (name == 'file') {
      currentFile = null;
    } else if (name == 'project') {
      inProject = false;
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
    throw const FormatException('Clover report contains no file records.');
  }
  final result = [for (final file in files.values) file.finish()];
  return CloverCoverageSummary(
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

int _skipXmlSpace(String text, int index) {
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

String _displayCloverSource(String raw, String workspaceRoot) {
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
