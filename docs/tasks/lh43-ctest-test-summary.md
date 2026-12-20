# LH-43 编程助手长程任务卡：CTest 结构化测试摘要

> 状态：**已完成（2026-12-20）**。承接 LH-42（CTest 发现/filter）与既有
> test_summary 机制；用户授权长程目标自动排期。本卡把真实 CTest console 输出
> 纳入 test_summary，不修改执行/过滤/重试。

## 1. 目标

1. `parseTestFailureSummary` 增 `ctest-test` → `_parseCTest`（仍仅 kind==test）。
2. 计数：取 `N% tests passed, F tests failed out of T` 的 F/T；`***Skipped` 状态行
   计 skipped；passed=T-F-skipped（负值截0）；若总结行缺失但状态行存在可用状态
   计数回退；无计数/名字 → null。
3. 失败名：优先 `The following tests FAILED:` 段落里的 `序号 - name (status)`
   行，回退状态行 `***Failed` / `***Not Run`；去重/规范空白/≤20/裁剪240。
4. **证据/收尾**：unit 用 LH-42 真实 CTest pass/fail/mixed 样本断言 passed/failed/
   name；ignored `.local/probe_lh40_jvm.dart` 真实 run_check 验证 pass/fail/mixed
   summary；全量门禁文档。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-43.1 | CTest parser + route | pass/fail/mixed 计数正确；失败名 adds_wrong；无 CTest 输出 null | **已完成** |
| LH-43.2 | 真实证据 | 真 run_check：adds_ok$ PASS summary failed0 passed1；adds_wrong$ FAIL failed1 passed0；adds_ failed1 passed1；证据/name 正确 | **已完成** |
| LH-43.3 | 收尾 | 任务卡/quality/README/AGENTS/roadmap/architecture、全量门禁、本地 commit、干净树 | **已完成** |

## 3. 明确不做

- 不改 run_check/test_filter/attempts/background/exit/hints；不新增工具/
  schema/description/依赖/ADR；不实现 CTest JSON/自定义 reporter。
- 不把 `***Skipped` 当失败；不改 `The following tests FAILED` 原文；其它
  CTest 版本/平台输出尽量保守，不识别返回 null。

## 4. 成本/风险/回滚

- 仅 parser+测试/文档；无新库文件/依赖；R1 固定模型输入不变，仅既有
  test_summary/failed_tests 输出。
- 风险：只针对实测 CTest console；Not Run 计入 failed；doctest/gtest/Catch 等
  其它 CTest 测试驱动的失败行在 summary 段仍可用，但正文未特殊解析；回滚 revert
  feature commit；ignored fixture 不提交。

## 5. 交付结果

- **已落地**：`test_failure_parser.dart` 增 `ctest-test` → `_parseCTest`：
  总结行 `N% tests passed, F tests failed out of T` 取 F/T；`***Skipped` 状态行
  计 skipped；passed=T-F-skipped（截0）；状态行可作计数回退；失败名优先
  `The following tests FAILED:` 后的 `序号 - name (status)` 行，回退
  `***Failed`/`***Not Run` 状态行；去重/规范空白/≤20/裁剪240；无 CTest 输出
  null。无新工具/依赖/schema/description/ADR。
- **证据**：unit 真实 CTest pass/fail/mixed 样本 + error null，无新增测试函数→
  **232 测试**（domain38/contracts2/adapters148/UI26/app18；格式120、架构62、
  analyze/Windows Release通过；0模型调用、无新pub依赖/许可）。ignored
  `.local/lh42_probe/cpp` + `.local/probe_lh40_jvm.dart` 真实 run_check：
  `adds_ok$` PASS/exit0/98ms/summary `ctest-test failed=0 passed=1 skipped=0`；
  `adds_wrong$` FAIL/exit8/112ms/summary failed1 passed0 skipped0/failed_tests
  `adds_wrong`；`adds_`（命中 both）FAIL/exit8/130ms/summary failed1 passed1
  skipped0/failed_tests `adds_wrong`。
- **限制/未验证**：只解析 CTest 默认 console；总结行假设单次运行；`***Not Run`
  计入 failed；`***Skipped` 按状态行推断；gtest/doctest/Catch 失败正文不单独
  解析；其它版本/平台/generator 未测。
- **本地提交（未 push/tag）**：`14609e0` — `feat: summarize CTest results in
  run_check evidence`；本卡收尾文档另见随后 `docs: close LH-43 ...` 提交。
