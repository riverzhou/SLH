# LH-243 编程助手长程任务卡：真实 pytest 9.1.1 JUnit XML fixture 验证

> 状态：**已完成（2026-12-21）**。本机 pytest 9.1.1 真实运行
> `pytest --junitxml` 产生 passed/failed/skipped 报告，清理易变字段后固化
> fixture；经 `run_check(junit_xml_path)` 真实只读路径得到与 pytest 一致的
> 1 failed/1 passed/1 skipped 与失败测试名。无生产代码修改/新依赖。

## 1. 真实工具与报告

- 本机 `python -m pytest --version` = `pytest 9.1.1`（Python314，Windows）。
- 临时 `/tmp/slh-pytest-junit-lh243`（仅系统 temp，已删除）包含 test_sample.py
  三个测试：test_passes (`1+1==2`)、test_fails (`2+2==5, "math mismatch"`)、
  test_skipped (`pytest.skip("not now")`)。执行
  `PYTHONDONTWRITEBYTECODE=1 python -m pytest -q -p no:cacheprovider
  --junitxml=junit.xml test_sample.py`，pytest exit1，stdout `.Fs` /
  `1 failed, 1 passed, 1 skipped`。
- 真实 XML 853 bytes：XML declaration + `<testsuites name="pytest tests">`
  `<testsuite name="pytest" errors="0" failures="1" skipped="1" tests="3"
  time=... timestamp=... hostname=...>`；testcase classname/name/time；
  failure message含 `&#10;` 与转义 `&gt;` 的源码/断言正文；skipped type=
  "pytest.skip" message="not now"。
- 固化 fixture `packages/slh_adapters/test/fixtures/pytest_9_1_1_junit_sample.xml`：
  仅将 time/timestamp/hostname 与 skipped 路径中的 temp/用户名替换为确定性
  `0.001`/`2026-01-01T00:00:00.000000+08:00`/`generated-host`/`<temp>`；
  原始 XML 结构/计数/failure 转义保留，807 bytes，无机器敏感路径。

## 2. 测试与边界

- `test_failure_parser_test.dart` 新增 real-pytest test（adapters302→**303**、
  总499→**500**）：读 fixture→复制 temp workspace `pytest-junit.xml`→trusted
  custom check exit0 调 `run_check(junit_xml_path)`；断言 isError=false、
  `test_summary: junit-xml failed=1 passed=1 skipped=1`、失败名
  `test_sample::test_fails`、`junit_xml: pytest-junit.xml (source: explicit
  JUnit report)`；evidence source=junit_xml/path、test_summary framework
  junit-xml/failed1/passed1/skipped1/failed_tests含 test_fails；报告 bytes不变。
- 定向 test 1/1通过；format/analyze修改文件无问题；format184/arch95不变；
  无新依赖/schema/存储/prompt；测试不调用 pytest/不需要 Python/JUnit文件。
- 限制：只覆盖 pytest 9.1.1 一个含 pass/fail/skip 的小报告；未测 parametrize/
  error/collection error/xfail/多嵌套 testsuite等格式；fixture 已清理易变
  字段而非原样字节，但真实结构来自工具输出；仅 Windows。

## 3. 回滚与验证

- 回滚：移除 fixture/test/文档即回 LH-242；无依赖/schema/存储迁移。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture95
  文件0违规、`flutter analyze` 无问题、format184 文件0改；domain89、contracts2、
  adapters303、UI38、app68，总计 **500** 测试；Windows Release 成功（6.9s）。
- 本地提交（未 push/tag）：`623eac0` —
  `test: validate run_check with a real pytest JUnit report`；随后 docs 收尾提交。
