# LH-13 编程助手长程任务卡：Dart LSP 格式化（预览 / 受控应用）

> 状态：**已完成（2026-12-20）**。在真实 LSP 诊断/导航/补全/重命名之后，补上
> 格式化这一编程助手日常闭环：先 dry-run 预览，再在 read-before-edit/hash
> 保护下应用。只支持单 `.dart` 文件、无新依赖、无 prompt 资产变化。

## 1. 阶段目标

新增 edit 工具面 `code_format`：
- 输入 `path`（workspace 相对 `.dart` 文件）、可选 `dry_run` bool（默认 false）、
  `timeout_ms` 1000–60000（默认 20000）；
- 调用真实 Dart language server 的 `textDocument/formatting`（options：
  tabSize=2、insertSpaces=true；由 Claude/Dart 服务端决定真实格式）；
- `dry_run=true`：只读预览——不写文件、不改 `_observedHashes`、不需要先 read，
  返回是否有变化、edits 数、原/建议 SHA-256、字节数、当前内容校验；
- `dry_run=false`：要求该文件有 fresh `read_file` 观察且 hash 与当前一致；不满足
  fail-closed 不写。生成 formatted 文本并在写入前再次确认源文件 hash 未变；
  无变化返回 Already formatted（isError=false，不写）；有变化则
  `_originals.putIfAbsent` 保存原字节、`_atomicWrite`、read-back hash 校验、
  更新 `_observedHashes`；写失败/校验失败尽量恢复原字节并如实报错；
- 输出严格 ≤12000 字符，动作/错误明确；readonly 工具面不暴露；不改 prompt/依赖。

## 2. 不在本批

- 文件夹/多文件格式化、保存时自动格式化、格式配置 UI；
- code actions/quick fixes、completion resolve 等 LSP 其它方法；
- 对非 `.dart` 的语言格式化（别的语言需要真实 formatter 另行验证）；
- C4 输入自动化、worktree、子代理。

## 3. 里程碑与验收

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-13.1 | LSP formatting client | `readDartFormattingEdits` 用 `_withDartDocumentConnection` 请求 `textDocument/formatting`（options tabSize2/insertSpaces true），解析 TextEdit[] 为 DartLspTextEdit[]；null/[] 正常；坏帧/坏结果/超时/缺 Dart 错误与既有 client 一致；`code_symbols`/navigation/completion/rename 回归通过 | **已完成** |
| LH-13.2 | `code_format`（dry-run + 受控应用） | dry_run 不写文件/不改 hash/无需 read；apply 需 fresh read 且 hash 一致；写入前再次确认源文件 hash；无变化 isError=false Already formatted；成功更新 hash/保存 `_originals` 可 restore_file；失败不把部分写当成功；输出摘要 bounded ≤12000；readonly 不暴露；非法/越界/缺 Dart error | **已完成** |
| LH-13.3 | 真实 LSP 回归 | 真实临时 Dart 包 + 真实 language server（不 mock）：unformatted 文件 dry-run 预览不改文件、read 后 apply 真实格式化、hash 更新后可继续 edit、restore_file 回 pre-format 字节、already formatted、未 read/外部改动 stale 拒绝；坏路径/缺 Dart/超时；全量门（≥184 测试） | **已完成** |
| LH-13.4 | 收尾 | quality §4.40、README/AGENTS/roadmap、task card、本地 commits、工作树干净、无新依赖/许可变化、不 push/tag | **已完成** |

## 4. 安全与约束

- **dry-run 只读**；**apply read-before-edit 不绕过**：只能应用 LSP
  `textDocument/formatting` 的 text edits，不写 workspace 外文件；不修改
  `.git`、不自动 commit/push。
- 源文件路径 `_canonicalExisting` containment+symlink 校验，必须现存普通 `.dart`；
  UTF-8 解码/编码；LSP UTF-16 offset 校验/倒序 apply 复用既有 helper；
  hash read-back；`_originals` 供 restore_file；不新建文件。
- 无新依赖/不改 prompt 资产；tool schema 成本如实记录（非零 token）；需决策或连续
  失败记录并停下。

## 5. 后续候选（本批不自动开始）

- code actions/quick fixes、format range/selection、多文件格式化另行排期。
