# LH-23 编程助手长程任务卡：多语言补全与工作区符号

> 状态：**已完成（2026-12-20）**。承接已完成的 LH-22；用户已授权按长程目标
> 自主排期、持续推进。本卡只在既有可信语言服务器注册表上扩展两个只读工具，不改变
> Stage C 顺序，不把未验证的写操作/全语言覆盖称为完成。

## 1. 目标

LH-22 已让 `code_symbols` / `code_definition` / `code_references` / `code_hover`
按扩展名使用真实 LSP server。本轮把同一通用层继续用于：

1. **`code_completion` 多语言化**：沿用 path + 1-based line/column schema；使用
   `_languageServerForFile` 选择 server；真实 `textDocument/completion`，保留
   capability 门、Dart analyzerStatus barrier、输出裁剪/哈希/read-only 边界；
   只读、不插入/不写文件/不改 `_observedHashes`。真实 gopls/clangd 与自定义
   fake LSP 回归。
2. **`code_workspace_symbols` 多语言化**：新增**可选** `path`（workspace 相对
   源文件）用于选择语言 server 并作为一次 didOpen 的 seed；省略时保持 Dart
   默认，完全兼容现有调用。非 Dart 在 `workspace/symbol` 前用有界
   `textDocument/documentSymbol` 请求作分析 barrier（仅在 server 声明该能力时）；
   输出 kind/name/container/1-based range/seed sha256/目标文件查询时 SHA-256；
   继续 max_items、timeout、≤12000 字符边界，不写文件/不改 hash。
3. **配置/安全**：复用 `SLH_LSP_SERVERS` 与内置 presets；不新增命令来源、依赖、
   网络、存储、常驻进程。能力缺失/未知扩展/缺 server/路径越界保持明确 error。
4. **真实证据**：Dart 既有回归；真实 gopls（Go）与 clangd（C/C++）的 completion
   和 workspace symbols；fake LSP 子进程验证自定义 server 的 completion/
   workspace/symbol 协议与 initialize/languageId 传递；全量门禁同改文档并提交。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-23.1 | `code_completion` 多语言 | gopls/clangd/fake LSP 返回真实补全；Dart 输出/semantics 保持；未知扩展/缺 server/capability error；≤12000/read-only | **已完成** |
| LH-23.2 | `code_workspace_symbols` 多语言 | 可选 path 选 server+seed barrier；Dart 无 path 兼容；gopls/clangd 真实结果；路径/能力/越界 error；目标 hash 与 seed hash；≤12000 | **已完成** |
| LH-23.3 | fake LSP 与边界回归 | 自定义 server completion/workspace symbol 实际路由；languageId/initializationOptions；schema 参数拒绝 | **已完成** |
| LH-23.4 | 收尾 | quality/README/AGENTS/roadmap/task card、全量 format/analyze/architecture/tests/build、本地 commit、干净工作树 | **已完成** |

## 3. 明确不做（本批）

- 不把 `code_actions` / `code_format` / `code_rename_preview` /
  `code_rename_apply` / `code_diagnostics` 多语言化（另卡；写操作与 diagnostics
  通知等待需要独立设计与测试）；
- 不增加常驻 LSP、后台索引、自动安装/下载 server、工作区级配置、UI 设置、新
  provider/依赖/模型、C4 键鼠输入或插件；
- 不改变 `code_workspace_symbols` 省略 path 时默认 Dart server 的旧语义；不改变
  readonly 工具面不暴露代码智能工具、edit mode 才暴露的边界。

## 4. 安全、成本与回滚

- `path` 只按 workspace containment/symlink canonicalize 规则解析；它是数据输入，
  不能传 command/args/env。`SLH_LSP_SERVERS` 仍仅进程环境，沿用 LH-22 的严格校验/
  fail-closed/无 shell 规则。
- 每个调用仍有硬 timeout，结束 kill/清理；textDocument/documentSymbol barrier 与
  workspace/symbol 都走同一 timeout 预算；没有固定 sleep。
- R1：只更新两个工具 description；`code_workspace_symbols` 新增可选 path schema；
  不新增常驻提示/工具数量/资产版本。模型因此知道两个工具已支持扩展名选择的 LSP，
  并可为 workspace symbols 指定 seed 文件。记录 description 字符差与回滚（revert
  feature commit；省略 path 的 Dart 行为不变）。
- 失败/新依赖/权限边界冲突时记录恢复点并停，不伪造通过。

## 5. 交付结果

- **已落地**：`code_completion` 按 path 扩展名选择可信 LSP server（Dart 保留
  analyzerStatus/documentSymbol barrier；其他 server 直接真实 completion）；
  `code_workspace_symbols` 新增可选 `path` 选 server 并 didOpen 作 seed，非 Dart
  在 workspace/symbol 前做有界 documentSymbol barrier（仅当声明），省略 path
  保持 Dart 默认。`code_workspace_symbols` 输出新增 seed sha256；目标文件 SHA-256/
  max_items/timeout/≤12000 边界保持。无新依赖/工具/prompt 资产/常驻 server。
- **安全**：path 走既有 containment/symlink 校验且只是数据；未扩 command/args/env
  来源、未改 `SLH_LSP_SERVERS` 严格校验；无固定 sleep；只读观测不授予编辑权限，
  不改 `_observedHashes`、不写文件。
- **真实验证**：Windows 11 + Dart 3.14.0、gopls v0.23.0、clangd 21.1.8；
  `multi_language_lsp_test.dart` 扩展 Go/C/C++/fake LSP 用例：真实 gopls
  completion（含 Widget）与 workspace symbol（Widget.Greet、seed hash）；
  clangd completion（add）与 workspace symbol（Function add）；fake LSP
  FakeSuggestion/Class FakeThing、languageId=fake-lang/initializationOptions 到达，
  wire log 6 次 didOpen；空白/不存在/无 server path 被拒。测试函数数未增（仍 6），
  全量仍 214。
- **全量门禁**：214 测试通过（domain 38、contracts 2、adapters 130、UI 26、app 18），
  格式 116 文件 0 待改，架构 61 文件 0 违规，`flutter analyze` 无问题，
  `flutter build windows` Release 成功；无模型调用（0 tokens）。
- **未验证/限制**：只把 completion 与 workspace symbols 加入多语言；Rust/Python/
  TypeScript 仍仅 preset/配置路径；clangd workspace symbols 受索引/
  compilation database 影响且不保证全仓索引完整；gopls 可能返回 stdlib 命中并标
  outside workspace；`code_actions`/`code_format`/`code_rename_preview`/
  `code_rename_apply`/`code_diagnostics` 仍 Dart-only；其他平台未测。
- **回滚**：revert 该 feature commit；或只回退对两个 handler/schema description
  的改动，Dart 省略 path 的旧语义不变。详细证据见 quality §4.50。
- **本地提交（未 push/tag）**：`8a87118` — `feat: add multi-language completion
  and workspace symbols`；本卡收尾文档另见随后 `docs: close LH-23 ...` 提交。
