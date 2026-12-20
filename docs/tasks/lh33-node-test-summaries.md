# LH-33 编程助手长程任务卡：Node/JS 测试器结构化摘要

> 状态：**已完成（2026-12-20）**。承接 LH-32；用户授权长程目标自动排期。本卡把
> `run_check` 的 test_summary 从四个内置 runner 延伸到 Node/JS 的常见测试输出：
> Node 内置 test runner（spec/TAP）、Jest、Vitest。

## 1. 目标

1. **Node check 路由**：`parseTestFailureSummary` 仍只解析测试检查；除内置四个
   id 外，允许 `checkId.startsWith('node-')` 且 `checkKind.contains('test')`
   （脚本名如 test/tests/test:unit → kind 保留、id 已 sanitize）进入
   `_parseNodeTest`。其它（analyze/build/lint/自定义非 test）仍返回 null。
2. **三种输出识别**：
   - Jest：`Tests:` 汇总行计数 failed/passed/skipped(+todo→skipped)；`● name`
     失败名（过滤 `● Console`），去重/裁剪。
   - Vitest：`Tests  N failed | N passed (N)` 汇总计数；` FAIL  <path> > suite >
     test` 失败名。
   - Node built-in（spec）：`ℹ tests/pass/fail/skipped N` 计数、`✖ name (durationms)`
     失败名（两处重复去重）；TAP：`# tests/pass/fail/skipped` 计数、`not ok N - name`。
   优先按汇总模式识别，互不混淆；无匹配 → null，保留 generic failure_hints。
3. **证据/收尾**：unit 样例来自真实捕获的 Node v24.21.0 spec/TAP、Jest 30.5.2、
   Vitest 5.1.2 输出；真实 run_check 自动测试新增 Node 内置 `node --test`；
   `.local` 临时安装的 Jest/Vitest 手动经真实 run_check 验证并保留命令/输出；
   全量门禁 + 文档。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-33.1 | Node gating + Jest/Vitest/Node 解析 | unit 三 runner 失败名/计数正确；未知 Node/非 test/null；TAP 支持 | **已完成** |
| LH-33.2 | 真实证据 | Node built-in run_check 自动测试；Jest/Vitest 经真实 run_check 手工探针 | **已完成** |
| LH-33.3 | 收尾 | 任务卡/quality/README/AGENTS/roadmap/architecture、全量门禁、本地 commit、干净树 | **已完成** |

## 3. 明确不做

- 不修改 project_checks 命令发现/命令执行/超时/exit code/isError/attempts；
  不为任意 reporter 猜格式；不解析 coverage/JUnit/JSON reporter；不改工具
  description/schema/prompt 资产（R1 固定 token +0，仅输出有界 summary）。
- 不把 Jest/Vitest 安装进仓库依赖；仅 `.local/lh33_tools`（ignored）临时验证。
- 不把无法识别的 Node 输出标为通过/失败；仍返回 null 并保留原始日志与 hints。

## 4. 成本/风险/回滚

- 仅改 `test_failure_parser.dart` 与测试/文档；架构文件数保持62、格式119、无新 pub
  依赖；R1 固定 description/schema/prompt 未改。风险为 reporter 版本/语言/颜色/
  自定义格式不匹配 → null（不误推断 pass）；只做 best-effort evidence。
- 回滚：revert feature commit；Node 检查退回原 generic hints。

## 5. 交付结果

- **已落地**：`test_failure_parser.dart` 扩展 Node gating：
  `checkId.startsWith('node-') && checkKind.contains('test')` 时调用
  `_parseNodeTest`（其它非 test 仍 null）。Jest `Tests:` 汇总（failed/passed/
  skipped/todo）+ `● name`（过滤 Console）；Vitest `Tests` 汇总 + `FAIL path > ...`；
  Node v24 内置 spec `ℹ tests/pass/fail/skipped` + `✖ name (duration)`（重复去重）
  及 TAP `#` 计数 + `not ok N - name`。无匹配 → null，继续 generic hints/原日志；
  不改 run_check 命令执行/exit code/attempts/timeout/background/工具 description/
  schema/prompt（R1 固定 token +0）。
- **证据**：unit 样例来自真实捕获 Node v24.21.0（spec/TAP）、Jest 30.5.2、
  Vitest 5.1.2 输出；真实自动 `run_check` Node fixture (`node --test`) 通过并
  evidence 断言 `test_summary: node-test failed=1 passed=1 skipped=0` /
  `failed_tests: adds wrong`；ignored `.local/lh33_tools` 临时 npm 安装的 Jest/
  Vitest 经临时 `.local/probe_test_summary_node.dart` 真实 run_check 输出：
  `test_summary: jest failed=1 passed=1 skipped=0`, `failed_tests: adds wrong`；
  `test_summary: vitest failed=1 passed=1 skipped=0`, `failed_tests:
  math.test.js > math > adds wrong`。临时工具未进入仓库依赖/第三方声明。
- **全量门禁**：**225 测试**（domain38/contracts2/adapters141/UI26/app18）、格式
  **119** 文件0待改、架构 **62** 文件0违规、`flutter analyze`无问题、
  `flutter build windows` Release成功；无模型调用0 tokens、无新 pub 依赖/许可
  变化；本地提交未 push/tag。
- **未验证/限制**：仅 default reporter 的 Jest/Vitest/Node spec/TAP；自定义
  reporter/JSON/JUnit、本地化或特殊格式不保证；Jest 多项目只取最后 `Tests:`；
  `● Test suite failed to run` 等非具体测试名可能进 failed_tests；Vitest 失败名
  含 path>suite>test；只取最后 attempt；解析失败不推断 pass/fail。Jest/Vitest
  真实验证依赖 ignored 临时安装（手动探针），Node 内置是自动真实测试。
- **本地提交（未 push/tag）**：`4d99679` — `feat: summarize Node Jest and Vitest
  test failures`；本卡收尾文档另见随后 `docs: close LH-33 ...` 提交。
