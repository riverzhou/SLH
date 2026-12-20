# LH-1 编程助手长程任务卡：C4 只读观察补全

> 状态：**已完成（2026-12-20）**。本卡是 [roadmap.md](../roadmap.md) 已确认的
> Stage C 内的一小批排期，不是新路线，也不放宽任何硬边界。
> 用户本轮要求：以「完善完备强大的编程助手」阶段性目标设目标、排工作计划、
> 自动执行长程任务。

## 1. 可验收目标

把 C4 的**只读观察层**补到真正可用，同时保持「先观察后操作」：

1. **LH-1.1 Windows UIA AX 树**：`desktop_list_windows` 返回可定位的窗口句柄；
   新只读工具 `desktop_accessibility_tree` 对显式窗口做有界 UI Automation
   Control View 树读取（depth/nodes/chars/timeout），不点击、不输入、不激活、
   不截图。
2. **LH-1.2 浏览器只读证据**：用隔离的临时 headless 浏览器读取一个显式 http(s)
   URL 的 console 错误/异常/失败请求与错误响应摘要（无请求体/响应体/header/
   cookie，全部有界）。
3. **LH-1.3 浏览器 accessibility 树**：对同一显式 URL 返回有界的
   accessibility 角色/名称 outline，页面内容一律是 untrusted data。
4. **LH-1.4 批次收尾**：工具/提示版本接线、关闭时零暴露、全量质量门、
   roadmap/quality/README/AGENTS 同步、每项独立本地 commit。

成功就是上述四项经真实运行证据验收并可回滚；不是「功能数量」。

## 2. 授权、边界与停下条件

- 授权：用户已总体批准编程助手长程目标，本轮要求排计划并自动执行；沿用
  2026-12-20 夜间授权，每个验证通过的里程碑可自动**本地 commit**。
- 不做：**push/tag/改历史**；键鼠输入/焦点/激活/全局自动化；浏览器登录/持久
  会话；截图视觉回归；LSP/子代理/插件/长期 memory/新 provider/新依赖；
  不把只读观察说成完整 CUA。
- 只在已有显式 observe 开关（`SLH_OBSERVE=1` + edit mode + workspace；设置 UI
  等价路径）下暴露新工具与提示；关闭时零 prompt、零 schema、零调用、零后台。
- 不新增依赖、不改变权限/存储/协议政策。若某一里程碑需要这些、或需要用户
  决策/新预算、或遇到连续失败/既有基线失败：记录事实与恢复点，停下等确认。
- 受控输入（C4 步骤 2+）是下一个**独立确认门**：需要 ADR 说明应用/窗口授权、
  逐调用审批、输入间隔、敏感动作确认、取消/清理；本批次不实现。

## 3. 里程碑与验收门

| ID | 交付 | 验收（必须有真实证据） | 状态 |
| --- | --- | --- | --- |
| LH-1.1 | Windows UIA 只读 AX 树 | `desktop_list_windows` 含 hwnd；新工具仅 observe 模式、非 Windows 诚实不可用；hwnd 必须是当前根窗口列表中的顶层窗口；depth≤8/nodes≤200/chars≤16000/20s 超时；输出标 untrusted；无输入/激活；真实 Windows 窗口 smoke + 边界/拒绝测试；关闭 observe 时零暴露 | **已完成**（quality §4.25，146 测试） |
| LH-1.2 | 浏览器 console/失败网络摘要 | 只接受显式 http(s) URL；隔离临时 profile；经本机 CDP 收集 console error/warning、未捕获异常、失败请求、HTTP≥400 响应；条数/字符/URL 有界；不返回请求/响应体、header、cookie；超时终止并清理进程；真实本地页面 smoke + 非法 URL 拒绝测试 | **已完成**（quality §4.26，149 测试） |
| LH-1.3 | 浏览器 accessibility outline | 同一显式 URL 经 CDP 读取有界 role/name outline（折叠 ignored/噪声节点，跳过冗余 StaticText，depth/nodes/chars 上限）；内容标 untrusted；不得触发页面输入/导航以外的动作；真实本地语义 HTML smoke（标题/按钮/链接/图片/输入/列表）与截断测试 | **已完成**（quality §4.27，151 测试） |
| LH-1.4 | 批次收尾 | 新工具只在显式 observe 模式注入；新 prompt 版本（若需要）有 R1/R2 说明；旧版本保留；全量 format/analyze/architecture/测试/必要构建通过；文档同改；每项本地 commit；工作树干净 | **已完成**（quality §4.25–4.27；151 测试；工作树干净） |

每项的详细 schema、预算、错误语义在实现时写进对应 `docs/quality.md` §4 记录；
若设计与上表冲突，先更新本卡再写代码。

## 4. 每里程碑固定流程

1. 读当前实现/测试/基线，确认本轮只做一个里程碑；
2. 写清 schema、输入校验、输出上限、错误/超时/取消、权限与成本（prompt 改动
   回答 R1/R2）；
3. 最小实现：不新增依赖；纯 Dart adapter 层；真实边界在运行时强制；
4. 测试：输入拒绝 → 边界/截断 → 关闭零暴露 → 真实 smoke（本机 Windows）；
5. 跑 format / analyze / architecture / 对应包测试 / 全量测试 / 必要构建；
6. 更新 roadmap/quality/README/AGENTS（以及必要任务卡）/本地 commit；
7. 自动继续下一个未完成里程碑；全部完成后 `update_goal complete` 并汇报。

## 5. 成本与回滚

- 新工具只在显式 observe 模式出现；默认模式不增加任何工具 schema 或提示 token。
- observe prompt 若新增一句指导，必须回答 R1 并在 quality 记录；保留旧版本
  资产供回滚。
- 每个里程碑一个本地 commit；回滚即回退该 commit 的改动。关闭 observe 开关
  立即回到无新工具/无新提示的行为。

## 6. 本批次之后（仅登记，不在本 goal 内）

受控输入/窗口级授权与审批 ADR；C5 LSP/worktree/working_set 注入/子代理；
C6 插件。每项都按 roadmap 的阶段门单独确认，不因本卡自动开始。

## 7. 交付结果（2026-12-20）

- 本地 commits（未 push/tag）：`de79125` LH-1.1 Windows UIA AX 树；
  `bf529ae` LH-1.2 浏览器 console/失败网络诊断；`6184d00` LH-1.3 浏览器
  accessibility outline；LH-1.4 文档收尾见本文件所在提交。
- 新增只读工具（只随 `SLH_OBSERVE=1` + edit mode + workspace 暴露）：
  `desktop_accessibility_tree`、`browser_diagnostics`、
  `browser_accessibility_tree`；`desktop_list_windows` 增加 hwnd。
- 版本化 prompt：`code_workspace.v8`（AX 树）、`v9`（+浏览器诊断）、
  `v10`（+无障碍 outline）；v7/v8/v9 旧资产保留。R1/R2 成本与回滚说明见
  quality §4.25–4.27。非观察仍 `code_workspace.v6`；关闭 observe 零工具/零提示。
- 最终全量验证（本机 Windows，2026-12-20）：**151 测试通过**（domain 38、
  contracts 2、adapters 69、UI 26、app 16）；`dart format --output=none
  --set-exit-if-changed` 95 文件 0 待改；`dart run tool/check_architecture.dart`
  57 文件 0 违规；`flutter analyze` 无问题；`flutter build windows` Release 成功。
  无云端/本地模型调用（0 tokens）；无新依赖。
- 真实 smoke：临时 WinForms 窗口经 `desktop_list_windows` 取 hwnd →
  `desktop_accessibility_tree` 读到控件名；本地 HTTP 页面经真实 headless
  Chrome 的 `browser_diagnostics`（console/异常/404/导航失败）与
  `browser_accessibility_tree`（标题/按钮/链接/图片/输入/列表/截断）通过。
- 回滚：按上述 commit 逐项 revert 即可；关闭 observe 开关立即回到无新工具/
  无新提示的行为。未验证：真实模型调用这三个新工具、非 Windows UIA、截图/
  输入自动化。
- 下一步确认门：C4 受控输入（应用/窗口级授权、逐调用审批、输入间隔、敏感
  动作确认、取消/清理）需独立 ADR 与用户明确确认；本批次到此停止，不自动
  展开 C5/C6。
