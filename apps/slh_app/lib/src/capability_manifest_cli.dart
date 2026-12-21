import 'dart:convert';
import 'dart:io';

import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_app/src/cli_version.dart';

const String capabilityManifestCliUsage = '''
Super Light Harness · 能力清单声明存储

用法:
  dart run apps/slh_app/bin/slh_capabilities.dart --store <directory> [--json] list
  dart run apps/slh_app/bin/slh_capabilities.dart --store <directory> install <workspace> <relative-manifest-path>
  dart run apps/slh_app/bin/slh_capabilities.dart --store <directory> upgrade <workspace> <relative-manifest-path>
  dart run apps/slh_app/bin/slh_capabilities.dart --store <directory> uninstall <manifest-id>
  dart run apps/slh_app/bin/slh_capabilities.dart --version

只管理显式 --store 目录中的声明副本（默认禁用；不加载/执行插件、不注入 prompt/
tool、不联网、不读取密钥）。install/upgrade 的源路径必须在显式 workspace 内且
满足 ≤64KiB 严格 manifest 校验；upgrade 仅接受严格更高的 version。
stdout 仅输出声明元数据摘要（id/version/kind/sha256），不回显 raw prompt/
evidence/limitation。所有命令都可加 --json：统一 schema slh.capabilities.v1；
list 输出 declarations 按 id（id/version/kind/sha256/stored_file_name/
enabled=false/executed=false）；install/upgrade 输出 operation+declaration
（同一公开元数据）；uninstall 输出 operation/id/removed=true。

退出码:
  0  成功（含 --help/--version、list）
  64 用法错误
  65 manifest 被校验拒绝
  66 文件不可用或请求的声明未安装
''';

/// Local declaration-only CLI for ADR0014's install store.
///
/// It never enables, executes, injects or downloads a plugin. The store
/// directory and workspace must be supplied explicitly by the operator.
Future<int> runCapabilityManifestCli(
  List<String> arguments, {
  StringSink? out,
  StringSink? err,
}) async {
  final output = out ?? stdout;
  final errors = err ?? stderr;
  if (arguments.length == 1 &&
      (arguments.single == '--help' || arguments.single == '-h')) {
    output.write(capabilityManifestCliUsage);
    return 0;
  }
  if (arguments.length == 1 && arguments.single == '--version') {
    output.writeln('slh_capabilities $slhCliVersion');
    return 0;
  }
  String? storePath;
  var jsonOutput = false;
  final rest = <String>[];
  for (var index = 0; index < arguments.length; index++) {
    final argument = arguments[index];
    if (argument == '--store') {
      if (storePath != null || index + 1 >= arguments.length) {
        errors.writeln('Expected exactly one non-empty --store <directory>.');
        errors.writeln('');
        errors.write(capabilityManifestCliUsage);
        return 64;
      }
      storePath = arguments[++index].trim();
      if (storePath.isEmpty) {
        errors.writeln('Expected exactly one non-empty --store <directory>.');
        return 64;
      }
    } else if (argument == '--json') {
      jsonOutput = true;
    } else {
      rest.add(argument);
    }
  }
  if (storePath == null) {
    errors.writeln('An explicit --store <directory> is required.');
    errors.writeln('');
    errors.write(capabilityManifestCliUsage);
    return 64;
  }
  if (rest.isEmpty) {
    errors.writeln('Expected a command: list, install, upgrade, or uninstall.');
    errors.writeln('');
    errors.write(capabilityManifestCliUsage);
    return 64;
  }
  final command = rest.first;
  final store = CapabilityManifestInstallStore(Directory(storePath));
  try {
    if (command == 'list') {
      if (rest.length != 1) {
        errors.writeln('list takes no arguments.');
        return 64;
      }
      final records = store.listInstalled();
      if (jsonOutput) {
        output.writeln(
          jsonEncode({
            'schema': 'slh.capabilities.v1',
            'declarations': [
              for (final record in records)
                {
                  'id': record.id,
                  'version': record.version,
                  'kind': record.kind.name,
                  'sha256': record.sha256Hex,
                  'stored_file_name': record.storedFileName,
                  'enabled': false,
                  'executed': false,
                },
            ],
          }),
        );
        return 0;
      }
      output.writeln(
        'Installed capability declarations (disabled; not executed): '
        '${records.length}',
      );
      for (final record in records) {
        output.writeln(
          '- ${record.id} version=${record.version} kind=${record.kind.name} '
          'sha256=${record.sha256Hex} stored=${record.storedFileName} '
          'enabled=false executed=false',
        );
      }
      return 0;
    }
    if (command == 'install' || command == 'upgrade') {
      if (rest.length != 3) {
        errors.writeln(
          '$command requires exactly <workspace> <relative-manifest-path>.',
        );
        return 64;
      }
      final record = command == 'install'
          ? store.installFromWorkspace(
              workspaceRoot: rest[1],
              relativePath: rest[2],
            )
          : store.upgradeFromWorkspace(
              workspaceRoot: rest[1],
              relativePath: rest[2],
            );
      if (jsonOutput) {
        output.writeln(
          jsonEncode({
            'schema': 'slh.capabilities.v1',
            'operation': command,
            'declaration': _declarationJson(record),
          }),
        );
        return 0;
      }
      output.writeln(
        '${command == 'install' ? 'Installed' : 'Upgraded'} disabled '
        'capability declaration copy: ${record.id} version=${record.version} '
        'kind=${record.kind.name} sha256=${record.sha256Hex} '
        'enabled=false executed=false',
      );
      return 0;
    }
    if (command == 'uninstall') {
      if (rest.length != 2) {
        errors.writeln('uninstall requires exactly <manifest-id>.');
        return 64;
      }
      final removed = store.uninstall(rest[1]);
      if (!removed) {
        errors.writeln('Capability manifest is not installed.');
        return 66;
      }
      if (jsonOutput) {
        output.writeln(
          jsonEncode({
            'schema': 'slh.capabilities.v1',
            'operation': 'uninstall',
            'id': rest[1],
            'removed': true,
          }),
        );
        return 0;
      }
      output.writeln(
        'Uninstalled capability declaration copy: ${rest[1]} '
        '(source workspace file is untouched).',
      );
      return 0;
    }
    errors.writeln(
      'Unknown command. Expected list, install, upgrade, or uninstall.',
    );
    errors.writeln('');
    errors.write(capabilityManifestCliUsage);
    return 64;
  } on FormatException catch (error) {
    errors.writeln('Capability manifest rejected: ${error.message}');
    return 65;
  } on FileSystemException catch (error) {
    errors.writeln('Capability manifest file unavailable: ${error.message}');
    return 66;
  }
}

Map<String, Object?> _declarationJson(
  InstalledCapabilityManifestRecord record,
) => {
  'id': record.id,
  'version': record.version,
  'kind': record.kind.name,
  'sha256': record.sha256Hex,
  'stored_file_name': record.storedFileName,
  'enabled': false,
  'executed': false,
};
