# LH-76 编程助手长程任务卡：只读 LSP 文档链接与代码透镜

> 状态：**已完成（2026-12-21）**。本轮沿用用户对编程助手长程目标的总体授权；
> 只增加 ADR 0008 既有只读 LSP 边界内的两个观测工具，不改变权限/依赖/协议。

## 1. 目标

补齐多语言代码理解的只读信息层：

1. 新增 `code_document_links`：按扩展名选可信 LSP server，调用真实
   `textDocument/documentLink`，返回有界 1-based range、target URI、可选 tooltip
   与查询时源码 SHA-256；只报告，不打开/解析/抓取 target。
2. 新增 `code_lenses`：调用真实 `textDocument/codeLens`；若 server 明确声明
   `codeLensProvider.resolveProvider=true`，只对缺失 command 的前 `max_items` 项发
   `codeLens/resolve` 补标题/命令 id；始终**不执行 command**，不输出 arguments/data。
3. 仅 edit 工具面暴露、只读、不写文件/不改 hash；无 capability/server/输入越界
   明确 fail-closed；沿用 fresh 进程 + timeout + 清理。
4. 真实 gopls 与定制 fake LSP 覆盖成功/空/解析/能力缺失/畸形/预算；全量门禁/
   文档/本地提交。

## 2. 边界与不做

- 不做：执行代码透镜命令、自动应用 Code Actions、打开/下载文档链接、documentLink
  解析（resolve）、常驻 LSP、全仓格式化、resource operations、键鼠/桌面输入、
  新依赖/新 provider/新 prompt 资产。
- 不改变既有 LSP registry/command 来源/权限；同既有只读 LSP 工具，查询前后文件
  字节不变且不更新 `_observedHashes`。
- 文档链接可能指向外部 URI：只显示经单行裁剪的字符串，不建立网络请求；不保证
  target 有效或属于工作区。
- 只读工具仍只在 edit 工具面（由调用方显式选择），readonly 集合零暴露。

## 3. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-76.1 | LSP client links/lenses 解析 | `LspDocumentLink`/`LspCodeLens` 类型与严格 range；真实 documentLink/codeLens；有界 resolve；非 Dart client capability；不回显 arguments/data | **已完成** |
| LH-76.2 | 工具接入/输出预算 | `code_document_links`、`code_lenses`（仅 edit 工具面、readOnly、≤12000 输出、1-based、hash、max_items/timeout）；不写文件/不执行 | **已完成** |
| LH-76.3 | 真实验证/门禁/收尾 | gopls 真实 3 链接/2 透镜；fake resolve/预算/缺能力/畸形；全量 288 测试/format/arch/analyze/Windows 构建；文档与 commit | **已完成** |

## 4. 成本、风险与回滚

- R1：只在显式 edit 工具面新增两个只读工具；`code_document_links` description
  +516 ASCII 字符、`code_lenses` +565 字符（共 1081 源码字符，约 270 token 的本地
  粗估，非 provider tokenizer；未新增 prompt 资产）。收益是模型能在不运行/不写
  的前提下取得链接目标和代码操作标题；不支持的 server 得到明确能力错误。
- 安全：command 只解析 `title`/`command` id，arguments 与 data 不进入输出也不
  执行；链接只是不可信数据字符串，不发网络/不读 target。source 只读并附 hash；
  每次新起 server、timeout 清理保持既有模型。
- 风险：resolveProvider 的 server 可能需要额外往返；仅前 max_items 项 resolve，
  初始列表很大时未使用项不会逐项补全；仍受既有 timeout。Dart 实测两项查询能返回
  （空集属有效结果），非空内容只在 gopls/fake 上验证。
- 回滚：移除两个工具注册、对应调用/解析与测试即可；关闭 edit 工具面立即零暴露。

## 5. 交付结果

- `language_server_client.dart`：新增 `LspDocumentLink`/`LspCodeLens` parser、
  `readDocumentLinks`、`readCodeLenses(maxResolutions)`；`initializeSession` 为
  非 Dart server 声明 `codeLens.resolveSupport` 与 `documentLink.tooltipSupport`；
  resolve 仅在 `resolveProvider=true` 且 command 缺失时发，永不执行 command。
- `workspace_read_only_tools.dart`：新增两个只读 edit 工具与输出；按 start/end
  排序（保留 server 返回的全部链接）、单行裁剪/空白折叠、总输出≤12000；
  invalid path/缺失 server/能力缺失/畸形结果均 isError。
- `multi_language_lsp_test.dart`（同一文件新增 3 个测试）：
  1) 真实 gopls v0.23.0 返回 3 个 document links（`https://go.dev/`、
     `https://pkg.go.dev/fmt` ×2）和 2 个 `gopls.generate` code lenses
     （`run go generate`、`run go generate ./...`），`max_items=1` 截断，
     源文件与 go.sum 不变，readonly 集合不暴露；缺失路径/输入拒绝。
  2) 定制可信 fake LSP：链接排序/tooltip/`target=(none)`/原始 data 不回显；
     resolveProvider 时只补所需项（`max_items=1` 只发 1 次 resolve），标题/命令 id
     保留、arguments/data 不输出；能力缺失、非法 range 明确 error；源文件不变。
  3) 内置 Dart language server 两个查询真实执行成功（真实返回可为空集），无错误。
- 文档：ADR 0008 补记、README/AGENTS/roadmap/architecture/quality §4.103 同步。
- 全量门禁：**288 测试通过**（domain43/contracts2/adapters191/UI29/app23）、
  格式 130 文件 0 待改、架构 67 文件 0 违规、`flutter analyze` 无问题、Windows
  Release 构建通过；无新依赖、无新 prompt 资产、未 push/tag。
- 本地提交（未 push/tag）：`dc95b52` — `feat: add read-only LSP links and code
  lenses`；本卡收尾文档见随后 `docs: close LH-76 LSP links and lenses batch`。

## 6. 未验证与后续

- 未执行任何 codeLens command、未应用任何 documentLink；不声称真实 UI/编辑器会
  如何渲染这些信息。未在真实 Rust/Python/TS server 上复验这两个新增工具；
  自定义 server 使用 scripted fake 覆盖 resolve 与异常。仅 Windows 10 本机验证。
- `codeLenses` 未实现 resolve 失败后的重试；`documentLink` 未支持 target resolve；
  后续仍待确认 C4 受控输入、LSP resource ops、更高级长任务/子代理等。
