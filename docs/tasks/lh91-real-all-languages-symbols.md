# LH-91 编程助手长程任务卡：all_languages 工作区符号真实 Dart+Go 验证

> 状态：**已完成（2026-12-21）**。本轮沿用编程助手长程目标授权；仅新增真实
> 多语言 LSP 回归测试，不改生产代码/工具 schema/依赖/权限。

## 1. 背景与目标

LH-89 交付的 `code_workspace_symbols all_languages:true` 只有双 fake server
测试，尚未在真实多语言 LSP 上验证分组/seed/workspace-symbol 行为。补齐一个
真实（本机安装的 gopls 与 Dart SDK）跨语言回归：

1. 临时 workspace 同时有 Go（`go.mod` + `main.go` 定义 `Widget` + `Greet`）与
   Dart（`lib/app.dart` 定义 `WidgetDart`）。
2. 调用 `code_workspace_symbols {'query':'Widget','all_languages':true}`（默认
   budgets）；断言 isError=false、多语言 header、
   `all_languages: 2 server group(s), one session per group`、
   `groups: Dart (lib/app.dart), Go (main.go)`、两组
   `--- Dart (seed lib/app.dart) ---` / `--- Go (seed main.go) ---`、
   各自 `Dart workspace symbol search` / `Go workspace symbol search`、
   `WidgetDart` 与 `Widget` 都出现、Summary/总输出≤12000。
3. 如 gopls/dart 不可用则跳过（本机可用；真实验证通过）；超时120s。
4. 不改变生产实现；保留 LH-89 fake 测试、旧单-server 测试；全量门禁/文档/commit。

## 2. 明确不做

- 不修改 `code_workspace_symbols` 生产逻辑/schema/description/R1；不新增工具/
  依赖/prompt/写权限；不修改任何真实 LSP 行为。
- 不声称覆盖所有 server/所有语言或符号完整性；仅验证本机 Dart+Go 两组的真实
  分组/seed/查询/输出路径；不并发/不跨组去重。
- 不引入真实 provider/模型调用；不使用用户仓库/秘密；只用临时目录 fixture。

## 3. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-91.1 | 临时 Dart+Go workspace 真实 LSP 回归 | 两组 header/seed/workspace search 均出现，两组符号 WidgetDart/Widget 可见，isError=false | **已完成** |
| LH-91.2 | 全量门禁/文档 | 302 测试（adapters205）、格式135、架构71、analyze/Windows Release；quality §4.117 | **已完成** |

## 4. 成本、风险与回滚

- R1 +0：无生产工具/description/schema/prompt 改动；只新增测试。
- 运行成本：仅测试额外启动一次 Dart LSP 与 gopls（本次约2s）；若工具链不可用
  则跳过；120s timeout；不连接网络/写 workspace 外除系统临时目录。
- 回滚：删除该测试与文档即可；不影响产品行为。

## 5. 交付结果

- `multi_language_lsp_test.dart` 新增 1 个测试
  `code_workspace_symbols all_languages uses real Dart and Go servers`：
  - 先检查 `gopls`、`dart` 命令可用性（不可用则跳过）；
  - 临时目录写 `go.mod`、`main.go`（type Widget / Widget.Greet / main）与
    `lib/app.dart`（class WidgetDart）；
  - 默认 `_tools(root.path)`（内置可信 server 配置）；
  - 调用 all_languages query Widget，断言多语言 header、2 groups、groups 行
    `groups: Dart (lib/app.dart), Go (main.go)`、两组 seed header、Dart/Go
    workspace search 输出、WidgetDart/Widget、Summary、≤12000。
- 全量门禁：**302 测试通过**（domain43/contracts2/adapters205/UI29/app23）、
  格式135、架构71、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 文档：README/AGENTS/roadmap/architecture/quality §4.117。
- 本地提交（未 push/tag）：`<LH91_FEAT_HASH>` —
  `test: verify all-language workspace symbols with real servers`；随后
  `docs: close LH-91 real all-languages symbols batch`。

## 6. 未验证与后续

- 仅验证本机 Windows 的 gopls/Dart SDK 两个真实 server 与一个小 fixture；
  未验证 Rust/Python/TS/自定义 server 的 all_languages 组合、所有包/seed 覆盖、
  并发/超时/更大仓库性能；fake 测试覆盖预算/错误参数，真实测试覆盖正常路径。
- 未验证其他平台/Go/Dart 版本；C4 受控输入仍等待用户确认。
