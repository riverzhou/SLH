# LH-218 编程助手长程任务卡：run_check 显式 JUnit XML 报告摘要

> 状态：**已完成（2026-12-21）**。`run_check` 增可选
> `junit_xml_path`，在最终尝试后只读解析显式工作区 JUnit XML 报告，产出与既有
> 测试摘要同形的 `test_summary`；缺失/畸形诚实报告，不编造、不执行报告内容。

## 1. 目标与范围

- `test_failure_parser.dart` 新纯函数 `parseJUnitXmlSummary(xml)`（无外部依赖）：
  拒绝 DOCTYPE/ENTITY，忽略注释/CDATA 干扰，按实际 `<testcase>` 统计
  `<failure>`/`<error>` 为 failed、`<skipped>` 为 skipped、其余 passed；失败名
  `classname::name`（_uniqueClipped 上限20、基本 XML entity 解码）；无 testcase
  返回 null；testcase 失衡抛 FormatException。`framework: junit-xml`。
  `maxJUnitXmlReportBytes=1 MiB`。
- `workspace_read_only_tools.dart` `run_check` schema/输入新增可选
  `junit_xml_path`（workspace-relative string，trim 后非空≤240、禁 ASCII 控制字符）。
  该 arg 只在命令/最后一次 attempt 完成后用于读取，不改变执行命令/测试筛选/
  attempts/退出判断；文件经 `_canonicalExisting` 工作区 containment、非 symlink
  regular file、声明及实际字节≤1MiB、UTF-8 解码、parser 解析（异常受控捕获）。
  - 成功：顶层 `test_summary` 采用 JUnit XML 摘要（覆盖基于 stdout 的最终摘要；
    attempts 里的 stdout 摘要保留）；evidence 增 `junit_xml_path`、
    `test_summary_source:'junit_xml'`；输出增
    `junit_xml: <path> (source: explicit JUnit report)`。
  - 缺失/畸形/过大/越界：不伪造摘要；evidence 增 `junit_xml_error`（受控消息），
    输出 `junit_xml: unavailable — <error>`；命令 passed 仍由 exit code 决定，
    若 stdout 有既有摘要则保留；无 source 标记。只读已有报告，不写/不执行它，
    不新增工具/依赖/prompt/权限/存储；仍仅 edit-mode run_check 暴露。
- 非目标：不改变 built-in runner 命令去自动加 `--junitxml`，不解析每 attempt 的
  多份报告路径/glob，不做 DTD/完整 XML 语法/命名空间校验，不验证 suite 聚合
  tests 属性与 testcase 是否一致，不从报告链接打开源文件。

## 2. 测试与真实证据

- `test_failure_parser_test.dart` 增2 tests（adapters290→292，总476→**478**）：
  1) 纯 parser：4 testcases（failure/error/skipped/passed）→ failed2/passed1/
     skipped1，failedTests `math::adds wrong`/`math::raises`，entity `skip & go`
     解码，0-test suite/null、非 XML/null，DOCTYPE 抛 FormatException；
  2) 真实 bash run_check（custom trusted project check，命令写
     `junit.xml` 后 `exit 1`）+ `junit_xml_path:'junit.xml'`：结果 error=true，
     输出 `test_summary: junit-xml failed=1 passed=1 skipped=1`、failed_tests
     `math::adds wrong`、`junit_xml: junit.xml (source: explicit JUnit report)`；
     evidence framework junit-xml/failed1/passed1/skipped1/
     `test_summary_source:junit_xml`/`junit_xml_path:junit.xml`。passing custom
     check + `junit_xml_path:'missing.xml'`：isError=false、输出
     `junit_xml: unavailable`、evidence 有 `junit_xml_error` 且无
     `test_summary_source`（证明不伪造）。
- 未验证真实 pytest/JUnit 文件落盘兼容性（解析器通用 XML fixture + 真实 bash
  写文件验证接线）；输出/限制已写清。

## 3. 成本、限制、回滚

- 成本：仅 run_check 显式参数时读取≤1MiB 的已有文件，parser 为线性有界
  正则/字符串处理；无新依赖/网络/命令/文件写入/默认调用变化。
- 限制：只读最终报告、仅统计 testcase（不信任/不使用 suite aggregate）、
  DTD/实体扩展拒绝、失败名去重/截断/最多20；事件发生在命令后，缺失报告不是
  重新执行或删除 evidence；不保证所有厂商 JUnit 扩展/命名空间；仅 Windows
  实测。
- 回滚：移除 parser/可选 arg/读取接线与测试/文档即回 LH-217；无 schema/存储/
  依赖迁移。

## 4. 验证与提交

- 定向：修改文件 `dart format`/`dart analyze` 无问题；纯 parser 与真实 bash
  `run_check` JUnit 集成测试各1/1通过。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture92
  文件0违规、`flutter analyze` 无问题、format180 文件0改；domain87、contracts2、
  adapters292、UI38、app59，总计 **478** 测试；Windows Release 成功（26.8s）。
- 本地提交（未 push/tag）：`ff110e9` —
  `feat: summarize explicit JUnit XML reports in run_check`；随后 docs 收尾提交。
