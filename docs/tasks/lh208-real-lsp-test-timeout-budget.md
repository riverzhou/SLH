# LH-208 编程助手长程任务卡：真实 gopls 测试调用的合理超时预算

> 状态：**已完成（2026-12-21）**。只改 `multi_language_lsp_test.dart` 的测试
> 工具包装层：未显式传 `timeout_ms` 且 tool schema 支持该字段的调用，自动补
> schema 允许的 `60000ms`；显式传 `timeout_ms` 的拒绝/挂起用例保持原参数。
> 不改生产工具默认20s、工具实现、断言或测试数量。

## 1. 证据与设计

- 近期重复失败均出现在 `multi_language_lsp_test.dart` 的真实 gopls 测试：
  - LH-198：Go built-in format/rename 20s timeout；
  - LH-202：Go code_workspace_symbols all_languages 14.7s timeout；
  - LH-207：Go built-in 的 `code_definition` 调用等默认20s，冷启动在并发套件下
    偶发超时；隔离复跑49s通过，随后默认完整套件 3:17 +284 通过。
- 该测试文件调用真实 gopls 的 plain calls 没传 `timeout_ms`，production schema
  对 language tools 明确允许 1000..60000（默认20000）；Rust/C++ 等其他真实 case
  偶发较慢也可能受益。超时预算是由 tool schema 公开支持的配置，不是替换/弱化
  断言或伪造结果。
- `_tools(root,{environment})` 返回的每个工具用 `_TestTimeoutTool` 包装：
  spec/name 原样转发；若 input 未含 `timeout_ms` 且 `spec.inputSchema['properties']`
  声明该字段，则复制 input 添加 `timeout_ms: 60000` 后调用 inner；否则原样调用。
  因此诊断/符号/导航/补全等真实调用获得 schema 上限内的合理冷启动预算；显式
  timeout 的“bounded by timeout”/hung-server 用例完全不受影响。
- 非目标：不改变 production 默认20s/上界60s、不改 gopls 配置/依赖/测试断言/
  skip/并发配置；不增加自动重试（避免隐藏真实持续超时）。

## 2. 验证

- 定向：`dart format`（test 文件0改）/`dart analyze` 该测试文件无问题；真实
  `Go built-in uses real gopls for navigation, symbols, completion, diagnostics
  and actions` 15s通过；`waiting for LSP diagnostics is bounded by timeout` 1s
  通过（证明显式低 timeout 用例未被覆盖）。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture92
  文件0违规、`flutter analyze` 无问题、format180 文件0改；domain87、contracts2、
  adapters284（默认 `dart test` 01:52）、UI38、app56，总计 **467** 测试；
  Windows Release 成功。LH-207 的偶发 gopls timeout 未复现。
- 本地提交（未 push/tag）：`e65d27c` —
  `test: give slow real LSP calls a bounded test budget`；随后 docs 收尾提交。

## 3. 限制、回滚

- 仍无法保证任意慢主机永不超时；若真实 gopls 持续超过60s，测试仍会失败（保留
  真实失败）；本次仅对显式省略 timeout 的 schema 支持调用应用测试侧预算，生产
  默认不变。
- 回滚：恢复 `_tools` 直接返回原始工具并删除 `_TestTimeoutTool` 即可回 LH-207；
  无生产/schema/存储/依赖迁移。
