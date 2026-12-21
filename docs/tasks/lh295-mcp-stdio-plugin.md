# LH-295 编程助手长程任务卡：本地 stdio MCP 工具插件 MVP

> 状态：**MCP stdio MVP 已实现，真实 Chrome Browser MCP 测试通过**（2026-12-22）；
> 项目验证检查插件仍待实现。范围：本地可信 stdio、tools only、逐调用审批；
> 不做远程 OAuth、市场、资源/采样/通知、常驻 daemon或系统沙箱。

## 1. 实现

- 新 `packages/slh_adapters/lib/src/plugins/mcp_stdio_plugin.dart`：
  `McpStdioPluginConfig`；`discoverMcpStdioTools` 启动本地 server→initialize→
  notifications/initialized→tools/list→关闭；`McpStdioTool` 每次 `call` 先向
  既有 `SlhInputApprovalBroker` 请求逐调用批准（toolName `mcp_call`，显示 server/
  原工具/参数摘要/超时），批准后才 `Process.start`（runInShell:false、清洗env、
  cwd工作区或当前目录；无 shell 解释），initialize→tools/call→关闭进程；20/30s
  可配超时1..60、输出≤24000、错误/超时/拒绝均 fail-closed；无后台常驻进程。
  Adapter 公共导出；`SlhToolSpec` 读取 MCP inputSchema/readOnlyHint/描述。
- 新 `apps/slh_app/lib/src/mcp_plugin_loader.dart`：从
  `%LOCALAPPDATA%\slh_app\plugins\mcp\*.json` 严格加载 `slh.mcp.v1`：id/name/
  description/command/args(≤32)/enabled 默认false/timeout1..60/maxTools1..64；
  单文件≤64KiB、≤16文件；坏/重复/未知字段忽略且不回显原文。
- main：仅 enabled true 的配置在启动时 discover；失败跳过；Tools与共享
  `SlhInputApprovalBroker` 通过新 `PersistentAppSettingsBackend.attachPluginTools`
  附加，重建真实连接。`chatConnectionFromEnvironment` 增 extraTools/
  extraApprovalBroker；无工作区也可用；不误加 controlled-input tools（修复
  prompt版/审批broker分离）；`ChatConnection.pluginToolNames`。
- 输入区插件菜单显示 “MCP 工具：N 个已加载（调用时逐次审批）”。

## 2. 自动验证

- adapter 真实 stdio fake server 测试1（dart test，用时~2s）：discover三工具；
  未审批不启动进程；批准后 echo:hello；审批请求含 server/工具/args；拒绝不启动；
  MCP isError→SlhToolResult.error；慢工具超时并清理；空参数/坏参数由 server 返回。
- app mcp loader测试2：enabled默认false、有效/禁用配置、坏schema/未知字段跳过、
  errors不含raw；extraTools+broker注入连接、pluginToolNames正确、无工作区时
  codeReadOnly/Edit false、promptProfileId null（不误加控制工具）。
- 全量门ALL_PASS：architecture114文件0违规、analyze无问题、format220文件0改、
  domain95/contracts2/adapters311/UI53/app85=**546**测试、Windows Release37.9s。

## 3. 真实 Chrome Browser MCP 验证

- 本机已装 `@browsermcp/mcp@2.5.0`（npm npx cache中的dist/index.js；Chrome扩展
  daemon已在运行）。用SLH adapter直接连真实server：discover **1工具**
  `mcp_browsermcp_browser`，inputSchema要求 commands 字符串；批准日志
  `mcp_call: Browser MCP / browser`。空参数→server明确返回“commands 是字符串”；
  `get url`在未选tab时返回明确无tab错误（协议/错误真实透传）；只读
  `tab list` **成功**，返回Chrome当前2个标签页（内容未写入文档/仓库）。
- 将同一配置写入本机
  `%LOCALAPPDATA%\slh_app\plugins\mcp\browsermcp.json`（不入库），用新构建
  Release重启；真实UI插件菜单出现 “MCP 工具：1 个已加载（调用时逐次审批）”。
  未在SLH UI模型中实测由模型发起 MCP tool-call（adapter真实调用+app加载计数已证；
  现有SLH模型路由/审批UI链路由单元测试保证）。
- `.local/browsermcp_probe.dart` 仅临时探针，未入库；真实Browser MCP操作可能受
  当前Chrome标签/扩展连接状态影响，错误会如实返回。

## 4. 限制 / 下一步

- 只支持 tools（不包含 MCP resources/prompts/sampling/notifications）；远程HTTP/
  OAuth/市场不支持；每次调用冷启动 server（无daemon），开销可见。
- 用户本地可信配置为显式opt-in；无UI编辑/安装；env仅白名单清洗；不是系统沙箱。
- 下一项：项目验证检查插件（复用有界命令/审批，显式触发不后台跑）。

## 5. 提交

- MVP 提交（未 push/tag）：`2cd77aa` —
  `feat: add local stdio MCP tool plugins with per-call approval`；随后 docs 收尾提交。
