# LH-57 编程助手长程任务卡：code_type_hierarchy 类型层级

> 状态：**已完成（2026-12-20）**。承接调用层级与 LSP capability 门；用户授权
> 长程目标自动排期。本卡新增只读 `code_type_hierarchy`，通过真实
> `textDocument/prepareTypeHierarchy` + `typeHierarchy/supertypes`/`subtypes`
> 查看命名类型的父/子类型；gopls capability 已确认 typeHierarchyProvider。

## 1. 目标

1. `language_server_client.dart` 增 `LspTypeHierarchyResult`
   （preparedItems/related，复用有 raw/range/selection 的
   `LspCallHierarchyItem` 模型）；新增 `readTypeHierarchy`：
   capability `typeHierarchyProvider`；同 fresh session 先
   `textDocument/prepareTypeHierarchy`（null→null/空 list→空结果/非 list
   LspException），再对首个 prepared item raw 请求 `typeHierarchy/supertypes`
   或 `subtypes`，null→空 related，非 list/对象 error。
2. 只读工具面增 `code_type_hierarchy`（readOnly/12000；path/line/column 必填 +
   direction enum supertypes(默认)/subtypes + max_items 1..100 默认20 +
   timeout_ms 1000..60000；R1 description 684 字符）；仅 edit 工具面暴露；
   复用路径/UTF-8/行列/server 校验；不写文件/不改 observed hash。
3. 输出：source SHA-256、direction、prepared item name/kind/uri/range/
   selection/detail、`supertypes/subtypes N shown of M`、related 条目
   name/kind/uri/range/selection/detail、目标文件 SHA-256 去重、Summary/
   Truncated；无 prepared/related 明确消息；invalid direction 明确 error。
4. **证据/收尾**：真实 gopls fixture Speaker interface/Dog/Cat：subtypes 2
   (Cat/Dog)、supertypes Dog→Speaker、max_items1 截断、invalid direction；
   新真实测试、validation 循环、旧工具回归/全量门禁/文档。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-57.1 | client model/readTypeHierarchy | capability 门；prepare→supertypes/subtypes；空/错误形状处理 | **已完成** |
| LH-57.2 | tool + bounded output | edit-only；校验；prepared/related ranges/hash/Truncated/≤12000 | **已完成** |
| LH-57.3 | 真实证据 | gopls Speaker subtypes/Dog supertypes/max_items1/invalid direction | **已完成** |
| LH-57.4 | 收尾 | 任务卡/quality/README/AGENTS/roadmap/architecture、全量门禁、本地 commit、干净树 | **已完成** |

## 3. 明确不做

- 不做递归多级类型树/完整继承图/多 prepared item；不处理 intersection types 等
  特殊语义；不改其它导航工具；不写文件/不改 WorkspaceEdit/observed hash；
  不新增依赖/ADR/常驻 prompt。
- 未声明 typeHierarchyProvider 的 server 按能力门 error，不伪造层级。

## 4. 成本/风险/回滚

- R1：新增 tool description 684 字符 + 既有四参数加 direction enum；仅在多语言
  LSP 只读工具面加类型层级，支持接口/实现影响面理解；无新依赖/常驻 prompt。
- 风险：typeHierarchy 由 server 决定语义（gopls 直接类型层级实测）；只首个
  prepared item/不递归；Pyright/TS 等未逐一验证；Windows 实测；回滚 revert
  feature commit。

## 5. 交付结果

- **已落地**：`language_server_client.dart` 增 `LspTypeHierarchyResult`
  （preparedItems/related）与 `readTypeHierarchy`（capability
  typeHierarchyProvider；同 fresh session prepare→supertypes/subtypes；
  复用带 raw/range/selection 的 LspCallHierarchyItem；null/空/错误 shape 处理）。
  只读工具面新增 `code_type_hierarchy`（readOnly/12000；path/line/column +
  direction supertypes(默认)/subtypes + max_items 1..100 默认20 + timeout_ms
  1000..60000；description 684 字符）；仅 edit 工具面暴露；复用校验；输出
  source SHA-256/direction/prepared item/related ranges/kind/detail/目标 SHA-256
  去重/Summary/Truncated；不写文件/不改 observed hash；无新依赖。
- **证据**：`code_navigation_test.dart` 新增1测试→**245 测试**
  （domain38/contracts2/adapters161/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实 gopls fixture
  Speaker interface/Dog/Cat：subtypes Speaker(line3 col7) →
  `Go type hierarchy (LSP typeHierarchy/subtypes ...`、prepared Speaker
  Interface range3:6-3:13、subtypes 2 shown of2、Cat range11:6-11:9、Dog range
  7:6-7:9、main.go sha256、无绝对路径；supertypes Dog(line7 col7) → prepared
  Dog Class、supertypes1 shown1、Speaker Interface range3:6-3:13；max_items1 →
  subtypes1 shown of2 + Truncated 2 total subtypes + 仅1条；invalid direction →
  `direction must be supertypes or subtypes`；validation 循环包含新工具；旧测试
  保持通过。ignored `.local/lh57_probe/go` 手探针复验；fixture未入库。
- **限制/未验证**：只真实测 Go gopls；其它内置/自定义 server/平台未逐一验证，
  未声明 typeHierarchyProvider 按能力门 error；只用首个 prepared item，不递归
  多级/特殊类型语义；只 Windows 实测。
- **本地提交（未 push/tag）**：`aa16b81` — `feat: add code_type_hierarchy LSP
  navigation`；本卡收尾文档另见随后 `docs: close LH-57 ...` 提交。
