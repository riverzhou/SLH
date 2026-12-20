# LH-62 编程助手长程任务卡：code_folding_range 代码折叠范围

> 状态：**已完成（2026-12-20）**。承接 LH-61 选择范围与 LSP capability 门；
> 用户授权长程目标自动排期。本卡新增只读 `code_folding_range`，通过真实
> `textDocument/foldingRange` 返回 server 报告的折叠区域；gopls 已声明
> `foldingRangeProvider: true`。

## 1. 目标

1. `language_server_client.dart` 增 `LspFoldingRange`（start/end line、可选
   start/end character、kind；校验非负整数/startLine≤endLine/同行字符顺序/
   kind 类型）与 `readFoldingRanges`：capability `foldingRangeProvider`；
   请求 `textDocument/foldingRange` textDocument uri；null→空 list、非 list/
   坏条目 LspException。
2. 只读工具面增 `code_folding_range`（readOnly/12000；path 必填 + max_items
   1..100 默认50 + timeout_ms 1000..60000；R1 description 520 字符）；仅 edit
   工具面暴露；复用路径/UTF-8/server 校验；不写文件/不改 hash。
3. 输出：server 头/source/sha256；`folding ranges: N shown of M (max_items X).`；
   每项 `folding[i]: lines a-b` + 可选 start_column/end_column（1-based）/kind；
   Truncated；无范围明确消息；≤12000；不输出绝对路径。
4. **证据/收尾**：真实 gopls fixture：8 shown of8；folding[0] lines3-5
   start_column25 end_column1；folding[5] lines15-20 start14 end1；
   folding[7] lines19-19 start10 end19；max_items2→2 shown of8 + Truncated；
   缺失 path/不存在文件 error；validation 只读/工具列表；全量门禁/文档/commit。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-62.1 | model + readFoldingRanges | capability 门；可选字段校验；null/错误 shape | **已完成** |
| LH-62.2 | tool + bounded output | edit-only；path/server 校验；ranges/Truncated/≤12000 | **已完成** |
| LH-62.3 | 真实证据 | gopls 8 ranges/max_items2/missing；旧测试保持 | **已完成** |
| LH-62.4 | 收尾 | 任务卡/quality/README/AGENTS/roadmap/architecture、全量门禁、本地 commit、干净树 | **已完成** |

## 3. 明确不做

- 不展开/应用折叠范围到 UI；不做语义块重写/自定义折叠；不处理 kind 的本地化；
  不写文件/不改 observed hash；不新增依赖/ADR/常驻 prompt。
- 未声明 foldingRangeProvider 的 server 按能力门 error；server 返回的 kind/
  可选字符原样展示，不推测。

## 4. 成本/风险/回滚

- R1：新增 tool description 520 字符 + 两参数；帮助理解文档块可折叠结构；
  无新依赖/常驻 prompt。
- 风险：折叠范围由 server 决定（含单行表达式区域）；可选 start/end character
  可能缺失，需正确展示；只真实 gopls 回归/Windows 实测；回滚 revert commit。

## 5. 交付结果

- **已落地**：`language_server_client.dart` 增 `LspFoldingRange`（start/end line、
  可选 start/end character、kind；校验非负整数/startLine≤endLine/同行字符顺序/
  kind 类型）与 `readFoldingRanges`（capability foldingRangeProvider；请求
  textDocument/foldingRange textDocument uri；null→空 list、非 list/坏条目
  LspException）；新增只读 `code_folding_range`（readOnly/12000；path 必填 +
  max_items 1..100 默认50 + timeout_ms 1000..60000；description 520 字符）；
  仅 edit 工具面暴露；复用路径/UTF-8/server 校验；输出 server/source/sha256、
  `folding ranges: N shown of M (max_items X).`、每项 folding[i] lines a-b +
  可选 1-based start_column/end_column/kind、Truncated；无范围明确消息；
  ≤12000；不写文件/不改 hash/无新依赖。
- **证据**：`code_navigation_test.dart` 新增1测试→**248 测试**
  （domain38/contracts2/adapters164/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实 gopls fixture
  Speaker/Dog/Cat：8 shown of8、[0] lines3-5 start_column25 end_column1、[5]
  lines15-20 start14 end1、[7] lines19-19 start10 end19；max_items2 →2 shown
  of8、[1] lines9-9 start7 end12、不含[2]、Truncated item budget2/8 total；
  missing.go → does not exist；无 path → path is required；validation 的只读
  不含新工具/tools 含新工具；旧导航/实现/类型/签名/调用/选择/高亮/超时测试
  保持通过。ignored `.local/probe_code_folding_range.dart` 手探针复验；fixture
  未入库。
- **限制/未验证**：只真实测 Go gopls；其它内置/自定义 server/平台未逐一验证，
  未声明 foldingRangeProvider 按能力门 error；不展开/应用折叠、不做语义块
  重写/kind 本地化；保留 server 顺序/可选字符原样；只 Windows 实测。
- **本地提交（未 push/tag）**：`14a6ea0` — `feat: add code_folding_range LSP
  navigation`；本卡收尾文档另见随后 `docs: close LH-62 ...` 提交。
