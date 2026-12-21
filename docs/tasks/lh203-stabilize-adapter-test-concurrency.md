# LH-203 编程助手长程任务卡：稳定 adapters 真实工具测试并发

> 状态：**已完成（2026-12-21）**。只新增包级测试配置，不修改业务代码/断言：
> `packages/slh_adapters/dart_test.yaml` 将默认并发设为 2、未显式覆盖的基础
> test timeout 设为 60s。真实外部语言服务器/浏览器测试在默认高并发下反复因
> CPU/进程争用触发偶发超时；`-j 2` 的完整试跑已 282/282 通过。

## 1. 已观察证据（不掩盖）

- LH-198 首次整批 adapters：`project_checks_test.dart` 的
  `run_check records real pass/fail evidence, hints, exit code and bounded retry`
  30s 测试超时并遗留 Windows 临时目录占用，及 `multi_language_lsp_test.dart` 的
  `Go built-in formats and applies a cross-file rename with gopls` 20s 超时；
  逐项复跑约 3s/8s 通过，随后默认并发完整复跑 2:35 +280 通过。
- LH-202 首次整批 adapters（新代码仅 R4 适配器与 CLI helper；未改这些测试）：
  `project_checks_test.dart` 同一用例 30s 超时、`multi_language_lsp_test.dart` 的
  `code_workspace_symbols all_languages uses real Dart and Go servers` gopls
  14.7s 超时；逐项复跑 5s/2s 通过。第二次默认并发完整 adapters 又出现
  `observation_tools_test.dart` 的 `concurrent browser screenshots retain distinct
  artifacts` 20s 超时；逐项复跑 10s 通过。之后 `dart test -j 2` 完整 4:22 +282 通过。
- 结论：失败集中在同时启动真实 gopls/clangd/headless Chrome/bash 的测试套件；
  同一用例隔离运行或降低并发时通过，属已知资源争用时序，不是这些断言的业务失败。
  未改任何既有测试超时、断言或跳过逻辑。

## 2. 变更

- 新 `packages/slh_adapters/dart_test.yaml`：
  - `concurrency: 2`：限制本包测试 suite 并行数，避免真实外部工具同时争抢 CPU/
    进程/端口；包内单个测试的 `Future.wait` 等并发语义不变。
  - `timeout: 60s`：只给未显式设置 timeout 的测试更多基础余量；原有显式
    `Timeout(...)` 的测试继续使用各自值。工具内部请求/子进程的 timeout 不变。
- 无生产 Dart 变更、无新依赖、无断言/跳过改动；不宣称根因已彻底修复或未来所有
  主机都不再超时。目标是让本机默认文档命令可重复通过。

## 3. 验证

- 默认命令：`cd packages/slh_adapters && dart test`（使用新 `dart_test.yaml`，无
  CLI `-j` 覆盖）03:32 完成 **+282 All tests passed**，无失败。
- 其余门复跑：architecture 91 文件0违规；`flutter analyze` 无问题；format178
  文件0改；domain87、contracts2、UI38、app49 各通过；Windows Release 构建成功。
  总计保持 **458** 测试，format178/arch91 不变。
- 不把这次通过宣称为永久稳定；配置只针对已观察的真实外部工具并发争用，若再失败
  必须按原日志调查/隔离复跑，不删断言。
- 本地提交（未 push/tag）：`5a397ab` — `test: stabilize adapter suite concurrency`；
  随后 docs 收尾提交。
