# LH-284 编程助手长程任务卡：roadmap 同步 LH-277–283 已确认声明型边界

> 状态：**已完成（2026-12-22，仅 docs）**。把用户“按你的建议做”确认的最小边界、
LH-277–283 的只读计划/渲染/上下文/终端审批/CLI flags/loopback 证据及限制补入
`docs/roadmap.md` C6 段；不改代码/测试。

## 1. 更新内容

- 在 LH-266–273 摘要后新增 LH-277–283：仅声明型 prompt/tool 模板贡献（无代码/
  子进程/FFI/DLL/网络/后台常驻）、逐次审批/预算/默认关闭/不自动执行、未加签名
  门槛和现有隐私边界。记录 `InstalledCapabilityPromptPlan`/renderer/
  `CapabilityPromptContext`、CLI helper 与 `--capability-store/--capability-id`
  flags、真实 assembler 与真实 loopback Responses 请求捕获证据。
- 更新 C6 段末句“尚无真实插件安装”为“已有声明副本安装store与声明型prompt片段
  动态上下文接线，但尚无真实可执行插件宿主/沙箱”，避免把旧描述当当前事实。
- 最新基线保持 **533** tests/format207/arch107；不重跑全量门（仅文档）。

## 2. 验证与回滚

- 仅 roadmap 文档，保持 CRLF 与最小 diff；不改源码/测试/依赖/基线数字。
- 回滚：移除新增摘要/修订句/本卡即回 LH-283；无迁移。

## 3. 提交

- 文档提交（未 push/tag）：`a9d341f` —
  `docs: sync declared-template capability CLI milestone in roadmap`；无生产/测试改动。
