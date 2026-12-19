# 工作任务：可插拔扩展能力（MCP、ACP、多 Agent、后台任务、长期 Memory、轨迹）

> 状态：**方向登记与设计原则，待排期/待确认**（用户 2026-12-20 指示）  
> 不在第 5 步或第一阶段两模型验证范围内；本文件不授权实现或启用任何一项。  
> 相关：[参考地基](../reference-foundations.md)、[参考阅读笔记](../references/flutter-agent-harness.md)、
> [第一阶段模型任务](model-capability-profiles.md)、[路线图](../roadmap.md)、
> [需求基线](../requirements-baseline.md)、[目标整体架构](../target-architecture.md)。

## 1. 用户指示

用户指出：**MCP、ACP、多 agent、后台任务、长期 memory、轨迹系统也需要纳入考虑**，
但应当**插拔式**；不要把所有东西塞入提示词造成系统臃肿、占用 token。系统需要更多
开关，做到“功能丰富但短小高效”。本文件把这些能力登记为未来候选，写明插拔接口、
开关、token 预算、默认关闭与验证要求，防止它们在真正排期时变成常驻 prompt 堆积。

## 2. 当前边界（不要误读）

- 现有五步与第一阶段两模型验证范围不变：不因本文件立即添加 MCP/ACP、后台执行、
  长期存储、轨迹持久化、额外 agent 编排或依赖。
- 当前 `agentic_harness` 的本地 Strata loopback 单会话/单 agent、云端仅前台有界
  `delegate_task`（ADR 0004）、无背景常驻、无 MCP/工具搜索等代码行为保持不变。
- 界面上的“后台任务”空态卡仍是真实空态，不在设计阶段加假开关、假任务、假进度。
- 用户此前的“不要先加非目标”与本次“纳入考虑”合并理解为：**已纳入候选设计，但
  仍需确认具体步骤、范围、依赖与默认后才实现**。
- 参考仓库 Fa 拥有这些能力，仅作设计启发，不替代 SLH 的边界/用户确认，不复制源码。

## 3. 核心原则：可插拔、按需加载、按需付费

### 3.1 能力（capability）而非一堆全局功能

- 每个扩展声明一个独立 **capability manifest**：稳定 id、版本、类型、默认关闭、
  可用的 scope（全局/profile/会话/任务）、所需权限、依赖、可用工具/命令、UI 入口、
  数据保留规则、卸载/禁用方式、质量证据与已知限制。
- 能力是**可启用/禁用、可卸载**的独立模块；关闭时必须对请求字节/行为无影响；
  核心对话/压缩/预算不依赖任何可选能力。
- 能力不直接往稳定 system 前缀里写无限文本；提示贡献必须是可枚举、有版本、有
  预算的片段，且同会话固定、不得运行时偷偷改写前缀（R3）。
- 跨层接口位置（adapter/contracts/app/UI）须在实现前按架构规则确认；vendor 类型不得
  越过 `src/harness` 防火墙；不为假想扩展提前建大而空的抽象层。

### 3.2 开关必须真实、分层、可观察

建议至少支持：

| 层级 | 用途 |
| --- | --- |
| 全局默认 | 新安装/新会话的默认；可选能力默认关闭，由用户显式打开 |
| Profile | 云端 DeepSeek / 本地 Qwen 等能力差异；同模型的质量证据决定可用默认 |
| 会话 | 用户当前会话临时开关；同会话中可关闭，但不改变已经发出的历史 |
| 任务/调用 | 单次工具/子任务授权上限、超时、最大调用数、是否允许写操作 |

UI 只显示已接通真实后端的开关；状态区分 **未安装 / 已安装禁用 / 已加载 / 当前可用**。
未实现的能力不放假 switch；每个已启用能力能看到它占用的提示/工具 schema tokens、
调用次数、耗时、错误与关闭入口。权限变更、外部服务连接、密钥引用必须有明确确认；
敏感能力关闭时不得仍有后台连接或残留进程。

### 3.3 不臃肿：分层加载与小预算

- **默认不注入**：未启用的能力零 prompt、零工具 schema、零后台轮询。
- **按需暴露工具/资源**：先给极小的能力目录或按需搜索/授权，再把相关工具 schema
  加入当前请求；不要把几十个 schema 一次性塞进系统前缀。工具发现/搜索如要做，
  本身也须有明确预算和可关闭，不是默认内置“大工具表”。
- **每个能力有硬预算**：实现时在 manifest/配置中至少给出
  `maxPromptTokens`、`maxToolSchemaTokens`、`maxPerTurnCalls`、并发/输出/token 上限；
  预算超限时明确报错/禁用该能力或降级，不静默膨胀。整体预算仍由 SLH 的
  `Budget`/`TokenCount`/provider usage 口径负责，不用厂商 chars/4 作 UI 精确数字。
- **提示片段要就餐**: 每条新增提示回答 R1：新增 token 换到什么具体行为？能放工具
  描述/按需工具结果就不放稳定 system；能用确定性摘要/digest 就不让模型猜。
- **默认内核简洁**：主 agent 保持轻量；辅助能力（多 agent、后台、永续记忆）是
  可选插件，不是主提示词的一部分，也不能改变默认行为。
- **透明成本**：上下文构成/策略/后台卡能看到能力 token/调用/费用/延迟来自哪里；
  未知显示未知，不假零。开启能力前后的质量/成本回归按 profile 留档。

## 4. 六类候选能力的设计考虑（暂不实现）

### 4.1 MCP（Model Context Protocol）连接器

- 作为 **adapter 层可插拔 connector**：每个 MCP server 是独立 capability，连接配置、
  认证引用、读写权限、工具/资源/prompts 列表均带版本；不把 server 协议类型送进
  `slh_ui` 或领域公共 API。
- 默认禁用；启用可按 server 粒度，再按工具/资源 allowlist 过滤；首次连接/读写工具
  需用户确认。不得自动信任 server 返回的说明/提示文本（prompt injection 风险）。
- 工具 schema 可能很大：按需发现/加载、只暴露当前任务相关工具、每人/每模型预算、
  可关闭；退出的 server/进程清理干净，外部错误不应杀死主对话。
- 依赖/跨平台（哪些平台能跑本地 MCP、是否只支持远程）与安全边界需单独确认；
  当前没有此能力，不假称已支持。

### 4.2 ACP（Agent Communication Protocol）互操作

**用户已于 2026-12-20 确认：这里的 ACP 指 Agent Communication Protocol**（开放协议，
用于 AI agents、应用和人之间通信），不是 Agent Client Protocol，也不是其他同名缩写。
协议资料（2026-12-20 查阅）：

- [i-am-bee/acp 仓库](https://github.com/i-am-bee/acp)、
  [README](https://github.com/i-am-bee/acp/blob/main/README.md)、
  [协议文档](https://agentcommunicationprotocol.dev)、
  [OpenAPI spec](https://github.com/i-am-bee/acp/blob/main/docs/spec/openapi.yaml)；
- README 列出主要概念：**Agent Manifest**（能力/名称/描述/元数据与发现）、
  **Run**（单次执行，支持同步或流式、中间/最终输出）、**Message / MessagePart**
  （有序、结构化、多模态内容）、**Await**（agent 暂停请求外部输入后再继续）、
  **Sessions**（跨交互的 session id/状态/历史）、**Trajectory Metadata**、
  **Citation Metadata**、distributed sessions、高可用部署等；
- 该项目 README 顶部注明 **“ACP is now part of A2A under the Linux Foundation”**，
  并链接 [公告讨论](https://github.com/orgs/i-am-bee/discussions/5) 和
  [ACP→A2A 迁移指南](https://github.com/i-am-bee/beeai-platform/blob/main/docs/community-and-support/acp-a2a-migration-guide.mdx)。
  因此**选型/版本/是否跟随迁移路线仍需确认**；不能未确认就锁定 ACP 旧 SDK/冻结规范
  或假设它与 A2A 一模一样。ACP 的协议是否可运行于我们的目标平台、许可证与依赖边界
  也需进入实现任务的 ADR 审查（本轮只做参考登记，未复制协议代码/SDK）。

SLH 设计考虑（未来可选，未实现）：

- 作为 **protocol adapter plugin**（如未来的 SLH ACP/Agent 互操作 adapter），不是
  新的模型 gateway，也不是第三个 provider：模型推理仍只走现有的 OpenAI Responses/
  Anthropic Messages gateway；ACP 负责外部 agent/应用之间的通信与协作。
- **发现/连接**：按 Agent Manifest 发现远程 agent 的名称、描述、能力与版本；每个
  endpoint/agent 是独立 capability，默认关闭；连接/认证/授权范围/允许的 agent
  allowlist 明确，外部 SDK/协议类型留在 adapter 层，不泄漏到 domain/UI/app。
- **运行映射**：把 ACP `Run` 的同步/流式/中间输出映射为 SLH 事件或外部能力结果；
  `Message/MessagePart` 的多模态内容按 SLH 能安全展示/消费的类型过滤；
  客户端能取消/超时/限制并发；失败/不兼容版本是真实错误事件。
- **Await 与审批**：ACP 的 `Await` 只能触发有明确用户的输入/确认 UI，不得自动
  代表用户批准工具调用/授权/花费；用户未确认时暂停或取消，不把等待中的请求塞进
  stable system prompt。
- **Sessions/state**：外部 session 与本地会话隔离、显式关联；不自动合并/覆盖
  当前会话历史；跨重启/共享状态的保留时长与数据最小化需确认（依赖未来存储步骤）；
  默认不把外部 session 的全文注入主上下文，只按预算取已知必要结果。
- **后台/多 agent 联动**：ACP 支持后台运行/streaming/await，但后台执行和多 agent
  编排仍分别受 4.3/4.4 的默认关闭开关与预算约束；协议支持不等于启用。
- **安全**：外部 agent manifest/消息/工具输出视为不可信内容，防止 prompt injection/
  memory laundering；发送给外部 agent 的输入按最小必要原则筛选并脱敏；记录轨迹
  （opt-in/本地默认）、可审计；不自动让外部 agent 获得本地文件/工具/记忆权限。
- **默认关闭/按需**：未启用时零网络、零告知性提示 token、零常驻服务；启用连接后
  只加载允许的 agent manifest/运行所需技能说明，不把整个协议文档或所有远程 agent
  描述写入前缀。

### 4.3 多 Agent（可选编排）

- 保留现有默认：本地单 agent，云端只有显式启用的前台有界 `delegate_task`（ADR 0004）。
  未来多 agent 是 **独立插件式 orchestrator**，不是把子 agent 说明常驻主提示。
- 每个角色/agent 是可配置的 capability；显式定义子任务、输入、允许工具、模型/
  profile、最大深度、并发、总 token/时间/费用预算；默认不自动 fan-out、不无限递归。
- 子 agent 独立上下文；父 agent 只收结构化、受预算控制的结果，不引入所有子 agent
  历史到主提示；并行/后台方式若支持需独立开关与取消/回收。
- 跨 agent 结果需来源/角色标注，防止一个子 agent 的文本变成主 agent 的“用户指令”；
  质量与安全按主模型 profile 回归；失败、超时、取消可解释。
- 多 agent 的收益需实测（何时比单 agent 更好），不以“更多 agent”作为默认卖点。

### 4.4 后台任务

- 与既有 UI“后台任务”空态卡对应，但**先实现可插拔任务执行器**后才变为真实：
  任务来源（用户手动/能力插件）、排队、执行、进度、取消、超时、失败、重试、完成
  通知、资源/费用上限、结果获取、留存/清理约定。
- 区分“后台执行单个任务”与“后台常驻 agent”：默认关闭后台执行；本地 loopback
  是否允许、能跑多久、是否跨重启继续，必须单独确认；不得偷偷启用
  `agentic_harness` 的 background/handoff 能力。
- 后台任务通过工具/队列按需进入上下文，不把任务日志/状态常驻主提示；UI 只在真实
  任务事件后显示（无假进度）；用户可一键取消/查看。
- 需要持久化/通知/跨平台调度时先确认存储、权限、合规与跨平台范围；未实现前空态卡
  不算支持。

### 4.5 长期 Memory

- 作为可替换的 **memory store/retriever 插件**，存储后端与模型解耦；候选作用域：
  user / project / session（默认最小权限，跨用户/项目不串数据）。当前没有持久化，
  该能力需要先有存储步骤。
- 默认关闭；只通过显式工具/命令读/写/更新/删除（或明确的 opt-in 自动提取）；绝不
  把全部记忆无条件塞进 system prompt。检索按当前任务按需取少量条目，有
  `maxRetrievedTokens`/条数/时间衰减上限，并展示来源与命中原因。
- 每条记忆有来源、时间、范围、可更新/删除与敏感标记；不得存 key/token/密码；
  写入/注入前 redaction；跨会话读取需用户许可；防记忆污染（工具/外部内容不能
  自动变成可信长期事实）。
- 记忆检索/写入的 usage 与主上下文分开统计/展示；质量回归验证“带 memory 是否真
  比无 memory 好”，不默认打开。

### 4.6 轨迹/可观测性系统

- 作为**事件/轨迹插件**：订阅真实会话/工具/子代理/后台/memory 事件，输出 append-only
  本地轨迹供调试、成本分析、质量回归和 UI 查看；不参与模型上下文，除非用户显式
  导出/摘要为输入。
- 默认本地、可关闭、可配置保留期限/大小；云上传/共享是独立 opt-in 开关，上传前
  先脱敏（绝不带 key/私有代码默认上传）。轨迹内容可能含敏感 prompt，安全标准高于
  普通日志。
- 与现有 SLH 事件流（`ModelEvent` 等）映射；不引入 vendor 类型到 UI/app；事件 schema
  版本化，损坏/缺失如实显示，不编造轨迹。持久化后端（未来 storage）决定之前只做
  内存/可选导出设计，不提前建 drift 表。
- Trajectory 也服务 A/B：记录 profile/corpus/用法/门禁来源，但不以自报基准替代实测。

## 5. 建议的后续排期顺序（提案，非已确认步骤）

用户要求全部“纳入考虑”，不要求现在实施；建议等第一阶段两模型验证收束后，按以下
顺序拆成独立确认的小步骤（顺序可在排期时调整）：

1. **能力注册与开关/预算的宿主骨架**（无实际外部 server）：capability manifest、
   配置/会话开关、按需加载与 token 成本可见；先证明关闭零影响、无假开关。
2. **本地轨迹/观测插件**：风险较低、直接帮助后续质量/A-B/调试；本地默认、导出
   opt-in。
3. **长期 Memory（本地存储）**：先存储步骤/迁移，再做显式读写的插件；默认关。
4. **MCP connector**：先只读/小范围 server，严格 allowlist、审批、schema 预算；
   不一开始接全部工具。
5. **后台任务执行器**：单任务、显式手动启动、可取消；跨重启/后台常驻另确认。
6. **多 agent 插件**：在已有 `delegate_task` 经验上扩展角色/并行，显式预算。
7. **ACP（Agent Communication Protocol）适配**：已确认协议名称；等确认版本/
   迁移到 A2A 的路线与具体场景（远程/本地 agent 协作、Await 审批等）后做 adapter。

每一步都必须有独立任务文档、ADR（若涉及边界/依赖/存储/协议）、配置卡/默认说明、
安全与质量回归；不得以“参考仓库有”作为跳过确认的理由。

## 6. 第一阶段要立即遵守的约束

- 第一阶段只做云端 `deepseek-v4.1-flash` 与本地 `qwen4-35B-A3B`（Strata）的模型
  profile 验证；不在此阶段实现以上六类插件。
- 不往当前 `stableInstructions`/保真摘要提示/回答提醒里塞 MCP/ACP/memory/轨迹的
  通用说明；当前提示保持精简，插件文本仅在未来启用时按预算加载。
- 不增加依赖、不预建未确认的插件包/数据库表/假 UI 开关；保持现有边界与测试通过。
- 未来实现任何候选，默认关闭；开启后也需按模型/版本单独验证，不与云端 v6 证据混用。

## 7. 待用户确认 / 待设计

1. **ACP = Agent Communication Protocol 已确认**；仍待确认采用的规范版本、是否
   按其 README 的 A2A 迁移路线、首批互操作场景与可连接 agent 范围；
2. 首批要做哪些候选（建议按 §5 顺序；是否先做轨迹/开关骨架）；
3. 是否需要跨重启的后台任务/长期 memory，持久化范围与数据保留/加密策略；
4. MCP 支持的传输/平台范围（本地进程/远程 server）、审批策略；
5. 多 agent 的收益目标和并发/费用上限；
6. 能力开关的 UI 入口/配置持久化时机；
7. 插件来源与安全模型（内置/签名/第三方、权限声明、沙箱/密钥引用）。

未确认前不改变当前运行时代码、依赖或默认能力。
