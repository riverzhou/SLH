# LH-8 编程助手长程任务卡：Dart LSP 符号大纲（下一阶段）

> 状态：**已完成（2026-12-20）**。前置 LH-7 的诊断已完成；
> LH-8 接续 C5「Code intelligence」，先做真实符号大纲，不直接跳到
> definitions/references/rename。

## 1. 阶段目标

让编程助手能用**官方 Dart language server**（`dart language-server
--protocol=lsp`，LSP JSON-RPC over stdio）只读查询单个 Dart/Flutter 文件的
`documentSymbol` 符号大纲（类/方法/函数/字段/枚举等），返回有界、结构化、
与文件 SHA-256 版本关联的结果，而不是靠正则或猜测。

## 2. 不在本批

- definitions/references/rename/completion/code actions（LH-9 候选）；
- 常驻 LSP server、文件监听、workspace symbol 全仓索引；
- JS/TS/Python 等其它语言；不引入第三方 LSP client 依赖；
- 改 prompt 资产/审批/编辑策略；C4 输入自动化。

## 3. 里程碑与验收

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-8.1 | 最小 LSP stdio JSON-RPC client | `Content-Length` 帧读写正确；initialize/initialized/didOpen/documentSymbol/shutdown/exit；带超时、取消后 kill、stderr drain；server 关闭/非零退出/坏帧/超时明确 error；不写 workspace | **已完成** |
| LH-8.2 | `code_symbols` 工具（edit 工具面只读） | 输入 workspace 相对 Dart 文件路径（必填）、可选 `max_items`（1–100，默认 50）；输出分层符号（name、kind、range line:col、selectionRange、detail、container/层级），文件 SHA-256；有界 ≤12000 字符与截断注记；越界/非 .dart/缺 Dart/缺文件/超时 error；readonly 不暴露；不改 `_observedHashes`；不新增 prompt 资产/依赖 | **已完成** |
| LH-8.3 | 真实 LSP 回归 + 收尾 | 临时真实 Dart 包里真实 language server 返回预期 class/函数/方法/字段等（不 mock）；嵌套与截断、坏输入/缺 Dart、timeout/kill；全量质量门（保持≥166 测试基线）、Windows Release、quality §4.35、README/AGENTS/roadmap、本地 commits、工作树干净 | **已完成** |

## 4. 安全与边界

- 只读：只发送 initialize/didOpen/documentSymbol/shutdown，不调用编辑/rename/
  completion；不执行用户代码；不修改文件或 `_observedHashes`。
- 路径先经 `_canonicalExisting` workspace containment + symlink 校验，只接受
  `.dart` 普通文件；LSP 的 file URI 用 canonical path 正确编码/解码。
- 每次调用启动独立 language server 并在 finally shutdown/exit/kill；超时
  返回 error，不泄露绝对主机路径；输出有字符/条数上限并标截断。
- 不改 prompt 资产，`code_symbols` description/schema 的每请求成本如实记录
  （非零 token）；无新依赖/权限；不 push/tag；需决策或连续失败记录并停下。

## 5. 后续候选（本批不自动开始）

- LH-9：definitions / references / rename / completion 等真正 LSP 导航
  （单独任务卡/ADR/成本验证）；其它 C5 候选（worktree 等）保持待确认。
