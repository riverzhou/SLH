# LH-32 编程助手长程任务卡：run_check 结构化测试失败摘要

> 状态：**已完成（2026-12-20）**。承接 C3/run_check 基线；用户授权长程目标自动
> 排期。本卡在保留原始 stdout/stderr、generic failure_hints 的基础上，为内置
> test checks 追加可信的有限结构化 summary，避免模型从日志海里猜失败测试名。

## 1. 目标

1. **独立只读解析器**：新增 `lib/src/code/test_failure_parser.dart`：
   `TestFailureSummary`（framework、failed_tests、failed/passed/skipped 可空计数）
   与 `parseTestFailureSummary(checkId, checkKind, output)`；仅当 `kind == test`
   且是内置 test check id 时解析，未知 Node 脚本/非 test check 返回 null（继续用
   原 generic hints），不猜测/不把空结果当通过。
2. **四类内置 runner**：
   - Dart/Flutter `dart-test`：进度行 `+passed [-failed]` 与 `[E]` 测试名；
     解析失败名/计数（pass-only 也得到 failed=0）。
   - pytest：`FAILED`/`ERROR` 短摘要行、最终 `N failed/passed/skipped/error(s) in ...`
     行计数；errors 计入 failed。
   - go test：`--- FAIL: TestName` 收集失败名（passed/skipped 未知保持 null）；
     无测试失败名（如编译错误）返回 null。
   - cargo test（quiet 与非 quiet）：`name --- FAILED` 或 `test name ... FAILED`
     失败名；`test result:` 多 target 计数求和。
   - 去 ANSI、规范空白、名称去重/上限20/裁剪240；不做任何执行/网络/写入。
3. **run_check 接线**：在已有 hints 计算旁解析 `last.stdout+stderr`；证据 JSON 新增
   `test_summary`（仅解析到内容时）；人读 summary 加 `test_summary:
   framework failed=... passed=... skipped=...` 与 `failed_tests: ...`（最多6个）；
   failure_hints/exit code/证据路径/输出 clip/退出状态不变。后台 timeout 无最终
   summary 不解析；重试仍取最后一次。
4. **证据/收尾**：unit 样例（实际捕获的 Dart/pytest/Go/Cargo 输出）覆盖四 runner
   和否定情形；真实 run_check temp fixture 跑 pytest/Go/Cargo 并断言 evidence
   JSON；Dart 真实 run_check 通过 `.local/lh32_probe/dart` 临时探针验证（不入库）；
   全量门禁、文档/任务卡/本地提交。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-32.1 | parser + 四 runner | samples 解析失败名/计数正确；未知/非 test/空 signal→null；ANSI/裁剪/去重 | **已完成** |
| LH-32.2 | run_check/evidence 接线 | evidence `test_summary`；summary 行 bounded；旧 hints/exit/JSON 均保持 | **已完成** |
| LH-32.3 | 证据 | unit 四 runner samples；真实 pytest/Go/Cargo run_check；Dart 手动真实 run_check；新增2测试 | **已完成** |
| LH-32.4 | 收尾 | 任务卡/quality/README/AGENTS/roadmap/architecture、全量门禁、本地 commit、干净树 | **已完成** |

## 3. 明确不做

- 不改变 run_check 命令发现/执行/超时/后台 job/退出码/attempts 语义；不新工具/
  新参数/新依赖；不改任何工具 description/schema/prompt 资产（R1 固定 token +0）。
- 不为任意 Node/Jest/Vitest/Mocha 或用户自定义输出猜格式；不做完整 JUnit XML/
  逐 assertion detail/results UI/coverage/测试重跑策略；不抓 stdout 以外的数据。
- `test_summary` 是 best-effort 的补充字段，不替代原始日志/generic hints；解析失败
  → null（不声称 tests passed/不存在失败）。

## 4. 成本/风险/回滚

- 新 lib 文件使架构扫描 61→62 Dart files；无新 pub 依赖/平台权限/网络。R1 固定
  description/schema 未改；run_check 输出新增至多 ~2 行 bounded summary（输出
  本身已有 30000 上限，evidence JSON 新增嵌套字段）。
- 风险：runner版本/本地化/颜色/自定义 reporter 可能不匹配 → 返回 null 继续旧
  hints；Dart progress regex 仅说明测试运行中；pytest 只匹配 summary 行；
  Go 无 passed 计数；Cargo 多 target 求和；所有计数只作 evidence 辅助，不改变
  exit code pass/fail。
- 回滚：revert feature commit；原 run_check output/evidence 字段保持可选。

## 5. 交付结果

- **已落地**：新增内部 `lib/src/code/test_failure_parser.dart`：
  `TestFailureSummary`、`parseTestFailureSummary(checkId,checkKind,output)`；
  仅 kind=test 且 dart-test/python-pytest/go-test/rust-test 解析，未知/非 test/
  空 signal→null。Dart/Flutter 进度和 `[E]`、pytest FAILED/ERROR+末计数（errors
  入 failed，summary 行时 skipped 默认0）、Go `--- FAIL`、Cargo quiet
  `name --- FAILED`/verbose `test name ... FAILED`+多 target test result 求和；
  ANSI 去除/空白规范/名称去重≤20/裁剪240。run_check evidence 可选
  `test_summary`；输出新增 `test_summary: ...` 与最多6个 `failed_tests: ...`，
  其余字段/退出码/重试/timeout/background/原 hints 不变。R1 固定
  description/schema 未改，仅输出新增有界行；无新工具/依赖/prompt 资产；未新增
  ADR（无新协议/权限/存储）。
- **证据**：`test/code/test_failure_parser_test.dart` +2 测试：unit 真实捕获的
  Dart/pytest/Go/Cargo 样例（含 Cargo verbose、Dart pass-only、否定情形）；
  真实 `run_check` pytest/Go/Cargo temp fixtures 输出+evidence JSON 断言通过；
  ignored `.local/lh32_probe/dart` 经临时 run_check 实测输出
  `test_summary: dart-test failed=1 passed=1 skipped=unknown` /
  `failed_tests: test\failure_test.dart: adds wrong`。
- **全量门禁**：**225 测试**（domain38/contracts2/adapters141/UI26/app18）、格式
  **119** 文件 0 待改、架构 **62** 文件 0 违规、`flutter analyze` 无问题、
  `flutter build windows` Release 成功；无模型调用 0 tokens、无新 pub 依赖/
  许可变化；本地提交未 push/tag。
- **未验证/限制**：仅四个内置 test check id，任意 Node/Jest/Vitest/Mocha/
  自定义 reporter 仍靠 generic hints；英文默认格式/版本/颜色/自定义 reporter
  不匹配时返回 null；Flutter test 未单独真实运行（同 dart-test 进度格式假设）；
  Go 无 passed/skipped；只取最后 attempt；解析失败不推断 pass/fail。
- **本地提交（未 push/tag）**：`962ef67` — `feat: summarize structured test
  failures in run_check`；本卡收尾文档另见随后 `docs: close LH-32 ...` 提交。
