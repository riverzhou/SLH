# LH-24 编程助手长程任务卡：多语言诊断与 Code Actions

> 状态：**已完成（2026-12-20）**。承接 LH-22/23 的可信 LSP 注册表与只读工具；
> 用户已授权按长程目标自主排期、持续推进。本卡只扩只读诊断与 code-action
> 预览，不扩写操作，不改 Stage C 顺序。

## 1. 目标

1. **通用 LSP diagnostics 收集**：在共享连接上等待 `textDocument/didOpen` 后的首个
   `textDocument/publishDiagnostics`（目标 URI，包含空诊断列表）；解析 severity/
   code/source/message/range，保留每服务端 timeout/kill/清理；不让等待无限挂起。
2. **`code_diagnostics` 多语言**：
   - Dart 文件/目录或无 paths 的旧 `dart analyze --format machine` 语义完全保持；
   - 非 Dart 时要求显式 1–20 个 workspace 文件、同一可信 server，按 path 扩展名
     选择内置/自定义 LSP server；拒绝目录/混合 server（清晰 error）；
   - 等待真实 publishDiagnostics，severity 过滤（error/warning/info→LSP 1/2/3，
     hint 计 below threshold）、max_items 1–100、timeout 1000–120000 总计预算；
     输出真实 code/message/1-based file:line:column、文件 sha256、截断/统计；
     只读、不改 `_observedHashes`、不写文件。
3. **`code_actions` 多语言**：沿用 path+1-based line/column 与可选 range schema；
   按扩展名选 server；非 Dart 在构造 context 前等待初始 diagnostics（真实 clangd
   quickfix 需要该 context）；仍只读预览，不应用 edit/command、不写文件。
4. **证据**：真实 gopls（Go）/clangd（C/C++）diagnostics 与 actions；自定义 fake
   LSP 子进程 diagnostics（warning/error 过滤/截断/超时）与 action preview；
   Dart 既有回归；全量门禁与文档同改。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-24.1 | 通用 LSP diagnostics | wait/parse/severity/filter/timeout；publish 空列表也完成；无固定 sleep；不泄露/不落盘 | **已完成** |
| LH-24.2 | `code_diagnostics` 多语言 | Dart 语义保持；非 Dart 显式文件/单 server；真实 gopls/clangd 输出 hash/位置；过滤/截断/缺 server/错误路径 | **已完成** |
| LH-24.3 | `code_actions` 多语言 | 真实 gopls/clangd 与 fake LSP；非 Dart 初始 diagnostics context；仍只预览不执行；capability/error/边界 | **已完成** |
| LH-24.4 | 收尾 | task card/quality/README/AGENTS/roadmap/architecture/ADR 补记、全量 format/analyze/architecture/tests/build、本地 commit、干净工作树 | **已完成** |

## 3. 明确不做

- 不把 `code_format` / `code_rename_preview` / `code_rename_apply` 多语言化（下一卡）；
- 不支持非 Dart `code_diagnostics` 的目录/工作区全量递归、多语言混合一次调用、
  pull diagnostics 或后台索引；要求显式文件和单一 server；
- 不增加依赖/常驻 server/自动下载/UI 配置/新模型/键鼠输入/插件。

## 4. 安全、成本与回滚

- `paths`/`path` 均走既有 canonical containment/symlink 规则；仍是数据，不是
  command/args/env。`SLH_LSP_SERVERS` 信任链/严格校验不变。
- 首个 publish 等待复用连接 deadline/timeout，finally 关 stdin/kill/2s 等退出，
  不留常驻进程；不会固定 sleep。若 server 不发布 diagnostics，等待明确 timeout。
- R1：只更新 `code_diagnostics` 与 `code_actions` description（及相应读输出），
  不新增工具/常驻 prompt/资产版本；记录字符差与关闭/回滚方式（revert feature
  commit）。非 Dart 诊断需要显式 paths 的语义在 schema description 说明。
- 遇到权限/依赖/需要用户决策或连续失败时保留恢复点并停，不伪造。

## 5. 交付结果

- **已落地**：共享 LSP client 新增 `LspDiagnostic` 解析与
  `waitForInitialDiagnostics(uri)`（didOpen 后首个 publishDiagnostics，空列表也
  完成；severity 1/2/3/4→ERROR/WARNING/INFO/HINT、缺失按 warning；沿用总
  deadline/timeout/kill）。`readDiagnostics` 与 `readCodeActions` 使用该等待。
  `code_diagnostics` 对非 Dart 支持显式 1–20 个同 server workspace 文件，Dart
  文件/目录或无 paths 保留原 analyzer 路径；`code_actions` 按扩展名多语言化，
  非 Dart 先等首 diagnostics 构造 context，仍只预览不应用/不写文件。无新依赖/
  工具/prompt 资产。
- **安全/边界**：路径仍 canonical/symlink containment，仅数据、不是命令来源；
  无固定 sleep、每请求由总 deadline 约束、finally 清理 server；目录/混合 server
  明确 error；不写文件/不改 `_observedHashes`；readonly 工具不暴露这些代码工具。
- **真实证据**：Windows 11、Dart 3.14.0、gopls v0.23.0、clangd 21.1.8。
  - Go `broken/bad.go`：`ERROR broken/bad.go:4:2 [UndeclaredName] undefined:
    missingName` + SHA-256；`main.go` 15:13 的 gopls code actions 含
    `Inline call to Println`（6 项，preview only）。
  - C `bad.c`：`ERROR bad.c:5:1 [expected_semi_after_stmt]` 与 `ERROR
    bad.c:8:17 [-Wimplicit-function-declaration]` + SHA-256；5:2 得 clangd
    `Apply fix: insert ';'`（Command quickfix）；这依赖首 diagnostics context。
  - fake LSP：publish warning+error 两条，`min_severity=error` 过滤 1 条 below、
    `max_items=1` 截断、code_actions 预览 quickfix edit 与 command；另增 1 个
    “server 从不 publish diagnostics” timeout 测试（1000ms，<6s 结束）。
- **全量门禁**：215 测试通过（domain 38、contracts 2、adapters 131、UI 26、app 18；
  adapters 130→131，+1），格式 116 文件 0 待改，架构 61 文件 0 违规，
  `flutter analyze` 无问题，`flutter build windows` Release 成功；无模型调用
  （0 tokens）。
- **未验证/限制**：非 Dart diagnostics 只支持显式文件、单一 server；不支持目录/
  全仓递归、pull diagnostics、didChangeConfiguration 或后续多次 publish 汇总；
  Rust/Python/TypeScript 仅 preset/配置路径，无真实 server 运行证据；gopls/clangd
  其他平台未测；`code_format` / `code_rename_*` 仍 Dart-only。
- **回滚**：revert 本 feature commit（或关闭非 Dart 扩展/不配置 server 即不进入
  LSP 路径；Dart 原 analyzer/ LSP 路径不动）。详细见 quality §4.51。
- **本地提交（未 push/tag）**：`f040c0d` — `feat: add multi-language diagnostics
  and code actions`；本卡收尾文档另见随后 `docs: close LH-24 ...` 提交。
