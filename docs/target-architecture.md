# SLH 目标整体架构设计（未来路线）

> 状态：**设计文档/提案，未实施**（2026-12-20）。  
> 权威冲突：[docs/design-principles.md](design-principles.md) 最高；
> 需求基线：[docs/requirements-baseline.md](requirements-baseline.md)；
> 当前实现：[docs/architecture.md](architecture.md)；状态：[docs/roadmap.md](roadmap.md)。
> 本文描述未来演进目标，不表示代码已具备这些模块；任何阶段/依赖/边界改动须
> 用户确认并有独立任务、测试、质量证据、必要时 ADR。

## 1. 设计目标：在“效能底线”上做到效率、快速、节省

SLH 的架构首先是一个**预算与能力治理系统**，其次才是一个功能集合：

- 内核薄、稳定、低 token；扩展能力在边缘、默认关闭、按需加载、可拔插。
- 任务正确性/硬约束/安全（效能）是硬底线；不靠牺牲质量省 token/提速。
- 每个 token、工具 schema、调用、等待、内存/存储/费用都有归属与可解释来源。
- 默认只用完成当前任务所需的模型、上下文、工具与步骤；可选能力未启用零影响。
- 模型能力有差异：提示档、窗口、触发、输出上限与默认策略按 profile 证据配置，
  不跨模型继承质量结论。
- 任何功能/插件要回答 R1 的同类问题：新增成本换来了什么可测收益？不能证明就
  默认关闭，可随时关闭/卸载且不留残留。

## 2. 总览：薄内核 + 可插拔外环

```text
┌───────────────────────────── Flutter UI（六端）─────────────────────────────┐
│ 会话/对话/上下文三栏、能力开关、预算与来源、审批、任务卡、轨迹查看（按步骤）     │
└───────────────────────────┬───────────────────────────────────────────────┘
                            │ 只通过 state/commands/回调，无 vendor/adapter 依赖
┌────────────────────── apps/slh_app（组装根）─────────────────────────────────┐
│ Runtime：Turn Coordinator / Session State / Approval / Cancel                │
│ Registries：ModelProfiles / PromptAssets / Capabilities / Permissions        │
│ Services：Budget&Context Engine / Memory / Background / Trajectory（可选）    │
└───────┬──────────────────────┬──────────────────────────┬────────────────────┘
        │                      │                          │
┌───────▼────────────┐ ┌───────▼─────────────┐ ┌──────────▼──────────────────┐
│ Model Gateway 层   │ │ Context & Budget 层 │ │ Capability Host（未来）      │
│ OpenAI Responses   │ │ SLH TokenCount      │ │ manifest/开关/权限/预算      │
│ Anthropic Messages │ │ assembler           │ │ MCP、ACP、多 agent、后台任务 │
│ Strata 走 OpenAI   │ │ summary/truncation  │ │ 长期 memory、轨迹记录        │
│ 兼容端点           │ │ digest/fail-closed  │ │ 每个插件可独立卸载/关闭       │
└────────────────────┘ └─────────────────────┘ └──────────┬──────────────────┘
                                                           │
┌────────────────────────── 数据/配置平面（未来分步）─────────────────────────┐
│ 文档配置卡/docs→运行时 config（待做）；Secret（env→未来 keychain）             │
│ Session/Message、Memory、Trajectory、Job 队列（未来 storage；表/迁移单列步骤） │
└───────────────────────────────────────────────────────────────────────────┘
```

**不变的三接口**仍只定义模型循环的 `PromptAssembler`、`ContextManager`、
`ModelGateway`。能力（MCP/ACP/memory 等）是面向宿主的**第四个未来边界**，不要塞进
这三个接口或 `slh_contracts`；若要新增能力接口，先以 ADR/架构任务确定独立模块
（例如纯 Dart 的 capability manifests/host 接口）与允许依赖，更新检查器，UI 继续
只依赖领域/接口类型或由 app 注入的回调，不直接 import adapter/vendor。

## 3. 组件职责与边界

### 3.1 Model Profile Registry（模型能力档案）

把“模型/端点/窗口/提示档/策略默认/质量证据”变成可追踪的 profile；文档配置卡
（`docs/config/models/`）是当前权威来源，未来才做运行时加载。字段至少：

- `profileId`、provider/gateway（`openai`/`anthropic`）、API root、准确 model ID；
- credentialEnv 名称（绝不存 value）；真实 contextWindow/maxOutputTokens、数据来源；
- 可用能力：stream/thinking/tool-calls/usage可靠度/多模态/本地限制；
- `promptProfile` 版本、默认策略开关/阈值/保留、per-profile 预算；
- 质量证据报告/语料/模型/日期、限制；生命周期状态（awaiting/testing/validated/rejected）。

选择 profile 在会话/连接创建时确定；切换模型是独立会话/profile，**不在同一会话
中途换**；提示 stable 前缀不随轮次变化（R3）。未知模型用保守默认且必须显式真实
窗口；不把 1,000,000 云端默认带给本地小模型。

第一阶段 A=`deepseek-v4.1-flash` @ 云端兼容端点；B=`qwen4-35B-A3B`/Strata（信息
待用户补）。其他模型不进入第一阶段；A/B 见 `docs/config/ab-testing.md`。

### 3.2 Prompt Registry / Composer（提示资产与组装）

未来把提示文本从 Dart 字符串常量提升为**有版本的提示资产**（如 Markdown +
front-matter + 占位符，或等价受审查格式），由生成/校验保证无漂移，而不是散落在
widget/业务逻辑；当前仍是代码内字符串，迁移属后续步骤，不能假称已做。

- 核心稳定指令（始终存在的最小内核）与可选能力片段分离；每条新增片段必须说明
  R1 收益/成本/回滚，未启用片段不进入请求。
- **同会话 stable 前缀固定**：核心提示+选择的提示档在会话开始确定。插件若需要
  影响模型行为，只能注入**带来源的 dynamic 内容**（工具结果/能力状态/按需说明），
  不得在轮次中改核心系统前缀；若要改核心提示，必须开新会话/新 profile。
- 可选片段/工具说明有 token 上限，按需加载；不把一个能力的说明书常驻。
- 提示档（如 `cloud_strong`、`local_small`）是可版本化配置，不是按品牌 if/else；
  一个模型用哪个档由 profile 验证证据决定；A/B transfer（同提示跨模型）与本地档
  分别报告。
- 参考 `flutter_agent_harness` 的 prompts 资产化/生成/漂移测试思路；SLH 不照搬其
  52 个提示文件或全部角色体系，先做小规模、可验证的资产层。

### 3.3 Context & Budget Engine（上下文与预算）

这是 SLH 的承重核心；目标是把“窗口→发送什么”变成可审计的分层决策。

**预算恒等式（默认）**

```text
availablePromptTokens = profile.contextWindow - profile.maxOutputTokens
input 预算 = 稳定核心 + 最近原始消息 + 摘要 + 确定性 digest
           + 工具输出 + 工具 schema/能力提示（仅已暴露）+ 检索到的 memory（若启用）
发送前必须：localEstimate <= availablePromptTokens；否则先压缩/降级/丢弃可选内容
发送后：记录 provider-reported usage（若存在）与本地估算、耗时、TTFT、重试
```

当前 app 默认仅做 `window − 1024`（1M→998,976），这是用户确认的“用足窗口、只留
输出空间”；未来新 profile 各自设定；不要偷偷引入固定 80% 预扣。

**分层内容与优先级**

| 层 | 内容 | 默认处理/预算策略 |
| --- | --- | --- |
| L0 稳定核心 | 最小 system 指令、安全/回答基线、已选 promptProfile 固定部分 | 同会话字节稳定；短而承重；版本化 |
| L1 当前任务 | 当前用户消息、最新必需工具 schema、本轮必需能力信息 | 永远不丢；必须先计预算；工具 schema 仅暴露本轮允许的 |
| L2 最近原文 | 最近用户/助手/工具消息 keep-recent | 逐出最旧；保留关键状态；可按 profile 配置 |
| L3 精确 digest | 本地确定性抽取的路径/参数/错误码/禁止项/JSON 等 | 小而有界；保留原文；不经过模型生成；预算失败宁可不压缩（fail-closed） |
| L4 模型摘要 | 保真提示摘要（模型调用） | 只是语义压缩层，不替代 digest；预算内才应用；失败不静默丢事实；usage 单列 |
| L5 按需外部 | memory 检索、MCP/ACP 结果、后台任务结果、轨迹查询结果 | 默认关；任务需要才取、取多少有上限、带来源/权限，不作为系统指令 |
| L6 原始轨迹/日志 | 轨迹/事件全量 | **绝不默认进 prompt**；仅本地观测/用户显式导出或摘要 |

**压缩/触发策略（目标）**

- 当前：用户确认的摘要阈值比例（默认 1.0，滑块 50–100%）、R4 工具截断、确定性 digest、
  模型保真摘要、回答提醒、fail-closed；先保持已验证行为。
- 可评估的后续增强（参考 Fa，非承诺）：第二观察通道（provider-reported observed
  context）、按 profile 的 overhead 校准、触发/保留 token/窗口参数的严格校验、
  cache-aware 压缩调用；在没有可信 provider usage 的本地模型上不得伪造观察值。
- 触发/窗口/提示/摘要上限变化要重新做同模型质量门；不能靠参考实现直接改默认。
- 所有压缩需原子保留当前用户消息/必需工具配对/硬约束，不让摘要“洗掉”承重信息；
  provenance 威胁模型见 §7。SLH 目前尚无完整 provenance 防护，列为后续安全任务。

**预算账本（目标）**：每次发送构造 `BudgetLedger`（组件/来源/owner/本地估算/
provider usage/是否 mandatory/可丢弃性），UI/轨迹可显示每项花在哪里。未知值标近似
或未知，不用 0/假数字。可选能力成本超预算时先降级/禁用可选能力，绝不削减 L0/L1
必需内容；必要时 fail-closed 明确错误。

### 3.4 Capability Host（未来能力宿主）

统一承载 MCP、ACP、多 agent、后台任务、长期 memory、轨迹，避免各自往 prompt 塞。

**manifest（建议固定字段）**

- 身份：`id`、`version`、`kind`、来源/签名；默认 `enabled=false`、`installed=false`；
- 可用范围与依赖：global/profile/session/task；所需 secrets 引用、平台/网络/文件权限；
- 与模型的接口：可选工具描述/工具 schema、可选动态提示片段；显式声明
  `maxPromptTokens`、`maxToolSchemaTokens`、`maxPerTurnCalls`、并发/超时/输出预算；
- 生命周期：`install → enable → connect/load → ready → in-flight → disable/dispose`；
  状态/错误/健康检查/取消/卸载清理，未知能力明确不可用；
- 数据：读写哪些存储/范围、保留/删除、是否会出网/上传、是否后台持续活动；
- 质量证据/已知限制/回滚；provider/模型无关核心，协议/HTTP/SDK 留在 adapter。

**分层开关/加载**

- 四层：全局默认（新能力默认关）→ profile → 会话 → 任务/调用；有效开关由策略
  合并；配置变更只影响下一次请求，in-flight 禁用/不突变（UI 真实反映）。
- 三态清晰：未安装 / 已安装禁用 / 已启用就绪 / 本轮已暴露。关闭时**零**提示、零
  schema、零网络/后台调用；不保留隐藏轮询。
- **懒加载/渐进披露**：默认只暴露极小的能力目录（或用户主动选择的 server/agent），
  需要时通过工具发现/授权把少量 schema 加入本轮；不要把所有 server 工具表塞进
  每个请求。提供能力 token 成本显示与硬上限，超限先不加载可选能力。
- 权限代理：每 capability 权限/每调用确认/撤销；密钥只引用 secure store；外部输出
  标 `tool/mcp/acp/memory` 来源，不能当 system/user 指令。
- 插件不变量：失败/超时只影响该能力并可取消；主对话/上下文/策略无它仍能运行。

**六类映射（详细边界见任务文档）**

| 能力 | 模块/接入 | 默认输入到模型的成本 | 数据/安全要点 |
| --- | --- | --- | --- |
| MCP | adapter connector；server/tool allowlist | 未启用 0；启用仅暴露选定工具 schema/结果 | 外部工具输出不可信；确认/权限/进程清理/schema 上限 |
| ACP | protocol adapter（Agent Communication Protocol；版本/A2A 迁移待定） | 未启用 0；仅必要 agent manifest/结果 | Manifest/Run/Message/Await/Sessions 映射；Await 要用户确认；外部 session 隔离 |
| 多 agent | 可选 orchestrator，扩展既有有界 delegate_task | 只有角色/任务小摘要，不收全部子历史 | 深度/并发/费用预算；结构化结果；来源标注；默认单 agent |
| 后台任务 | 任务执行器插件/队列（未来 storage） | 只有显式查询/必要结果，不常驻日志 | 手动启动/取消/超时/通知；不等于后台常驻 agent |
| 长期 memory | 可替换 store/retriever 插件 | 默认 0；按需少量检索带来源/预算 | 显式读写/作用域隔离/删除/不存 secret/防污染 |
| 轨迹 | 观测事件插件/本地 trace | 默认 0（不进 prompt） | 本地优先/可关闭/opt-in 上传/脱敏/保留策略 |

### 3.5 Gateway/协议边界

- 模型推理仅现两套 gateway（OpenAI Responses / Anthropic Messages；Strata 兼容）；
  公共 API 只用 SLH 类型；vendor 只留在 `slh_adapters/lib/src/harness/**`。
- MCP/ACP 是 **能力通信协议**，不是模型 provider/gateway；各自留协议 adapter，不把
  协议 SDK 类型暴露到 domain/UI/公共 contracts。
- 未来若新增依赖或 workspace 包（例如 capability host/协议 SDK），必须精确版本、
  更新 checker/架构/ADR；不提前建包。

### 3.6 数据与配置平面（未来分步）

| 平面 | 目标职责 | 现状/边界 |
| --- | --- | --- |
| Profile/Config | 模型 profile、promptProfile、能力开关/预算的持久化配置；配置来源可追踪 | 目前文档卡 + 环境变量；无设置页/持久化；低层策略默认安全关闭，app bootstrap 当前默认摘要/截断开 |
| Secret | API key/token 存系统 keychain；只提供引用 | 当前仅 env；绝不放 docs/drift/log；未来 keychain 单列步骤 |
| Session | 对话/工具/摘要事件持久化与恢复 | 当前内存；未来 drift schema/迁移/读取等价测试单列 |
| Memory | 长期条目/作用域/检索索引 | 未来插件 + storage；与 session transcript 分离；默认关 |
| Trajectory | append-only 事件轨迹、成本/调试/质量证据 | 未来插件/存储；本地默认、可关；不进 prompt |
| Job | 后台任务队列/状态/取消/恢复 | 未来插件/storage；目前 UI 空态，无执行 |

不提前建空表/空接口；每次只做当前确认步骤，schema 迁移/保留/加密策略先设计确认。

### 3.7 UI 与开关

- 保持现有三栏/信息架构（桌面三栏、窄屏底部导航）与固定上下文卡顺序；未来新增
  的某些卡片/能力中心必须复用真实状态，不能破坏固定顺序或塞满主对话。
- 能力在 UI 中按“未安装/禁用/就绪/本轮已暴露”展示，真实开关分层（全局/profile/
  会话/任务）；权限、数据出网、后台、memory 上传/保留有显式确认与撤销入口。
- 上下文/成本面板显示每能力/工具 schema/摘要/memory 的 tokens、来源、调用/耗时；
  关闭能力必须可见其成本归零；未知显示未知，不伪造 savings/进度。
- 运行中只允许安全变更（如关闭下一轮），不能中途改已发送请求/稳定前缀。

## 4. 端到端回合流水线（目标）

1. 会话创建：解析 profile（模型/窗口/提示档/策略默认/能力权限），确定稳定前缀；
   不支持的配置 fail fast。
2. 用户提交：TurnCoordinator 收集当前消息、会话允许的工具与能力（仅有效开启项）。
3. 能力按需：为当前任务暴露最少工具/schema，必要时检索 memory/MCP/外部状态；
   不把未用能力/全量历史塞入。
4. 上下文/预算：对 L0–L5 各项本地 token 估算形成 ledger；与
   `window−outputReserve` 比较；超预算先降可选内容/触发摘要/digest/截断；
   应用已批准阈值与 fail-closed；不能解决则明确报超预算，不静默截掉承重信息。
5. 组装/调用：同会话 stable 前缀字节一致；发送流式请求；支持取消/超时。
6. 事件/事实：流式文本/思考/真实工具/子代理/等事件到 UI；记录 TTFT/耗时/重试/
   usage 来源；错误/取消不伪装成功。
7. 结果/副作用：工具/后台/memory 写操作须先权限/用户确认；外部结果先来源标记再
   作为数据进入；完成才提交相应状态/历史/摘要。
8. 观测/校准：轨迹（若启用）记事件/成本；provider usage 用于校准（仅可信/若可用）；
   质量/回归数据另行写入报告，不污染正常运行 prompts。
9. 关闭/清理：能力禁用取消在途/清监听；不残留后台连接/进程；下一轮零成本。

## 5. 安全、隐私与可信度架构

- **信任分层**：用户输入、系统稳定指令、模型输出、工具输出、MCP/ACP 外部消息、
  memory 条目、轨迹各带来源；外部内容是数据，不得升级成系统/用户指令。
- **最少权限**：read/write/exec/network 按能力/调用授权；审批、确认、撤销；
  外部 agent 调用/后台任务/export 上传都需明确 user opt-in。
- **秘密**：只保存引用（env→keychain）；prompt/日志/轨迹/报告脱敏；外部 URL 不带
  token；文档也不记录值。
- **防污染**：摘要/digest/长期 memory 须评估工具输出/文件内容中的 prompt injection、
  伪造角色/用户请求来源；未来用 typing/来源标签/sanitizer/输入上限与对抗性回归
  （Fa 的 provenance 设计是参考，不是 SLH 已验证）。当前本地正则 digest 是辅助
  保真，不是安全边界；真实代码/工具长会话前要单列威胁模型。
- **可控成本/拒绝服务**：每能力超时/并发/token/输出/费用/后台时长上限；取消可到
  进程/连接；循环/重试上限；失败可解释。

## 6. 效率/质量/速度/节省的可测指标与门

| 维度 | 主要指标（按 profile/任务/阶段） | 约束/报告 |
| --- | --- | --- |
| 效能 | 任务通过率、硬约束/原文/字段保真、baseline 对比、错误率/取消/恢复 | 硬回退 0；用户阈值 3%；整数 allowed failures；策略实际应用覆盖完整；同模型/同语料配对 |
| 效率 | 成功任务平均 prompt/输入/输出 token、工具 schema token、调用数、重试、上下文压缩比、cache 命中真实值 | 不牺牲 L0/L1/必需 schema；关闭能力的成本应 0；消融 A/B 证明收益 |
| 快速 | TTFT、总完成时间、首字/流式延迟、请求/工具/后台周转、取消响应 | 与实际 trace/usage 对应；慢本地模型只调其 profile timeout（参考思路，待验证） |
| 节省 | provider/local token、费用估算、缓存/存储/带宽/CPU、后台空闲成本 | 来源/计价/未知要标注；不得靠隐藏调用/自报基准或假 savings |

质量门：以 normal-v6 为现有云端证据基线；任何新模型/提示档/摘要策略/窗口/语料
改动都单独复跑同任务四 arm、记录报告和完整失败；A/B 与策略 gate 分开。其他插件
须定义自身“启用 vs 关闭”配对任务与成本指标，默认关闭，未验证不允许默认开。

## 7. 与参考地基的取舍（充分参考，不照搬）

已查阅 [IstiN/flutter_agent_harness](https://github.com/IstiN/flutter_agent_harness)
main `66b206ad8baeaa9f39b064eb8475b6da2fb5a5b1`（详见
[笔记](references/flutter-agent-harness.md)）。借鉴顺序：

| 参考点 | SLH 目标采纳方式 | 不照搬/待验证 |
| --- | --- | --- |
| prompts 为 Markdown 资产、生成常量、漂移测试 | 未来提示资产版本化 + override + drift test；核心/能力片段分离 | 不复制其 52 个提示/多角色体系；SLH 当前仍是 Dart 字符串（待实现） |
| model roles/fallback/custom providers/超时 | 能力档案区分 promptProfile/模型参数；本地慢 endpoint 可按 profile 设 timeout；未来角色可配置 | 当前只做两个模型，不引入多角色/多 provider；no auto failover 未确认 |
| provider queue compaction 随模型走 | profile 绑定窗口/阈值/保留/提示档，独立质量门 | 不自定数值；不把其他模型配置带入本地 |
| 估算+observed usage/overhead 校准、triggerRatio/reserveTokens/keepRecentTokens | 后续独立任务实验双通道/校准/配置；默认仍用户确认的 1.0 + 滑块 | 需要可信 provider usage；本地 Strata 未知；不在本阶段暗改触发 |
| 紧急确定性 tier + 质量 LLM tier、cache-aware 压缩 | 强化 SLH 的 digest/摘要/截断/fail-closed 分层及成本可观测 | 不引入其庞大状态机、JSONL session 树、MCP/ACP/工具等整包；我们按步骤重新设计 |
| provenance/sanitizer/working set/pinned steering | 未来摘要/长期 memory/外部 agent 的安全威胁模型与回归；工作集只作为可选/小预算 | 当前未实现完整 provenance；需威胁模型/测试，不宣称免疫 |
| 后台/多 agent/MCP/ACP/memory/轨迹功能 | 只借能力分层与“按需不膨胀”的设计原则，进入可插拔候选表 | 当前五步/第一阶段不启用；不因参考自动引入范围/依赖 |

参考仓库自身 README 基准是自报/引用，不是 SLH 实测；我们不复制其源码或依赖；若未来
复制任何 MIT 代码/文本，需按许可保留版权并更新 `docs/third-party-notices.md`。

## 8. 分阶段落地路线（建议，需逐项确认）

| 阶段 | 内容 | 退出/验收要点 | 依赖/不做什么 |
| --- | --- | --- | --- |
| **P0 已完成(文档)** | 需求基线、配置系统、参考地基、可插拔候选、目标架构 | 文档一致/链接/秘密检查 | 不改代码/默认 |
| **P1 当前进行** | 云端 DeepSeek、本地 Qwen/Strata 两模型 A/B 与质量验证；profile 配置补齐 | 用户提供 B 信息；A 现有 gate；B 独立四 arm/gate；未过摘要关 | 不扩模型、不引入插件 |
| **P2 运行时 profile/提示资产/开关骨架** | 文档配置→运行时 profile；提示资产版本化/漂移测试；能力 manifest/真实开关/预算账本最小宿主 | 默认 off、关闭零影响；同会话前缀不变；不破坏 105 tests；有 ADR/代码/回归 | 不接外部协议/server；不预建空包/表 |
| **P3 本地轨迹/观测** | append-only 本地事件、成本/质量证据、可选导出；默认本地 | 关闭零开销；脱敏/保留/损坏诚实；有助于 P1/P2 回归 | 不上传、不进 prompt；存储仅必要最小步骤 |
| **P4 持久化/密钥基础** | 配置/会话可选恢复，keychain（如用户要求）；schema/迁移/等价测试 | 可撤销/删除/清理；无 secret 明文；跨重启语义确认 | 不提前做 memory/后台表 |
| **P5 长期 memory** | 可替换 store/retriever、显式工具、作用域/来源/删除/预算 | 显式写入/检索、默认关、token/来源可见、安全/质量门 | 不自动全量注入；不存 secret |
| **P6 MCP connector** | adapter 插件、server allowlist、懒发现、权限审批、失败隔离 | 先只读/小范围；schema token 上限/关零影响；安全测试 | 不全部工具常驻；不改模型 gateway |
| **P7 后台任务执行器** | 显式任务队列/取消/超时/通知/资源费用 | UI 空态变真实；不自动后台常驻 agent；重启语义确认 | 不用 agentic_harness 后台能力未确认；需 storage |
| **P8 多 agent 插件** | 有界 orchestrator、显式角色/预算/结构化结果 | 默认关；收益/成本 A/B；取消/回收/来源标注 | 不默认 fan-out；不替代单 agent |
| **P9 ACP adapter** | Agent Communication Protocol 协议 adapter；先确认版本/A2A 迁移 | manifest/run/message/await/sessions 边界、安全与取消 | 不猜协议/不新建模型 provider；间隔较长 |

顺序可调；每项先写任务+配置卡/权限说明+质量/成本验收，涉及边界/依赖/存储/协议
先 ADR；用户确认后才进入实现。禁止“一边等确认一边先做下一阶段”。

## 9. 需要先确认/待解决

1. B 本地模型信息（接口/模型 ID/凭据引用/真实窗口输出/能力）与 A/B 首批语料范围；
2. MCP/ACP/多 agent/后台任务/长期 memory/轨迹的优先级和首批（上表仅是建议）；
3. ACP 采用规范版本、是否随 README 提示迁移到 A2A；首批场景；
4. 是否需要跨重启存储/后台、存储后端/加密/保留/删除；keychain 何时做；
5. 能力插件封装/签名/第三方来源/权限模型；UI 能力开关入口；
6. 提示资产格式/生成与跨语言(中文/英文)验证；是否引入 per-model 提示 override；
7. 双通道触发/观测 usage/overhead 校准/多角色 fallback 是否值得及如何验证；
8. 中文/代码工程语料、更大的独立样本、seed 控制及多模型质量矩阵；
9. 跨平台（macOS/Ubuntu/Android/iOS）实机验证与打包；不宣称已有。

## 10. 变更纪律

- 本设计是“未来该怎么做”的地图，不是当前实现声明；实现状态只以 roadmap/代码/
  报告为准。任何设计变化先改文档（需求基线/本文件/任务/配置/ADR），用户确认后
  再写代码。
- 总宗旨“效率、效能、快速、节省”与 R1–R6 是评审任何方案的第一道门；不通过则
  停下解释 trade-off，不悄悄引入膨胀、常驻成本或质量妥协。
