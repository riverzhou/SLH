# SLH 的参考地基

> 更新：2026-12-20  
> 目的：把“运行时依赖地基”和“外部设计参考地基”并列登记，避免把参考实现
> 误当成依赖、把外部功能误当成本项目已确认范围。

## 1. 两类地基

| 类型 | 项目 | 与 SLH 的关系 | 权威入口 |
| --- | --- | --- | --- |
| 运行时地基依赖 | `agentic_harness` `2.2.0` | 唯一已锁定的 harness 运行时依赖；只能从 `packages/slh_adapters/lib/src/harness/` 导入，不改上游源码；用于 `Runner`、事件流、`ModelClient`、底层 `ContextManager` 和 ADR 0004 的云端前台子代理 | [ADR 0001](decisions/0001-agentic-harness-distribution.md)、[docs/design-principles.md](design-principles.md) §3 |
| 外部设计参考地基 | [IstiN/flutter_agent_harness](https://github.com/IstiN/flutter_agent_harness)（Fa / Factory Agent） | **只读设计参考**，不是依赖，不加入 `pubspec.yaml`，不复制代码，不作为运行时来调用。用它的文档/实现回答我们在提示词组织、压缩触发、模型角色和配置分层上的困惑；是否采纳任何想法须走 SLH 的任务/质量/边界确认 | [详细阅读笔记](references/flutter-agent-harness.md)、[仓库](https://github.com/IstiN/flutter_agent_harness) |

让我们参考的、另一个上游来源 `pi-mono`（`packages/ai` + `packages/agent`）是
`flutter_agent_harness` 自己 README 说明的架构来源；它不因此自动成为 SLH 的
依赖或已批准参考实现。要另行评估时记录决定。

## 2. 查阅快照与边界

- 外部分析基于 2026-12-20 查阅的 `main`，commit
  `66b206ad8baeaa9f39b064eb8475b6da2fb5a5b1`（GitHub API 返回的 main）；
  GitHub 仓库持续变化，后续重读时对照 commit 或更新快照，不把 main 的漂移当同一事实。
- 许可证：GitHub API/README 标为 **MIT**；若未来复制任何代码/文本片段，需要保留
  许可与版权并在 `docs/third-party-notices.md` 登记。当前只做文档级概念参考，未复制
  源码、未添加依赖。
- 参考仓库是大型完整 agent（provider 列表长、工具/技能/MCP/多 agent/持久化等）；
  用户 2026-12-20 已要求把 MCP、ACP、多 agent、后台任务、长期 memory、轨迹系统
  作为**未来可插拔候选**考虑，见
  [docs/tasks/pluggable-capabilities.md](tasks/pluggable-capabilities.md)；但当前
  五步/第一阶段仍不实现、不启用，不能借参考直接引入额外 provider/存储/后台常驻。
  SLH 的六平台范围、防火墙和用户确认门不因参考改变。
- 外部 README 的基准成绩是项目自报/引用的信息，本次没有复跑，不作为 SLH 质量证据。
- SLH 的权威规则仍是 [docs/design-principles.md](design-principles.md)、
  [docs/architecture.md](architecture.md)、[docs/roadmap.md](roadmap.md)。

## 3. 它帮我们回答哪些困惑

详见 [references/flutter-agent-harness.md](references/flutter-agent-harness.md)。当前
最相关的四点：

1. **提示词不能埋在代码字符串里**：它把提示词放为版本化 Markdown、支持 override，
   将“提示文本资产”与“模型/角色配置”分开；但不能据此认为每个模型都必须复制一份
   完全不同的提示。SLH 目标仍是按验证过能力档共享提示、按 profile 参数化。
2. **压缩不是只有“LLM 摘要”或“本地删除”二选一**：它明确分为紧急 tier（turn 中
   确定性、无 LLM）与质量 tier（turn 边界、LLM/judge）。这与 SLH 的
   “模型摘要 + 本地原文 digest + fail-closed”方向一致，但它的规模远大于本阶段。
3. **触发不只看字符估算**：它用估算通道 + provider 已观察上下文/校准 overhead，
   取压力较大者；观察值越过线可强制触发。对 SLH 的本地小模型 1M 错配、云模型
   provider usage 可信度、窗口用足但防溢出有直接参考价值。
4. **压缩后的安全边界**：它强调 typed transcript 与 summary provenance sanitizer，
   防止工具输出被摘要洗成“用户要求”；SLH 当前把消息映射为纯文本再摘要，不能假设
   没有此类风险，后续用于真实代码/工具长会话时要评估。

## 4. 对当前第一阶段任务的影响

第一阶段（云端 `deepseek-v4.1-flash` + 本地 `qwen4-35B-A3B`/Strata）仍保持：

- 同一模型卡配置、同一语料与 A/B 协议；参考仓库的信息不改变本地待用户补充项。
- 在 profile 设计里明确区分：`promptProfile`（提示档/提示文本版本）、
  `providerConfig`（窗口、输出、端点）、`modelRole`（若未来采用主/小/计划角色）
  和 `qualityEvidence`；不让四者混在一个字段。
- 触发策略/阈值/窗口按 profile 配置；参考的 `triggerRatio`/`reserveTokens`/
  `keepRecentTokens` 思想可借鉴，但 SLH 当前先保持用户确认的默认 1.0（用尽可用窗口）、
  50%–100% 滑块；是否增加 observed-usage 通道/ overhead 校准须单列任务并验证，
  不能因为参考实现有就直接改默认。
- 如果在任务中学到具体的提示/触发/压缩改动，先写回
  [docs/tasks/model-capability-profiles.md](tasks/model-capability-profiles.md)、
  quality 回归与 profile 卡，再实现；参考不能替代 SLH 自己的实测。
