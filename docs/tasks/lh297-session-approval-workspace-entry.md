# LH-297 编程助手长程任务卡：会话级审批 + 醒目新建工作区入口

> 状态：**实现并通过定向/全量测试**（2026-12-22）。

## 1. 会话级审批（按用户要求 2+3）

- `ChatController` 增加内存 `Set`：`_sessionApprovedTools`（key=toolName|target）
  与 `_sessionApprovedMcpServers`（mcp_call target 的 "server / tool" 前缀）。
  `_resetRuntime` 清空（新会话/切换会话/重连/workspace/profile变更均重置；重启
  天然不持久化）。
- `approvalHandler` 遇到已授权 key/server 直接返回 approved（不显示 pending）；
  `respondInputApproval(approved,{rememberForSession,rememberMcpServer})` 仅在
  `mcp_call`/`plugin_check` 可记住；server级仅 `mcp_call` 且 target 含 " / "。
  高风险 `browser_interact`/`desktop_*` 不受这两个 grant 影响。
- 审批面板 4 个按钮：拒绝 / 批准本次调用 / 本会话允许此工具（mcp_call、
  plugin_check）/ 本会话允许此 MCP server（仅 mcp_call 且可解析 server）。
  说明文案写明内存、换会话/工作区/重启失效。未添加“已授权列表/撤销”UI（留在
  后续 UX backlog）；现有 `startNewSession` 可清空。
- 新 controller 测试2：同工具两次只第一次弹窗且第二次自动通过、新会话后再次
  要求审批；server级批准跨该 server 不同工具自动通过。

## 2. 可见的“新建工作区”

- 用户反馈只看到“新会话”找不到新建工作区：侧栏 `_WorkspaceCard` 的小图标换成
  有文字 **打开/切换** 按钮。
- `workspace-switcher-dialog` 增加 app 注入的 `WorkspaceFolderCreator` provider；
  有实现时显示 **新建文件夹并打开**，先创建新空目录再走 `saveWorkspaceRoot`
  持久化/切换；无 provider 时按钮不显示。main 注入 `createWorkspaceFolder`：
  绝对路径校验、已存在拒绝、`Directory.create(recursive:true)` 后返回。
- 新 app test 验证创建空目录、existing/relative 拒绝；widget test 断言对话框有
  “新建文件夹并打开”按钮。既有 workspace 切换/最近列表/会话隔离保持。
- 仍未原生文件夹选择；路径输入/最近列表/新建文字按钮已可用。

## 3. 自动门

- 见 LH-296 §3 同一次最终 run：arch116、analyze无问题；domain95/contracts2/
  adapters312/UI55/app87=551测试、Windows Release35.7s；format在 `dart format`
  一个测试后225文件0改。`Two new controller tests`已随UI55通过；app87含新建目录test。

## 4. 提交

- 提交（未 push/tag）：`dc13f97` —
  `feat: add verification plugins, session approval grants and workspace creation`；随后 docs 收尾提交。
