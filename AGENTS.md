# AGENTS.md — Super Light Harness 编码代理指南

> 当前基线：**Windows-first v1.0-rc1 可用版（内部）· 2026-12-22**。
> 本文件是代理工作的浓缩规则；路线、验收和边界细节以
> [docs/roadmap.md](docs/roadmap.md)、[docs/quality.md](docs/quality.md)、
> [docs/architecture.md](docs/architecture.md) 和已接受 ADR 为准。

## 1. 开始前先读

1. [docs/roadmap.md](docs/roadmap.md) — 阶段、范围、验收门与非目标（唯一路线真源）。
2. [docs/design-principles.md](docs/design-principles.md) — 工程与安全底线。
3. [docs/methodology.md](docs/methodology.md) — 调研 → 最小切片 → 验证 → 记录。
4. [docs/architecture.md](docs/architecture.md) — 分层、依赖方向与能力 seam。
5. [docs/conventions.md](docs/conventions.md) 与 [docs/ui-design.md](docs/ui-design.md)。
6. 当前任务与真实证据：先 `git status --short --branch`，再查
   `docs/tasks/`、`docs/quality.md`、`docs/decisions/`。**不要相信旧摘要胜过当前文件。**

## 2. 项目目标与当前状态

SLH 是**本地优先、服务本地推理小模型的轻量级 Harness**，追求效率、效能、快速、
节省；由桌面 app + `slh_chat` CLI 组成，支持 OpenAI Responses 与 Anthropic
Messages 两个协议；模型只保留已注册的 `deepseek-v4.1-flash` 和本地 Strata
`qwen4-35b-a3b-ud-iq4_xs`。

**目标平台**：Windows 10/11、macOS 27+、Ubuntu 26.04+、Android、iOS、鸿蒙。
当前 v1.0-rc1 只在 Windows 10/11 上实现并验收；其他平台是目标，不得写成已支持；
跨平台实现/验收按 `docs/roadmap.md` 的 D 阶段另开范围，不能拿 Windows 结果背书。

v1.0-rc1 已实现：

- 多工作区（打开/切换、最近列表、新建空文件夹并打开）与按工作区持久化会话
  （含无工作区纯聊天、新建/切换/删除、重启恢复）。
- 输入区旁的工作区与权限入口（只读分析 / 编辑+bash）；单条消息最多 10 张图片，
  附件与消息有缩略图。
- 三类简单插件：`slh.skill.v1` 工作流 prompt 包、`slh.mcp.v1` 本地 stdio MCP
  tools、`slh.check.v1` 项目验证检查。
- 审批面板：拒绝 / 仅本次 / 本会话允许此工具 / 本会话允许此 MCP server。
  会话级 grant 只存内存且只适用于 `mcp_call` / `plugin_check`，新会话、切换
  workspace/profile、重连或重启即失效；不能用于 `browser_interact` / `desktop_*`。
- C1–C5 既有能力：只读代码理解、受控编辑/bash、检查/覆盖率和证据、受控观察与
  输入、工作区 working_set、checkpoint、worktree、LSP、git 只读、图像与 trace 只读。

**v1.0-rc1 不是**公开安装包，未验证 macOS/Linux/移动端；没有系统级沙箱；
无远程 HTTP/OAuth MCP、插件市场、常驻 daemon、原生文件夹选择器或会话审批撤销 UI。

## 3. 不可越过的硬边界

- **分层**：`slh_domain` 纯 Dart，无 Flutter/IO/厂商依赖；`slh_contracts` 只依赖
  domain 与三个稳定接口；`slh_adapters` 纯 Dart；`slh_ui` 只依赖 Flutter/允许的包 +
  contracts/domain，不直接 IO/HTTP/secret；`apps/slh_app` 是 composition root。
  `agentic_harness` 只能在 `packages/slh_adapters/lib/src/harness/**` 内导入；不修改
  vendor。唯一 FFI 窄例外在 `packages/slh_adapters/lib/src/platform/**` 与 app 的
  Windows DPAPI 路径。改边界必须同步 `tool/check_architecture.dart` 与文档，不能弱化检查。
- **依赖**：不随便加依赖；需说明当前需求、精确版本、lockfile、许可证/第三方声明。
  不 `dependency_overrides`、不改 pub cache/vendor、不引入新 provider/推理引擎。
- **秘密**：API key/token 不入库、settings、prompt、日志、测试夹具或报告；真实
  endpoint/IP 不写文档，只用 `$SLH_*_BASE_URL` 或脱敏占位。密钥只走 Windows DPAPI
  (view write-only、不回显)；其他平台 `UnavailableSecretVault` 不假装持久。
- **审批与执行**：看不到 surface/被拒/取消/迟到批准/重叠/旧 stream 都 fail-closed；
  必须经 `SlhInputApprovalBroker`，不能用 session gate 或 UI 隐藏代替权限检查。
  MCP 每次调用先审批再启动本地 server；无 shell、清洗 env、工作区 cwd、超时/输出有界。
  验证检查超时只终止直接进程，不保证子进程/外部副作用；**不要称其为系统沙箱**。
- **工具/插件**：插件配置本地、显式 `enabled:true` 才启用；坏/重复/超限文件忽略且
  不回显原文；默认关闭。Skill 选中只把 prompt 可见写入输入框，不自动发送/执行。
  旧 C6 声明型 prompt 片段只是实验性 CLI 能力，不可冒充完整执行宿主。
- **文件编辑**：读后编辑、sha256 陈旧检测、canonical/symlink containment、精确或
  最小 patch、原子写/read-back/失败回滚、restore_file；git 工具只读；worktree 固定
  `.slh-worktrees/<slug>`、不 --force、不自动 merge/commit/push。
- **上下文与提示**：稳定前缀逐字节固定；动态内容只能进动态区；每请求先预算；
  prompt/模板改变须有 R1/R2/R3/R6 证据、记录验证与回滚、默认安全关闭；不得用
  chars/4 冒充精确 tokenizer，不能把本地估算与 provider usage 混写。

## 4. 数据与 UI 规则

- settings：`%LOCALAPPDATA%\slh_app\settings.json`（非敏感）。
- sessions：`%LOCALAPPDATA%\slh_app\chat_sessions.json`，按 workspaceRoot 分桶
  （空字符串 = 纯聊天）；明文本地 JSON，不存密钥/图片/usage/耗时。损坏文件显示错误，
  不覆盖。
- 插件：`plugins/skills/*.json`、`plugins/mcp/*.json`、`plugins/checks/*.json`
  都在同一个 app 数据目录下；参考 README 中的 schema 示例。
- UI 只显示真实状态：未知就是未知，无任务显示空态，不造假进度/工具/开关。
  主题由语义 token 驱动；360 窄屏走单栏 + 底部导航；≥1200 三栏；不要另做中屏专版。
  设置修改要持久且重启恢复；会话/工作区/权限入口用中文可见文案。
- 用户可见文案要诚实说明“本会话允许仅内存”“不是系统沙箱”“新会话/重启失效”等边界。

## 5. 常用命令

都在仓库根执行；Flutter tests 必须进入各自包目录。

```powershell
dart run tool/check_architecture.dart
flutter analyze
dart format --output=none --set-exit-if-changed apps/slh_app/lib apps/slh_app/bin apps/slh_app/test packages tool

cd packages/slh_domain   ; dart test
cd ../slh_contracts      ; dart test
cd ../slh_adapters       ; dart test
cd ../slh_ui             ; flutter test
cd ../../apps/slh_app    ; flutter test
flutter build windows
```

窗外的大型 LSP/浏览器/桌面测试可能较慢；`packages/slh_adapters/dart_test.yaml`
固定 `concurrency:2`、基础 `timeout:60s`，不要为省时间删/弱化断言、降低并发或隐藏
真实超时。运行前如有必要 unset 影响 branch 的 `SLH_*`（profile/base URL/trace/
summary/tool trunc/observe/desktop allowlist/capability 等），使用默认门。

当前已知基线（2026-12-22，v1.0-rc1）：**551 测试通过**
（domain 95 / contracts 2 / adapters 312 / UI 55 / app 87）、architecture 116 文件、
format 225 文件、analyze 无问题、Windows Release 构建成功。实际结果才算证据；
如果基线变了，在质量记录中解释原因而不是把旧数字写回去。
更具体的历史证据/任务结果见 `docs/quality.md` 与 `docs/tasks/`。

## 6. 工作流与完成定义

1. **先读现状**：`git status --short --branch`、相关 docs/ADR/任务卡；不动未完成的
   用户改动；确认当前阶段/授权门。超范围需求先说明冲突、代价和备选，不能自行扩权。
2. **设计最小切片**：取直接代码证据，写清楚 R1/R2（成本/预算）、权限、失败/取消/
   回滚边界；需要时先写 ADR/任务卡。只在用户确认的边界内实现。
3. **实现并测试**：direct + regression + boundary；不弱化断言；更新 README/AGENTS/
   roadmap/quality/ADR 同次改动。
4. **验证**：相关测试 → 全量门 → 必要的 Windows Release 构建。真实 UI/桌面功能需要
   真实 Windows 证据；不能用的环境限制要如实写。记录命令/结果/原始失败/复跑与限制。
5. **提交**：检查 `git diff`（范围、secret、生成物、许可）；本地 commit 用约定式信息。
   `push`/`tag` 必须得到用户当次明确授权（或用户已有明确授权），不擅自改历史/强推。
6. **汇报**：说明完成了什么、怎么验证、已知限制、下一步需要用户决定什么；不要虚报
   “全平台/全语言/完整产品/已完成”。目标未达成时保留 active；真的外部阻塞如实 blocked。
