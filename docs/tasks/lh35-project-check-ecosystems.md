# LH-35 编程助手长程任务卡：更多项目检查生态发现

> 状态：**已完成（2026-12-20）**。承接 LH-34/project_checks 基线；用户授权长程
> 目标自动排期。本卡把项目检查发现从 Dart/Node/Python/Rust/Go 扩展到 .NET、
> Maven、Gradle；只做真实 manifest 发现，不自动安装工具/不改执行语义。

## 1. 目标

1. **.NET**：工作区根存在 `.sln`/`.csproj`/`.fsproj`/`.vbproj` 文件时发现
   `dotnet-test [test]`，command `dotnet test`，source 为按名排序的首个根项目/
   解决方案文件名；只列文件（不跟随目录/链接）。
2. **Maven**：根 `pom.xml` → `maven-test [test]`，command `mvn -q test`，source
   `pom.xml`。
3. **Gradle**：根 `build.gradle.kts`（优先）或 `build.gradle` → `gradle-test
   [test]`；有 `gradlew` 用 `./gradlew test`，仅 `gradlew.bat` 用
   `./gradlew.bat test`，都无则 `gradle test`；source 标注 manifest + wrapper。
   只在解析根 manifest 存在时发现；命令字符串/参数不含用户输入。
4. **证据/收尾**：项目发现测试新增独立用例覆盖 .NET/Maven/Gradle、wrapper 优先级
   与 bat fallback；真实 `dotnet test` 临时 xUnit 项目经 `run_check dotnet-test`
   验证（restore 后 exit FAIL、generic hints）；Maven/Gradle 未安装只做发现/
   单元测试；全量门禁文档。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-35.1 | discovery 扩展 | .NET/Maven/Gradle 根 manifest 显示稳定 id/command/source；wrapper 优先/gradle bare/bat fallback | **已完成** |
| LH-35.2 | description/测试 | project_checks description 更新；新发现用例 + 既有所有测试保持 | **已完成** |
| LH-35.3 | 真实证据 | dotnet SDK 11.0.101 临时 xUnit 项目真实 run_check FAIL; Maven/Gradle 未装如实标注 | **已完成** |
| LH-35.4 | 收尾 | 任务卡/quality/README/AGENTS/roadmap/architecture、全量门禁、本地 commit、干净树 | **已完成** |

## 3. 明确不做

- 不安装 Maven/Gradle/Java 构建工具；不实际执行未安装的 Maven/Gradle 命令；
  不修改 run_check 执行/超时/后台语义或 project_checks 输出格式。
- 不新增 dotnet/Maven/Gradle test_filter 支持或 dotnet 输出结构化解析（它们不在
  LH-34 四个内置 test filter / LH-32 四语言 summary 范围；后续另立）。
- 不做递归多项目/多模块发现、构建/覆盖率、.NET 多 target 汇总或 Maven settings/
  Gradle daemon 控制；只读根目录 manifest。

## 4. 成本/风险/回滚

- R1：仅 `project_checks` description 330→351 字符（+21）；无新工具/依赖/权限/
  prompt 资产/ADR。只新增少量 File.existsSync 与一次根目录 listSync（无递归）。
- 风险：Maven/Gradle/Java 工具缺失时 run_check 会真实失败（不伪造 PASS）；
  Gradle wrapper 脚本存在但不可执行时按真实 exit 返回；dotnet 输出可能本地化
  （实测中文），当前只走 generic hints/test_summary 可能 null。回滚 revert feature
  commit，旧五生态发现保持。

## 5. 交付结果

- **已落地**：`_discoverProjectChecks` 新增：
  - 根 `.sln`/`.csproj`/`.fsproj`/`.vbproj`（Dir.listSync followLinks=false 的
    File）→ `dotnet-test`，`dotnet test`，source 为排序首文件名；
  - 根 `pom.xml` → `maven-test`，`mvn -q test`；
  - 根 `build.gradle.kts` 优先/`build.gradle` → `gradle-test`；有 `gradlew` 用
    `./gradlew test`，仅 `gradlew.bat` 用 `./gradlew.bat test`，否则 `gradle test`；
    source 附 wrapper。
  仅更新 `project_checks` description 330→351 字符（+21）；无新工具/依赖/ADR；
  不改 run_check/过滤/摘要。
- **证据**：`project_checks_test.dart` 新增 1 测试（→**228 测试**，
  domain38/contracts2/adapters144/UI26/app18；格式120、架构62、analyze/Windows
  Release 通过；无模型调用0 tokens、无新 pub 依赖/许可）：
  断言 Demo.sln/mvn/pom/gradle kts 直接发现；写 gradlew 后 → `./gradlew test`；
  独立 bat-only workspace → `./gradlew.bat test`。
  真实 .NET 探针（ignored `.local/lh35_probe/dotnet/SlhProbe`，dotnet SDK
  11.0.101 xUnit AddsOk+AddsWrong）经 `.local/probe_dotnet_check.dart`：发现
  `dotnet-test [test]: \`dotnet test\` (source: SlhProbe.csproj)`；run_check FAIL
  exit1 2018ms，failure_hints `Expected: 3 | Actual: 2`（真实失败）。
- **未验证/限制**：Maven/Gradle 本机未安装，仅 discovery/wrapper unit 验证，
  未真实执行/下载依赖；dotnet 输出本地化中文，没有 test_summary（仍 generic
  hints）；新三生态不支持 test_filter；只识别根 manifest，不递归多模块；其他
  平台/未装工具未验证。
- **本地提交（未 push/tag）**：`7d4fbeb` — `feat: discover dotnet maven and
  gradle checks`；本卡收尾文档另见随后 `docs: close LH-35 ...` 提交。
