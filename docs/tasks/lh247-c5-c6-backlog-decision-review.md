# LH-247 编程助手长程任务卡：C5/C6 剩余候选与确认门复核

> 状态：**复核完成（2026-12-21，仅文档）**。本轮不做新代码：盘点 roadmap
> 中仍开放的 C5/C6/C4/跨平台方向，区分“已有授权、可继续小切片”与“涉及新
> 契约/政策/外部预算、需用户选择”的门，避免把自动推进无限扩大。

## 1. 当前完成与仍在外的范围

- 已落地（摘要）：C1/C2/C3 的只读理解、受控编辑/bash/check/证据、覆盖/测试
  摘要、真实 pytest/JUnit、多语言 LSP（Dart/Go/C/C++/Rust/Python/TS/JSON/CSS/
  HTML/C#/YAML/PHP/Bash/Prisma/Svelte/Vim/TOML 等已落地或有真实条件验证）；
  C4 只读观察 + 受控 A 浏览器/B Windows UIA 首切片；C5a–d 工作台/本地 Qwen/
  CLI/checkpoint/worktree；C6 仅只读 capability manifest audit（ADR0012仍
  Proposed）；部分验证证据与限制见 README/quality。
- roadmap 仍明确的 C5 候选（每项独立小步，不是已完成）：
  1. Working set/结构化压缩：当前 goal/decision/red list/next/pinned constraints
     的结构化长期记忆与任务回归/A-B（当前只有工作集 notes/动态上下文/摘要/
     截断等切片）。
  2. 子代理深化：只读 Explore/Review、默认关闭、深度/写范围不相交/父复核/
     每类预算/取消；现有 delegate_task 是既有云端有界子代理而非完整体系。
  3. 高级工具（Code Mode/PTC/tool search/testkit）需先证明降低轮次/成本。
  4. 事件/回放/可视化：已有受控 trace 采集与只读 CLI 回放（含 summary-only/
     JSON），仍无 trace UI、rotation、加密/签名、会话恢复、工具重演或完整
     会话保证。
- C6 当前只有只读 manifest audit；实际插件安装/启用/宿主/执行/API/发布需
  新 ADR 与用户确认，未实现，不能凭“确认插件方向”当作已授权任意代码执行。
- C4 完整 CUA（更多应用/动作/审批形状）与跨平台 macOS/Linux/移动端验收：用户
  已明确 macOS/Linux 验证暂缓，Windows-first；不可虚报全平台/所有语言。
- 远程真实模型质量/成本 A/B、真实云端调用额度/语料、会话历史持久化、密钥库
  跨平台适配等仍涉及用户预算/政策/ADR 决策；本地已通过的 mock/loopback/测试
  不代表这些外部事实。

## 2. 建议的下一决策门

- 下一轮若继续自动小切片，较不需新政策的是：不改存储/权限的 trace/CLI/覆盖
  解析或测试加固；但边际收益已降低。
- 真正高价值的下一步需要用户选择一个优先级并确认边界：
  - **C5 结构化长期记忆/子代理深化**：需新契约与安全/预算设计（可能新 prompt/
    model 调用）。
  - **C5 trace UI/rotation/加密或恢复**：需新存储/文件生命周期/UI 权限设计，
    部分需新 ADR。
  - **C6 实际插件宿主**：必须先接受新 ADR 并确认安装/执行/权限政策；当前
    ADR0012 Proposed 不赋予执行能力。
  - **跨平台验收/真实模型 A/B**：需用户提供平台/预算/语料/凭据政策。
- 因此本轮不擅自进入上述决策门；保持当前已验证基线与 active goal，等待用户
  对优先级的明确选择，而不是把“已确认方向”解释成无限自动扩张。

## 3. 验证与提交

- 仅文档，无生产/测试/依赖变更；沿用 LH-246 全量通过基线（501/domain89/
  contracts2/adapters303/UI38/app69、format184/arch95）。
- 回滚：移除本卡/quality记录即回 LH-246。

- 文档提交（未 push/tag）：`96f1c7d` —
  `docs: record C5 C6 backlog and confirmation gate review`；无生产/测试改动。
