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
