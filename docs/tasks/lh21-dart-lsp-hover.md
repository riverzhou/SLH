# LH-21 编程助手长程任务卡：Dart LSP Hover 悬停信息（code_hover）

> 状态：**已完成（2026-12-20）**。在诊断/导航/补全/重命名/格式化/code actions 之后，
> 补上只读 `textDocument/hover`：让模型能在不读整文件的情况下查询符号类型、
> 签名与文档。

## 1. 阶段目标

新增 edit 工具面只读 `code_hover`（readonly 不暴露）：
- 输入 `path`（workspace 相对 `.dart`）、1-based `line`/`column`（复用
  `_readDartPositionInput` 范围校验）、`timeout_ms` 1000–60000（默认 20000）；
- 真实 Dart language server：initialize/didOpen → `waitForAnalysisIdle()` →
  `textDocument/hover` → shutdown/exit；
- 解析 Hover.contents 的 MarkupContent / MarkedString / MarkedString[]（均归一为
  文本；数组用空行连接，MarkedString code block 用 fenced 文本），可选 range
  1-based 输出；null → `No hover information at that position.`（isError=false）；
- 输出 bounded ≤12000：header、source line/column、source sha256、hover 文本、
  可选 range；不写文件、不改 `_observedHashes`、不建 `.dart_tool`；坏响应/缺
  Dart/timeout 明确 error；无新依赖/无 prompt 资产；schema 成本如实记录。

## 2. 里程碑与验收

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-21.1 | LSP hover client | `DartLspHover` 解析 contents 各形/range；`readDartHover` 用 `_withDartDocumentConnection` + analyzer idle 后请求 `textDocument/hover`；null/坏结果/超时处理 | **已完成** |
| LH-21.2 | code_hover 工具（edit 工具面只读） | path/line/column/timeout 校验；输出 header/source hash/contents/range；≤12000；无 hover 空结果；readonly 不暴露；不改 `_observedHashes`/不写文件 | **已完成** |
| LH-21.3 | 真实 LSP 回归 | 真实临时 Dart 包 + 真实 language server（不 mock）：对类/方法符号 hover 返回真实内容（含符号名/类型/文档），空白位置 No hover，invalid line/column 错误，缺 Dart、假慢 `.bat` timeout，readonly 不暴露，无写入/无需 read；全量门 ≥205 测试 | **已完成** |
| LH-21.4 | 收尾 | quality §4.48、README/AGENTS/roadmap、task card、本地 commits、工作树干净、无新依赖/许可变化、不 push/tag | **已完成** |

## 3. 安全与约束

- 只读 LSP 方法；无 edit/command；不改 `_observedHashes`；不写文件/不建
  `.dart_tool`；复用 `_readDartPositionInput`、`_withDartDocumentConnection`、
  既有 timeout/kill/stderr drain。
- 输出内容可能含 server 返回的 markdown/代码；只当作数据展示，clip ≤12000；
  无新依赖/无 prompt；需要决策/连续失败记录并停下。

## 4. 后续候选（本批不自动开始）

- code_signature_help、documentHighlight、LSP 常驻 server 等另行排期。

## 5. 交付结果（2026-12-20）

- 本地 commit（未 push/tag）：`1c994b1` — `feat: add Dart LSP hover tool`。
- edit 工具面新增只读 `code_hover`（spec.readOnly=true；readonly 不暴露）：
  - 输入 path（`.dart`，复用 `_readDartPositionInput` 的 containment/symlink/
    现存文件/1-based line/column 范围校验）、可选 timeout_ms 1000–60000
    （默认 20000）；缺/坏 line/column/path、缺 Dart 明确 error。
  - `dart_lsp_client.dart`：`DartLspHover`（contents 文本 + 可选零基 range）；
    `_hoverContentsToText` 支持 MarkupContent、MarkedString、MarkedString[]
    （数组空行连接，带 language 用 fenced 代码块）；`readDartHover` 经
    `_withDartDocumentConnection` initialize/didOpen →
    `waitForAnalysisIdle()` → `textDocument/hover`（零基 line/character）→
    `DartLspHover?`；null/坏 shape/超时走既有语义。
  - 输出 header、source line/column、source sha256、可选 1-based `range`、
    `--- hover ---` 文本；null/空 contents → `No hover information at that
    position.`（isError=false）；整段 `_clipBashOutput(...,12000)` ≤12000；
    不写文件/不改 `_observedHashes`/不建 `.dart_tool`；schema/description 约
    1290 字符（非零 token）；无新依赖/无 prompt 资产。
- 真实行为（Dart server）：`WidgetModel()` hover 返回 markdown `(new)
  WidgetModel()`、`Declared in`、fenced ```dart、range 3:13-3:24；`describe`
  hover 含 String 签名；blank 空行 No hover information；hover 未授予 edit
  权限（未 read edit_file 仍被拒）。
- 测试：新 `test/code/code_hover_test.dart` 3 个，真实临时 Dart 包 + 真实
  language server（不 mock）：构造器/方法/空行 hover、source hash/range/
  ≤12000/无 `.dart_tool`/文件未变；readonly 无/edit 有、spec.readOnly=true、
  line/column 0/越界、不存在 path、../outside、非 .dart、缺 dartPath 全部
  error；Windows 假慢 `.bat` + timeout_ms=1000 → timed out after 1000ms（<6s）。
  - 全量：**208 测试通过**（domain 38、contracts 2、adapters 124、UI 26、app 18；
    adapters 121→124，+3）、格式 114 文件 0 待改、架构 60 文件 0 违规、`flutter
    analyze` 无问题、`flutter build windows` Release 成功；无模型调用（0 tokens）。
- 限制/未验证：仅 Dart/Flutter；hover 内容/sections 由 server 决定，真实响应
  是 MarkupContent（MarkedString[] 归一化代码未被真实响应直接覆盖）；无
  hover 内跳转/编辑；每次新起 server 等 analyzer idle；仅 Windows 11 实测。
