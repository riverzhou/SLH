# SLH 需求基线（截至 2026-12-20）

> 定位：把用户到目前为止提出的产品、架构、质量与范围要求收束成一份可追溯基线。  
> 规则权威：[docs/design-principles.md](design-principles.md)；
> 状态/确认门：[docs/roadmap.md](roadmap.md)；
> 工作方法：[docs/methodology.md](methodology.md)；
> 目标设计：[docs/target-architecture.md](target-architecture.md)。
> 本文件不是新功能的实施授权；实现仍须按已确认步骤与确认门。当前路线阶段为
> **Stage C1 已完成 / C2 进行中**（用户已批准本次编程助手长程目标），见 [roadmap.md](roadmap.md)。

## 1. 最高目标：效率、效能、快速、节省

已写入 [docs/design-principles.md](design-principles.md) §0（核心宪法），不可被任何
模型/插件/功能需求绕过：

- **效率**：用最少必要上下文、工具 schema、调用与步骤完成任务。
- **效能**：正确性、质量、硬约束保真、可靠、安全是底线；不能用它们换 token。
- **快速**：TTFT、完成时间、响应和加载尽快；流式、按需、不阻塞。
- **节省**：token/费用/缓存/存储/带宽/算力都省在真实地方并透明展示，不造假数据。
- 新增能力必须说明收益、成本、测量与关闭方式；无法证明收益的默认关闭；不能把
  功能说明常驻塞进提示词。

## 2. 产品定位、平台与不可变边界

- 本地优先的六平台多模型 harness 客户端与**编程开发系统**（当前首个阶段性产品目标）；
  目标平台见 [docs/design-principles.md](design-principles.md)（Windows、macOS Apple Silicon 27+、
  Ubuntu 26.04+、Android、iOS；HarmonyOS 暂缓，Web 不支持）。三 PC 平台统一 bash，
  Windows 必须安装 MSYS2/Git Bash，缺失时 fail-closed 并给修复指引，不退回 cmd/PowerShell。
- 代码开发系统 Stage C0–C6、范围/非目标/验收门以 [roadmap.md](roadmap.md) 为唯一真源：
  只读 code copilot → 受控 edit+统一 bash+验证 → 自动化测试/证据 → 浏览器/PC 自动化 →
  长任务/工程深化 → 可选插件。调研见
  [四家开源 Harness 报告](references/open-source-harness-prompt-and-code-system-research.md)。
- 项目原创代码/文档采用 **GNU GPL v3.0 only（GPL-3.0-only）**，完整文本见根 `LICENSE`；
  第三方依赖与随包字体保留各自 MIT/BSD/OFL 许可并在 `docs/third-party-notices.md` 列明。
- P2 夜间安全窄版本已落地最小骨架（2026-12-20）：运行时 `SLH_PROFILE` model profile、
  `cloud_strong.v1` 版本化提示/摘要资产、domain capability manifest/分层 switch/
  硬预算账本；**不安装/不启用任何 MCP/ACP/后台/多 agent/长期记忆/轨迹能力**。
  **用户已批准 B 本地摘要默认开启**（仍可 `SLH_SUMMARY=0`）；显式 `SLH_*` 覆盖 profile；
  push/tag 仍须用户逐次明确指令（允许里程碑自动 commit）。
- 推理交给现成引擎；SLH 负责上下文编排、透明 UI、质量/成本/开关治理。
- 只支持 OpenAI Responses 与 Anthropic Messages 两种模型 gateway；本地 Strata 走
  OpenAI Responses 兼容端点，不新增第三种 provider/协议。
- `agentic_harness` 仅为 runtime 地基依赖（精确版本 `2.2.0`，仅
  `slh_adapters/lib/src/harness/**` 可导入 vendor 类型）；不改 vendor 源码，类型不
  越过 firewall；UI/domain 不引 vendor/网络/数据库。
- 保留本地 loopback 单会话/单 agent、云端仅用户显式开启的前台有界 `delegate_task`
  （ADR 0004）；在用户确认新步骤前不实现后台常驻、额外工具/MCP/ACP/多 agent 等。
- 不引入新依赖/抽象层/数据表只因为“以后可能用”；配置 JSON 持久化与 Windows DPAPI
  密钥保险箱已实现（P4 最小版），其他平台系统密钥库和会话持久化仍未开始。
- 稳定 system prompt 同会话逐字节不变（R3）；不按轮次偷偷改提示/加系统文本。
- API key/token 只来自用户提供的环境/未来 keychain；不写进文档、配置、日志、prompt、
  质量报告或提交。

## 3. 已实现基线（第 1–5 步）

| 方面 | 已落地事实 | 证据/限制 |
| --- | --- | --- |
| Gateway/模型调用 | OpenAI Responses、Anthropic Messages；本地 Strata 兼容；流式 `ModelEvent`、思考/工具/子代理事件、取消/错误 | 真实 live 已分别验证用户临时云端 DeepSeek 兼容端点与本地 Qwen/Strata（baseline 10/10、transfer 四 arm gate_met）；官方 OpenAI/Anthropic 端点未 live 验证；其他平台未实测 |
| UI | 三栏/窄屏底部导航、Iris/Midnight Iris、真实流式对话、时间线折叠+消息时间戳、完整 GFM Markdown（`flutter_markdown_plus 1.1.0`）+ `highlight_fork` 代码高亮、随包 Noto Sans/SC/TC/JP/KR + JetBrains Mono 多语言字体、上下文仪表盘与策略控件、设置对话框/快速选 profile/本地配置持久化、错误/子代理/后台空态诚实呈现 | 截图是当时版本，旧图右侧占位说明已标注；其他平台安全存储/会话恢复未适配；字体的 SIL OFL 许可全文随包/第三方声明保留 |
| Token 事实 | provider-reported usage 与本地估算分开显示，未知不填假零；TTFT/耗时/速度/上下文分项真实 | chars/4 只作内部参考 |
| 上下文策略 | 稳定前缀固定；真实 `ContextManager.maybeCompress`；滚动摘要（同模型保真提示 + 256 输出上限 + 本地确定性原文 digest + 回答保真提醒 + fail-closed）；R4 工具输出头尾截断 | 摘要/截断质量证据见下；摘要调用 usage 未并入主 usage；digest 是正则技术 token 抽取，未证明所有语言/工具注入安全 |
| 模型窗口 | app bootstrap 默认 1,000,000 窗口、1024 输出预留，可用 prompt=998,976；只用最大窗口−最后一轮输出空间 | 1M 来自已测模型/DSH 显示；其他模型必须显式真实窗口；本地 Qwen 不继承 |
| 质量工具 | 固定语料、四 arm（baseline/summary/truncation/combined）、多重复、报告 JSON、整数 `allowedOverallFailures`、hard regression=0、策略应用覆盖校验；历史失败报告保留 | normal-v6 是一次 3 重复运行，无 seed，baseline 有一次自身波动，不是统计保证 |
| A 云端配置 | [cloud-deepseek-v4.1-flash 配置卡](config/models/cloud-deepseek-v4.1-flash.md)、配置系统、A/B 协议 | normal-v6 gate_met 后用户确认默认启用摘要/截断；本地 B transfer 亦 gate_met 且用户批准本地摘要默认开启；两模型仅指初始阶段范围，code 系统阶段仍只用这两个目标模型 |

### 3.1 质量门槛（用户确认）

- 硬约束（关键路径、参数、字段名、格式、错误码、禁止项）**零回退**；等同/改写/丢值
  不算通过。
- 总体通过率允许下降 ≤3%；但按离散配对观察取整数
  `floor(pairedTasks × 3% / 100)`：当前 30 条配对允许 **0** 条失败，1 条失败=3.33%
  已超限。要允许 1 条总体失败需 ≥34 条观察（建议 ≥100 个更独立任务），且更严格
  硬回退仍为零；重复不是独立任务。
- 必须核对策略实际应用覆盖：每个 long-history 任务摘要实际应用、每个大工具输出
  任务实际截断；no-op 通过不算摘要/截断质量。
- gate 必须用同模型/同语料/配对 baseline；不能把云端 gate 借给本地或新配置；
  不删失败样例、不覆盖旧报告。
- 当前证据：normal-v6：baseline 29/30、truncation 30/30、summary 30/30、
  combined 30/30；三个 arm 硬回退 0、摘要/截断应用均 6/6，`gate_met`；用户看后
  确认摘要默认开启。v2–v5 的失败/回退记录见 `tool/quality_reports/README.md`。
  A 端稳定性复测 `phase1-A-deepseek-v4.1-flash-2026-12-20-r2.json` 同条件四 arm
  均 30/30、硬回退 0、应用 6/6、gate_met（主请求 36,916 tokens）；两轮有限复测仍
  无 seed，不宣称统计确定，也不涉及本地 B。
- 摘要已从纯模型摘要演变为“模型保真摘要 + 确定性本地 digest + 回答提醒 + fail-closed”；
  不能把本地 digest 冒充模型摘要，也不能说对任意模型/语言都有效。

## 4. 第一阶段（已完成模型接入/验证；当前主线进入 code 系统 C0 规划）

用户 2026-12-20 指示：**只集中验证两个模型**，不扩到其他模型；必须能做 A/B 切换
对照。

| 角色 | 模型 | 配置/状态 |
| --- | --- | --- |
| A 云端基准 | `deepseek-v4.1-flash` @ `$SLH_CLOUD_BASE_URL`，gateway openai | 已落配置卡/质量证据；凭据只记录环境变量 `SLH_API_KEY`（或 UI 写入的 DPAPI vault），不保存值到设置；runtime profile `cloud-deepseek-v4.1-flash` |
| B 本地 transfer 已验证 | `qwen4-35b-a3b-ud-iq4_xs` @ `$SLH_STRATA_BASE_URL`（OpenAI Responses/Strata） | 用户已提供：窗口262144、模型 maxTokens65536、reasoning max→xhigh、credentialEnv `STRATA_API_KEY`（值不入库）；2026-12-20 baseline 冒烟10/10；**cloud_strong transfer 四 arm×3重复均30/30、硬回退0、应用6/6、gate_met**；私有 LAN HTTP 对本地 profile 显式 opt-in；用户已批准本地摘要默认开启（`SLH_SUMMARY=0` 可关）；runtime profile `local-qwen4-35b-a3b-strata` |

要求：

1. 提示词/模型能力相关：按能力档（如 `cloud_strong`/`local_small`）区分提示与策略，
   不按品牌硬编码；`promptProfile`、provider/model 参数、角色与质量证据分离。
2. 用户可使用长上下文：默认用足真实最大窗口，只留下本轮输出预留；动态触发滑块
   50%–100%（默认 100%）。本地小模型必须设置真实窗口，不继承 1M。
3. 云端/本地各自跑同语料四 arm 配对回归；B 先做 cloud prompt transfer，再测本地
   保守档，结果分开。A 通过不继承给 B；B 未过 gate 前 `SLH_SUMMARY=0`。
4. A/B 评测用独立进程/profile，避免同会话历史污染；运行时已在设置界面支持显式
   profile 切换（会在下一轮重建连接）。评测记录窗口/条件/提示档/报告路径/模型设置，
   不写凭据。
5. 配置文档系统见 [docs/config/README.md](config/README.md)；A/B 协议见
   [docs/config/ab-testing.md](config/ab-testing.md)；本地卡见
   [local-qwen4-35b-a3b-strata.md](config/models/local-qwen4-35b-a3b-strata.md)。
6. 运行时 profile/版本化提示已落地：`apps/slh_app/assets/model_profiles.json` +
   `prompt_profiles.json`（`cloud_strong.v1`）+ `SLH_PROFILE`；无 profile 时保留 legacy。
   `cloud_strong.v1` 只覆盖当前聊天/保真摘要，不是 code 工具提示包；code 系统的
   prompt/tool/budget/权限尚待 Stage C1 实现。

## 5. 未来可插拔能力（已要求考虑，未实现）

用户要求 **MCP、ACP、多 agent、后台任务、长期 memory、轨迹系统**纳入考虑，做成
**插拔式**；系统需要更多真实开关，功能丰富但短小高效，不能把所有说明塞进提示词。

- ACP 已确认为 **Agent Communication Protocol**（不是 Agent Client Protocol）；
  官方 README 查阅时注明其已并入 Linux Foundation 下 A2A，版本/迁移路线待确认。
- 默认关闭；未启用零 prompt/零工具 schema/零后台活动；按需加载/发现/授权。
- capability manifest、权限/scope/版本、真实开关分层（全局/profile/会话/任务）；
  每项有 prompt/tool-schema/token/调用/并发/输出预算，超限可观察；不把功能说明
  常驻稳定前缀；真实 UI 才能显示开关，不放假开关。
- MCP（connector、allowlist/审批/schema 预算/不可信内容）、ACP（协议 adapter、
  Manifest/Run/Message/Await/Sessions 映射、不自动授权外部 agent）、多 agent
  （可选 orchestrator、独立上下文、深度/并发/费用预算、默认单 agent）、后台任务
  （真实执行器、生命周期/取消/通知/资源上限，不等于后台常驻 agent）、长期 memory
  （可替换存储、显式读写、按需少量检索、来源/删除/不存 secret）、轨迹系统
  （本地优先、可关闭、opt-in 导出/脱敏、默认不进 prompt）。
- 完整提案与待确认问题：[docs/tasks/pluggable-capabilities.md](tasks/pluggable-capabilities.md)。
- 目标架构/预算/插件边界：[docs/target-architecture.md](target-architecture.md)。

## 6. 参考地基

- 运行时地基依赖：`agentic_harness 2.2.0`（pub 精确版本；只经 adapter；不改源码）。
- 外部设计参考地基：[IstiN/flutter_agent_harness](https://github.com/IstiN/flutter_agent_harness)
  （MIT；查阅快照 main `66b206ad8baeaa9f39b064eb8475b6da2fb5a5b1`；只读参考、不引入
  依赖/不复制代码）。详见 [docs/reference-foundations.md](reference-foundations.md) 与
  [阅读笔记](references/flutter-agent-harness.md)。
- 可借鉴重点：提示词版本化资产生成与 drift 测试；model roles/fallback/对慢本地
  endpoint 的 timeout 调优；按模型/部署的 compaction 配置；双通道触发
  （估算+observed usage/overhead 校准）；紧急确定性 tier 与质量 LLM tier；摘要
  provenance/sanitizer/working set/cache-aware call 等。只借思路，不照搬全部
  功能、不新增依赖、不用其自报基准当 SLH 质量证据。

## 7. 跨领域要求（未来设计不得丢）

- **提示与配置**：稳定前缀同会话固定；提示文本/版本/override 可追踪；配置卡为
  单一事实源；凭据只存引用（env/keychain）；profile/提示改版本必须重新跑质量门。
- **Token/预算**：每轮发送前先检查预算；只发必要信息；工具/能力按需暴露；
  summary/digest/tool schema/memory retrieval 等各成本可解释；未知不假零；provider
  usage 与本地估算 provenance 分开。
- **安全**：外部工具/MCP/ACP/memory 内容是不可信数据，不变成系统指令；批准边界/
  最小权限/沙箱/脱敏/来源标记/审计；key 不入 prompt/日志/存储；用户控制持久化/
  后台/网络/上传。
- **可靠性与状态**：取消、超时、错误、重试、卸载清理明确；能力关闭零影响；
  数据 schema/迁移/保留将来独立确认；不提前建 drift 表。
- **质量工程**：per-profile、同语料、四 arm、重复/门槛/覆盖/失败报告保留；A/B 与
  质量证据分离；每个新插件/提示/模型改版要有自己的验证计划。
- **UI/透明性**：现有三栏、固定卡片顺序、真实事件/usage/成本/开关；不展示未接通的
  controls（可展示明确空态），不伪造任务/进度/节省。
- **文档与决策**：需求/设计/配置/任务/质量/路线图同步；边界、依赖、存储、协议、
  难回滚选择需 ADR；schema/commands 可直接复制执行；未运行的测试/平台不宣称通过。

## 8. 仍需确认/未完成

1. 本地 Qwen 摘要默认是否启用待用户确认（transfer 已 gate_met）；本地保守提示档
   当前无需另造；更大中文/代码长语料、默认1.0阈值、工具调用/长上下文等细项仍需
   独立验证；
2. ACP 规范版本、是否跟随 A2A 迁移、首批 ACP 场景；
3. 六类候选的排期/首批（总架构给提案）、开关 UI/配置持久化时机；
4. 后台/长期 memory 是否跨重启、存储/保留/加密；MCP 传输/平台/审批策略；
5. 多 agent 收益目标/并发/费用上限；轨迹导出/上传/保留；
6. 质量语料继续扩大（中文/代码工程/更多独立任务、seed 控制）；跨平台实机验证；
7. 第 5 步最终确认/后续步骤的逐项确认门；未确认前只做文档，不实现/默认启用新能力。

## 9. 变更规则

需求基线/设计不是一次定稿的借口。新增/更改需求先更新本文件或对应任务文档，说明
影响的需求/原则/默认/证据，再按用户确认进入设计与实现；总宗旨与 R1–R6 等核心
约束除非用户明确同意，不得被功能扩展悄悄改写。
