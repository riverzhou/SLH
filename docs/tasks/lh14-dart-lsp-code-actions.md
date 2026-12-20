# LH-14 编程助手长程任务卡：Dart LSP Code Actions 只读预览

> 状态：**已完成（2026-12-20）**。在诊断/导航/补全/重命名/格式化之后，补上
> `textDocument/codeAction` 的只读 quick-fix/refactor 候选预览；**不应用编辑**。

## 1. 阶段目标

新增 edit 工具面只读 `code_actions`：
- 输入 `path`（workspace 相对 `.dart`）、1-based `line`/`column`、可选
  `end_line`/`end_column`（不给则用光标所在 diagnostic 的范围；无 diagnostic 时
  用光标点）、可选 `max_items` 1–100（默认 20）、`timeout_ms` 1000–60000
  （默认 20000）；
- 真实 Dart language server 的 `textDocument/codeAction`：initialize/didOpen →
  `waitForAnalysisIdle()` 读取 `$/analyzerStatus` 与 `textDocument/
  publishDiagnostics` 通知（保存每个 URI 的诊断）→ 用与请求范围相交的
  diagnostics 作为 context → 请求 code actions → shutdown/exit；
- 解析 `CodeAction | Command`（title/kind/isPreferred/disabled/edit 摘要/
  command）；输出每个候选的 title/kind/preferred/edit 数/target files（或
  command），不展示完整 newText；有界 ≤12000 字符、Summary/max_items 截断；
  结果去重；不写文件/不改 `_observedHashes`；readonly 不暴露；
- 无 actions / 无关 diagnostic 时 isError=false 的空结果；invalid range/缺
  Dart/坏响应/timeout 明确 error；无新依赖、无 prompt 资产变化。

## 2. 不在本批

- 应用 code action/quick fix/WorkspaceEdit；completion resolve；自动 fix；
- 常驻 LSP、文件监听、其它语言、写权限/审批改变。

## 3. 里程碑与验收

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-14.1 | LSP diagnostics/codeAction client | `_DartLspConnection` 记录 publishDiagnostics；`waitForAnalysisIdle` 读取通知（不丢失 diagnostics）；`DartLspCodeAction` 解析 CodeAction/Command（title/kind/isPreferred/disabled/edit/command）；`readDartCodeActions` 传上下文诊断/range 并解析列表 | **已完成** |
| LH-14.2 | `code_actions` 工具（edit 工具面只读） | path/range 验证（1-based、end 合法、在文件内）；按光标定位 diagnostic；max_items/timeout_ms；输出候选 title/kind/preferred/edit 数/文件/command + Summary/max_items 截断、≤12000；无结果/无 diagnostic 明确；readonly 不暴露、不改 `_observedHashes`、不写文件 | **已完成** |
| LH-14.3 | 真实 LSP 回归 | 真实临时 Dart 包：缺失 import 的 undefined identifier 诊断触发真实 quick fix（至少一个 code action，含标题/kind/edit 摘要），光标位置查不到 action / query 无结果空结果，截断，坏路径/坏 range/缺 Dart，慢 `.bat` 超时；无 `.dart_tool`、无文件修改；全量门（≥187 测试） | **已完成** |
| LH-14.4 | 收尾 | quality §4.41、README/AGENTS/roadmap、task card、本地 commits、工作树干净、无新依赖/许可变化、不 push/tag | **已完成** |

## 4. 安全与约束

- 只读 LSP 方法：initialize/initialized/didOpen + textDocument/codeAction +
  shutdown/exit；**不应用任何 edit/command**，不写文件/不建 `.dart_tool`/不改
  `_observedHashes`。
- 输入 path `_canonicalExisting` containment+symlink、`.dart` 普通文件；range
  1-based 且在文件范围；`end` 不小于 start；不把 diagnostics 原文当可执行指令。
- 结果只显示 action 标题/kind/标记/摘要，不 dump 大段 newText；总量≤12000；
  无新依赖/不改 prompt；schema 成本如实记录（非零 token）；需决策/连续失败
  记录并停下。

## 5. 后续候选（本批不自动开始）

- 受控应用 code action（基于 hash/read-before-edit/原子写/回滚）另行排期。
