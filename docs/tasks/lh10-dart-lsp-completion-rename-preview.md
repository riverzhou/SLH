# LH-10 编程助手长程任务卡：Dart LSP 补全与重命名预览（只读）

> 状态：**已完成（2026-12-20）**。接续 LH-9 的只读定义/引用导航，继续补齐真实
> LSP 的补全与重构预览；**仍不写文件、不自动应用 WorkspaceEdit**。

## 1. 阶段目标

1. **`code_completion`**：给定 workspace 相对 `.dart` 文件 + 1-based
   line/column，调用真实 LSP `textDocument/completion`，返回有界补全候选
   （label、kind、detail、insertText/textEdit.newText、preselect、is_incomplete），
   支持 `max_items` 1–100（默认 20）、`timeout_ms` 1000–60000（默认 20000）；
2. **`code_rename_preview`**：给定同一位置 + `new_name`（Dart 标识符校验），调用
   真实 LSP `textDocument/rename`，只返回 **WorkspaceEdit 预览**（按文件/位置列出
   `newText`，含当前 workspace 文件 SHA-256），不写文件、不自动应用；支持
   `max_items` 1–100（默认 50）、`timeout_ms`；
3. 两个工具都是 edit 工具面 readonly 语义、readonly 工具面不暴露；无新依赖、
   无 prompt 资产变化；不改 `_observedHashes`、不写文件/不建 `.dart_tool`；
   `max_items`/12000 字符/消息单行截断与 error 一致。

## 2. 不在本批

- 自动应用 rename/WorkspaceEdit、completion 自动插入、code actions；
- 常驻 LSP server、workspace symbol 全仓索引、其它语言；
- 改 prompt/审批/编辑权限；C4 输入自动化。

## 3. 里程碑与验收

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-10.1 | LSP client completion/rename 扩展 | 解析 CompletionList/CompletionItem[]（kind/detail/insertText/textEdit，isIncomplete）与 WorkspaceEdit（changes 与 documentChanges/TextDocumentEdit）；`readDartCompletion` / `readDartRenamePreview`；共享 session 生命周期与错误；`code_symbols`/LH-9 回归通过 | **已完成** |
| LH-10.2 | 两个只读工具 | `code_completion`：path/line/column + max_items/timeout_ms，输出候选 label/kind/detail/insert、is_incomplete、summary/截断、文件 sha256；`code_rename_preview`：path/line/column + new_name + max_items/timeout_ms，输出 files/edits/newText/range、workspace 文件 hash、workspace 外 URI 标注、summary/截断、“preview only; no files modified”。两者 readonly 不暴露、只读不改 `_observedHashes`、≤12000 字符 | **已完成** |
| LH-10.3 | 真实 LSP 回归 | 临时真实 Dart 包 + 真实 language server（不 mock）：member completion（greet/name 等）、rename 预览（declaration+call site 的 edits/newText）、include/no-result、max_items 截断、非法/越界/缺 Dart、慢 `.bat` timeout kill、无 `.dart_tool`/无文件修改；全量门（≥173 测试） | **已完成** |
| LH-10.4 | 收尾 | quality §4.37、README/AGENTS/roadmap、task card、本地 commits、工作树干净、无新依赖/许可变化、不 push/tag | **已完成** |

## 4. 安全与约束

- 只读 LSP 方法：initialize/initialized/didOpen + completion/rename +
  shutdown/exit；**rename 只生成预览，不调用 applyEdit，不写任何文件**。
- 输入 path 必须经 `_canonicalExisting` containment+symlink 校验且为 `.dart`；
  line/column 必须 1-based 且位于文件内；`new_name` 必须非空且匹配 Dart 标识符
  正则 `^[A-Za-z_$][A-Za-z0-9_$]*$`（不保证不是关键字，交给 LSP error 如实反馈）。
- workspace 目标文件显示相对路径并附查询时 SHA-256；workspace 外 URI 截断标注
  `[outside workspace; not hashed]`，不读/不 hash 外部文件；结果有 item 与字符
  上限并标 truncated；不改 `_observedHashes`/不建 `.dart_tool`。
- 不改 prompt 资产；两个新 tool schema 的每请求成本如实记录（非零 token）；无新
  依赖；需决策/连续失败记录并停下。

## 5. 后续候选（本批不自动开始）

- LH-11：把 rename preview 变成可审阅的受控应用（exact edits/hash/原子写/回读），
  或 code actions/completion resolve 等；worktree/子代理等保持待确认。

## 6. 交付结果（2026-12-20）

- 本地 commit（未 push/tag）：`e3ba8f9` — `feat: add Dart LSP completion and
  rename preview tools`。
- `dart_lsp_client.dart` 新增 CompletionList/CompletionItem 解析与
  `readDartCompletion`、`DartLspTextEdit`/WorkspaceEdit（changes/documentChanges）
  解析与 `readDartRenamePreview`；复用 `_withDartDocumentConnection` 的 LSP
  framing/timeout/stderr drain/shutdown/kill。**发现并处理真实 Dart server 行为**：
  didOpen 后立即 completion 返回空列表；先发 documentSymbol 作为分析 barrier 后
  返回 6 items（测试实测，未使用固定 sleep）；completion 实现已采用 barrier。
- edit 工具面新增只读 `code_completion` / `code_rename_preview`（readonly 不暴露）：
  - 共享 path/1-based line/column 范围校验与 `_canonicalExisting` containment；
    `max_items` 1–100（默认20/50）、`timeout_ms` 1000–60000（默认20000）。
  - completion 输出 6 种实际字段：label/kind/detail/insertText/preselect、
    `is_incomplete`、source sha256、Summary/max_items 截断、≤12000 字符。
  - rename preview 需 `new_name`（Dart 标识符正则校验），输出源/目标 SHA-256、
    `range=… new=…`、workspace 外 URI 标注不 hash、仅预览不修改（READ-ONLY —
    preview only, no files modified）、Summary/max_items 截断、≤12000 字符。
    不写文件、不调用 applyEdit、不建 `.dart_tool`、不改 `_observedHashes`；
    预览后未 read 的 edit_file 仍被拒。
- 测试：新 `test/code/code_completion_rename_test.dart` 4 个，真实临时 Dart 包 +
  真实 language server（不 mock）：
  1. completion at line8 col5 返回 6 实际 items（greet/name/…）、is_incomplete、
     source sha256、无根绝对路径/无 `.dart_tool`；max_items=1 只 1 条 + item budget
     截断、≤12000。
  2. rename preview at line4 col10 new_name=welcome → 真实 edits
     `range=4:10-4:15 new=welcome` 与 `range=12:11-12:16 new=welcome`、源文件
     逐字未变、哈希完整、无 `.dart_tool`；max_items=1 截断。
  3. readonly 不暴露/edit 有；missing/escape/目录/非 .dart/line=0/line 越界都
     error；new_name 缺失/非法格式 error；缺 dartPath “Dart executable not found”。
  4. Windows 假慢 `.bat` + timeout_ms=1000 → timed out after 1000ms（<6s）。
  - 全量：**177 测试通过**（domain 38、contracts 2、adapters 93、UI 26、app 18；
    adapters 89→93，+4）、格式 104 文件 0 待改、架构 60 文件 0 违规、`flutter
    analyze` 无问题、`flutter build windows` Release 成功；无模型调用（0 tokens）。
- 成本：无新依赖/无 prompt 资产；`code_completion` ~1245 +
  `code_rename_preview` ~1342 = ~2587 源码字符进入 edit 工具面每请求（非零
  token，未精确 tokenizer 测量）。
- 限制：只读 completion 与 rename 预览；不自动应用 WorkspaceEdit/不自动插入；无
  code actions/completion resolve；只支持单 `.dart` source；每调用新起 language
  server；completion 需要 documentSymbol 分析 barrier（Dart server 行为）；仅
  Windows 11 实测；timeout 直接杀 server 进程（非 job object）。
