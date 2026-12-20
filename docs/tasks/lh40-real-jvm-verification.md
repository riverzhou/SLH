# LH-40 编程助手长程任务卡：Maven / Gradle 真实执行验证

> 状态：**已完成（2026-12-20）**。承接 LH-35 发现、LH-37 test_filter；用户授权
> 长程目标自动排期。本卡只补齐之前 Maven/Gradle “未安装仅 missing-tool 验证”的
> 真实证据，不把临时工具或 fixture 入库。

## 1. 目标

1. 在 ignored `.local/lh40_tools` 安装真实 Apache Maven 3.9.11 与 Gradle（先用
   8.14.3，再按本机 Java 25 兼容性改用 9.9.4；只作验证，不作交付依赖）。
2. ignored `.local/lh40_probe/maven` / `gradle` 各建 JUnit 临时 fixture
   （MathTest：addsOk 通过、addsWrong 失败），用真实 `run_check`（Dart probe
   `.local/probe_lh40_jvm.dart`）经 PATH 运行：
   - maven-test filter `MathTest#addsOk` PASS / `addsWrong` FAIL；
   - gradle-test filter `MathTest.addsOk` PASS / `addsWrong` FAIL；
   - 命令/exit/耗时/摘要/hints 如实记录；若失败不伪造。
3. 若真实执行暴露代码 bug 则修复+回归；若只是 fixture/工具兼容性问题，
   记录并修正环境。无源码变动则保持既有全量基线。
4. 文档：任务卡、quality、README/AGENTS/roadmap/architecture；本地 commit；
   工作树干净。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-40.1 | 临时工具安装 | Maven 3.9.11 / Gradle 9.9.4 可执行，校验和/版本记录；只在 `.local` | **已完成** |
| LH-40.2 | Maven 真实 pass/fail | maven-test 发现；addsOk filter PASS、addsWrong FAIL；真实 exit/耗时 | **已完成** |
| LH-40.3 | Gradle 真实 pass/fail | gradle-test 发现；addsOk filter PASS、addsWrong FAIL；工具兼容性记录 | **已完成** |
| LH-40.4 | 收尾 | 文档、全量/静态门禁复核、本地 commit、干净树 | **已完成** |

## 3. 明确不做

- 不把 Maven/Gradle/JDK 下载物、`.m2`/`.gradle` 缓存、临时 fixture 或探针加入
  Git/交付；不新增仓库依赖或自动安装行为。
- 不修改 `project_checks`/`run_check`/test_filter 语义（除非真实执行发现 bug
  并另记录修复）；不新增 Maven/Gradle test_summary parser（新格式另立后续卡）。

## 4. 成本/风险/回滚

- 成本：仅 ignored `.local` 网络下载/缓存，约数百 MB；不占仓库/不提交。
- 风险：Maven Central/Gradle distribution 网络/版本兼容；Gradle 8.14.3 在
  Java 25 报 Unsupported class file major version 69，改 9.9.4；Gradle 9 测试
  需要 junit-platform-launcher fixture 依赖。真实执行失败按实际记录，不改
  工具结果伪造绿色。回滚仅 revert 文档 commit（无源码变更）。

## 5. 交付结果

- **真实工具（ignored `.local/lh40_tools`）**：Apache Maven 3.9.11（Java
  25.0.4.1）、Gradle 8.14.3 尝试后因 `Unsupported class file major version 69`
  改用 Gradle 9.9.4；`gradle-9.9.4-bin.zip` SHA-256
  `b2e9488498a2495d12f499d55c9a16fc48b1961ef051d384e13276e333de9f9b` 校验通过；
  Gradle 9 JUnit fixture 增 `junit-platform-launcher:1.11.4`。临时工具/fixture/
  缓存未入库，验证后已停止临时 Gradle daemon。
- **真实 run_check（ignored `.local/lh40_probe/{maven,gradle}` 的 JUnit
  MathTest addsOk/addsWrong，经 `.local/probe_lh40_jvm.dart` + 本次 PATH 注入）**：
  - Maven discovery `maven-test [test]: \`mvn -q test\` (source: pom.xml)`；
    filter `MathTest#addsOk` → PASS、exit0、1882ms、executed_command
    `mvn -q test -Dtest='MathTest#addsOk'`、test_filter 对应、hints none；
    filter `MathTest#addsWrong` → FAIL、exit1、2912ms、hints 含
    `AssertionFailedError: expected: <3> but was: <2>`（另有 Maven `[Help 1]`
    噪声）；未输出 test_summary（Maven parser 未实现）。
  - Gradle discovery `gradle-test [test]: \`gradle test\` (source: build.gradle)`；
    filter `MathTest.addsOk` → PASS、exit0、3199ms、executed_command
    `gradle test --tests 'MathTest.addsOk'`、hints none；filter
    `MathTest.addsWrong` → FAIL、exit1、3213ms、hints 含
    `MathTest > addsWrong() FAILED` / `AssertionFailedError at MathTest.java:15`；
    未输出 test_summary（Gradle parser 未实现）。
  - 无 filter 的直接 Maven/Gradle 真实运行均 exit1（2 tests, 1 failure）。
- **仓库变更**：本卡无源码/测试改动；既有基线仍为 LH-39 的 **231 测试**
  （domain38/contracts2/adapters147/UI26/app18）、格式120、架构62、Windows
  Release；仅 docs 收尾 commit。
- **未验证/限制**：wrapper `./gradlew`（仅裸 gradle）、多模块/多项目、Maven/
  Gradle structured test_summary、其它平台/JDK；真实工具不在 PATH 时仍按
  missing-tool 失败。
- **本地提交（未 push/tag）**：`cbb3657` — `docs: verify Maven and Gradle filters
  with real tools`；本卡收尾文档另见随后 `docs: close LH-40 ...` 提交。
