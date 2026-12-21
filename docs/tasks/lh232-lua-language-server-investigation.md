# LH-232 编程助手长程任务卡：LuaLS 3.19.4 真实 LSP 调查（不接入）

> 状态：**已完成调查（2026-12-21），未接入内置 preset、无生产/测试改动**。
> 官方 LuaLS 3.19.4 Windows x64 在真实自定义 LSP 探针中 documentSymbol 成功，
> 坏 Lua 语法诊断成功；但合法无诊断文件的首次 diagnostics 等待在两次独立运行中
> 均 30s 超时（isError=true），不满足“干净文件可得到 0 诊断”的契约，先不接入。

## 1. 临时工具与证据

- 官方 GitHub release API `LuaLS/lua-language-server` latest=3.19.4；临时下载
  <https://github.com/LuaLS/lua-language-server/releases/download/3.19.4/lua-language-server-3.19.4-win32-x64.zip>
  （4,504,607 bytes）到系统 temp `/tmp/slh-lua-3.19.4`，解压后
  `bin/lua-language-server.exe --version` 输出 `3.19.4`；LICENSE 为 MIT。
  仅用于临时探针，未入仓库/pubspec/全局 PATH；zip、解压目录、release JSON 与
  临时探针 test 文件均已删除。
- 探针使用可信 `SLH_LSP_SERVERS` custom server：`command` 指向临时 exe、
  `args: []`、`extensions:['.lua']`、`language_id:'lua'`，不修改 workspace
  command/env；调用真实 `code_symbols`/`code_diagnostics`（timeout_ms 30000）。
- 合法 fixture：`sample.lua` 有 `local function add(a,b)`、`local config = {name=
  "demo", count=3}`、`return { add=add, config=config }`，原 hash
  `8755f1cc...`。

## 2. 实际结果

- `code_symbols` isError=false：标题
  `Lua symbol outline (LSP documentSymbol via lua-language-server language-server)`，
  9 shown of 9 symbols，包括 `Function add detail=function (a, b)`（range/selection）、
  `Constant a`/`Constant b`、`Object config detail={name, count}`、
  `String name detail="demo"`、`Number count detail=3`、`Object return`、
  `Variable add`/`Variable config`；file sha256 正确、源 hash 不变。
- 合法文件首次 `code_diagnostics` 两次运行均：`isError=true`，
  `Lua diagnostics failed: Lua language server timed out after 30000ms; the
  server was stopped.`；两次都在约31s结束（重跑仍复现，不是首次冷启动）。
  说明在本次初始化/能力交互下，LuaLS 对无问题文件没有在该窗口内发送适配器等待的
  首次 `textDocument/publishDiagnostics`（或未发送空诊断）。
- 把同一文件改成坏 Lua（缺 `end`、`if true then` 等）后 `code_diagnostics`
  isError=false，约823ms返回真实诊断：`server: Lua (lua-language-server)`，
  6 shown of 6 matched，包含 `ERROR sample.lua:1:7 [miss-end] Miss corresponding
  'end' .`、`[keyword] <keyword> cannot be used as name.`、
  `[unknown-symbol] Unexpected symbol \`1\`.`；合法/坏文件 hash 行为正常。

## 3. 决策、限制、恢复队列

- 决策：**不接入** built-in preset。符号路径真实可用，坏语法诊断可用；但常见
  无诊断文件会每次等满30s并返回诊断失败，若接入将给用户常见路径带来假失败/
  超时，不符合现有 LSP diagnostics 契约。无生产/测试改动（只新增本调查卡与
  quality 记录）；不绕过适配器超时/首次 publish 语义，也不新增通用“无消息即成功”
  的宽松猜测。
- 后续可评估：等 LuaLS 新版本或文档明确的初始化/设置，使干净文件发送空
  `publishDiagnostics`（或安全纳入 pull diagnostics）；需要重新用相同合法/坏
  fixture 验证后再考虑 preset。不能把本调查当成 Lua 支持已交付。
- 无新依赖/权限/存储/prompt；当前测试基线仍 domain89/contracts2/adapters301/
  UI38/app67 共497，format184/arch95。仅文档变更，无全量重跑；git diff 检查
  干净后本地 docs commit。

## 4. 验证与提交

- 文档提交（未 push/tag）：`ddbee48` —
  `docs: record LuaLS diagnostics investigation without preset`；本轮无生产/测试
  代码改动、无全量门重跑（沿用 LH-231 通过的 497/format184/arch95 基线）。
