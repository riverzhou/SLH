# Super Light Harness（SLH）

SLH 是一个 **本地优先、服务本地推理小模型的轻量级 Harness**，追求
**效率、效能、快速、节省**：由 Flutter 桌面应用和 `slh_chat` CLI 组成，
连接 OpenAI Responses / Anthropic Messages 兼容端点，把“理解代码 → 精准修改 →
运行项目验证 → 留下证据”的能力交给模型，同时把权限、上下文预算、工具执行和
失败边界留在本机。

**目标平台**：Windows 10/11、macOS 27+、Ubuntu 26.04+、Android、iOS、鸿蒙。
当前 `v1.0-rc1` **只在 Windows 10/11 上实现并验收**；其他平台是后续目标，
尚未构建/验证，不代表现在已支持。六平台路线与 D 阶段见
[docs/roadmap.md](docs/roadmap.md)。

> **当前版本：`v1.0-rc1`（内部候选版，2026-12-22）**
>
> 已修复多工作区、会话持久化等可用性问题，并加入三类简单插件。
> 这是 Windows-first 的内部试用版，**不是**已签名/已发行的安装包；
> 其他目标平台尚未实现/验证。

## 现在能用什么

- **多工作区**：侧栏 **打开/切换** 按钮，输入路径或选择最近工作区；
  对话框可 **新建文件夹并打开**。当前工作区与“只读分析 / 编辑+bash”权限显示在输入区上方。
- **会话历史**：按工作区分别保存（没有工作区的纯聊天也独立保存）；
  侧栏可 **新建、切换、删除** 会话，重启后恢复上次会话并可继续对话。
- **代码任务**：工作区内的只读读取/搜索/符号导航/LSP 诊断；显式同意后可编辑文件、
  运行 bash、项目检查、测试结果/覆盖率解析、checkpoint、worktree 和只读 git。
- **受控观察与输入**：浏览器/UIA 只读观察，以及经逐调用审批的受控输入工具。
- **两个模型档案**：`cloud-deepseek-v4.1-flash`、`local-qwen4-35b-a3b-strata`；
  支持设置、策略、上下文预算与本地 Windows DPAPI 密钥存储。
- **三类简单插件**（默认安全关闭，详见下文）：工作流 Skill 包、本地 stdio MCP
  工具、项目验证检查插件。
- **图片**：单条消息最多 10 张；待发送图片显示 92×70 缩略图并可移除，已发送图片也有缩略图。

## 当前界面截图

以下三张为 **v1.0-rc1 Release 真实窗口在深色主题、3840×2160 下截取的最新截图**
（2026-12-22）。三次对话都是由 SLH 真实调用 **qwen4 via Strata Responses** 产生的，
界面显示 provider-reported usage、端到端耗时与平均 tok/s。截图保留真实窗口内容
（无密钥），没有合成数据、没有遮蔽。

![SLH Markdown 对话渲染：标题、列表、表格、引用与行内代码](docs/assets/v1-markdown-rendering.png)

*Markdown 对话渲染（真实 qwen4 回复）：标题、列表、表格、引用、行内代码与消息
时间/状态；provider-reported in 6,112 / out 185 / 缓存 3,325，端到端 11.4s，
平均 16.2 tok/s。*

![SLH 代码渲染：Dart 代码块高亮](docs/assets/v1-code-rendering.png)

*代码渲染（真实 qwen4 回复）：Dart 关键字/字符串/注释/行内 code 高亮；
provider-reported in 6,107 / out 652 / 缓存 3,325，端到端 23.5s，平均 27.7 tok/s。*

![SLH MCP 调用结果：全新会话里用 Browser MCP 搜索昨天三条要闻](docs/assets/v1-mcp-result.png)

*MCP 调用（真实 qwen4，全新 0 轮会话）：点名 `mcp_browsermcp_browser` 后发起单次
commands 链，选中 Chrome 元宝标签、输入并提交“2026-12-21 昨天最重要的三条新闻”的
查询、等待并读取结果；工具调用完成，qwen4 列出 3 条要闻摘要与来源。首次审批
使用“本会话允许此工具”。截图显示 `达到输出上限`（第三条来源被截断，正文到
LPR/世行/救助金为止）。provider-reported in 16,454 / out 1,603 / 缓存 10,066，
端到端 1m 09s，平均 23.0 tok/s。*

## 快速开始

环境：Windows 10/11、Flutter 3.50.1 stable / Dart 3.14；代码工具的 bash 需要
MSYS2/Git Bash。无可用 bash 时代码工具会 fail-closed 并给出原因。

```powershell
# 在仓库根（D:\GitHub\slh）
flutter pub get
cd apps/slh_app
flutter build windows
.\build\windows\x64\runner\Release\slh_app.exe
```

**配置模型**

1. 打开应用右上角的设置按钮；
2. 选择 `Qwen4 35B-A3B · 本地 Strata` 或云端 profile；
3. 填写 endpoint（本地可通过环境变量 `SLH_STRATA_BASE_URL` / 设置页提供）和 API key，
   点击保存。密钥写入 Windows DPAPI，不进入 settings.json、Git 或对话记录；
4. 设置工作区：点击侧栏 **打开/切换**，输入已有目录的绝对路径，或点
   **新建文件夹并打开** 创建一个空目录后切换。

**会话与数据的本机位置**

| 内容 | 位置 |
| --- | --- |
| 非敏感设置 | `%LOCALAPPDATA%\slh_app\settings.json` |
| 会话历史 | `%LOCALAPPDATA%\slh_app\chat_sessions.json` |
| 工作流插件 | `%LOCALAPPDATA%\slh_app\plugins\skills\*.json` |
| MCP 插件 | `%LOCALAPPDATA%\slh_app\plugins\mcp\*.json` |
| 验证检查插件 | `%LOCALAPPDATA%\slh_app\plugins\checks\*.json` |
| 密钥 | Windows DPAPI（当前用户），由应用管理 |

会话文件按工作区 root 分桶，是本地明文 JSON；不存密钥、图片、provider usage 或耗时。
删会话后不会自动从文件系统安全擦除旧内容。

## 插件（v1.0）

插件配置都是本地 JSON。文件存在并不启用：必须显式写入 `"enabled": true`
（Skill 包由你从菜单选择使用）。坏文件会被忽略，不回显内容。

### 1. 工作流 Skill / Prompt 包

`%LOCALAPPDATA%\slh_app\plugins\skills\<name>.json`：

```json
{
  "schema": "slh.skill.v1",
  "id": "review-check",
  "name": "只读代码审查",
  "description": "审查当前工作区并列出风险",
  "prompt": "请只读审查当前工作区：先读项目结构和入口，列出风险、未测试行为和建议，不修改文件。"
}
```

在输入区的 **插件** 菜单里选中后，prompt 会**可见地插入输入框**，可编辑后再发送；
不会自动发送或执行任何代码。

### 2. 本地 stdio MCP 工具插件

`%LOCALAPPDATA%\slh_app\plugins\mcp\<name>.json`：

```json
{
  "schema": "slh.mcp.v1",
  "id": "browsermcp",
  "name": "Browser MCP",
  "description": "Chrome Browser MCP",
  "command": "C:\\Program Files\\nodejs\\node.exe",
  "args": ["C:\\path\\to\\@browsermcp\\mcp\\dist\\index.js"],
  "enabled": true,
  "timeout_seconds": 30,
  "max_tools": 64
}
```

- 启动时只对 `enabled:true` 的配置执行 `initialize` → `tools/list`，再暴露模型工具；
- 每次真正调用工具前，沿用应用审批面板：**拒绝 / 批准本次调用 /
  本会话允许此工具 / 本会话允许此 MCP server**；后两者只存内存，
  新会话、切换工作区/profile 或重启后失效，只适用于 `mcp_call` / `plugin_check`；
- 无 shell、环境变量白名单、工作区 cwd、超时 1..60 秒、输出上限、调用结束即关闭
  server 进程；每次调用是冷启动；
- 仅本地可信 stdio server 的 **tools**；不做远程 HTTP/OAuth、市场、resources/prompts；
- 这是受审批的本地进程，**不是系统级沙箱**。

### 3. 项目验证检查插件

`%LOCALAPPDATA%\slh_app\plugins\checks\<name>.json`：

```json
{
  "schema": "slh.check.v1",
  "id": "architecture",
  "name": "架构检查",
  "description": "运行 SLH 架构 firewall 检查",
  "command": "dart",
  "args": ["run", "tool/check_architecture.dart"],
  "enabled": true,
  "timeout_seconds": 60
}
```

启用的检查会成为模型可见的 `verify_<id>` 无参工具（命令/参数固定在本地配置）。
调用前逐次审批；原样返回退出码、有界 stdout/stderr；超时会终止直接进程，
但不保证清理其子进程或外部副作用。无后台自动执行。

## 主要文档

| 文档 | 用途 |
| --- | --- |
| [docs/roadmap.md](docs/roadmap.md) | 路线图与范围确认门的唯一真源 |
| [docs/quality.md](docs/quality.md) | 质量门、真实证据、边界与已知限制 |
| [docs/architecture.md](docs/architecture.md) | 分层、导入方向与能力 seam |
| [docs/design-principles.md](docs/design-principles.md) | 工程原则与安全底线 |
| [docs/methodology.md](docs/methodology.md) | 调研、实现、验证与记录方法 |
| [docs/conventions.md](docs/conventions.md) | 代码、目录与文档约定 |
| [docs/ui-design.md](docs/ui-design.md) | UI 视觉与交互规范 |
| [docs/releases/v1.0-usable-acceptance.md](docs/releases/v1.0-usable-acceptance.md) | v1 可用版验收与限制 |
| [docs/decisions/0015-v1-simple-plugin-system.md](docs/decisions/0015-v1-simple-plugin-system.md) | 插件系统边界 |
| [docs/tasks/](docs/tasks/) | 按任务记录的实现/验证细节 |

## 架构一眼看懂

```text
apps/slh_app       Flutter 桌面应用 + CLI；composition root（配置、gateway、连接、文件 IO）
packages/slh_ui    Flutter 界面与状态控制器；只通过 provider/接口使用能力
packages/slh_adapters  纯 Dart 适配：模型网关、工具、LSP、MCP、检查与本地进程
packages/slh_contracts 领域间的少而稳定的接口（PromptAssembler / ContextManager / ModelGateway）
packages/slh_domain    纯 Dart 领域模型、预算、审批、消息、能力与安全性规则
tool/             架构 firewall 检查与质量脚本
```

依赖方向为 `apps → ui/adapters/contracts/domain`，`ui → contracts/domain`，
`contracts → domain`；`slh_domain` 不依赖 Flutter、IO 或厂商包。
`agentic_harness` 只能在 `packages/slh_adapters/lib/src/harness/**` 内部导入，
不向公共 API/UI/domain 暴露。完整规则由
`dart run tool/check_architecture.dart` 机器检查（当前 116 个 Dart 文件，0 违规）。

## 开发与验证

```powershell
dart run tool/check_architecture.dart
flutter analyze
dart format --output=none --set-exit-if-changed apps/slh_app/lib apps/slh_app/bin apps/slh_app/test packages tool

cd packages/slh_domain && dart test
cd ../slh_contracts && dart test
cd ../slh_adapters && dart test
cd ../slh_ui && flutter test
cd ../../apps/slh_app && flutter test
flutter build windows
```

当前基线（2026-12-22，v1.0-rc1）：**551 测试通过**
（domain 95 / contracts 2 / adapters 312 / UI 55 / app 87）、architecture 116 文件、
format 225 文件、Windows Release 构建成功。真实 Windows 验收包含：重启恢复会话、
工作区切换与会话隔离、新建文件夹入口、Skill 插入、MCP 与验证检查加载；真实
Chrome Browser MCP 2.5.0 的 `tab list` 及元宝搜索经 SLH MCP 适配器跑通。
更早的详细质量证据、环境限制与逐项结果留在 [docs/quality.md](docs/quality.md)。

### CLI 入口

```powershell
dart run apps/slh_app/bin/slh_chat.dart --version
dart run apps/slh_app/bin/slh_chat.dart --list-profiles --json
dart run apps/slh_app/bin/slh_trace.dart --help
dart run apps/slh_app/bin/slh_capabilities.dart --help
```

CLI 的具体参数与 loopback 示例、profile 选择及质量 runner 见
[docs/config/README.md](docs/config/README.md) 与 `slh_chat.dart --help`。
CLI 不读取 UI 的 settings/DPAPI；API key 通过环境变量提供。

## 已知限制（v1.0-rc1）

- 当前只有 Windows 10/11 已实现并验收；macOS 27+、Ubuntu 26.04+、Android、
  iOS、鸿蒙是目标平台，尚未验证。无安装器、签名或发布渠道。
- 没有系统级沙箱；插件/命令以当前用户权限运行，只安装可信的本地配置。
- MCP：仅本地 stdio 的 tools，无远程 HTTP/OAuth、resources/prompts 或市场；
  每次工具调用冷启动 server；超时清理不保证外部副作用。
- 工作区目前用输入/粘贴绝对路径 + 最近列表，未接原生文件夹选择器；
  “新建文件夹并打开”会创建空目录。
- 会话持久化不含图片、usage、耗时、子代理细节；会话级审批只在内存且尚无撤销/授权列表 UI。
- C6 旧声明型 prompt 片段保留为实验性 CLI 能力，不等于完整插件系统。
- 更完整的未验证项与历史限制见 [docs/quality.md](docs/quality.md) 和验收记录。

## 许可证

见 [LICENSE](LICENSE)。第三方字体与依赖许可见对应资产文件及 `docs/` 引用。
