# LH-12 编程助手长程任务卡：Dart LSP 工作区符号搜索

> 状态：**已完成（2026-12-20）**。LH-8 的 `code_symbols` 只读单个文件；LH-12
> 增加跨文件的真实 `workspace/symbol` 语义搜索，让编程助手不必只靠 grep 猜测
> 符号位置。仍只读、无写入、无新依赖/无 prompt 资产变化。

## 1. 阶段目标

新增 edit 工具面只读 `code_workspace_symbols`：
- 输入 `query`（非空字符串，裁剪/截断到 300 字符）、可选 `max_items` 1–100
  （默认 20）、`timeout_ms` 1000–60000（默认 20000）；
- 每次启动独立真实的 `dart language-server --protocol=lsp`，initialize/
  initialized → `workspace/symbol`（不需要 didOpen）→ shutdown/exit；沿用
  Content-Length framing、stderr drain、超时/kill、DartLspException；
- 解析 `workspace/symbol` 结果（SymbolInformation 的 name/kind/containerName/
  location.uri+location.range；兼容 WorkspaceSymbol 的 location 对象），显示
  1-based `range=L:C-L:C`、Kind、name、containerName（如有）、workspace 相对路径、
  去重、条数/字符上限、Summary、max_items 截断注记与目标文件查询时 SHA-256；
  workspace 外 URI 截断标注 `[outside workspace; not hashed]` 不 hash；
- `max_items`/总输出 ≤12000、没有 query/非法参数/缺 Dart/坏响应/超时明确 error；
  readonly 工具面不暴露；不写文件、不建 `.dart_tool`、不改 `_observedHashes`。

## 2. 不在本批

- code actions / quick fix / completion resolve；文件重命名等 resource ops；
- workspace 常驻 LSP server、文件监听、结果缓存、其它语言；
- 写操作/审批/prompt 修改；C4 输入自动化。

## 3. 里程碑与验收

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-12.1 | LSP `workspace/symbol` client | `DartLspWorkspaceSymbol` 解析 name/kind/containerName/location（uri+range 或 workspace symbol location 对象）；`readDartWorkspaceSymbols`（start LSP → initialize → initialized → workspace/symbol → shutdown/exit → finally kill）；错误/超时/坏帧与既有 client 一致 | **已完成** |
| LH-12.2 | `code_workspace_symbols` 工具（edit 工具面只读） | query 非空+裁剪≤300、max_items 1–100 默认20、timeout_ms 1000–60000 默认20000；输出 1-based range、kind/name/container、相对路径、SHA-256、去重、Summary/max_items 截断、≤12000 字符；workspace 外 URI 标注不 hash；缺 query/缺 Dart/越界参数错误；readonly 不暴露；无文件写入/不改 `_observedHashes` | **已完成** |
| LH-12.3 | 真实 LSP 回归 | 临时真实 Dart 多文件包：真实 workspace/symbol 找 class/function/method（跨文件、container）、query 大小写行为如实、无结果、max_items 截断、非法/超时 kill、无 `.dart_tool`；全量门（≥181 测试）；质量文档与本地提交 | **已完成** |
| LH-12.4 | 收尾 | quality §4.39、README/AGENTS/roadmap、task card、本地 commits、工作树干净、无新依赖/许可变化、不 push/tag | **已完成** |

## 4. 安全与约束

- 只读 LSP 方法：initialize/initialized + workspace/symbol + shutdown/exit；
  不打开写需要；不调用 rename/completion/codeAction。
- query 仅做 trim/裁剪；不拼接 shell/命令（Process.start 参数数组）；结果 URI
  转 workspace 相对路径前先确认 inside root；workspace 外只显示 URI 不读文件。
- 无新依赖/不改 prompt 资产；tool description/schema 成本如实记录（非零 token）；
  需决策或连续失败记录并停下。

## 5. 后续候选（本批不自动开始）

- code actions / quick fixes、workspace diagnostics 全量语义缓存等另行排期。
