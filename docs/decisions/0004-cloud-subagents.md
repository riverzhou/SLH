# ADR 0004：云端可选子代理，本地默认单会话

- 状态：Accepted
- 日期：2026-12-19
- 决策者：项目用户（明确选择在本次同步实现云端子代理）
- 相关：[设计原则](../design-principles.md)、[架构](../architecture.md)、
  [UI 设计](../ui-design.md)、[路线图](../roadmap.md)

## 背景

原 v1/R5 明确规定只有单 agent，不引入 handoff 或子 agent。用户随后补充：
本地模型通常只有一个会话，不开子代理（没有收益）；如果要兼容云端模型，还要支持
子代理以及 UI 显示。用户在询问范围冲突后明确选择“本回复就同时实现云端子代理”。

云端 API 本身并不强制子代理；这是用户新增的产品能力。它可以被收窄为可逆、可测试
的一层，而不放开后台常驻 agent 或任意工具执行。

## 决定

1. **修订 R5 的适用范围**：本地 Strata / loopback 连接保持单会话、不启用子代理；
   云端 OpenAI Responses / Anthropic 连接可以启用**前台子代理**。这替代“v1 绝不
   引入任何子代理”的绝对表述；handoff、多 agent 编排、后台常驻 agent、MCP、
   Skills、工具搜索与后台任务执行仍然不启用。
2. **唯一工具是 `delegate_task`**，由上游 `agentic_harness 2.2.0` 的 `SubagentTool`
   实现，`background: false`。子代理用独立的新上下文和同一云端 `ModelClient`，完成
   一段自包含任务并返回结果；父 run 等待结果后继续合成答复。父 `RunConfig` 限制
   `maxTurns: 8`、`maxSubagentDepth: 1`；子代理 `RunConfig` 为 `maxTurns: 3`；两者
   都禁用 Runner 自带 context compaction。只为此工具添加 allow 规则，不开放别的工具。
3. **默认关闭，按连接启用**：公开 gateway 构造器 `enableSubagents` 默认 `false`。
   app bootstrap 在非 loopback 的 OpenAI/Anthropic 连接上默认开启，可用
   `SLH_SUBAGENTS=0` 关闭；任何 loopback Strata 连接即使传了开关也强制关闭。CLI
   的 `--subagents` 显式开启，loopback 同样关闭。
4. **事件与 UI 真实显示**：领域 `ModelEvent` 增加非终止事件
   `ModelSubagentStarted`、`ModelSubagentProgress`、`ModelSubagentFinished`；
   `HarnessModelGateway` 从上游 `ToolCallStarted` / `ToolProgress` / `ToolResultEvent`
   映射它们。`ChatController` 维护 `ChatSubagent` 状态；右侧 `ContextPane` 的“子代理”
   卡显示真实任务标签、运行/完成/失败/取消状态与真实结果摘要。没有子代理事件就没有
   子代理行，不造演示任务。取消/失败的主请求会把仍在 running 的子代理标记为取消/失败。
5. **测试与证据**：用 `FakeModelClient` 走真实上游 `SubagentTool` 的父/子/收尾三次
   模型调用，验证事件与请求；chat controller/widget 测试覆盖状态与 UI；真实云端
   兼容端点走 UI 控制器的多轮对话里出现两次子代理调用（截图可见完成摘要）。

## 理由

- 用户的明确选择优先于旧边界；把子代理限制在云端、前台、一级、单一工具，比放开
  多 agent/后台自治更小、更可审查。
- 复用上游 `SubagentTool` 的上下文隔离与错误处理，比自建第二套循环可靠。
- UI 只消费结构化事件，不从文本猜测子代理；没有真实事件就不显示“子代理”。

## 后果

- `HarnessModelGateway` 在启用子代理时使用 Runner 多回合循环；默认关闭时仍是一条
  单回合纯文本路径。`ModelGateway` 接口本身不需要新增方法，只扩展密封事件集合，
  所有穷尽 switch 已同步。
- 父请求会增加工具定义和可能的额外子代理模型调用，耗时与 token 成本都会上升；
  云端默认开启是产品选择，本地/loopback 不受影响，用户可设 `SLH_SUBAGENTS=0`。
- 子代理继承云端 `ModelClient` 的能力；它不拥有额外文件、终端、网络或 MCP 工具。
- 后台任务列表仍为空态；本次不启用 `SubagentTool(background: true)`。后台常驻 agent
  仍是非目标。

## 重审条件

- 用户要求启用后台子代理、嵌套子代理、可写工具、handoff 或多 agent；
- 上游 `SubagentTool` / `RunConfig` 行为或限制变化；
- 本地模型也需要子代理，或云端子代理导致质量/成本明显劣于直接单会话。
