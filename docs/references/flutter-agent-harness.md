# 参考阅读笔记：IstiN/flutter_agent_harness（Fa）

> 阅读日期：2026-12-20  
> 快照：GitHub `main` commit `66b206ad8baeaa9f39b064eb8475b6da2fb5a5b1`（查阅时）  
> 仓库：[https://github.com/IstiN/flutter_agent_harness](https://github.com/IstiN/flutter_agent_harness)  
> 许可证：MIT（GitHub API/README；当前仅文档参考，未复制代码或添加依赖）  
> 地位：[参考地基索引](../reference-foundations.md) 中的**外部设计参考地基**，与运行时依赖
> `agentic_harness 2.2.0` 并列，但绝不是 SLH 的依赖或用户已批准功能。

## 1. 我们为什么看它

SLH 当前最困惑的问题：

- 提示词是否应按模型能力区分？如何不把提示字符串埋进代码、也不为每个品牌复制副本？
- 何时触发压缩？只靠字符/4 估算与本地 token 计数器，能否兼顾云端大窗口与本地小模型？
- “大模型摘要”和“本地确定性压缩”如何分工，怎样避免摘要失败时静默丢事实？
- 云端/本地不同模型如何配置窗口、输出、摘要触发与提示版本？

Fa 是 Dart/Flutter 的完整 agent harness（README 自述包含 streaming providers、带
工具的 agent loop、JSONL 会话、compaction、终端编码 agent `fa`），并且文档相当
详尽。我们只借它的设计思路和问题清单，不把整个产品纳入 SLH。

主要来源（同快照）：

- [README](https://github.com/IstiN/flutter_agent_harness/blob/66b206ad8baeaa9f39b064eb8475b6da2fb5a5b1/README.md)
- [docs/compaction.md](https://github.com/IstiN/flutter_agent_harness/blob/66b206ad8baeaa9f39b064eb8475b6da2fb5a5b1/docs/compaction.md)
- [prompts 目录](https://github.com/IstiN/flutter_agent_harness/tree/66b206ad8baeaa9f39b064eb8475b6da2fb5a5b1/prompts)
- [仓库根](https://github.com/IstiN/flutter_agent_harness)

本次只读了仓库 README、compaction 文档、prompts 目录 API、仓库元数据和 main 提交
信息；没有逐行审计全部实现、没有克隆或执行其测试/基准。以下标明“其 README/文档称”
而非 SLH 实测结论。外部 README 的 leaderboard/自报成绩不用于 SLH 质量判断。

## 2. 与我们的问题对应的发现

### 2.1 提示词/模型角色：资产化，不等于按品牌复制

README 的 “What's inside” 写明：

- **Model-agnostic prompts**：所有 LLM prompts 是 versioned Markdown，支持 override，
  不再把 prompt strings 埋在代码里；
- Agent core 有 model roles（`default`/`smol`/`slow`/`plan`）与 fallback chains；
- provider 配置可以按模型/部署选；多条 provider queue entries 各自带
  `contextWindow`/`compaction` 等配置（在 compaction 文档中亦有说明）。

对 SLH 的启示：

1. 把提示文本当**有版本的配置资产**，与调用逻辑/模型参数分离；在 SLH 可以先定义
   `promptProfile`/文本版本和 override 规则，不必立刻做庞大的多角色体系。
2. “模型无关提示”是它的默认策略，按角色/能力可能换提示，但不是简单按
   OpenAI/Anthropic/Strata 分支。SLH 的 `cloud_strong` / `local_small` 应按**能力档**
   和验证证据选择；先分别从云端/本地实测迁移成功率。
3. 模型窗口、输出、compaction 触发等属于**随模型/部署走的配置**，不能默认从云端
   复制给本地。

### 2.2 触发：两个观察通道，而非只有字符估算

[compaction 文档的 “The trigger model”](https://github.com/IstiN/flutter_agent_harness/blob/66b206ad8baeaa9f39b064eb8475b6da2fb5a5b1/docs/compaction.md)
说明它在每个 turn 边界评估两个通道：

- **Estimate channel**：活跃 transcript 的 chars/4 请求估算；
- **Observed channel**：上一笔 provider 报告的已接受上下文
  （`usage.input + usage.cacheRead`）；取 `max(estimate, observed)`，观察值单独越线
  时可以 FORCED 触发（因为 estimate 看不到）；
- 比较线是 `window − reserveTokens`，reserve 可由 `CompactionSettings.forWindow`
  曲线或用户配置决定。

可调参数（文档列出，且有严格校验）：

- `compaction.triggerRatio`（0<r<1）：把触发线移到 `r × window`；
- `compaction.reserveTokens`（正整数）：直接给定保留量，与 triggerRatio 互斥；
- `compaction.keepRecentTokens`：压缩后保留最近区域大小；
- provider queue entry 的 `compaction` 块跟随模型，active entry 的块整体生效，切换
  fallback model 就切换触发配置。

对 SLH 的启示：

- 我们用本地 token 估算/字符估算时，都会遇到云端 provider-reported usage 与实际
  计费不同、中文密度不同的问题；参考它可考虑“估算 + 已观察 usage/校准”双通道，
  但必须是后续独立任务和实测，不能现在直接暗改用户确认的 1.0 默认。
- 触发/保留是模型/部署级参数，正对应我们的 capability profile 字段；本地 Qwen
  未确认窗口、未必有可靠 usage 报告，必须先探测。
- 文档自己写明“estimator 的 density 对非拉丁文本 under-read 是单独 follow-up”，
  直接印证我们 normal 语料主要是英文、中文长历史/代码场景未验证的风险。

### 2.3 压缩不是二选一：紧急确定性 tier vs 质量 LLM tier

同一文档的 “The two-tier engine”：

- **Emergency tier**：mid-turn、确定性、无 LM；用于 over-window guard / message-cap
  relief，包含去重重复读取、保留每类最新 N 组、局部 trim 等；
- **Quality tier**：turn boundaries、judge/LLM-led，生成结构化 checkpoint summary/
  digest；还有 cache-aware 调用、handover 重试、provenance 等分层策略。
- 它还有“soft window”、最新真实用户 turn 不得丢失、已知 overhead 计费/校准、
  provider usage anchor、可见 notices 等设计。

对 SLH 的启示：

- 我们现在做的“模型保真摘要 + 本地确定性 digest + 回答提醒 + fail-closed”方向
  与它的分层思想一致，但零件远少于它；只借概念，不引入它的大型状态机/依赖。
- 我们的本地 deterministic digest 是保底保存原文，不是它的完整 Emergency tier；
  我们目前的 fail-closed 是宁可报预算错也不静默丢旧消息，后续可再比较其它策略。
- 云端/本地小模型可能需要不同的“何时用 LLM、何时只用确定性”默认；`local_small`
  先关闭模型摘要是有根据的保守选择，不是永远不允许。

### 2.4 压缩后的安全：来源/角色边界

compaction 文档的后段（“Digest provenance”）讨论 “compaction laundering”：
把角色化 transcript 压平后再摘要，可能让工具输出中伪造的“用户要求”进入摘要的
用户意图段落；其做法包括 typed ledger、digest/checkpoint 提示中的 origin-provenance
规则、持久化前 sanitizer、对工具来源的引用打标、对抗性回归 transcript。

对 SLH 的现实风险：

- 我们现在把 SLH 消息映射为 `user`/`assistant` 纯文本，再交上游摘要；本地 digest
  用正则从 transcript 抽取，未做来源标记/防伪造。质量语料是合成的，未覆盖工具
  输出／文件内容中的提示注入。
- 这不等于已经发现漏洞，但不能宣称“摘要安全”；在真实代码工程/工具长会话推广前，
  要把 provenance 风险写入 profile 限制/后续任务，先设计来源标记/输出过滤/测试。
- 该文档的机制很庞大，是否实现由后续任务范围决定；当前仅登记参考。

### 2.5 配置、角色和持久化的规模差异

README 还列出它拥有：models roles/fallback chains、API key rotation、429 mid-turn
takeover、stream watchdogs、大量 providers（OpenAI-compatible、Anthropic、Google、
Copilot 等）、几十种工具、技能、MCP、A2A、checkpoint/rewind、长期 memory、
JSONL session 树、trajectory ledger、审批 gate、Flutter web/移动/桌面、后台 job 等。

这些大多**不是** SLH 当前五步/第一阶段目标。用户 2026-12-20 已要求把 MCP、ACP、
多 agent、后台任务、长期 memory、轨迹系统纳入未来**可插拔**能力考虑，提案见
[docs/tasks/pluggable-capabilities.md](../tasks/pluggable-capabilities.md)：默认关闭、
按需加载、硬 token 预算和真实开关；当前仍未实现/未排期，不得因为参考里有就直接
引入额外 provider、后台常驻、工具搜索/多角色编排，不把它的依赖或源码复制进 SLH。
SLH 仍然只用两个标准 API 与既有依赖，本地 Strata 走兼容端点。

### 2.6 进一步核对 prompts/providers 的实现约束

同快照另读了
[docs/agents/prompts.md](https://github.com/IstiN/flutter_agent_harness/blob/66b206ad8baeaa9f39b064eb8475b6da2fb5a5b1/docs/agents/prompts.md)
与
[docs/agents/providers.md](https://github.com/IstiN/flutter_agent_harness/blob/66b206ad8baeaa9f39b064eb8475b6da2fb5a5b1/docs/agents/providers.md)：

- prompts 文档规定每个 LLM prompt 是 `prompts/**` 下 Markdown 文件，带 YAML
  frontmatter（name/description）与 `{{name}}` 占位符；不能把 prompt 字符串字面量
  放 Dart 文件；由脚本生成 Dart 常量，`prompts_sync_test` 把关漂移。这比“把提示
  放文档里”更具体：资产→生成→漂移测试/可复核，对应 SLH 的 P2 提示资产化提案。
- providers 文档有 model roles 的 fallback chain、自定义 provider registry、
  endpoint 模型列表、`wire:` 方言覆盖、模型绑定 preflight 校验与每条目可见警告。
  对 SLH 的启发是**把模型、实际端点、协议方言、角色/提示档、超时都记录成 profile
  可验证的关系**，不把“同一模型名”当配置正确。
- 它还明确 **scoped provider timeouts**：`connectTimeoutMs`/`streamIdleTimeoutMs`
  可按角色链条目/自定义 provider/模型条目覆盖；慢本地模型只需加宽那个本地条目的
  idle timeout，而不要拖慢云端。对 SLH 的本地 Qwen/Strata profile 是直接可登记的
  参数（但本阶段尚未实现/未确认数值）。
- 它的 `smol` 角色还服务压缩 judge/hide，文档提醒慢本地模型/强制 reasoning 可能
  让 judge 预算耗尽，需要 judge 失败时降级（无 judge 的确定性 hide）和预算参数；
  这与 SLH “本地小模型不能假设和强云端同样遵守摘要提示/按时响应”一致。

不是因此引入其 provider 数量、角色 fallback、生成脚本依赖或超时默认值；这些仅
列入 SLH 未来 profile/提示资产/质量任务讨论，当前实现仍未迁移。

## 3. 建议的后续评估（只登记，不擅自实现）

优先级从高到低：

1. **profile 配置维度对齐**：沿用我们的 `docs/config` 模型卡，参考它的
   provider-queue-entry 思路，把窗口/输出/触发阈值/提示档与模型 profile 绑定；
   明确哪些字段由用户/证据决定。当前先把云端/本地两模型验证完。
2. **观察通道与 overhead 校准**：如果云端 provider usage 可信且本地 Strata usage
   可得，考虑给 SLH 的触发增加 observed channel；先做独立 A/B 回归，不改变当前
   `SLH_SUMMARY_THRESHOLD=1.0` 默认；没有可信 usage 时不能伪造。
3. **提示资产版本化/override**：把 SLH 的保真摘要/回答提醒/system prompt 从代码
   字符串提升为可追踪版本与 override 的文档化提示配置；先小步，不必立刻做多角色。
4. **来源安全**：在真实代码工程语料/工具长会话进入前，建立摘要/ digest 的
   provenance 威胁模型与最小回归（工具输出伪造用户请求、外部文本污染摘要等）。
5. **数字/质量口径**：它的记录/基准用于启发测试设计，但 SLH 的 gate 仍由用户
   批准的 3% / 零硬回退 / 策略应用覆盖/真实报告决定。

## 4. 当前结论

把这仓库当作“遇到提示词、压缩触发、模型配置、摘要安全困惑时可以对照的外部
参考地基”。它支持我们已做的方向（提示资产化、按模型部署参数、确定性+LLM分层、
失败时不静默删事实、来源安全的重要性），但没有给我们本地 Qwen/Strata 的质量证据，
也没有替代用户确认的默认值。后续如果要将某个具体参考设计落地，先写任务/配置卡，
再改代码并做同模型 A/B 回归。
