# LH-61 编程助手长程任务卡：code_selection_range 语法选择范围

> 状态：**已完成（2026-12-20）**。承接 LH-57 类型层级与 LSP capability 门；
> 用户授权长程目标自动排期。本卡新增只读 `code_selection_range`，通过真实
> `textDocument/selectionRange` 返回光标处的嵌套语法范围链；gopls 已声明
> `selectionRangeProvider: true`。

## 1. 目标

1. `language_server_client.dart` 增 `LspSelectionRange`（start/end 字段 + parent
   链，递归解析 depth>32 抛 LspException）与 `readSelectionRange`：
   capability `selectionRangeProvider`；请求 `textDocument/selectionRange`
   positions `[line,column]`；null→null、空 list→null、非 list/非对象 error。
2. 只读工具面增 `code_selection_range`（readOnly/12000；path/line/column 必填 +
   max_items 1..100 默认20 + timeout_ms 1000..60000；R1 description 588 字符）；
   仅 edit 工具面暴露；复用路径/UTF-8/行列/server 校验；不写文件/不改 hash。
3. 输出：server 头/source/sha256；从最内层 selection[0] 到 parent 链的 1-based
   range；Summary N shown of M / Truncated；无结果 `No selection range found at
   that position.`；≤12000；不输出绝对路径。
4. **证据/收尾**：真实 gopls fixture Speaker/Dog/Cat：line3 col7 type chain 4
   ranges（3:6-3:13 → 3:6-5:2 → 3:1-5:2 → 1:1-20:2）；line18 col16 declaration
   chain（18:6-18:23、15:13-20:2、1:1-20:2 等，6 total）；max_items2 截断；
   新真实测试、validation 循环、旧工具回归/全量门禁/文档。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-61.1 | model + readSelectionRange | capability 门；parent 链解析/depth cap；null/错误 shape | **已完成** |
| LH-61.2 | tool + bounded output | edit-only；校验；selection ranges/Summary/Truncated/≤12000 | **已完成** |
| LH-61.3 | 真实证据 | gopls type/declaration 链、max_items2、validation；旧测试保持 | **已完成** |
| LH-61.4 | 收尾 | 任务卡/quality/README/AGENTS/roadmap/architecture、全量门禁、本地 commit、干净树 | **已完成** |

## 3. 明确不做

- 不支持多位置批量查询/多 cursor；不返回 AST 节点类型；不做 UI 选择范围；
  不写文件/不改 WorkspaceEdit/observed hash；不新增依赖/ADR/常驻 prompt。
- 未声明 selectionRangeProvider 的 server 按能力门 error；server 返回的重复/
  任意范围按原顺序呈现，不自行去重。

## 4. 成本/风险/回滚

- R1：新增 tool description 588 字符 + 既有四参数；为精确重构提供当前语法的
  嵌套范围；无新依赖/常驻 prompt。
- 风险：selectionRange 由 server 决定（gopls 实测有重复范围/链长随语法），
  解析 depth cap 32；只首个 position；其它 server/平台未逐一验证；回滚 revert
  feature commit。

## 5. 交付结果

- **已落地**：`language_server_client.dart` 增 `LspSelectionRange`（start/end
  line/column + parent 链；depth>32 抛 LspException）与 `readSelectionRange`
  （capability selectionRangeProvider；textDocument/selectionRange positions
  [line,column]；null/空 list→null；非 list/非对象 error）；新增只读
  `code_selection_range`（readOnly/12000；path/line/column + max_items 1..100
  默认20 + timeout_ms；description 588 字符）；仅 edit 工具面暴露；复用校验；
  输出 server/source/sha256、selection[i] 1-based range 链、Summary/Truncated；
  不写文件/不改 hash/无新依赖。
- **证据**：`code_navigation_test.dart` 新增1测试→**247 测试**
  （domain38/contracts2/adapters163/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实 gopls fixture
  Speaker/Dog/Cat：line3 col7 Speaker → selection[0] 3:6-3:13、[1] 3:6-5:2、
  [2] 3:1-5:2、[3] 1:1-20:2、Summary 4 shown of4；line18 col16 declaration →
  [0] 18:6-18:23、[3] 15:13-20:2、[5] 1:1-20:2、Summary 6 shown of6；max_items2
  → Summary 2 shown of4 + Truncated 4 total selection ranges；无绝对路径；
  validation 循环包含新工具；旧导航/实现/类型/签名/调用层级/类型层级/高亮/
  超时测试保持通过。ignored `.local/probe_code_selection_range.dart` 手探针
  复验；fixture未入库。
- **限制/未验证**：只真实测 Go gopls；其它内置/自定义 server/平台未逐一验证，
  未声明 selectionRangeProvider 按能力门 error；仅单 position、不返回 AST 种类、
  不做 UI 选择/去重（保留 server 顺序与重复范围）；只 Windows 实测。
- **本地提交（未 push/tag）**：`e217e1a` — `feat: add code_selection_range LSP
  navigation`；本卡收尾文档另见随后 `docs: close LH-61 ...` 提交。
