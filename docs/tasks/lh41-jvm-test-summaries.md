# LH-41 编程助手长程任务卡：Maven / Gradle 结构化测试摘要

> 状态：**已完成（2026-12-20）**。承接 LH-40 真实工具输出、LH-32/36 test_summary
> 机制；用户授权长程目标自动排期。本卡把 Maven/Gradle 的失败计数与失败测试名纳入
> 既有 `test_summary`，不修改执行/过滤/重试。

## 1. 目标

1. `parseTestFailureSummary` 增 `maven-test` → `_parseMavenTest`、`gradle-test` →
   `_parseGradleTest`（仍仅 kind==test）。
2. Maven：取最后的 `Tests run: T, Failures: F, Errors: E, Skipped: S` 汇总；
   failed=F+E、passed=T-failed-S（不 <0）；失败名取
   `name -- Time elapsed: ... <<< FAILURE!/ERROR!`，回退 `[ERROR]   Name:line ...`;
   无计数/名字（例如 `mvn -q` 成功只有 warnings）→ null。
3. Gradle：解析 `Suite > method() FAILED` → `Suite.method`，解析
   `N tests completed, F failed[, S skipped]` → failed/passed/skipped；禁止
   `\s` 跨行误把 `> Task :testClasses UP-TO-DATE` 拼入失败名；无计数/名字
   （如 `BUILD SUCCESSFUL`）→ null。
4. **证据/收尾**：unit 使用 LH-40 真实 Maven 3.9.11/Gradle 9.9.4 输出样本，断言
   counts/names/pass-only null；ignored 真 run_check（`.local/probe_lh40_jvm.dart`）
   验证 filter 失败摘要/多测试计数/正常 pass-only null；全量门禁文档。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-41.1 | Maven parser | 真实失败样本 summary failed1 passed0/1、name demo.MathTest.addsWrong；pass-only null | **已完成** |
| LH-41.2 | Gradle parser | 真实失败样本 summary failed1 passed0/1、name MathTest.addsWrong；task 行不误匹配；pass-only null | **已完成** |
| LH-41.3 | 真实/自动证据 | unit 断言；真实 run_check 4+ 种过滤输出摘要与失败名 | **已完成** |
| LH-41.4 | 收尾 | 任务卡/quality/README/AGENTS/roadmap/architecture、全量门禁、本地 commit、干净树 | **已完成** |

## 3. 明确不做

- 不改 run_check/test_filter/attempts/background/exit/hints 机制；不新增工具/
  schema/description/依赖/ADR；不实现 Maven/Gradle pass-only 的计数猜测。
- 不处理多模块聚合/自定义 reporter/其他语言输出；只解析实测默认 console 输出。

## 4. 成本/风险/回滚

- 仅 `test_failure_parser.dart` + 测试/文档；无新库文件/依赖；R1 固定模型可见
  输入不变（只复用既有 test_summary/failed_tests 输出）。
- 风险：Maven 多类/多模块汇总、Gradle 参数化/嵌套测试名格式未全覆盖；解析失败
  返回 null 不推断通过。回滚 revert feature commit；真实工具/fixture 保持 ignored。

## 5. 交付结果

- **已落地**：`test_failure_parser.dart` 增 `maven-test`/`gradle-test` 路由。
  Maven：取最后 `Tests run: T, Failures: F, Errors: E, Skipped: S`；failed=F+E，
  passed=T-failed-S（截0）；失败名取 `name -- Time elapsed ... <<< FAILURE!/ERROR!`
  行，回退 `[ERROR]   Name:line ...`；pass-only warnings→null。Gradle：解析
  `Suite > method() FAILED` → `Suite.method`（去末尾 `()`），`N tests completed,
  F failed[,S skipped]`；pass-only `BUILD SUCCESSFUL`→null。修复 Gradle 正则跨行
  把 `> Task :testClasses UP-TO-DATE` 拼入失败名，改为同行 `[ \t]` 分隔并在
  unit 样本加入 task 行。无新工具/依赖/schema/description/ADR。
- **证据**：unit 真实 Maven/Gradle 样本 + 多测试样本（failed1 passed1）+
  pass-only null，无新增测试函数→**231 测试**（domain38/contracts2/adapters147/
  UI26/app18；格式120、架构62、analyze/Windows Release通过；0模型调用、无新pub
  依赖/许可）。ignored `.local/probe_lh40_jvm.dart` 真实 run_check：
  - Maven `MathTest#addsOk` PASS/1751ms/无 test_summary；`MathTest#addsWrong`
    FAIL/1750ms/summary `maven-test failed=1 passed=0 skipped=0`/
    `failed_tests: demo.MathTest.addsWrong`；`MathTest#*` FAIL/1746ms/summary
    failed1 passed1 skipped0/同 name。
  - Gradle `MathTest.addsOk` PASS/3134ms/无 test_summary；`MathTest.addsWrong`
    FAIL/3223ms（修后）/summary `gradle-test failed=1 passed=0 skipped=0`/
    `failed_tests: MathTest.addsWrong`；`MathTest` FAIL/3178ms/summary failed1
    passed1 skipped0/同 name。临时工具/fixture 未入库，结束已 `gradle --stop`。
- **限制/未验证**：Maven -q 成功与 Gradle 默认成功不打印计数→summary null；
  Maven 只取最后汇总行、多模块聚合未验证；Errors 并入 failed；Gradle 参数化/
  嵌套显示名仅保守规范化；只实测 Maven 3.9.11/Gradle 9.9.4 默认 console 输出/
  Windows，其它结构/reporters/平台未测。
- **本地提交（未 push/tag）**：`a53db7f` — `feat: summarize Maven and Gradle test
  failures`；本卡收尾文档另见随后 `docs: close LH-41 ...` 提交。
