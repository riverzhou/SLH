# LH-9 编程助手长程任务卡：Dart LSP 定义与引用导航

> 状态：**已完成（2026-12-20）**。接续 LH-8 的 `code_symbols`，继续把 C5
> Code intelligence 的真实 LSP 导航补齐到只读 definitions / references。

## 1. 阶段目标

让编辑工具面可以用官方 Dart language server 做**只读**导航：
1. `code_definition`：给定 workspace 相对 `.dart` 文件 + 1-based line/column，
   调用真实 LSP `textDocument/definition`，返回目标位置（Location / LocationLink
   两种响应均解析），含 1-based range/selectionRange 与目标 workspace 文件
   SHA-256；
2. `code_references`：同一位置调用 `textDocument/references`，可选
   `include_declarations`（默认 false）与 `max_items`，返回引用位置/哈希；
3. 复用 LH-8 的 LSP stdio 生命周期、Content-Length framing、超时/kill、stderr
   drain、readonly/不改 `_observedHashes`/无新依赖/不改 prompt；source position
   越界、坏路径、非 `.dart`、缺 Dart、超时/坏帧明确 error。

## 2. 不在本批

- rename / completion / code actions / 写操作（LH-10+ 候选，需另卡与确认）；
- workspace symbol 全仓索引、常驻 language server、其它语言；
- 改 prompt 资产、审批或编辑权限；C4 输入自动化。

## 3. 里程碑与验收

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-9.1 | LSP client 导航扩展 | `DartLspLocation` 支持 Location/LocationLink（targetUri/targetRange/targetSelectionRange 与 uri/range）；`readDartDefinitions`/`readDartReferences`；共享 session 生命周期，advertise definition linkSupport；保留 `code_symbols` 回归 | **已完成** |
| LH-9.2 | `code_definition` / `code_references`（edit 工具面只读） | 输入 path+1-based line/column，可选 max_items 1–100（默认20）/timeout_ms 1000–60000（默认20000）/references `include_declarations` bool 默认 false；1-based range/selection、去重、目标 SHA-256、workspace 外 URI 标注不 hash；≤12000 字符与截断；readonly 不暴露、只读不授予 edit、不改 `_observedHashes` | **已完成** |
| LH-9.3 | 真实 LSP 回归 | 临时真实 Dart 包 + 真实 language server（不 mock）：class constructor/function/method definition、references 默认排除/包含 declaration、max_items 截断、无结果、越界/坏输入/缺 Dart、慢 `.bat` 超时 kill、workspace 无 `.dart_tool` 写；全量门（≥169 测试） | **已完成** |
| LH-9.4 | 收尾 | quality §4.36、README/AGENTS/roadmap、task card、本地 commits、工作树干净、无新依赖/许可变化、不 push/tag | **已完成** |

## 4. 安全与约束

- 只读 LSP 方法：initialize/initialized/didOpen + `textDocument/definition` 或
  `textDocument/references` + shutdown/exit；不调用 rename/applyEdit/completion。
- 输入路径经 `_canonicalExisting` containment+symlink 校验且必须为 `.dart`
  普通文件；line/column 必须为正且 line/column 在文件范围内；超时直接终止并
  明确 error；不写文件/不建 `.dart_tool`/不改 `_observedHashes`。
- 目标在 workspace 内显示相对路径并附查询时 SHA-256；workspace 外的 URI 显示
  原文（截断）并标注 `[outside workspace; not hashed]`，不读/不 hash 外部文件。
- 不改 prompt 资产；两个新工具的 description/schema 每请求成本如实记录（非零
  token）；无新依赖；需决策/连续失败记录并停下。

## 5. 后续候选（本批不自动开始）

- LH-10：rename/completion/code actions 等真正写/补全能力（单独 ADR/任务卡）；
  worktree、子代理与其它 C5 候选保持待确认。

## 6. 交付结果（2026-12-20）

- 本地 commit（未 push/tag）：`ed9bcd7` — `feat: add Dart LSP definition and
  reference navigation`。
- `dart_lsp_client.dart`：抽取共享 `_withDartDocumentConnection`（code_symbols
  迁移后全部回归通过）；`DartLspLocation` 解析 Location/LocationLink 与
  targetSelectionRange；新增 `readDartDefinitions` / `readDartReferences`；
  initialize 增加 definition.linkSupport / references capability；LSP 错误/
  timeout/stderr drain/最终 kill 沿用。
- edit 工具面新增只读 `code_definition` / `code_references`（readonly 不暴露）：
  - `path`（`.dart`，`_canonicalExisting` containment+symlink）+ 1-based
    `line`/`column`（验证在文件行/列范围内）；
  - 可选 `max_items` 1–100（默认 20）、`timeout_ms` 1000–60000（默认 20000）；
    `code_references` 可选 `include_declarations` bool（默认 false）。
  - 输出 1-based range/selection 的 `- <rel> range=… selection=…` 行、去重、
    Summary、max_items 截断、workspace 目标文件 SHA-256；workspace 外 URI 标注
    `[outside workspace; not hashed]`；整段严格 ≤12000 字符。
  - 不写文件/不建 `.dart_tool`/不改 `_observedHashes`；未 read 的 edit 仍被拒；
    无新依赖、无 prompt 资产变化；两 tool schema 源码块约 1258+1366=2624 字符
    进入 edit 面每请求（非零 token）。
- 测试：新 `test/code/code_navigation_test.dart` 4 个，真实临时 Dart 包 + 真实
  language server（不 mock）：
  - definition：Greeter 构造调用 → constructor `range=3:3-3:22
    selection=3:3-3:10`；function add → `range=7:1-7:32 selection=7:5-7:8`；
    method greet → `range=4:3-4:44 selection=4:10-4:15`；空白位置无定义。
  - references：默认 include_declarations=false 只有 range=12，不含声明
    range=4；true 同时含 4 与 12；max_items=1 只 1 条 + item budget 截断、≤12000。
  - 两工具分别验证 readonly/edit 暴露、missing/escape/目录/非 dart/缺 path/
    line=0/column=0/行或列越界/缺 Dart 都明确 error。
  - Windows 假慢 `.bat` timeout_ms=1000 → `timed out after 1000ms`（<6s）。
  - 全量：**173 测试通过**（domain 38、contracts 2、adapters 89、UI 26、app 18；
    adapters 85→89，+4）、格式 103 文件 0 待改、架构 60 文件 0 违规、`flutter
    analyze` 无问题、`flutter build windows` Release 成功；无模型调用（0 tokens）。
- 限制：只读定义/引用（无 rename/completion/code actions/workspace symbols）；
  单 `.dart` source；每调用新起 language server 无常驻/无缓存；使用项目
  analysis_options/SDK；workspace 外目标仅显示 URI 不 hash；位置校验用行长度
  近似列边界；查询时改文件有竞争需重跑；仅 Windows 11 实测；timeout 直接杀
  language server 进程（非 job object）。
