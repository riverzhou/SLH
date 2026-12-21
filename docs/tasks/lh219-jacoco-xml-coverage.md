# LH-219 编程助手长程任务卡：coverage_summary 只读 JaCoCo XML

> 状态：**已完成（2026-12-21）**。新无依赖 JaCoCo XML line/branch parser 接入
> 现有 `coverage_summary`：按 `<sourcefile><line>` 的 `nr/ci/mi/cb/mb` 计行/分支，
> 支持标准 JaCoCo DOCTYPE（不解析/不打开 DTD），保持只读、8MiB 上限与输出边界。

## 1. 目标与范围

- 新 `coverage_jacoco_xml.dart`：`JacocoCoverageSummary`/`JacocoFileCoverage`、
  `parseJacocoXml(text, workspaceRoot)`。安全扫描标准 XML prolog/注释/CDATA；
  仅接受标准 JaCoCo `report PUBLIC "-//JACOCO//DTD Report x.y//EN" "report.dtd"`
  DOCTYPE（只跳过声明，不解析 DTD/不读 report.dtd），其他 `<!...`/未知实体/
  重复属性/不匹配标签/超过64层嵌套 fail closed。按 `package name` +
  `sourcefile name` 组成展示路径；`<line>` 位 `ci/mi/cb/mb` 非负：
  ci>0 为已覆盖行、ci=0 为未覆盖（记 uncovered nr）；分支 found=cb+mb/hit=cb；
  重复 nr 拒绝；无 sourcefile 拒绝。不打开被引用源文件。
- `workspace_read_only_tools.dart` `coverage_summary` 在 XML 输入含 `<report\b`
  时路由 JaCoCo；沿用既有 `_canonicalExisting`/非 symlink file/8MiB/BOM/UTF-8/
  hash/只读检查，文件字节不改；输出 `JaCoCo XML coverage summary (read-only...)`、
  `format: jacoco XML`、files/total line/branch、按最差行覆盖率排序、
  max_files/未覆盖行最多12样例/截断说明/12000 字符输出，与 Cobertura 同形。
  Cobertura 路由/输出与既有格式不变；无新依赖/pubspec/工具/schema/prompt/
  权限/存储。
- 非目标：不运行 JaCoCo/测试/覆盖率工具、不解析 class/method 聚合 counter 来
  替代逐行计数、不读源文件/DTD、不做外部 XML 实体/DTD 解析、不保证所有
  JaCoCo/第三方变体；不新增 Java/Kotlin 执行或构建。

## 2. 测试与真实证据

- `coverage_summary_test.dart` 增2 tests：
  1) 合法标准 JaCoCo（XML declaration + 标准 DOCTYPE，`report name=demo`，
     `com/example/Foo.java` 3行：1行未覆盖、1行分支1/2、1行无分支；
     default package `Root.java` 1行未覆盖；class/aggregate counter 故意存在但
     不用）→ 输出 report/hash/format jacoco XML/files2/line coverage2/4
     (50.0%)/branch1/2(50.0%)、Root.java 最差且 uncovered_lines=1、
     com/example/Foo.java lines2/3 branches1/2 uncovered_lines=5、2 shown of2、
     输出≤12000；报告字节前后完全一致（hash 来自实际 bytes）。
  2) 6 个恶意/畸形 XML（非 JaCoCo DOCTYPE/line outside sourcefile/负 mi/负 mb/
     sourcefile 未闭合/未知 entity）均 isError=true 且 `Invalid JaCoCo XML report`
     含对应受控错误；测试不写被引用源文件、不执行 XML 内容。
- 只新增文件/测试；adapters292→294、总478→**480**；format180→181、
  arch92→93。

## 3. 成本、限制、回滚

- 成本：只在显式已有 XML 报告路径上解析≤8MiB 文本，线性扫描/内存有界；无
  Java/JaCoCo 依赖、无网络、无新命令/后台/文件写入。仅新增一个私有 parser
  library（arch 文件数+1）。
- 限制：只按 sourcefile line 字段推导，忽略 class/method/aggregate counter；
  若厂商报告缺失 line/包含源码内联不一致，可能显示与聚合不同，属于显式
  line-derived 结果；支持标准 JaCoCo DOCTYPE 但不加载 DTD，其他合法但非标准
  DOCTYPE 拒绝；未用真实 `jacocoagent`/`jacococli` 产出报告验证（通用真实
  structured XML fixture + 工具真实只读路径验证）；仅 Windows 实测。
- 回滚：移除 JaCoCo parser/路由/测试/文档即回 LH-218；无依赖/存储/schema 迁移。

## 4. 验证与提交

- 定向：新增 parser/route 文件 `dart format`/`dart analyze` 无问题；JaCoCo
  合法报告与6个畸形反例测试各1/1通过（初跑修正测试中一个本属合法的反例标签后
  通过；parser 的生产逻辑未因此弱化）。既有 Cobertura/XML 测试随套件通过。
- 全量（默认 env，未设 SLH_* gates/server 路径）：architecture93 文件0违规、
  `flutter analyze` 无问题、format181 文件0改；domain87、contracts2、UI38、
  app59、Windows Release（49.0s）通过。adapters 首次默认运行一个无关真实 UIA
  `desktop_send_key...` PageDown 用例未立即出现预期树节点失败；隔离复跑1s通过，
  随后默认完整复跑 **02:36 +294 passed**。总计 **480** 测试。
- 本地提交（未 push/tag）：`22ff37e` —
  `feat: summarize JaCoCo XML coverage reports read-only`；随后 docs 收尾提交。
