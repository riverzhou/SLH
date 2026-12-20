# LH-55 编程助手长程任务卡：code_call_hierarchy max_depth 多层调用树

> 状态：**已完成（2026-12-20）**。承接 LH-48 的一层调用层级；用户授权长程目标
> 自动排期。本卡为 `code_call_hierarchy` 增可选 `max_depth`（1..3），同一 LSP
> 会话递归展开多层 caller/callee，受 max_items 总节点预算与祖先键环保护。

## 1. 目标

1. `LspCallHierarchyCall` 增 `children`（默认 const []）；
   `LspCallHierarchyResult` 增 `nodeBudgetReached`；`readCallHierarchy` 增
   `maxDepth`（默认1）/`maxNodes`（depth>1 总节点预算），同一 fresh session
   递归调用 incoming/outgoing；ancestor key=uri+selection 起点防止沿祖先环无限；
   预算耗尽停止；深度1 行为/结果完全兼容。
2. `code_call_hierarchy` schema 增 `max_depth` 1..3 默认1；description 更新
   （859 字符，说明多层/节点预算）；workspace 传 maxDepth/maxNodes；
   `max_depth: N` 头；depth1 旧输出保持；depth>1 `call_tree: depth N; nodes
   listed: X (max_items M).` + 递归树 `caller[0.0]`/`callee[0.0]`、children、
   call_site（outgoing 嵌套调用点用 parent 文件而非 root 文件）、目标 SHA-256
   去重；Truncated 节点预算；仍 ≤12000/不写文件。
3. **证据/收尾**：扩展真实 gopls 测试：helper incoming max_depth2 → nodes4，
   caller[0.0]/caller[1.0] 均 main、call_site16:10-16:16/16:20-16:27；
   max_items2 → nodes2 + node budget Truncated 且 caller[1] omitted；手探针
   main outgoing max_depth2 验证嵌套 callee[0.0] helper/call_site8:9-8:15、
   [1.0] helper/call_site12:9-12:15；旧 depth1 tests/全量门禁/文档/commit。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-55.1 | model/client 递归与预算/环保护 | depth1兼容；depth2/3 children；节点预算；无死循环 | **已完成** |
| LH-55.2 | tool schema + tree output | max_depth schema/validation；树形输出/哈希/call_site/Truncated | **已完成** |
| LH-55.3 | 真实证据/门禁 | gopls depth2/incoming+budget/outgoing探针；244 测试、格式120、架构62、analyze/build | **已完成** |
| LH-55.4 | 提交收尾 | 任务卡/quality/README/AGENTS/roadmap/architecture、feature+close commit、干净树 | **已完成** |

## 3. 明确不做

- 不支持 >3 层/图去重（仅祖先环保护，兄弟重复节点可重复出现）；不新增新LSP工具/
  依赖/ADR/常驻 prompt；不写文件/不改 WorkspaceEdit/observed hash；不回溯所有
  callee/超时预算细粒度限流。
- 不改变 depth1 旧 Summary/Truncated 语义；不把递归树当完整程序调用图。

## 4. 成本/风险/回滚

- R1：description +115 字符（744→859）+ max_depth schema；按需 opt-in 多层树在
  同一会话完成影响面分析；无新依赖/常驻 prompt；默认1不改变模型行为。
- 风险：递归增加同一 LSP 服务器负载（maxDepth≤3/总节点预算 max_items）；
  祖先环保护防止互递归无限；仅 gopls Python/TS?（Python pyright 手探针可作后续）
  多层实测；回滚 revert feature commit。

## 5. 交付结果

- **已落地**：`LspCallHierarchyCall.children`（默认 const []）/
  `LspCallHierarchyResult.nodeBudgetReached`；`readCallHierarchy` 增
  `maxDepth`（默认1）/`maxNodes`（depth>1 总节点预算）；同一 fresh LSP session
  递归 incoming/outgoing；ancestor key=uri+selection 起点环保护；预算耗尽停止
  并标记；depth1 旧行为兼容。`code_call_hierarchy` schema 增 `max_depth` 1..3
  默认1，description 744→859 字符；输出 `max_depth: N`；depth1 旧 Summary/
  Truncated 保持；depth>1 `call_tree: depth N; nodes listed: X (max_items M).`
  + 递归 `caller[0.0]`/`callee[0.0]`、children、call_site（嵌套 outgoing 用
  parent 文件）、目标 SHA-256 去重、node budget Truncated；≤12000；不写文件。
- **证据**：扩展 `code_navigation_test.dart` 真实 gopls 测试（测试数仍**244**：
  domain38/contracts2/adapters160/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：helper incoming
  max_depth2 → `max_depth: 2`、`call_tree: depth 2; nodes listed: 4 (max_items
  20).`、caller[0.0]/caller[1.0] main、call_site16:10-16:16/16:20-16:27、sha；
  max_depth2+max_items2 → nodes listed2、caller[0.0] main 保留、caller[1]省略、
  `Truncated: call tree node budget 2 reached`；旧 depth1 incoming/outgoing/
  max_items1/validation/超时保持。ignored `.local/probe_code_call_hierarchy.dart`
  对 `.local/lh48_probe/go` 手探针 main outgoing max_depth2：callee[0] caller
  子 callee[0.0] helper call_site8:9-8:15；callee[1] another 子 callee[1.0]
  helper call_site12:9-12:15。
- **限制/未验证**：max_depth 仅1..3；只祖先环保护（兄弟重复节点可出现）；
  不提供完整调用图/全局去重；多级仅 gopls 真实回归（pyright/其它 server 多层
  未逐一验证）；同一会话串行请求受 max_items 总节点预算/整体 timeout 约束；
  Windows 实测。
- **本地提交（未 push/tag）**：`8128720` — `feat: add multi-level call hierarchy
  depth`；本卡收尾文档另见随后 `docs: close LH-55 ...` 提交。
