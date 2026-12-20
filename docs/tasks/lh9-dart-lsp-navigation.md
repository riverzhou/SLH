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
