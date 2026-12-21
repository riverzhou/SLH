import 'dart:async';

import 'package:slh_domain/slh_domain.dart';

/// Interactive terminal approval for one controlled-input request.
///
/// [readLine] and [write] are injectable for tests. Only an explicit
/// `y`/`yes`/`批准`/`同意` line approves; EOF, any other line, a cancelled
/// request or an unexpected error denies without executing input.
Future<SlhInputApprovalDecision> promptCliInputApproval(
  SlhInputApprovalRequest request, {
  required String? Function() readLine,
  required void Function(String) write,
  CancelToken? cancel,
  String heading = '输入审批',
  String note = '以上输入尚未执行。批准只授权本次调用；拒绝不会发送任何输入。',
  String promptLine = '输入 y/yes/批准 同意本次调用，其它任意输入或 EOF 拒绝: ',
}) async {
  if (cancel?.isCancelled ?? false) {
    return const SlhInputApprovalDecision.denied('cancelled');
  }
  String oneLine(String value) => value.replaceAll(RegExp(r'\s+'), ' ').trim();
  try {
    write(
      '\n[$heading] ${oneLine(request.toolName)} · ${oneLine(request.target)}',
    );
    for (final action in request.actions) {
      write('  • ${oneLine(action)}');
    }
    write(note);
    write(promptLine);
    final line = readLine();
    if (cancel?.isCancelled ?? false) {
      return const SlhInputApprovalDecision.denied('cancelled');
    }
    if (line == null) {
      return const SlhInputApprovalDecision.denied('input_closed');
    }
    final answer = line.trim().toLowerCase();
    if (answer == 'y' || answer == 'yes' || answer == '批准' || answer == '同意') {
      return const SlhInputApprovalDecision.approved();
    }
    return const SlhInputApprovalDecision.denied('denied by user');
  } on Object {
    return const SlhInputApprovalDecision.denied('approval_failed');
  }
}
