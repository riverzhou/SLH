import 'dart:io';

/// Enforces the SLH import firewall before analyze and tests run.
///
/// Run from the repository root:
///
///     dart run tool/check_architecture.dart
void main(List<String> arguments) {
  if (arguments.length > 1) {
    stderr.writeln('Usage: dart run tool/check_architecture.dart [root]');
    exitCode = 64;
    return;
  }

  final root = Directory(
    arguments.isEmpty ? Directory.current.path : arguments.single,
  ).absolute;
  final rootPath = _slashes(root.path);
  final layers = _layers();
  final violations = <_Violation>[];
  var scannedFiles = 0;

  for (final layer in layers) {
    final libDirectory = Directory('${root.path}/${layer.path}/lib');
    if (!libDirectory.existsSync()) {
      violations.add(
        _Violation(
          file: '${layer.path}/lib',
          line: 1,
          uri: '-',
          reason: 'Layer library directory is missing.',
        ),
      );
      continue;
    }

    final files =
        libDirectory
            .listSync(recursive: true, followLinks: false)
            .whereType<File>()
            .where((file) => file.path.endsWith('.dart'))
            .toList()
          ..sort((left, right) => left.path.compareTo(right.path));

    for (final file in files) {
      scannedFiles += 1;
      final content = file.readAsStringSync();
      final filePath = _slashes(file.absolute.path);
      final relativePath = filePath.substring(rootPath.length + 1);

      for (final reference in _references(content)) {
        if (!reference.uri.startsWith('package:') &&
            !reference.uri.startsWith('dart:')) {
          final target = _resolveRelative(file, reference.uri);
          if (target == null ||
              !_isInside(target, '${root.path}/${layer.path}/lib')) {
            violations.add(
              _Violation(
                file: relativePath,
                line: reference.line,
                uri: reference.uri,
                reason: 'Relative imports must stay inside this package lib/.',
              ),
            );
          }
          continue;
        }

        if (reference.uri.startsWith('package:agentic_harness/')) {
          if (!_isInside(
            filePath,
            '${root.path}/packages/slh_adapters/lib/src/harness',
          )) {
            violations.add(
              _Violation(
                file: relativePath,
                line: reference.line,
                uri: reference.uri,
                reason:
                    'Only packages/slh_adapters/lib/src/harness/ may import '
                    'agentic_harness.',
              ),
            );
          }
          continue;
        }

        if (layer.name == 'slh_adapters' &&
            (reference.uri == 'dart:ffi' ||
                reference.uri.startsWith('package:ffi/') ||
                reference.uri.startsWith('package:win32/'))) {
          final isWin32Package = reference.uri.startsWith('package:win32/');
          final allowed =
              !isWin32Package &&
              _isInside(
                filePath,
                '${root.path}/packages/slh_adapters/lib/src/platform',
              );
          if (!allowed) {
            violations.add(
              _Violation(
                file: relativePath,
                line: reference.line,
                uri: reference.uri,
                reason:
                    'slh_adapters may import dart:ffi/package:ffi only under '
                    'lib/src/platform/ (ADR 0007); package:win32 is app-only.',
              ),
            );
          }
        }

        if (reference.uri.startsWith('dart:')) {
          if (layer.forbiddenSdkLibraries.contains(reference.uri)) {
            violations.add(
              _Violation(
                file: relativePath,
                line: reference.line,
                uri: reference.uri,
                reason: '${layer.name} must not import ${reference.uri}.',
              ),
            );
          }
          continue;
        }

        final packageMatch = RegExp(r'^package:([^/]+)/')
            .firstMatch(reference.uri);
        final packageName = packageMatch?.group(1);
        if (packageName == null) {
          violations.add(
            _Violation(
              file: relativePath,
              line: reference.line,
              uri: reference.uri,
              reason: 'Import must use a valid package: or dart: URI.',
            ),
          );
          continue;
        }

        final isWorkspacePackage = layer.workspacePackages.contains(
          packageName,
        );
        final isAllowedExternal = layer.allowedExternalPackages.contains(
          packageName,
        );
        final isOtherThirdParty =
            !_workspacePackageNames.contains(packageName) &&
            !isAllowedExternal &&
            layer.allowThirdPartyPackages &&
            !layer.forbiddenThirdPartyPackages.contains(packageName);

        if (!isWorkspacePackage && !isAllowedExternal && !isOtherThirdParty) {
          violations.add(
            _Violation(
              file: relativePath,
              line: reference.line,
              uri: reference.uri,
              reason: 'Package import is not allowed from ${layer.name}.',
            ),
          );
        }
      }
    }
  }

  if (violations.isEmpty) {
    stdout.writeln(
      'Architecture check passed: scanned $scannedFiles Dart files, '
      '0 violations.',
    );
    return;
  }

  violations.sort((left, right) {
    final byFile = left.file.compareTo(right.file);
    return byFile != 0 ? byFile : left.line.compareTo(right.line);
  });
  for (final violation in violations) {
    stderr.writeln(
      '${violation.file}:${violation.line}  ${violation.uri}\n'
      '  ${violation.reason}',
    );
  }
  stderr.writeln(
    'Architecture check failed: ${violations.length} violation(s).',
  );
  exitCode = 1;
}

const _workspacePackageNames = {
  'slh_domain',
  'slh_contracts',
  'slh_adapters',
  'slh_ui',
  'slh_app',
};

const _pureDartForbiddenSdkLibraries = {
  'dart:ffi',
  'dart:html',
  'dart:io',
  'dart:js',
  'dart:js_interop',
  'dart:ui',
  'dart:web_gl',
};

List<_Layer> _layers() {
  return [
    const _Layer(
      name: 'slh_domain',
      path: 'packages/slh_domain',
      workspacePackages: {'slh_domain'},
      allowedExternalPackages: {},
      forbiddenSdkLibraries: _pureDartForbiddenSdkLibraries,
    ),
    const _Layer(
      name: 'slh_contracts',
      path: 'packages/slh_contracts',
      workspacePackages: {'slh_contracts', 'slh_domain'},
      allowedExternalPackages: {},
      forbiddenSdkLibraries: _pureDartForbiddenSdkLibraries,
    ),
    const _Layer(
      name: 'slh_ui',
      path: 'packages/slh_ui',
      workspacePackages: {'slh_ui', 'slh_contracts', 'slh_domain'},
      allowedExternalPackages: {
        'flutter',
        'flutter_riverpod',
        'flutter_markdown_plus',
        'highlight_fork',
        'markdown',
        'material_ui',
      },
      forbiddenSdkLibraries: {'dart:ffi', 'dart:io'},
    ),
    const _Layer(
      name: 'slh_adapters',
      path: 'packages/slh_adapters',
      workspacePackages: {'slh_adapters', 'slh_contracts', 'slh_domain'},
      allowedExternalPackages: {},
      forbiddenSdkLibraries: {'dart:ui'},
      allowThirdPartyPackages: true,
      forbiddenThirdPartyPackages: {
        'cupertino_ui',
        'flutter',
        'flutter_riverpod',
        'material_ui',
      },
    ),
    const _Layer(
      name: 'slh_app',
      path: 'apps/slh_app',
      workspacePackages: {
        'slh_app',
        'slh_ui',
        'slh_contracts',
        'slh_domain',
        'slh_adapters',
      },
      allowedExternalPackages: {
        'flutter',
        'flutter_riverpod',
        'material_ui',
        // Composition-root OS adapters only: Windows DPAPI vault via FFI.
        'ffi',
        'win32',
      },
      forbiddenSdkLibraries: {},
    ),
  ];
}

List<_Reference> _references(String source) {
  final pattern = RegExp(
    r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''',
    multiLine: true,
  );
  return [
    for (final match in pattern.allMatches(source))
      _Reference(
        uri: match.group(1)!,
        line: '\n'.allMatches(source.substring(0, match.start)).length + 1,
      ),
  ];
}

String? _resolveRelative(File source, String reference) {
  try {
    return _slashes(
      Uri.file(source.absolute.path).resolve(reference).toFilePath(),
    );
  } on UnsupportedError {
    return null;
  } on FormatException {
    return null;
  }
}

bool _isInside(String path, String directory) {
  final normalizedPath = Platform.isWindows
      ? _slashes(path).toLowerCase()
      : _slashes(path);
  var normalizedDirectory = Platform.isWindows
      ? _slashes(directory).toLowerCase()
      : _slashes(directory);
  if (!normalizedDirectory.endsWith('/')) {
    normalizedDirectory += '/';
  }
  return normalizedPath.startsWith(normalizedDirectory);
}

String _slashes(String path) => path.replaceAll(r'\', '/');

final class _Layer {
  const _Layer({
    required this.name,
    required this.path,
    required this.workspacePackages,
    required this.allowedExternalPackages,
    required this.forbiddenSdkLibraries,
    this.allowThirdPartyPackages = false,
    this.forbiddenThirdPartyPackages = const {},
  });

  final String name;
  final String path;
  final Set<String> workspacePackages;
  final Set<String> allowedExternalPackages;
  final Set<String> forbiddenSdkLibraries;
  final bool allowThirdPartyPackages;
  final Set<String> forbiddenThirdPartyPackages;
}

final class _Reference {
  const _Reference({required this.uri, required this.line});

  final String uri;
  final int line;
}

final class _Violation {
  const _Violation({
    required this.file,
    required this.line,
    required this.uri,
    required this.reason,
  });

  final String file;
  final int line;
  final String uri;
  final String reason;
}
