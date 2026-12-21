# LH-224 编程助手长程任务卡：JaCoCo/Clover BOM 与 max_files/输出边界回归

> 状态：**已完成（2026-12-21）**。本轮只补测试：把 JaCoCo、Clover 加入既有
> UTF-8 BOM 全格式回归；新增两种 XML coverage 的 3 文件 max_files=2 回归，
> 验证最差覆盖排序、截断说明/摘要、未选 file 不显示、输出≤12000、报告 bytes 不变。

## 1. 目标与证据

- 既有 `coverage_summary accepts UTF-8 BOM on every supported report format`
  只含 LCOV/Go/Python/Istanbul/Cobertura；本轮在其 cases 增加：
  - JaCoCo BOM + XML declaration + 标准 JaCoCo DOCTYPE + sourcefile p/A.java
    1行 covered → 期望 `JaCoCo XML coverage summary`、原 bytes 不变；
  - Clover BOM + coverage/project/file(name a.php)/stmt count1 + metrics 0/0 →
    期望 `Clover XML coverage summary`、原 bytes 不变。
- 新测试 `coverage_summary applies max_files and bounded output to JaCoCo and
  Clover`：同一 temp root 写两报告各3文件（最差0/1、中间1/2、最好2/2），
  `max_files:2` 调用；断言 isError=false、files3、`showing 2 of 3:`、
  `Truncated: file budget 2 reached`、`Summary: 2 shown of 3 coverage files`、
  不包含被截掉的 `b/Best.`、输出≤12000、报告 bytes 前后一致；通过现有纯
  read-only tool 真路径，无需外部服务。
- 未改生产代码/工具 schema/依赖/权限/存储；仅回归已有边界行为。

## 2. 成本、限制、回滚

- 成本：仅 test/文档，无新依赖/后台/IO 产品行为。
- 限制：fixture 级 XML（无真实 JaCoCo/Clover 工具产出）；不是所有 max_files
  边界（1/100/超长错误文案）穷举；仅 Windows 实测。
- 回滚：移除新增 cases/test/文档即回 LH-223；无 schema/依赖/存储迁移。

## 3. 验证与提交

- 定向：coverage_summary_test.dart `dart format`/`dart analyze` 无问题；BOM 全格式
  回归与新 max_files 边界回归各1/1通过。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture94
  文件0违规、`flutter analyze` 无问题、format182 文件0改；domain87、contracts2、
  adapters299、UI38、app59，总计 **485** 测试；Windows Release 成功（4.9s）。
- 本地提交（未 push/tag）：`34f2254` —
  `test: cover JaCoCo and Clover XML coverage boundaries`；随后 docs 收尾提交。
