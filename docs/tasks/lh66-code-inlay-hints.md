# LH-66 编程助手长程任务卡：code_inlay_hints 内联提示

> 状态：**已完成（2026-12-20）**。承接 LH-62 foldingRange；用户授权长程目标
> 自动排期。本卡新增只读 `code_inlay_hints`，通过真实
> `textDocument/inlayHint` 返回范围化、可排序、有界的 label/kind/position。

## 1. 目标

1. `language_server_client.dart` 增 `LspInlayHint`（line/column/label/kind/
   tooltip/paddingLeft/Right；label String 或 label parts value 拼接，kind
   1=type/2=parameter/other=kind-N，tooltip String 或 MarkupContent.value；坏
   shape LspException；textEdits 不应用）与 `readInlayHints`：capability
   `inlayHintProvider`；请求 `textDocument/inlayHint` textDocument + range
   start/end；null→空 list、非 list/坏条目 error。
2. `language_server_registry.dart`：`_BuiltinPreset` 增可选 settings 并传
   LanguageServerSpec；Go 内置 gopls 启用 `gopls.hints` 的
   assignVariableTypes/compositeLiteralFields/parameterNames/rangeVariableTypes
   （gopls 默认关这些 hints；手探针对比证明开启前 0、开启后 4 hints）。
3. 只读工具面增 `code_inlay_hints`（readOnly/12000；path 必填 + 可选 1-based
   start_line/end_line 默认整文件/单次最多500行 + max_items 1..200 默认50 +
   timeout_ms；R1 description 635 字符）；仅 edit 工具面暴露；复用路径/UTF-8/
   server 校验；对 server 返回 hints 按请求行范围过滤（真实 gopls 返回范围外
   hints）、按 line/column/kind/label 排序稳定输出；source sha256；Summary/
   Truncated；不写文件/不改 observed hash/无新依赖。
4. **证据/收尾**：真实 gopls Point/add fixture：全文件 4 hints（line13 col3
   type Point、line15 col8 type int、line15 col16 parameter a:、line15 col19
   parameter b:）；start_line15/end_line15 →3 shown of3 无 Point；max_items1 →
   1 shown of4 + Truncated；reversed/outside error；validation 只读/工具列表；
   旧测试/全量门禁/文档/commit。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-66.1 | model + readInlayHints | 能力门；label parts/kind/tooltip/padding 校验；错误 shape | **已完成** |
| LH-66.2 | Go gopls hints settings | 内置 preset 可传 settings；真实 gopls 返回 hints | **已完成** |
| LH-66.3 | tool + bounded sorted output | 行范围/最多500行/排序/过滤/sha/Truncated/≤12000；只读 | **已完成** |
| LH-66.4 | 真实证据/收尾 | gopls 4 hints/range/max_items/error；文档/全量门禁/commit/干净树 | **已完成** |

## 3. 明确不做

- 不应用 textEdits、不修改文件、不改 observed hash；不渲染 Markdown tooltip；
  不请求 500 行以上范围；不逐一验证其它语言 server hints 默认设置；
  不新增依赖/ADR/常驻 prompt。

## 4. 成本/风险/回滚

- R1：tool description 635 字符 + 4 可选参数（含两个范围参数）；提供类型/参数
  名等内联提示，帮助理解代码；Go gopls preset 新增设置只在 server 端启用 hints，
  不新增 prompt/deps。
- 风险：gopls hints 默认关闭（需内置 settings；其它自定义 server 由用户
  settings 控制）；返回顺序非确定（客户端排序）；gopls 可能返回范围外 hints
  （客户端按行过滤）；只 Windows/Go gopls 实测；回滚 revert feature commit。

## 5. 交付结果

- **已落地**：`language_server_client.dart` 增 `LspInlayHint`（line/column/
  label/kind/tooltip/padding；label String 或 parts.value 拼接，kind 1=type/
  2=parameter/other=kind-N，tooltip String 或 MarkupContent.value，坏 shape
  LspException；textEdits 不应用）与 `readInlayHints`（capability
  inlayHintProvider；textDocument/inlayHint textDocument+range；null→空 list、
  非 list/坏条目 error）。`language_server_registry.dart` 增 `_BuiltinPreset`
  可选 settings 并传 LanguageServerSpec；Go 内置 gopls 设置 `gopls.hints` 四开关
  （assignVariableTypes/compositeLiteralFields/parameterNames/
  rangeVariableTypes）。新增只读 `code_inlay_hints`（readOnly/12000；path +
  可选 1-based start_line/end_line 默认整文件/单次≤500行 + max_items 1..200
  默认50 + timeout_ms；description 635 字符）；仅 edit 工具面暴露；对 server
  返回 hints 按请求行范围过滤（gopls 实际返回范围外 hints）并按 line/column/
  kind/label 排序；source sha256/Summary/Truncated；≤12000；不写文件/不改
  hash/无新依赖。
- **证据**：`code_navigation_test.dart` 新增1测试→**252 测试**
  （domain38/contracts2/adapters168/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实 gopls
  Point/add fixture；手探针 `.local/probe_code_inlay_hints.dart` 显示默认
  gopls 返回 0 hints（hints disabled），用 settings 后返回 4；自动测试全文件
  →4 shown of4、line13 col3 type Point、line15 col8 type int、line15 col16
  parameter a:、line15 col19 parameter b:、无绝对路径；start_line15/end_line15
  →source lines15-15、3 shown of3、无 Point；max_items1 →1 shown of4/label
  Point/无 hint1 + Truncated item budget1/4 total；start16/end15 →start_line
  must not exceed end_line；end99 →end_line99 is outside；validation 的
  read-only 不含新工具/tools 含新工具；旧 LSP 测试保持通过。
- **限制/未验证**：只真实测 Go gopls；Dart/其它 server 的 inlayHint 结果/默认设置
  未逐一验证（自定义 SLH_LSP_SERVERS 的 settings 由用户提供）；范围按整行并
  客户端过滤（单次≤500行）；不应用 textEdits、不渲染 Markdown tooltip、不处理
  label part tooltip 等扩展；只 Windows 实测。
- **本地提交（未 push/tag）**：`c08a0ce` — `feat: add code_inlay_hints LSP
  navigation`；本卡收尾文档另见随后 `docs: close LH-66 ...` 提交。
