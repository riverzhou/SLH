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

## 6. 交付结果（2026-12-20）

- 本地 commit（未 push/tag）：`99b58b5` — `feat: add Dart LSP code actions
  preview`。
- `dart_lsp_client.dart`：
  - `_DartLspConnection._readMessage` 记录 `textDocument/publishDiagnostics`
    （每 URI 的 diagnostics 列表，`diagnosticsFor(uri)`）；`_request` 与
    `waitForAnalysisIdle` 都经此，不丢诊断通知；
  - 新 `DartLspCodeAction.fromJson` 支持 CodeAction 与 Command 两形
    （title/kind?/isPreferred/disabled.reason/edits WorkspaceEdit/command）；
  - 新 `readDartCodeActions`：didOpen → `waitForAnalysisIdle()` → 如无 end 且
    光标在 diagnostic 内自动用该 diagnostic range/context；有显式 range 则附相交
    diagnostics → `textDocument/codeAction`（triggerKind=1）→ 解析列表；null→[]；
    非列表/坏响应/超时 error；timeout/kill 沿用。
- edit 工具面新增只读 `code_actions`（spec.readOnly=true；readonly 不暴露）：
  - path（`.dart`、`_readDartPositionInput` containment/symlink+范围校验）、
    可选 end_line/end_column（必须同时给出、positive、在文件内、end≥start）；
    max_items 1–100（默认 20）、timeout_ms 1000–60000（默认 20000）。
  - 输出 header（read-only preview; no edits or commands applied）、source
    line/column/sha256、selection、actions N shown of M、每项
    `- [kind|Command] title [preferred] [disabled] [edits=N files=…] [command=…]`、
    无结果、max_items 截断、Summary；≤12000 字符；不写文件/不改
    `_observedHashes`/不建 `.dart_tool`；不应用任何 edit/command。
  - **真实 Dart server 返回 Command 形态**：use.dart 缺 import 的真实诊断产生 4 个
    Command（Add 'import' of 'defs.dart'、Add 'import' of 'defs.dart' with
    'show'、Create class 'WidgetModel'、Create function 'WidgetModel'；
    command=dart.edit.codeAction.apply）；输出 `[Command]` + title + command；
    Command 无 kind/edit，不伪造。CodeAction 形（kind/preferred/edit 摘要）解析
    代码已实现但本次真实响应未覆盖。
- 测试：新 `test/code/code_actions_test.dart` 3 个，真实临时 Dart 包 + 真实
  language server（不 mock）：
  1. use.dart 缺 import 于 line2 col13 → `Add 'import' of 'defs.dart'` 等 4 个
     actions、`- [Command]`、command=dart.edit.codeAction.apply、Preview only；
     文件未改/无 `.dart_tool`。
  2. 显式 range 2:13-2:25 成功；quiet.dart 仅注释 → No code actions；use.dart
     max_items=1 → Summary 1 shown of、Truncated、≤12000；readonly 无/edit 有、
     spec.readOnly=true；missing/escape/end<start/只给 end_line/line 越界 error；
     缺 dartPath “Dart executable not found”。
  3. Windows 假慢 `.bat` timeout_ms=1000 → timed out after 1000ms（<6s）。
  - 全量：**190 测试通过**（domain 38、contracts 2、adapters 106、UI 26、app 18；
    adapters 103→106，+3）、格式 108 文件 0 待改、架构 60 文件 0 违规、`flutter
    analyze` 无问题、`flutter build windows` Release 成功；无模型调用（0 tokens）。
- 成本：无新依赖/无 prompt 资产；`code_actions` schema/source 块约 1497 字符进入
  edit 工具面每请求（非零 token，未精确 tokenizer）。
- 限制：只读候选预览，不应用任何 action/edit/command；真实 Dart server 返回
  Command（kind/preferred/edit 字段缺省）；CodeAction 形解析未获真实响应覆盖；
  项目 analysis_options/SDK 决定实际 actions；每次新起 server 等 analysis idle；
  仅 Windows 11 实测。
