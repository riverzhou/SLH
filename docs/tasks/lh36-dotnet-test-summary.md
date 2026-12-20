# LH-36 编程助手长程任务卡：dotnet test 结构化摘要

> 状态：**已完成（2026-12-20）**。承接 LH-35（发现 dotnet-test）；用户授权长程
> 目标自动排期。本卡把 `test_failure_parser.dart` 的 test_summary 扩展到
> `dotnet-test`，支持实测的英文与中文本地化 xUnit 输出。

## 1. 目标

1. **路由**：`parseTestFailureSummary` 在 `checkKind==test` 且
   `checkId=='dotnet-test'` 时调用 `_parseDotnetTest`；其它 check 保持原路由/null。
2. **计数**：识别英文 `Failed:/Passed:/Skipped:` 与中文 `失败:/通过:/已跳过:`
   （半角/全角冒号）汇总行；从末行向前找同时含至少两个计数的行；返回
   failed/passed/skipped，pass-only 也得到 failed=0。
3. **失败名**：识别 `Failed <name> [N ms]` / `失败 <name> [N ms]` 行，以及
   `[xUnit.net ...] <name> [FAIL]` 行并去重；无计数/失败名（如 restore/build
   error）返回 null，不把无法识别当通过。
4. **证据/收尾**：unit 样例来自真实 dotnet SDK 11.0.101 的英文/中文输出（含
   AddsWrong）；真实 ignored `.local/lh35_probe/dotnet/SlhProbe` 经 run_check 默认
   locale 与 `DOTNET_CLI_UI_LANGUAGE=en VSLANG=1033` 分别得到
   `test_summary: dotnet-test failed=1 passed=1 skipped=0` /
   `failed_tests: SlhProbe.UnitTest1.AddsWrong`；全量门禁文档。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-36.1 | dotnet parser + route | en/zh 计数/失败名、xUnit FAIL 行、pass-only、build error null | **已完成** |
| LH-36.2 | 证据 | unit 真实样例；真实 run_check en+zh 输出/证据通过；旧测试保持 | **已完成** |
| LH-36.3 | 收尾 | 任务卡/quality/README/AGENTS/roadmap/architecture、全量门禁、本地 commit、干净树 | **已完成** |

## 3. 明确不做

- 不支持其他 .NET runners（MSTest/NUnit）的非 xUnit 行格式的特殊文案；不解析
  error message/stack trace 到 test_summary（仍靠原始日志/generic hints）。
- 不改变 run_check 执行/exit code/isError/timeout/background/test_filter；
  不新增工具/依赖/prompt/schema/description（R1 固定模型可见输入 +0）。
- 不把 dotnet 加入 test_filter 支持（仍仅 LH-34 四个内置 id）；不运行/修改用户
  真实解决方案；真实探针仅在 ignored `.local`。

## 4. 成本/风险/回滚

- 仅 `test_failure_parser.dart` + 测试/文档；无新依赖/库文件/架构数变化；R1 固定
  description/schema 未改，仅 run_check 输出多出已存在机制的 test_summary 行。
- 风险：dotnet 版本/本地化（仅实测英文/简体中文）或非 xUnit 格式不匹配 → null；
  只取最后汇总/最多20个名称；解析失败不推断 pass。回滚 revert feature commit。

## 5. 交付结果

- **已落地**：`test_failure_parser.dart` 新增 `dotnet-test` 路由与
  `_parseDotnetTest`：末行向前解析英文 `Failed:/Passed:/Skipped:` 与中文
  `失败:/通过:/已跳过:`（全/半角冒号）计数（≥2 个计数行）；失败名解析
  `Failed/失败 <name> [N ms]` 与 `[xUnit.net ...] <name> [FAIL]` 行并去重；
  pass-only 返回 failed0；无计数/失败名的 build/restore error → null。
  无新增工具/依赖/schema/description（R1 固定模型可见输入 +0）。
- **证据**：unit 真实中/英文输出样例来自 dotnet SDK 11.0.101（AddsWrong）：
  framework `dotnet-test`、failed_tests `SlhProbe.UnitTest1.AddsWrong`、
  failed1/passed1/skipped0；pass-only failed0/passed2；build error null。未新增
  测试函数（→**228 测试**，domain38/contracts2/adapters144/UI26/app18；格式120、
  架构62、analyze/Windows Release 通过；无模型调用0 tokens、无新 pub 依赖/许可）。
  真实 ignored `.local/lh35_probe/dotnet/SlhProbe` 经
  `.local/probe_dotnet_check.dart` 跑 run_check：默认中文 locale 输出
  `test_summary: dotnet-test failed=1 passed=1 skipped=0` /
  `failed_tests: SlhProbe.UnitTest1.AddsWrong`（exit1 1851ms）；
  `DOTNET_CLI_UI_LANGUAGE=en VSLANG=1033` 同 summary/name（exit1 1850ms）。
- **未验证/限制**：只支持实测的 en/zh xUnit 风格；MSTest/NUnit 其它格式/语言未
  验证；test_summary 不含 error message/stack trace（在原始日志/generic hints）；
  多 project/target 只取最后汇总行；dotnet-test 不支持 test_filter；其它平台未测。
- **本地提交（未 push/tag）**：`01ea125` — `feat: summarize dotnet test failures
  in English and Chinese`；本卡收尾文档另见随后 `docs: close LH-36 ...` 提交。
