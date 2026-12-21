# LH-238 编程助手长程任务卡：LuaLS 干净文件诊断后续调查（仍不接入）

> 状态：**调查已收束（2026-12-21），无代码/测试/依赖改动**。本轮尝试用合法
> custom `settings` 复查 LuaLS 3.19.4 的干净文件首次 publish 缺失，但 GitHub
> 重新下载连续 TLS重置/超时；结合适配器代码与 LSP 语义复核，仍保持不接入。

## 1. 复核证据

- LH-232 已记录真实 LuaLS 3.19.4 探针：合法 fixture documentSymbol 9/9 成功，
  坏 Lua 语法诊断6 ERROR成功，但合法无诊断文件在两次运行都等首次
  `textDocument/publishDiagnostics` 30s超时（isError=true）。
- 本轮检查 `language_server_client.dart`：`readDiagnosticsBatch` 调用
  `waitForInitialDiagnostics`，后者循环直到 `_publishedDiagnostics` 出现该 URI
  的 publish；未实现 pull diagnostics，也无“静默即0诊断”的宽松回应。
  `initializeWorkspace` 的标准 client capabilities 不声明额外的 pull 诊断能力。
- 本轮尝试重新临时下载官方 LuaLS 3.19.4 win32-x64 zip 以测试合法 custom
  settings（如 diagnostics.enable=true），GitHub 连接连续重试仍失败（curl
  exit35/28，三次尝试后跳过）；临时目录已清理，未声称做过设置探针。
- 外部资料复核强调 LSP 服务端可能对干净文件延迟/省略空 diagnostics；不能
  以预设超时或静默作为可靠 clean 信号，否则通用适配器会制造 false clean。
  在未有真实干净文件成功证据前不添加 Lua preset，也不改全局首次 publish 语义。

## 2. 限制、结论、回滚

- 结论：**不接入**；仍需重新下载/设置探针或查清 LuaLS 配置后再决定。
  保留 LH-232/234 的其它语言能力与 guard 不变；测试基线仍498（domain89/
  contracts2/adapters302/UI38/app67）、format184/arch95；仅 docs，不重跑全量门。
- 回滚：移除本调查卡/quality记录即回 LH-237；无依赖/存储/schema迁移。
- 后续：LH-239 已通过 GitHub API 成功临时取回 LuaLS 并执行合法 settings 探针，
  干净文件仍30s超时，继续不接入；详见 `lh239-luals-settings-probe.md`。

## 3. 验证与提交

- 文档提交（未 push/tag）：`b520b6d` —
  `docs: record LuaLS clean diagnostics follow-up blocked by network`；无生产/测试
  改动，沿用 LH-234 的 498/format184/arch95 基线。
