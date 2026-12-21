import 'dart:io';

import 'package:slh_adapters/slh_adapters.dart';
import 'package:slh_app/src/cli_version.dart';
import 'package:slh_domain/slh_domain.dart';

const String traceReplayUsage =
    '''
Super Light Harness · 只读 trace 元数据回放

用法:
  dart run apps/slh_app/bin/slh_trace.dart [--summary-only|--json] [--kind <kinds>] <local-trace-file>
  dart run apps/slh_app/bin/slh_trace.dart --version

只读取一个显式本地 UTF-8 JSONL 元数据 trace 文件（≤1 MiB、≤2000 条），
打印元数据摘要与事件时间线。不调用模型/网络/工具，不写 workspace，不执行
回放动作，不恢复会话，不打开 trace 中提到的东西，也不重演任何副作用。
trace 是不可信数据；坏记录或越界会明确拒绝，错误不回显文件原文。
--summary-only 只输出摘要（records/counts/tokens/compression），不打印事件
时间线；仍读取并校验全部记录与输入边界，摘要覆盖全部已加载记录。
--json 只输出机器可读 JSON 摘要（schema slh.trace.metadata_summary.v1；
scope loaded_records；仅 counts、按来源分列 tokens、compression 聚合；不打印
时间线/不回显 trace 记录字段/不写文件）；与 --summary-only 同用时 JSON 优先。
--version 打印 slh_trace 版本并退出0（不读取 trace 文件）。
--kind <kinds> 仅筛选时间线显示：逗号分隔 model_request/model_usage/
tool_started/tool_finished/compression_decision/session_closed（仅一次，
不支持空kinds/未知kind）；摘要与校验仍覆盖全部加载记录，不改变输出上限语义；
与 --summary-only/--json 同用返回64。
可选输出最多 $maxTraceMetadataReplayChars 字符；超过时只显示前缀时间线并标
timeline_truncated，摘要计数仍覆盖全部已加载记录。
空文件会被明确显示为没有元数据记录，不代表完整会话。

退出码:
  0  成功显示（含 --help）
  64 用法错误
  65 trace 文件格式/边界被拒绝
  66 trace 文件不可读取或不存在
''';

/// Runs the local-only metadata trace replay CLI with injectable text sinks.
///
/// It reads only the explicit operator-supplied path, never writes files and
/// never initializes a model gateway, tool registry or workspace session.
Future<int> runTraceReplayCli(
  List<String> arguments, {
  StringSink? out,
  StringSink? err,
}) async {
  final output = out ?? stdout;
  final errors = err ?? stderr;
  if (arguments.length == 1 && arguments.single == '--version') {
    output.writeln('slh_trace $slhCliVersion');
    return 0;
  }
  if (arguments.length == 1 &&
      (arguments.single == '--help' || arguments.single == '-h')) {
    output.write(traceReplayUsage);
    return 0;
  }
  var summaryOnly = false;
  var jsonOutput = false;
  Set<TraceEventKind>? onlyKinds;
  final paths = <String>[];
  for (var index = 0; index < arguments.length; index++) {
    final argument = arguments[index];
    if (argument == '--summary-only') {
      summaryOnly = true;
    } else if (argument == '--json') {
      jsonOutput = true;
    } else if (argument == '--kind') {
      if (onlyKinds != null || index + 1 >= arguments.length) {
        errors.writeln('Expected exactly one non-empty --kind <kinds>.');
        errors.writeln('');
        errors.write(traceReplayUsage);
        return 64;
      }
      final raw = arguments[++index].trim();
      final names = raw.split(',').map((name) => name.trim()).toList();
      if (names.isEmpty || names.any((name) => name.isEmpty)) {
        errors.writeln('Expected comma-separated non-empty trace kinds.');
        errors.writeln('');
        errors.write(traceReplayUsage);
        return 64;
      }
      final parsed = <TraceEventKind>{};
      for (final name in names) {
        final kind = traceEventKindFromName(name);
        if (kind == null) {
          errors.writeln(
            'Unknown trace kind "$name"; expected model_request, model_usage, '
            'tool_started, tool_finished, compression_decision, session_closed.',
          );
          errors.writeln('');
          errors.write(traceReplayUsage);
          return 64;
        }
        parsed.add(kind);
      }
      onlyKinds = parsed;
    } else {
      paths.add(argument);
    }
  }
  if (onlyKinds != null && (summaryOnly || jsonOutput)) {
    errors.writeln('--kind cannot be combined with --summary-only or --json.');
    errors.writeln('');
    errors.write(traceReplayUsage);
    return 64;
  }
  if (paths.length != 1 ||
      paths.single.isEmpty ||
      paths.single.startsWith('-')) {
    errors.writeln('Expected exactly one local trace file path.');
    errors.writeln('');
    errors.write(traceReplayUsage);
    return 64;
  }
  try {
    final records = await readTraceMetadataFile(paths.single);
    output.write(
      jsonOutput
          ? renderTraceMetadataSummaryJson(records)
          : renderTraceMetadataReplay(
              records,
              summaryOnly: summaryOnly,
              onlyKinds: onlyKinds,
            ),
    );
    return 0;
  } on FileSystemException catch (error) {
    errors.writeln('Trace metadata file is unavailable: ${error.message}');
    return 66;
  } on FormatException catch (error) {
    errors.writeln('Trace metadata rejected: ${error.message}');
    return 65;
  }
}
