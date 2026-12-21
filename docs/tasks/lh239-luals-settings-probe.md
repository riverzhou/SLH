# LH-239 编程助手长程任务卡：LuaLS 合法 settings 探针（仍不接入）

> 状态：**已完成调查（2026-12-21），无生产/测试/依赖改动**。LH-238 因 GitHub
> 网络阻塞未做设置探针；本轮改用 GitHub API asset endpoint 成功取回官方
> LuaLS 3.19.4 并执行 legal custom settings 探针，合法干净文件仍等待
> publishDiagnostics 30s 超时，因此继续不接入内置 Lua preset。

## 1. 本轮网络获取与设置探针

- 常规 GitHub release URL 超时后，GitHub API
  `repos/LuaLS/lua-language-server/releases/tags/3.19.4` 可访问，获取 Windows
  x64 asset id `873951861`；通过
  `api.github.com/repos/LuaLS/lua-language-server/releases/assets/873951861`
  + Accept octet-stream 下载，首次请求超时后 curl 重试成功取得完整
  4,504,607 bytes zip，临时解压 `bin/lua-language-server.exe`。
- 临时 custom SLH_LSP_SERVERS（仅系统 temp）：display_name Lua、.lua→lua、
  args []；**合法 settings**
  `{'Lua': {'diagnostics': {'enable': true, 'workspaceDelay': 0,
  'workspaceRate': 100}}}`。合法 fixture
  `local function add(a,b)... local config={name="demo",count=3} ... return ...`。
- 真实结果（timeout_ms 30000）：
  - `code_symbols` isError=false：9 shown of 9 symbols（Function add、
    Constant a/b、Object config、String name、Number count、Object return、
    Variable add/config），file sha256正确，说明 server 正常响应符号。
  - `code_diagnostics` 30s后 `isError=true`：
    `Lua diagnostics failed: Lua language server timed out after 30000ms; the
    server was stopped.`；未得到干净文件0诊断，未发送/未被适配器接收空
    publish。此探针在 settings 配置下仍复现 LH-232 超时。
- 临时 zip/解压目录/release JSON/探针 test 文件均已清理；无新增依赖/代码/
  测试计数（仍498/domain89/contracts2/adapters302/UI38/app67、format184/arch95）。

## 2. 结论、限制、回滚

- 结论：合法 `Lua.diagnostics.enable/workspaceDelay/workspaceRate` settings
  未解决干净文件首次 publish 缺失，继续**不接入** built-in Lua preset；不修改
  适配器超时或静默判定语义，不把不完整证据说成 Lua 支持。
- 限制：只测一个干净 fixture + 单 settings 组合，未穷举 LuaLS 全部配置/
  pull diagnostics/其他版本；坏语法诊断行为沿用 LH-232真实成功记录；仅 Windows。
- 仅 docs，不重跑全量门（沿用 LH-234 的498基线）；回滚：移除本卡、补记/quality
  即回 LH-238。

## 3. 验证与提交

- 文档提交（未 push/tag）：`968bcbd` —
  `docs: record LuaLS diagnostics settings probe remains blocked`；无生产/测试
  改动，沿用 LH-234 的 498/format184/arch95 基线。
