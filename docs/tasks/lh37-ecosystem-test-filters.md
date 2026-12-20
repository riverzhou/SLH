# LH-37 编程助手长程任务卡：.NET / Maven / Gradle 的 test_filter

> 状态：**已完成（2026-12-20）**。承接 LH-34（test_filter）与 LH-35（新生态
> 发现）；用户授权长程目标自动排期。本卡让新三生态也能从失败摘要做局部重跑。

## 1. 目标

1. `_commandWithTestFilter` 扩展：
   - `dotnet-test` → `dotnet test --filter <quoted>`；
   - `maven-test` → `mvn -q test -Dtest=<quoted>`（粘在属性名后由 shell 单引号
     保护值整体）；
   - `gradle-test` → `<gradle/gradlew> test --tests <quoted>`（含 wrapper 形式）。
   仍只支持 kind=test 的已知内置 id；Node/自定义 check 继续 unsupported error；
   filter 仍 trim 非空≤300/拒绝控制字符/单引号 argv。
2. run_check description 列出新生态 filter 与 7 个受支持 id；错误信息列出全部
   7 个。evidence `executed_command`/`test_filter` 沿用 LH-34 的字段。
3. **证据**：真实 dotnet SDK 11.0.101 临时 xUnit 项目经 run_check：
   AddsOk filter → PASS exit0/test_summary failed0 passed1；
   AddsWrong filter → FAIL exit1/failed_tests AddsWrong；中文 locale parser 仍
   由前卡覆盖。Maven/Gradle 本机缺失时经真实 run_check 验证实际构造命令/evidence
   （命令 not found 为真实失败，不等于过滤语义通过）；自动测试新增对应 wiring 用例。
4. 全量门禁、文档、本地 commit、工作树干净。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-37.1 | filter 分支/描述/错误 | 三个新 id 正确命令；7 列表更新；单引号/旧四个保持 | **已完成** |
| LH-37.2 | 自动测试 | Maven/Gradle missing-tool run_check 记录 executed_command/test_filter；旧测试保持（+1） | **已完成** |
| LH-37.3 | 真实 dotnet | AddsOk PASS failed0 passed1；AddsWrong FAIL failed_tests；evidence command 正确 | **已完成** |
| LH-37.4 | 收尾 | 任务卡/quality/README/AGENTS/roadmap/architecture、全量门禁、本地 commit、干净树 | **已完成** |

## 3. 明确不做

- 不安装 Maven/Gradle，不声称其真实 filter 执行/Surefire/Gradle 多模块语义通过；
  只验证命令构造/证据与真实 dotnet。
- 不支持 Node/Jest/Vitest 的 test_filter；不改变默认 run_check 无 filter 行为/
  摘要解析/超时/后台/attempts；不新增工具/依赖/ADR。

## 4. 成本/风险/回滚

- R1：run_check description 618→700 字符（+82）+既有 filter 参数值；不新增 schema
  字段。风险：Maven/Gradle 的 filter 语法由工具自身解释，实际匹配需后续安装验证；
  单引号安全沿用已测 `_bashSingleQuote`。回滚 revert feature commit。

## 5. 交付结果

- **已落地**：`_commandWithTestFilter` 在原四个基础上：
  `dotnet-test → dotnet test --filter <q>`、
  `maven-test → mvn -q test -Dtest=<q>`、
  `gradle-test → <gradle/gradlew> test --tests <q>`；不支持的 Node/自定义仍 error，
  错误文案列全7个 id。run_check description 618→700 字符（+82）；不改 schema/
  filter 校验/单引号转义/evidence 字段/摘要/超时/后台/attempts。
- **自动测试**：`run_check_filter_test.dart` 新增1测试→**229 测试**
  （domain38/contracts2/adapters145/UI26/app18；格式120、架构62、analyze/Windows
  Release 通过；无模型调用0 tokens、无新 pub 依赖/许可）。本机 mvn/gradle 缺失；
  真实 run_check 记录 Maven/Gradle executed_command 分别为
  `mvn -q test -Dtest='Example Test'`、`gradle test --tests 'Example Test'`，
  保留原 command/test_filter，命令缺失导致真实 isError（不声称过滤语义通过）。
  若 mvn/gradle 存在，对应 missing-tool wiring 条件跳过。
- **真实 dotnet**：ignored `.local/lh35_probe/dotnet/SlhProbe` 经
  `.local/probe_dotnet_filter.dart`（英文 locale）：filter
  `FullyQualifiedName=SlhProbe.UnitTest1.AddsOk` → PASS、exit0、1322ms、
  `test_summary: dotnet-test failed=0 passed=1 skipped=0`，命令
  `dotnet test --filter 'FullyQualifiedName=SlhProbe.UnitTest1.AddsOk'`；
  `...AddsWrong` → FAIL、exit1、1734ms、summary failed1 passed0 skipped0、
  `failed_tests: SlhProbe.UnitTest1.AddsWrong`。
- **限制/未验证**：Maven/Gradle 未安装，仅命令构造/evidence；未真实跑 Surefire/
  Gradle --tests/多模块/wrapper 过滤；Node/Jest/Vitest 仍不支持 test_filter；
  其它平台未测。
- **本地提交（未 push/tag）**：`1200415` — `feat: extend test filters to dotnet
  maven and gradle`；本卡收尾文档另见随后 `docs: close LH-37 ...` 提交。
