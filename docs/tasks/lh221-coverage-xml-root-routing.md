# LH-221 编程助手长程任务卡：coverage_summary XML 按真实根元素路由

> 状态：**已完成（2026-12-21）**。修正 LH-219 路由用原始文本
> `RegExp('<report\\b')` 的误判：XML 注释/元数据出现 `<report` 时可能把
> Cobertura 报告路由到 JaCoCo。改为跳过 BOM/空白/prolog/注释/DOCTYPE 后读取
> 真实第一个根元素名；`report` → JaCoCo，其余走既有 Cobertura 路径。

## 1. 目标与范围

- `workspace_read_only_tools.dart` 新 helper `_coverageXmlRootName(text)`：
  跳过前后空白、`<?...?>`、`<!--...-->`、带引号/内部子集的 DOCTYPE 直到根
  `<name`；读取第一个 XML 名称（不完整/非元素返回 null）；不解析实体或不打开
  文件。`coverage_summary` 的 XML 分支改 `if (_coverageXmlRootName(text) ==
  'report')` 才调用 `parseJacocoXml`，否则仍走既有 `parseCoberturaXml`。
  既有 invalid DOCTYPE 测试仍由对应 parser 给出受控错误；Cobertura/JaCoCo
  内容解析、大小/路径/只读/输出边界不变。
- 非目标：不改变 JaCoCo/Cobertura parser、不改输出/schema/依赖/工具，不新增
  格式；仅修正路由判定。

## 2. 测试与真实证据

- `coverage_summary_test.dart` +1（adapters294→295，总480→**481**）：
  1) Cobertura `coverage.xml` 带 XML declaration + 注释
     `<!-- decoy <report name="not-the-root"></report> -->` + `<coverage>` 根
     → isError=false、Cobertura XML summary/format、含 lib/a.py、无 Invalid
     JaCoCo；旧路由会误入 JaCoCo。
  2) JaCoCo `jacoco.xml` 带 UTF-8 BOM + XML declaration + 标准 DOCTYPE + 注释
     `<!-- <coverage><class filename="decoy.py"/></coverage> -->` + `<report>`
     根（package p/A.java 一行 covered）→ isError=false、JaCoCo XML summary/
     format jacoco XML/files1、含 `- p/A.java: lines 1/1 (100.0%)`、无 Invalid
     Cobertura；两文件原 decoy 内容仍在（只读）。
- 回归：既有 JaCoCo 6 个畸形反例仍通过；`dart format`/`dart analyze` 修改文件
  无问题。

## 3. 成本、限制、回滚

- 成本：只在 XML coverage 路径中扫描根元素（线性、输入已有8MiB上限）；无新
  依赖/存储/prompt/权限/后台/文件写入/工具。
- 限制：根路由不是完整 XML parser（只用于选 parser，随后对应 parser 仍做
  严格校验/拒绝）；处理标准 XML 注释/prolog/DOCTYPE/引号/内部子集，不处理
  根前的元素级结构（非合法 XML）；仅 Windows 实测。
- 回滚：移除 helper/改回原 `<report` 正则/移除该测试与文档即回 LH-220；无依赖/
  schema/存储迁移。

## 4. 验证与提交

- 定向：修改文件 `dart format`/`dart analyze` 无问题；新根路由回归1/1、既有
  JaCoCo 畸形反例1/1通过。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture93
  文件0违规、`flutter analyze` 无问题、format181 文件0改；domain87、contracts2、
  adapters295、UI38、app59，总计 **481** 测试；Windows Release 成功（52.8s）。
- 本地提交（未 push/tag）：`67b00bc` —
  `fix: route XML coverage reports by their real root element`；随后 docs 收尾提交。
