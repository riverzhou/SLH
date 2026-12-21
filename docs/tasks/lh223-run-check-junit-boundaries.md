# LH-223 编程助手长程任务卡：run_check JUnit XML 路径边界回归

> 状态：**已完成（2026-12-21）**。本轮仅测试补充（无生产代码改动）：验证
> LH-218 的 `junit_xml_path` 在越界路径、过大报告、畸形 XML 时只报受控
> unavailable 且不伪造/泄露摘要；UTF-8 BOM 有效报告正常识别，evidence 标记正确。

## 1. 证据与设计

- LH-218 的实现已对 `junit_xml_path` 做 `_canonicalExisting` containment/
  symlink 检查、声明/实际字节≤1MiB、UTF-8 解码、parser 控制错误；缺失报告已有
  集成测试，但未覆盖越界/超大/畸形/BOM 边界。本轮补真实 bash run_check 回归，
  不改生产代码或业务语义。
- 测试 fixture（temp base/workspace）：
  - `../outside.xml` 在 workspace 外写有效 `<testsuite><testcase classname=
    "secret" name="outside"/></testsuite>`；`junit_xml_path:'../outside.xml'`
    必须输出 `junit_xml: unavailable`、不含 `secret`/`test_summary:`，evidence
    `junit_xml_error` 含 `outside the workspace`、无 `test_summary_source`；
    外部文件内容仍在（未被修改/读取进摘要）。
  - `large.xml` 1MiB+1 字节（`maxJUnitXmlReportBytes+1`）→ unavailable 含
    `JUnit XML report is too large`，evidence 有 `junit_xml_error`、无 source。
  - `malformed.xml` `<testsuite><testcase name="broken">` → unavailable 含
    `Invalid JUnit XML report`，evidence 无 `test_summary`/source。
  - `bom.xml` 以 `\ufeff` 开头、单 testcase → isError=false、
    `test_summary: junit-xml failed=0 passed=1 skipped=0`，evidence
    `test_summary_source:junit_xml`/`junit_xml_path:bom.xml`/test_summary map。
  - 所有调用使用 custom trusted test check `exit 0`；`junit_xml_path` 指定时
    命令执行/passed 语义不变，错误只反映在 junit 字段。

## 2. 测试与限制

- `test_failure_parser_test.dart` 增1 tests：adapters297→**298**，总483→**484**；
  format182/arch94 不变（仅 test 文件）。
- 覆盖边界来自真实文件+真实 bash run_check；没有覆盖 symlink race/超大声明与
  实际大小竞态等并发攻击（已有 `_canonicalExisting`/二次字节检查降风险），
  未验证其他平台；无生产变更。
- 回滚：移除该 test 与文档即回 LH-222；无 schema/依赖/存储迁移。

## 3. 验证与提交

- 定向：test 文件 `dart format`/`dart analyze` 无问题；新边界回归 1/1 与既有
  JUnit 集成回归 1/1 通过。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture94
  文件0违规、`flutter analyze` 无问题、format182 文件0改；domain87、contracts2、
  adapters298、UI38、app59，总计 **484** 测试；Windows Release 成功（21.5s）。
- 本地提交（未 push/tag）：`6e714ca` —
  `test: cover JUnit XML report path boundaries`；随后 docs 收尾提交。
