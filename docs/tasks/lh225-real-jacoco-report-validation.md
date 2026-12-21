# LH-225 编程助手长程任务卡：真实 JaCoCo 0.8.13 报告验证与 fixture 回归

> 状态：**已完成（2026-12-21）**。用本机 Zulu Java 25.0.4.1 + 官方 JaCoCo
> 0.8.13 runtime agent/CLI nodeps（仅临时下载到系统 temp，未入库依赖）生成
> 真实 exec/XML/HTML 报告，确认真实 XML 经 `coverage_summary` 得到与 JaCoCo
> 聚合 counter 一致的行/分支计数与 uncovered lines；保存脱敏 sessioninfo 后
> 的真实 XML 作为永久 fixture 回归。

## 1. 真实工具证据

- 来源：Maven Central 官方 `org.jacoco:org.jacoco.agent:0.8.13:runtime` 与
  `org.jacoco:org.jacoco.cli:0.8.13:nodeps` jar；
  `https://repo1.maven.org/maven2/org/jacoco/org.jacoco.agent/0.8.13/org.jacoco.agent-0.8.13-runtime.jar`
  与
  `https://repo1.maven.org/maven2/org/jacoco/org.jacoco.cli/0.8.13/org.jacoco.cli-0.8.13-nodeps.jar`。
  仅作为临时验证工具，未加入 pubspec/repo 二进制/运行时。Java 为
  `/c/Program Files/Zulu/zulu-25/bin/java`（OpenJDK 25.0.4.1 LTS）。
- 临时 Java `com.example.Calculator`：`classify(int)` 两个 if（n<0、n==0），
  main 仅调用 classify(-4)、classify(0)；结果运行输出 `-1`、`0`，未走正数
  分支。javac -g 编译，`java -javaagent:...runtime.jar=destfile=...exec,output=file,includes=com.example.*`
  采集，再由 `java -jar ...nodeps.jar report ... --classfiles ... --sourcefiles
  ... --xml ... --html ...` 生成真实报告（XML 2762 bytes，exec 73 bytes，HTML
  目录存在）。在 MSYS `/tmp` 路径上 Java 启动曾因不识别 `/tmp` 失败；改用
  `cygpath -m` 的 Windows 临时路径后正常，无产品问题。
- 真实 XML（不是手写 fixture）：XML declaration 与标准
  `<!DOCTYPE report PUBLIC "-//JACOCO//DTD Report 1.1//EN" "report.dtd">`
  同一行、`<report name="JaCoCo Coverage Report"><sessioninfo .../>`、package
  `com/example`、class `com/example/Calculator` 内 method/counter 嵌套、sourcefile
  `Calculator.java` line nr=3(mi3/ci0),5(ci2,cb2),6,8(mb1,cb1),9,11(mi2/ci0),
  15,16,17 与 LINE missed2 covered7/BRANCH missed1 covered3 聚合 counter。
- 工具结果：`coverage_summary` 真实只读路径输出 JaCoCo XML summary、files1、
  `line coverage: 7/9 (77.8%)`、`branch coverage: 3/4 (75.0%)`、
  `- com/example/Calculator.java: lines 7/9 (77.8%), branches 3/4 (75.0%);
  uncovered_lines=3,11`；与 JaCoCo 自身 LINE/BRANCH 聚合计数一致，报告 bytes/sha
  前后一致。

## 2. 固化测试与边界

- 新增 fixture `packages/slh_adapters/test/fixtures/jacoco_0_8_13_calculator.xml`：
  从真实输出复制，仅将 volatile `<sessioninfo id/start/dump>` 替换为固定
  `generated-local/1797871296/1797871297`；class/method/line/counter/DOCTYPE
  等真实内容不改，2757 bytes。
- `coverage_summary_test.dart` 新增 real-report test（读 fixture 断言存在、
  写 temp workspace、hash/bytes/计数/路径/uncovered_lines 严格断言）；
  adapters299→**300**，总485→**486**；format182/arch94 不变（fixture 非 Dart）。
- 临时 JaCoCo jar、Java class、exec/XML/HTML 已在系统 temp 清理；测试不联网、
  不需 Java/JaCoCo，不修改生产代码/schema/依赖。

## 3. 限制、成本、回滚

- 限制：仅一个小型 Java 类/一次 local agent dump；不代表多包/多源目录/大型报告；
  只覆盖 sourcefile line 推导，不声称验证 JaCoCo 全功能/其他版本；仅 Windows
  实测。真实 HTML/exec 内容不交付，仅 XML fixture 作回归。
- 回滚：移除 fixture/test/文档即回 LH-224；无依赖/schema/存储迁移。

## 4. 验证与提交

- 定向：fixture 从真实 JaCoCo XML 脱敏复制（2757 bytes）；新 real-report
  回归 1/1 通过（lines7/9、branch3/4、uncovered_lines=3,11、hash/bytes）。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture94
  文件0违规、`flutter analyze` 无问题、format182 文件0改；domain87、contracts2、
  adapters300、UI38、app59，总计 **486** 测试；Windows Release 成功（6.1s）。
- 本地提交（未 push/tag）：`952985b` —
  `test: validate coverage summary with a real JaCoCo report`；随后 docs 收尾提交。
