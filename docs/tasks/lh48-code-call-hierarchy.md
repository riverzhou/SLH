# LH-48 编程助手长程任务卡：code_call_hierarchy 调用层级导航

> 状态：**已完成（2026-12-20）**。承接多语言 LSP 只读导航；用户授权长程目标
> 自动排期。本卡新增只读 `code_call_hierarchy`，通过真实
> `textDocument/prepareCallHierarchy` + `callHierarchy/incomingCalls`/
> `outgoingCalls` 查看某个函数的直接调用者/被调用者，不写文件/不运行代码。

## 1. 目标

1. `language_server_client.dart` 增 `LspCallRange` / `LspCallHierarchyItem` /
   `LspCallHierarchyCall` / `LspCallHierarchyResult` / `readCallHierarchy`：
   capability `callHierarchyProvider`；同一 fresh document session 先
   `textDocument/prepareCallHierarchy`，再对首个 prepared item 发
   `callHierarchy/incomingCalls` 或 `outgoingCalls`；保留 raw item 供后续请求；
   解析 name/kind/detail/uri/range/selectionRange 与 `from`/`to`/`fromRanges`；
   null→null、空列表/非对象/缺字段抛 LspException（空 prepared → 空结果）。
2. 只读工具面增 `code_call_hierarchy`（readOnly、12000；path/line/column 必填 +
   `direction` enum incoming/outgoing 可选默认 incoming + max_items 1..100 默认20 +
   timeout_ms 1000..60000）；description 744 字符；仅 edit 工具面暴露；复用于
   code_navigation 的输入/路径/UTF-8/行列校验；不写文件/不改 hash。
3. 输出：source SHA-256、direction、prepared item name/kind/uri/range/selection/
   detail；直接 caller/callee 列表（name/kind/uri/range/selection/detail）、
   call_site 位置范围、目标文件 SHA-256；`callers/callees N shown of M`
   与 Truncated；无 prepared item 明确消息；invalid direction 明确 error；
   无绝对路径泄漏（工作区内相对路径）。
4. **证据/收尾**：真实 gopls fixture helper/caller/another 验证 incoming 2 个
   callers + callsite 范围、outgoing caller→helper、max_items=1 截断与 invalid
   direction；新真实自动测试、旧工具回归、全量门禁/文档。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-48.1 | models + readCallHierarchy | 准备项→incoming/outgoing 同会话；raw item 保持；空/错误形状处理 | **已完成** |
| LH-48.2 | tool + output | edit-only；validation；prepared/range/callsite/hash；Summary/Truncated/≤12000 | **已完成** |
| LH-48.3 | 真实证据 | gopls incoming/outgoing/max_items/invalid direction；旧导航/validation/超时保持 | **已完成** |
| LH-48.4 | 收尾 | 任务卡/quality/README/AGENTS/roadmap/architecture、全量门禁、本地 commit、干净树 | **已完成** |

## 3. 明确不做

- 不做递归/完整调用树、多级展开、incoming+outgoing 一次混合；只对首个 prepared
  item 请求一层 calls；不修改 WorkspaceEdit/不写文件/不运行项目代码；不改其它
  导航工具语义；不新增依赖/ADR/常驻 server/prompt 资产。
- 其它 server 若未声明 callHierarchyProvider 或 data 不兼容，按既定能力/协议错误
  返回，不伪造层级。

## 4. 成本/风险/回滚

- R1：新增 tool description 744 字符 + 既有四参数加 direction enum；仅在既有
  read-only/edit 工具面多一个调用层级导航工具，支持影响面分析；无新依赖/常驻
  prompt。
- 风险：不同 LSP 的 CallHierarchyItem data/结构可能不同；使用首个 prepared item，
  不展开多级；gopls 真实验证，其它 server/平台未测；回滚 revert feature commit，
  旧工具不变。

## 5. 交付结果

- **已落地**：`language_server_client.dart` 增 `LspCallRange`/
  `LspCallHierarchyItem`/`LspCallHierarchyCall`/`LspCallHierarchyResult` 与
  `readCallHierarchy`（capability callHierarchyProvider；同 fresh session
  prepare→incoming/outgoing，raw item 原样用于第二请求；解析
  name/kind/detail/uri/range/selection 与 from/to/fromRanges；null/空/错误处理）。
  只读工具面新增 `code_call_hierarchy`（readOnly/12000；path/line/column +
  direction incoming/outgoing default incoming + max_items 1..100 default20 +
  timeout_ms 1000..60000）；复用校验；输出 prepared/range/selection/detail、
  callers/callees 一层列表、call_site ranges、目标 sha256、Summary/Truncated；
  不写文件/不改 observed hash。tool description 744 字符；无新依赖/ADR。
- **证据**：`code_navigation_test.dart` 新增1测试→**238 测试**
  （domain38/contracts2/adapters154/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可）：真实 gopls fixture helper/caller/
  another：incoming helper line3 col7 → `Go call hierarchy (LSP
  callHierarchy/incomingCalls ...`、prepared helper [Function] range3:6-3:12、
  callers 2 shown of2、caller[0] caller range7:6-7:12 call_site8:9-8:15、
  caller[1] another range11:6-11:13 call_site12:9-12:15、source/target sha256、
  无绝对路径；outgoing caller line7 col7 → prepared caller、callees1 shown1、
  helper range3:6-3:12 call_site8:9-8:15；max_items=1 → callers1 shown of2 +
  Truncated；invalid direction error；validation 循环包含新工具；旧导航/验证/
  超时保持通过。ignored `.local/lh48_probe/go` 手探针复验；fixture/探针未入库。
- **限制/未验证**：仅真实测 Go gopls；其它 server/平台、data 兼容性未验证，
  未声明 callHierarchyProvider 按能力门 error；只用首个 prepared item，不递归/
  不展开多级/不同时 in+out；ranges 由 LSP 返回，不能替代动态分析。
- **本地提交（未 push/tag）**：`5cb2bd1` — `feat: add code_call_hierarchy LSP
  navigation`；本卡收尾文档另见随后 `docs: close LH-48 ...` 提交。
