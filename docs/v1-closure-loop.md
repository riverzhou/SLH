# SLH Windows-first v1 内部候选版收尾闭路（已执行完成）

> 状态：**G0–G5 通过，v1 内部候选版收尾完成**（2026-12-22）。目标是用最短路径把已实现能力冻结为
> 一个可验证、可交接的 **Windows-first v1 内部候选版（Internal RC）**，不是
> 宣称公开发布、可安装发行包或全平台支持。闭路期间**不新增功能**；只允许为
> P0/P1 缺陷做带回归测试的小修。
>
> 冻结验收代码 HEAD：`afae422`（起始 `449baab`）；最终全量 **534 测试**（domain 95 / contracts 2 /
> adapters 310 / UI 48 / app 79）、format **207** 文件、arch **107** 文件 0 违规、
> `flutter analyze` 无问题、Windows Release 构建成功（6.8s）。G3 用户真实 Windows 10
> 桌面 Strata qwen4 冒烟 `Reply with OK only` → `OK` 通过；G4 无 P0/P1；最终证据见
> [v1.0-rc-acceptance.md](releases/v1.0-rc-acceptance.md) 与
> [v1.0-rc-notes.md](releases/v1.0-rc-notes.md)。这是内部候选版，不是对外发布版/
> 全平台产品。

## 1. v1 范围（冻结）

**纳入 v1（已有实现，做验收，不再扩写）**

- Windows Flutter 桌面 app 与 `slh_chat` CLI：两个已注册模型 profile、设置持久化、
  本地 Windows DPAPI 密钥库、流式聊天/工具事件 UI。
- C1 只读代码理解；C2 受控编辑/edit-write/bash/项目验证；C3 检查/证据/覆盖率/
  JUnit；C4 浏览器/UIA 只读观察与逐调用审批的受控输入；C5 working_set、checkpoint、
  worktree、LSP、git 只读、读图/截图、多语言验证、只读 trace 查看与 kind 筛选。
- C6 **仅声明型 prompt 片段**：声明 store 安装/升级/卸载、只读审计/catalog/UI、
  CLI JSON、审批 session/task 租约、`--capability-store/--capability-id` CLI
  动态上下文接线（显式 opt-in；不执行插件代码/子进程/FFI/网络）。

**明确不纳入 v1（写入 release notes 的已知边界）**

- tool 模板 schema/tool 执行/工具注入、任意插件代码、插件子进程/FFI/网络/沙箱；
- macOS/Linux/mobile 构建与实测（D 阶段，暂缓）；
- 公开发布渠道、安装器/签名/自动更新、应用图标/组织标识（尚未定案）；
- 真实交互终端子进程的完整模型 E2E（目前有 helper、真实 assembler、真实 loopback
  gateway 请求测试；`winpty` 在当前环境无可用伪终端控制）；
- 真实桌面人工走查（此前 Computer Use 应用访问超时；需用户手动冒烟或明确接受
  “仅自动化证据”的 v1）。

## 2. 闭路总图

```text
G0 冻结范围/记录已知限制
        ↓
G1 同一 HEAD 全量自动门（必须通过）
        ↓
G2 快速可复现冒烟（CLI / 制品哈希 / 现有 loopback 证据索引）
        ↓
G3 用户 10 分钟手动冒烟（Windows 桌面 app；可选本地 loopback 或已配置模型）
        ↓
G4 缺陷分诊：P0/P1 → 小修 + 回归 + 回到 G1；最多 2 轮
        ↓
G5 最终全量门再次全绿 + 写验收记录/已知限制 + 本地 commit
        ↓
停止自动推进，v1 内部候选版收束（不 push/tag，除非用户明确要求）
```

每个 gate 的产物是一个具体证据（命令输出摘要/哈希/冒烟记录），不是口头“应该可以”。
任一门不过就停在该门，不进入下一门。

## 3. 放行门槛与判定

### G0 范围冻结（我们执行，约 1 个短轮）

- 以 `docs/v1-closure-loop.md` 为 v1 范围唯一清单；不再开新功能任务卡。
- 检查 `git status` 干净，记录 HEAD hash；README/AGENTS/roadmap 标明“v1 RC 收尾中”。
- 从 quality/ADR/任务卡抽取已知限制，写入验收记录草稿；不隐藏未验证项。

### G1 自动全量门（必须通过）

- `dart run tool/check_architecture.dart` → 107 文件 0 违规；
- `flutter analyze` → 无问题；
- `dart format --output=none --set-exit-if-changed ...` → 207 文件 0 改；
- domain 95 / contracts 2 / adapters 310 / UI 48 / app 79，总计 **534** 测试；
- Windows Release 构建成功，记录 `slh_app.exe` 路径、构建时间与 SHA-256；
- 失败处理：保留原日志，区分环境卫生/时序与回归；孤立重跑一次，仍失败不得放行。

### G2 快速可复现冒烟（自动，约几分钟）

- `slh_chat --version` 与 `--list-profiles --json` 输出固定可解析；
- 用临时目录运行 `slh_capabilities`：install/list `--json` → 禁用声明元数据，
  uninstall 后源文件未变（不留临时文件/不污染工作区）；
- 重跑现有真实 loopback 关键证据：capability 动态上下文进入 Responses 请求、
  C6 关闭路径零残留；读回结果摘要，不依赖公网/真实密钥；
- 记录 exe SHA-256 与全量门摘要到验收记录。

### G3 用户 10 分钟手动冒烟（唯一需要你手动的门）

1. 资源管理器双击 `apps/slh_app/build/windows/x64/runner/Release/slh_app.exe`；
2. 确认窗口打开、三栏/主题正常、设置对话框打开并关闭；
3. 用你已有的 profile（本地 loopback 或云端 key；文档/记录不写密钥）发送
   `Reply with OK only`；确认流式结果或明确错误提示（若没有可用 endpoint，至少
   记录启动/设置/声明查看器通过，模型回复标“未验证”）；
4. 可选：设置 → 只读能力声明查看器，用临时 store 目录查看已安装声明；
5. 把结果（pass/fail + 截图可选 + 日期/Windows 版本）发给我。

这是对“真实 Windows 用户能启动并使用”的人工证据；不能用 widget 测试冒充。
若无法手动，我们只能宣布“自动化开发收尾完成、桌面人工验收未验证”，不能宣布
真实可用 v1——是否接受由你决定。

### G4 缺陷分诊与闭环修复

- **P0**（启动崩溃/数据丢失/密钥泄露/绕过审批）：停止收尾，必须修复+回归+回 G1。
- **P1**（核心流程不可用/loopback 冒烟失败/发布构建失败）：必须修复+回归+回 G1。
- **P2/P3**（体验、可选功能、未验证平台/插件扩展）：只写入已知限制/后续 backlog，
  **不阻塞 v1**。
- 最多 **2 轮小修**；每轮只改缺陷对应最小代码+测试+文档，不顺手加功能。超过 2 轮
  仍有 P0/P1 → 如实报告阻塞，不无限拉长。

### G5 收尾（完成定义）

同时满足才关闭 v1：

1. G1 全量门在同一最终 HEAD（无未提交源码）再次全绿，Windows Release 成功；
2. G3 用户手动冒烟 pass，或用户明确书面接受“未验证”的自动化收尾；
3. 无已知 P0/P1 未闭环；P2/P3 均写入已知限制/backlog；
4. `docs/releases/v1.0-rc-acceptance.md` 写入：基线 HEAD、版本、日期、G1/G2 结果、
   exe 路径+sha256、G3 结果、已知限制、回滚方式；README/AGENTS/roadmap 更新为 v1 RC；
5. `git status` 干净；本地 commit（不自动 push/tag）；用户确认后停止自动推进。

## 4. 时间盒与停止规则

- 预计 **2–3 个短轮**：G0/G1/G2 一轮，G3 用户手动一轮，G5 收尾一轮；若 G3/G4
  发现 P0/P1，最多再 2 轮小修。
- 最大自动轮预算只用于收尾；到第 100 轮前后仍无法满足 G5 则如实 blocked/报告，
  不为凑 200 轮继续写功能。
- 回滚：任何小修失败就回退该提交（不改历史、不 force push）；v1 范围文档不改写
  来掩盖失败；若最终不满足 G5，明确列出剩余 P0/P1 和未验证项，不发布。

## 5. 开始前需要你确认的最小事项

1. 同意 **v1 = Windows-first 内部候选版（Internal RC）**：只冻结已有能力，不做
   tool 模板/插件执行/跨平台/安装包发布；版本号/图标/渠道另议。
2. 你是否方便做 G3 的约 10 分钟手动冒烟（若不方便，是否接受“桌面人工验收未验证”
   的自动化收尾）。
3. 是否同意收尾完成后只本地 commit、不 push/不建 tag。

你回复“按闭路走”后，下一轮直接从 G0/G1 开始，不再增加功能。
