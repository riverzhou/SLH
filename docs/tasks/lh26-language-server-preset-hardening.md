# LH-26 编程助手长程任务卡：真实多语言 server 验证与协议兼容加固

> 状态：**已完成（2026-12-20）**。承接 LH-22–LH-25；用户已授权按长程目标自主
> 排期并继续执行。本卡针对“所有语言”目标中尚未真实运行的内置 presets 做验证与
> 兼容修复；不新增应用依赖或自动下载行为。

## 1. 目标

1. **真实 server 覆盖**：用本机临时目录安装的真实 pyright 1.1.414、
   typescript-language-server 6.1.0 + TypeScript 5.9.3、rust-analyzer 1.98.1 验证
   内置 Python / TypeScript / Rust presets（与已实测的 Dart/gopls/clangd 合并）；
   测试条件不满足时跳过，不伪装通过；本地临时工具在 `.local/`（已忽略），不进仓库
   依赖/发布包。
2. **跨平台 URI 兼容**：真实 pyright/rust-analyzer 在 Windows 发布的
   `publishDiagnostics` URI 可带小写盘符或 `%3A` 编码，而客户端请求 URI 由
   `Uri.file` 生成；把 diagnostics map 按规范化文件路径（Windows 小写）匹配，
   避免诊断已到却超时；只影响匹配不改变输出路径。
3. **客户端能力声明补齐**：对非 Dart 内置 server 在 initialize 声明
   `publishDiagnostics`（TS server 据此启用诊断推送）、completion、codeAction
   （literal/preferred/disabled）、rename、formatting；Dart 路径保持原能力面。
   `code_actions` 对 clangd 因此得到真实 CodeAction 预览（quickfix edit/preferred），
   更新对应回归断言；其它工具行为保持。
4. **Rust readiness/清理加固**：为内置 rust-analyzer 声明
   `experimental.serverStatusNotification` 并等待 `experimental/serverStatus`
   `quiescent=true` 后再发语义请求（否则早期 hover/definition 返回 null 或
   content-modified）；Windows LSP 进程 finally 先 `taskkill /PID /T /F` 清理包装器
   的整棵进程树，再直接 kill/等待退出，避免临时目录被遗留子进程占用；无新依赖。
5. **证据/收尾**：新增真实 Python/TS/Rust preset 测试（符号/导航/诊断/Rust
   quiescence），扩展 fake LSP 验证客户端 capability 与 alternate URI，Dart 原回归；
   全量门禁、文档/任务卡/ADR 补记、本地 commit、工作树干净。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-26.1 | URI 规范化 + capabilities | diagnostics 在 pyright/rust-analyzer/TS 真实到达；TS 诊断启用；定制 fake 用 alternate URI + require publish cap 通过 | **已完成** |
| LH-26.2 | Python/TS/Rust 真实 preset 测试 | 3 个新测试真实运行（env/PATH 可用时），真实 symbols/navigation/diagnostics；无工具时跳过 | **已完成** |
| LH-26.3 | Rust readiness + 进程树清理 + 安装提示 | Rust hover/definition 在 quiescence 后正确；任务结束无残留进程/锁；TS install hint 写明 TypeScript 5 兼容 | **已完成** |
| LH-26.4 | 收尾 | quality/README/AGENTS/roadmap/architecture/ADR/任务卡、全量门禁、本地 commit、干净树 | **已完成** |

## 3. 明确不做

- 不把本地临时安装的 server 加入应用依赖、第三方声明或自动下载；产品仍只从
  内置 presets/可信环境选择已有可执行文件。
- 不为每个 server 增加专属语法适配或完整 settings 同步；`didChangeConfiguration`/
  resource ops/全仓诊断/后台常驻仍不做。
- 不改变 Dart 内置路径 capabilities/输出语义，不删除/弱化既有断言；clangd
  codeAction 断言随真实新能力改为验证 quickfix edit/preferred（更具体）。

## 4. 成本、风险与回滚

- 新测试无新运行时依赖/prompt 资产/工具；真实 server 仅在本地验证时运行（显式
  `SLH_*_PATH` 或 PATH 可用）。只变更 client capabilities、URI key、Rust readiness
  与 Windows 清理；回滚为 revert feature commit（Dart 原行为保持）。
- `taskkill` 参数数组直传，无 shell；只针对本进程启动的 LSP pid `/T /F`；仅
  Windows，失败回退直接 kill。风险是误杀共享 pid？pid 来自当前子句柄且生命周期
  内，清理前进程已退出时 taskkill 无害失败。
- URI key 仅用于 diagnostics 内部匹配，不把降小写路径用于文件访问/写入；非 Windows
  保持精确大小写。

## 5. 交付结果

- **修复**：① `_lspUriKey` 规范化 `publishDiagnostics` 内部匹配 key（Windows 文件
  路径小写/解码 `%3A`；非 file URI 原样），修复 pyright/rust-analyzer 诊断已到达
  仍超时问题；② 非内置 Dart client capabilities 增补 publishDiagnostics/
  completion/codeAction/rename/formatting，TS 开始推送诊断、clangd 返回真实
  CodeAction literal quickfix preview（C 测试断言更新为更具体结果）；③ 内置 Rust
  preset 等 `experimental/serverStatus quiescent=true` 后再查（hover/definition
  修复）；④ Windows LSP finally 用 `taskkill /PID /T /F` 清理包装器子树，再直接
  kill/等待；⑤ TS install hint 指明兼容 TypeScript 5。
- **真实工具/版本**：本机 `.local/lsp_tools`（忽略）临时安装 pyright 1.1.414、
  typescript-language-server 6.1.0 + TypeScript 5.9.3；rustup component add
  rust-analyzer 1.98.1。未加入 pubspec/lockfile/第三方声明，产品不自动下载。
  Windows 11 + Dart 3.14.0 + 已有 gopls v0.23.0/clangd 21.1.8。
- **真实证据**：新增 `multi_language_preset_servers_test.dart` 3 测试：
  - Python：真实 symbols（Function add/use、Variable a）、definition
    `main.py range=1:5-1:8`、hover `def add(...)-> int`、diagnostics
    `ERROR main.py:6:19 [reportArgumentType]` + SHA-256；
  - TypeScript：真实 symbols/definition/hover、diagnostics
    `ERROR src/main.ts:6:17 [2345] Argument of type 'string'...` + SHA-256；
  - Rust：真实 symbols/fields/methods/main、quiescent 后 hover
    `fn greet(&self, prefix: &str) -> String` 与 definition 6:5-8:6/selection
    6:8-6:13、clean diagnostics 0 matched；
  - fake LSP 启用 `require_publish_capability` + `alternate_diagnostic_uri`，原有
    14 次 didOpen/diagnostics/actions 回归与 Dart/Go/C/C++ 回归通过。
- **全量门禁**：220 测试通过（domain 38、contracts 2、adapters 136、UI 26、app 18；
  adapters 133→136，+3）、格式 117 文件 0 待改、架构 61 文件 0 违规、
  `flutter analyze` 无问题、`flutter build windows` Release 成功；无模型调用
  （0 tokens）、无新增 pub 依赖/许可变化。
- **未验证/限制**：真实测试条件依赖本机 server（缺失时跳过）；Rust quiescence 仅
  内置 preset，custom 配置未暴露该开关；TypeScript 7.1.2 与 TS server 6.1.0
  不兼容（需 TS5，已写 install hint）；其他任意 server 仍取决于自身 capabilities/
  通知；didChangeConfiguration/settings、pull diagnostics、resource ops、全仓
  诊断/格式化、后台常驻、其他平台未做/未测。
- **回滚**：revert feature commit；Dart 内置 capabilities/行为与工具描述保持。
  详细见 quality §4.53。
- **本地提交（未 push/tag）**：`cd385cc` — `fix: harden real language server
  presets`；本卡收尾文档另见随后 `docs: close LH-26 ...` 提交。
