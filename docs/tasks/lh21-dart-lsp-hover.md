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
