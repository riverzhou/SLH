# LH-39 编程助手长程任务卡：run_check 每次 attempt 的证据保留

> 状态：**已完成（2026-12-20）**。承接 C3 重试基线、LH-32/33/36 摘要；用户授权
> 长程目标自动排期。本卡修复 attempts=2 时第一次失败日志/摘要被最后一次覆盖的
> 证据缺口，用于 flaky/恢复分析。

## 1. 目标

1. **捕获每个 attempt**：runCheck 的 loop 维护与 attempts 对齐的
   `attemptCaptures`（backgrounded 尝试为 null；正常 capture 记入）。
2. **逐 attempt 日志**：evidence 目录为每个 capture 写
   `<base>.attempt<N>.stdout.log` / `.stderr.log`；`attempts[i]` 增 `stdout_log`/
   `stderr_log`；background 尝试无 capture 不伪造日志。原 top-level `stdout_log`/
   `stderr_log`/failure_hints/test_summary 仍是最后尝试（兼容）。
3. **逐 attempt 结构化摘要**：对每个 capture 调 `parseTestFailureSummary`，
   `attempts[i]['test_summary']` 可选保存；多 attempt 时人读输出增
   `attempt N test_summary: ...` 与可选 `attempt N failed_tests: ...`（≤6），
   顶层 `test_summary:` 仍只表示最后 attempt。pytest 汇总行若只含 failed 而省略
   passed，则推断 passed=0（同 skipped=0 修正），使失败-only 首轮摘要完整。
4. **证据/收尾**：真实 pytest flaky fixture（首次失败、第二次通过）attempts=2
   自动测试检查两次 exit/USD 摘要/日志内容/路径不同/最终 PASS；旧测试保持。
   全量门禁文档。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-39.1 | attemptCaptures + 每 attempt 日志/摘要 | 两次捕获都有独立日志与 summary；background 不伪造；顶层兼容 | **已完成** |
| LH-39.2 | 多 attempt 人读摘要 + pytest 计数推断 | attempt N 行/失败名；顶层仍最后；失败-only pytest passed0/skipped0 | **已完成** |
| LH-39.3 | 证据 | 真实 flaky pytest attempts=2：attempt1 FAIL 摘要/日志 first run fails，attempt2 PASS，最终 PASS | **已完成** |
| LH-39.4 | 收尾 | 任务卡/quality/README/AGENTS/roadmap/architecture、全量门禁、本地 commit、干净树 | **已完成** |

## 3. 明确不做

- 不改变 attempts 上限2/重试策略/失败退出/isError；不改 background job 语义/
  timeout；不把中间失败尝试的日志当作最终结果；不新增工具/schema/description。
- 不解析非测试检查的文本为结构化 summary（仍 null）；不做 flaky 自动重跑策略
  变更或无界重试；不删除原 top-level 字段。

## 4. 成本/风险/回滚

- 无新依赖/库文件/schema；R1 固定 description 未改；run_check 仅多写每 attempt
  日志/JSON 可选字段，并在 attempts>1 时多几行 human summary（有界输出）。
- 风险：重复日志占少量临时磁盘；attempts 的数字对齐依赖 loop push顺序（已用
  测试覆盖）；test_summary null 的检查仍原样；背景尝试无 capture 不写伪数据。
- 回滚 revert feature commit；数字/retry/exit 行为保持；原 top-level evidence
  字段保持兼容。

## 5. 交付结果

- **已落地**：runCheck loop 维护与 attempts 对齐的 `attemptCaptures`；每个正常
  capture 写独立 `<base>.attempt<N>.stdout.log` / `.stderr.log`，`attempts[i]`
  增 `stdout_log`/`stderr_log` 与可选 `test_summary`；backgrounded 无 capture
  不伪造。顶层 `stdout_log`/`stderr_log`/`failure_hints`/`test_summary` 仍最后
  尝试。attempts>1 时人读增 `attempt N test_summary:` 与可选 `attempt N
  failed_tests:`（≤6），顶层仍最终；pytest 汇总缺 passed 时推断 passed=0
  （同 skipped=0）。无新工具/依赖/库文件/schema/R1 固定 description 变化。
- **证据**：`test_failure_parser_test.dart` 新增1测试→**231 测试**
  （domain38/contracts2/adapters147/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；无模型调用0 tokens、无新 pub 依赖/许可）：真实 flaky pytest
  `test_flaky.py`（marker 首次 assert False `first run fails`，第二次通过）经
  run_check attempts=2 timeout30000：最终 PASS、attempts `1: exit=1, 2: exit=0`；
  human `attempt 1 test_summary: pytest failed=1 passed=0 skipped=0`、`attempt 1
  failed_tests: test_flaky.py::test_flaky - AssertionError: first run fails`、
  `attempt 2 test_summary: pytest failed=0 passed=1 skipped=0`、顶层 summary
  failed=0 passed=1 skipped=0；evidence passed=true、attempts[0/1] exit1/0、
  summary failed1 passed0 / failed0 passed1、failed_tests 含 test_flaky；
  两个 attempt stdout_log 存在且路径不同（attempt1 含 first run fails，
  attempt2 含 1 passed）；顶层 stdout_log 存在。
- **限制**：重试仍≤2；background job 当前输出不产生 attempt summary；每个
  capture 同时保留 attempt 日志与顶层最终日志（少量重复磁盘）；仅 parser 识别
  的测试 runner 有结构化 summary，其它检查仅逐 attempt 日志；其它平台未测。
- **本地提交（未 push/tag）**：`ce26b59` — `feat: preserve run_check evidence for
  each attempt`；本卡收尾文档另见随后 `docs: close LH-39 ...` 提交。
