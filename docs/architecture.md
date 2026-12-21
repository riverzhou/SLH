# 架构

> 当前阶段（2026-12-21）：Stage C 的 C1/C2/C3、C4 只读观察、截图与受控输入、
> C5 长任务工作台与 LH-2…LH-196 已落地；C4 只读观察、LH-95 受控浏览器输入与 LH-96 Windows UIA 输入（逐调用审批）已落地；完整 CUA、C6 插件/部分工程深化待继续。完整阶段/
> 验收/非目标以 [roadmap.md](roadmap.md) 为唯一真源；当前状态/验证见
> [quality.md](quality.md) 与 [README](../README.md)。本页早期章节保留原始分层
> 与契约设计；代码工具实际落地后的结构见 §8（LH-23 更新）。

## 1. 要保护的不变量

SLH 的长期资产不是某个模型 SDK 的用法，而是稳定的领域边界：

1. UI 和业务代码只说 SLH 自己的语言，不知道 `agentic_harness`、OpenAI/Anthropic
   SDK 或 drift 的类型长什么样。
2. 推理内核可以替换、fork 或停止维护，变化被 adapter 吸收。
3. token 的估算、校准和节省都有来源；策略可开关、可配置、可回归。
4. 同一份 Dart 逻辑服务桌面和移动端，平台目录只放薄壳。

## 2. 分层与依赖方向

```mermaid
flowchart TB
  app["apps/slh_app<br/>平台壳 + 组装根"]
  ui["packages/slh_ui<br/>展示 + 界面状态"]
  contracts["packages/slh_contracts<br/>三个防火墙接口"]
  domain["packages/slh_domain<br/>领域模型与规则"]
  adapters["packages/slh_adapters<br/>Harness / Provider gateways"]
  vendor["agentic_harness<br/>第三方内核"]
  storage["packages/slh_storage（后续）<br/>drift 基础设施"]

  app --> ui
  app -. 组装时注入 .-> adapters
  app -. 后续 .-> storage
  ui --> contracts
  ui --> domain
  adapters --> contracts
  adapters --> domain
  contracts --> domain
  adapters -. 仅 lib/src/harness/ .-> vendor
  storage -. 后续 .-> domain
```

依赖只能沿箭头向下。`slh_ui` 到 adapter 的边不存在，也不允许新增。

| 包 | 唯一职责 | 可以依赖 | 明确不能包含 |
| --- | --- | --- | --- |
| `slh_domain` | 稳定领域模型与纯规则 | Dart SDK 的纯语言/集合库 | Flutter、IO、网络、drift、`agentic_harness`、其他工作区包 |
| `slh_contracts` | 声明 `PromptAssembler`、`ContextManager`、`ModelGateway` | `slh_domain` | 具体实现、Flutter、任何厂商 SDK、额外的通用抽象层 |
| `slh_adapters` | 把内核和推理后端翻译成 contracts | `slh_contracts`、`slh_domain`、必要的纯 Dart 第三方包 | Flutter/UI 依赖、把 vendor 类型放进公开 API |
| `slh_ui` | 主题、布局、组件、界面状态 | contracts、domain、Flutter、`material_ui`、`flutter_riverpod`、`highlight_fork 1.1.0`（语法引擎）、`flutter_markdown_plus 1.1.0` + `markdown 7.4.0`（GFM 渲染） | adapter、drift、`agentic_harness`、`dart:io`、请求业务规则 |
| `slh_app` | `main`、平台壳、Provider 组装、生命周期 | UI、contracts、domain、adapters；之后的 storage | 业务规则、厂商类型、散落的页面实现 |
| `slh_storage`（后续） | drift 数据库、迁移、领域对象映射与安全存储实现 | contracts/domain、drift、`flutter_secure_storage` | 让 drift 表对象或驱动类型进入 UI/domain |

`material_ui` 是当前 Flutter 3.50 模板使用的官方 Material UI 包，不是业务选型，
也不改变上述边界。包之间的 `package:` 依赖必须同时出现在各自的 `pubspec.yaml` 中。

### 三个接口是唯一的业务接缝

`slh_contracts` 只暴露以下角色，不增加万能基类或仓储抽象：

- `PromptAssembler`：决定给模型组装什么；管理稳定前缀和动态区。
- `ContextManager`：决定上下文怎么被压缩、截断和保留。
- `ModelGateway`：屏蔽推理后端差异，统一流式事件，并提供 SLH 自己的 token 计数。

第 2 步定稿、第 3 步经用户批准后把 `ContextManager` 改为异步（见
[ADR 0002](decisions/0002-async-compaction.md)）的接口位于 `slh_contracts/lib/src/`：

```dart
abstract interface class PromptAssembler {
  AssembledPrompt assemble(SessionState session, Budget budget);
}

abstract interface class ContextManager {
  Future<CompressionResult> maybeCompress(List<Message> history, Usage usage);
}

abstract interface class ModelGateway {
  Stream<ModelEvent> stream(AssembledPrompt prompt, CancelToken? cancel);
  TokenCount countTokens(String text);
}
```

`agentic_harness` 的 `ContextManager` 与 SLH 的同名接口不是同一个类型：前者只能在
`slh_adapters/lib/src/harness/` 内被引用，绝不能泄漏进 `slh_contracts`。

`slh_domain` 在 `lib/src/` 按概念提供以下类型（都从 `package:slh_domain/slh_domain.dart`
导出，零 Flutter / vendor / IO）：

| 类型 | 语义要点 |
| --- | --- |
| `TokenCount` | 非负整数 + `localEstimate` / `providerReported` 来源；两者不相等 |
| `Budget` | `contextWindow`、`maxOutputTokens`、`safetyMarginTokens`，剩余 `availablePromptTokens` |
| `Usage` | prompt / completion `TokenCount`，可选且仅后端回报的 `cachedPromptTokens`（未知为 null） |
| `Message` | `id`、`user` / `assistant` / `tool` 角色、逐字保留的 `content`；user 可带不可变 `images`（`MessageImage`，PNG/JPEG/WebP/GIF≤16MiB、每消息≤4，其他角色拒绝）；无 system 角色 |
| `SessionState` | 会话 `id`、不可变 `history`（旧→新）、可选 `rollingSummary` |
| `AssembledPrompt` | 不可变 `stablePrefix` + `dynamicContext` + `messages` + `budget` + 本地 `promptTokens`；`systemPrompt` 只在动态区前拼两个换行，保证前缀字节稳定 |
| `CompressionResult` | 不可变 `messages`、`wasCompressed`、本地 `beforeTokens` / `afterTokens`、可选 `summary` 与 `tokenDelta` |
| `ModelEvent`（sealed） | `ModelTextDelta`，以及 `ModelCompleted` / `ModelFailed` / `ModelCancelled` 三种终止事件；`FinishReason` 为 `stop` / `length` / `refusal`；`ModelCompleted.usage` 可为 null（后端未报告，不伪造 0） |
| `CancelToken` | 一次性、幂等的协作取消；`cancel()`、`isCancelled`、`whenCancelled`、监听器 |
| `ContextStrategyConfig` / `ToolOutputTruncationPolicy` | 第 5 步纯 Dart 配置：滚动摘要开关/阈值/保留条数，工具输出截断开关/最大字符数；阈值默认 1.0（用尽可用窗口，只预留输出）；低层构造安全默认关闭，app bootstrap 依据用户确认默认开启工具截断与滚动摘要（环境变量可关闭）；稳定前缀由 R3 契约始终启用 |

约束：`MessageRole` 故意不含 `system`；system 文本只活在 `AssembledPrompt` 的稳定
前缀与动态区。`CompressionResult` 的前后计数必须是本地估算；压缩不修改传入列表。
`ModelGateway.stream` 在取消时必须以 `ModelCancelled` 结束，正常文本块后只能有一个
终止事件。详细文档注释就是契约的一部分，修改公共签名须同步本节、测试和下游文档。

## 3. 防火墙如何落地

### 3.1 导入规则

| 来源位置 | 可以导入 | 禁止导入 |
| --- | --- | --- |
| `packages/slh_domain/lib/**` | 自身、Dart 语言/集合库 | 所有其他包；`dart:io`、`dart:ui`、`dart:ffi` 等平台库 |
| `packages/slh_contracts/lib/**` | 自身、`slh_domain`、Dart 语言/集合库 | Flutter、adapters、任何厂商包；平台库 |
| `packages/slh_ui/lib/**` | 自身、`slh_contracts`、`slh_domain`、`flutter`、`material_ui`、`flutter_riverpod`、`highlight_fork`、`flutter_markdown_plus`、`markdown` | adapters、`slh_app`、drift、`agentic_harness`；`dart:io`、`dart:ffi` |
| `packages/slh_adapters/lib/src/harness/**` | 自身包的 contracts/domain、纯 Dart 第三方包、`agentic_harness` | Flutter/UI 包、`slh_ui`、`slh_app` |
| `packages/slh_adapters/lib/**` 的其他位置 | 同上，但**不含** `agentic_harness` | Flutter/UI 包、`agentic_harness` |
| `packages/slh_adapters/lib/src/platform/**` | 同上 + `dart:ffi`/`package:ffi`（仅 Win32 Job Object 窄绑定，ADR 0007） | Flutter/UI 包、`agentic_harness`、`package:win32`、将 Win32 类型暴露到公开 API |
| `apps/slh_app/lib/**` | `slh_ui`、`slh_contracts`、`slh_domain`、`slh_adapters`（以及后续获准的 storage）、Flutter/Riverpod/material_ui | `agentic_harness` 或任何推理厂商 SDK |

补充约束：

- 跨包只能导入 `package:<name>/<name>.dart` 等公开接口，不能导入对方的
  `package:<name>/src/...`。
- adapter 的公开入口只导出 contracts/domain 和 SLH 自己的实现类型；vendor 类型只
  出现在 `src/harness/` 内部签名中。
- 不修改 pub cache 中或未来固定版本中的 `agentic_harness` 源码。需要补丁时走 fork，
  且仍被限制在 adapter 的 harness 子目录。
- FFI 窄例外（ADR 0007）：只有 `packages/slh_adapters/lib/src/platform/**` 可导入
  `dart:ffi` / `package:ffi`（当前 `win32_job.dart` 的 Win32 Job Object 与
  `win32_desktop.dart` 的只读窗口枚举/UIA 绑定），不导出公共 API；`package:win32`
  仍只 app DPAPI 使用。其余适配器/UI 仍禁用 FFI。

### 3.2 自动检查

`tool/check_architecture.dart` 扫描所有工作区包的 `lib/**/*.dart`，检查相对导入是否
越出本包、SDK 与第三方包是否在白名单内，以及 `agentic_harness` 是否只出现在
`packages/slh_adapters/lib/src/harness/` 下。
并检查 ADR 0007 的窄规则：`slh_adapters` 仅 `lib/src/platform/` 内可导入
`dart:ffi`/`package:ffi`，`package:win32` 在 adapters 中禁止。

它检查的是生产代码的导入语句，不代替：

- `pubspec.yaml` 的依赖声明检查与版本解析；
- `flutter analyze` 的类型与 lint 检查；
- 代码评审对“是否把 vendor 类型藏进领域对象”的判断。

新增工作区包、批准新的第三方依赖或改变分层时，必须同步更新检查脚本和本文表格。
不要通过放宽规则来让失败消失。

### 3.3 agentic_harness 适配（第 3 步）

`packages/slh_adapters/pubspec.yaml` 精确声明 `agentic_harness: 2.2.0`，由仓库根
`pubspec.lock` 锁定 hosted 来源和校验和，没有 submodule、Git 引用或
`dependency_overrides`。只有 `lib/src/harness/` 下的文件导入
`package:agentic_harness/...`：核心的 `harness_model_gateway.dart`、
`harness_context_manager.dart`，以及第 4 步的 `providers/openai_responses_gateway.dart`
与 `providers/anthropic_gateway.dart`。`HarnessPromptAssembler`、`SlhTokenEstimator`、
`gateway_validation.dart` 与 OpenAI 推理事件兼容用的
`providers/openai_reasoning_compat_client.dart`（只用 `http`/`dart:convert`）不导入厂商包。

| SLH 实现 | 上游真实 API | 行为与 v1 边界 |
| --- | --- | --- |
| `HarnessModelGateway`（内部，`src/harness`） | `Runner.run` → `AgentRun.events`；`ModelClient.stream`；sealed `RunEvent`；`SubagentTool`（仅 `enableSubagents`）；`ThinkingDelta`（仅 `enableThinking`） | 默认一次回合：`maxTurns:1`、无工具、`ContextPolicy.disabled`。`enableSubagents:true` 时唯一工具是上游 `SubagentTool(name: delegate_task, background:false)`，父 `maxTurns:8`、`maxSubagentDepth:1`，子 context fresh、最多 3 回合，共享同一云端 `ModelClient`；仍不启用 handoff、后台子代理、MCP 或工具搜索。`RunCompleted` 映射为唯一终止事件；`RunError` + `RunCompleted(error)` 合并为一个 `ModelFailed`；取消 relay 到上游 token 并以 `ModelCancelled` 结束。接受 user/assistant 消息；user 的 `MessageImage` 转上游 `ImageBlock`，工具结果的图片也进入下一轮 ToolResultBlock；assistant/tool 图片拒绝，tool 消息、空消息或末条非 user 得到 `ModelFailed` 且不调用模型。 |
| `HarnessContextManager`（内部，`src/harness`） | `ContextManager.compact`、`rawEstimate`、`estimate`、`noteRequest`、`noteUsage` | `maybeCompress` 是异步的，直接调用上游三阶段压缩；`ContextPolicy` 的 `enabled`、`compactAt`、`keepRecentMessages`、`summarize` 均由构造参数决定，可注入 vendor `ModelClient` 作为 summarizer。前后 token 数标为 `localEstimate`；每图上游粗估 1200。上游摘要作为普通 user 消息留在返回的 `messages` 中，`CompressionResult.summary` 为 null；user 图片块保留，tool 消息和其它非文本内容直接报错而不是被丢弃。 |
| `HarnessPromptAssembler`（公共入口） | 无直接 vendor 调用 | 构造时固定 system 指令，滚动摘要只进入动态区；`systemPrompt` 仅由稳定前缀 + `\n\n` + 动态区组成。本地 token 估算超过 `Budget.availablePromptTokens` 时抛 `StateError`，不超预算发请求。 |

**事件语义细节**：`HarnessModelGateway` 用一个私有 `_ObservingModelClient` 包装注入
的 `ModelClient.stream`，只为捕获上游 `MessageStop.reason`（Runner 的 `RunEvent`
只暴露 run 级 `StopReason`，会丢失 `maxTokens`）。这使 `ModelCompleted.finishReason`
能区分 `stop`、`length`、`refusal`。`ModelCompleted.usage` 仅当
`ModelCapabilities.reportsUsage` 为真时用 `UsageUpdated.total` 的 provider-reported
字段构造（因为父请求开启子代理时可包含多次模型调用）；否则为
null。缓存计数只有上游 `cacheReadTokens > 0` 才映射为
`cachedPromptTokens`，未报告或 0 保持未知。`countTokens` 使用 SLH 自己的启发式
`SlhTokenEstimator`，结果始终标为 `localEstimate`，不是 tokenizer 精度承诺。
`ThinkingDelta` 原样映射为 **单独的** `ModelThinkingDelta`，绝不拼进可见文本；
`ToolCallStarted` 映射为 `ModelToolCallStarted`（名称/短标签/完整输入），
`ToolResultEvent` 映射为 `ModelToolCallFinished`（失败标记/完整结果）；当它是
`delegate_task` 时同时映射非终止的 `ModelSubagentStarted` / `ModelSubagentProgress` /
`ModelSubagentFinished` 供右侧子代理卡使用。`ModelCompleted`/`ModelFailed`/
`ModelCancelled` 仍是唯一终止事件。`enableThinking:true` 把上游
`ThinkingConfig(enabled:true)` 放入父/子 `ModelSettings`；默认 `false`。

**公开边界**：adapter 的 harness 测试全部使用脚本化 `FakeModelClient` / 假上游
输入，不访问网络。`HarnessModelGateway` 与 `HarnessContextManager` 依赖 vendor
构造参数，仍留在 `src/harness/` 内部；第 4 步的公共 gateway 在下一节以只接收
SLH/Dart 配置的构造器暴露。第 5 步才会用 SLH 自己的策略配置把
`HarnessContextManager` 暴露到公共入口，不会把 vendor 类型带进 API。

### 3.4 只支持 OpenAI Responses 与 Anthropic（第 4 步）

`slh_adapters.dart` 在 `HarnessPromptAssembler` 之外只增加两个 provider gateway；
二者都实现 `ModelGateway`，拥有自己的 vendor `ModelClient`，并提供 `close()`：

| 公共 gateway | 标准 API / 上游 client | 配置与边界 |
| --- | --- | --- |
| `OpenAiResponsesGateway` | `POST {baseUrl}/responses`（`OpenAiResponsesClient`） | 默认 API root `https://api.openai.com/v1`；非 loopback 必须 HTTPS；显式 `allowPrivateHttp`/`SLH_ALLOW_PRIVATE_HTTP=1` 才允许私有 LAN 字面 IP 的明文 HTTP（ADR 0005）。`apiKey` 可省略，仅用于无认证的本地 Strata；OpenAI 官方端点需要调用方提供 key。可选 `http.Client` 仅作测试/代理注入，默认由 gateway 自己创建并关闭 HTTP client。 |
| `AnthropicGateway` | `POST {baseUrl}/v1/messages`（`AnthropicClient`） | 默认 API root `https://api.anthropic.com`；`apiKey` 必须非空；发送 `anthropic-version: 2023-06-01` 并流式读取 Messages SSE。非 loopback 必须 HTTPS（同样支持显式 `allowPrivateHttp` opt-in）。 |

**本地 Strata 不新增第三种 provider 或协议。** 它通过 `OpenAiResponsesGateway` 的
`baseUrl` 接入自己的 OpenAI Responses 兼容端点，文档示例为
`http://127.0.0.1:8080/v1`。明文 HTTP 只允许 `localhost` / `127.0.0.1` / `::1`；
模型 ID、端口和可选认证 key 由用户配置，不能硬编码。Strata 本地实机不在第 4 步
验证范围内（见 [ADR 0003](decisions/0003-provider-scope.md)）。

**云端子代理（ADR 0004）。** 两个公共 gateway 都有 `enableSubagents` 开关，默认关闭。
app bootstrap 在非 loopback 的 OpenAI/Anthropic 连接上默认开启（`SLH_SUBAGENTS=0`
关闭），任何 loopback Strata 连接强制关闭；CLI 用 `--subagents` 显式开启。开启后
只有 `delegate_task` 一个前台工具，找不到 handoff、后台子代理或任意其他工具。

**思考请求。** 公共 gateway 另有 `enableThinking`（默认关闭）：
`OpenAiResponsesGateway` 将 `reasoningModel` 设为 `true`、请求
`reasoning: {summary: auto}`（上游标准 `reasoning_summary_text.delta` 会映射为
`ModelThinkingDelta`）；它还用 `OpenAiReasoningCompatClient` 把部分兼容网关实际发出的
非标准 `response.reasoning_text.delta` 帧规范为标准 summary 形状，不读取隐藏推理、不写
自定义 SSE 解析器。`AnthropicGateway` 传标准 `ThinkingConfig(enabled:true)`（上游
`AnthropicClient` 生成 adaptive/summarized thinking 请求，处理 `thinking_delta`）。
app bootstrap 云端默认开启、`SLH_THINKING=0` 关闭；本地 loopback 默认关闭、可用
`SLH_THINKING=1` 显式开启；CLI 用 `--thinking` 显式开启。没有 provider thinking 事件
时 UI 不显示思考块，不从回答中提取隐藏思维链。

### 3.5 高密度真实对话 UI（第 4 步用户追加）

- 三栏宽度从 304/360 收紧为 **252 / 308**；中栏 16:9 参考下约 1360 逻辑 px，
  消息列最大 1080、表头与输入区占满中栏。目标是从 DSH 参考学到的紧凑 chrome：
  窄侧栏、少留白、密集垂直节奏，而不复制其品牌或功能项。
- `slh_ui/lib/src/chat/`：`ChatConnection`（由 composition root 注入
  `ModelGateway` + `PromptAssembler` + `Budget` + provider/model 标签）、
  `ChatController`（Riverpod `Notifier`）。UI 不创建 HTTP、不读 key、不 import
  adapter。`ChatController` 发真实 `ModelGateway.stream` 请求：增量更新 assistant
  entry、完成后才把该轮写入下一轮 history、失败/取消保持可见但不污染历史。
- `ConversationPane` 使用真实多行 `TextField` + 发送/停止按钮，支持 `Ctrl/Cmd+Enter`
  发送；流式增量逐块显示，`CancelToken` 可取消；失败展示真实 code/message；
  `ChatEntry` 只保存真实 usage。`SessionPane` 提供“新会话”清空当前内存会话；
  不假造历史列表。`ContextPane` 的预算/会话用量来自 `ChatState.lastUsage` /
  `lastPromptEstimate`（label 区分“后端回报/本地估算/尚未估算”），不显示虚构缓存。
- 速度卡把真实计时与估算来源分开：生成中用本地 `countTokens(可见输出) ÷ 自请求开始
  的耗时` 显示实时估算（右下 composer 同步显示）；完成后用“Σ provider-reported
  completion tokens ÷ Σ 端到端耗时（含首 token 等待/子代理等待）”显示累计平均，
  并列出最近一次的首 token 延迟与总耗时。无计时或用法未知显示“—”，不猜数字。
- 子代理状态来自 `ChatState.subagents`（`ChatSubagent`）；`ContextPane` 的“子代理”
  卡只从真实 `ModelSubagent*` 事件产生，显示运行/完成/失败/取消与结果摘要；本地
  loopback 明确显示“本地关闭”。后台任务仍为诚实空态，策略仍无开关。
- 助手 `ChatEntry` 另有 `thinking`、`toolCalls`、`elapsed/timeToFirstToken`。思考行与
  工具调用行默认折叠成一行（思考为预览、工具为名称/状态/标签）；点击在本地切换
  展开（`StatefulWidget` 展开态，不写入历史）。工具展开显示名称、完整输入和结果，
  状态由真实的 running/completed/failed/cancelled 生命周期决定；流式思考只来自
  `ModelThinkingDelta`。右栏顺序为预算→速度→子代理→用量→构成→策略→后台任务，
  标题固定、卡片区独立滚动。每条助手完成脚注显示 provider usage、端到端耗时和该轮
  平均 tok/s。
- 对话区采用 DSH 式时间线：`_TimelineRow` 统一给用户/思考/工具/回答提供 22px 图标栏
  + 7px 间距 + 同列内容；用户 prompt 是左对齐 mintWash 行，不再是右对齐气泡。
  Widget 测试断言四类 leading icon 的 x 相同。
- `slh_ui` 的 Markdown 渲染采用维护中的 **`flutter_markdown_plus 1.1.0`**（官方
  flutter_markdown 的续作）+ Dart `markdown 7.4.0` GFM 解析器，覆盖表格、引用、
  任务列表、嵌套列表、链接、强调、删除线、水平线等；代码围栏仍由我们的
  `pre` builder 接管，继续使用 `highlight_fork 1.1.0` 的 194 grammar/19 类 scope、
  `SlhColors.syntax*` 主题 token 和 CJK 回退。文本不再走已删除的 markdown-lite
  解析器；未知/缺省语言自动检测并纯文本兜底，不调用外部高亮服务。
  **字体随包发布**：`NotoSans-VF.ttf`（ThemeData 主字体，覆盖拉丁/希腊/西里尔/主要
  西方语言）→ `NotoSansSC-VF.ttf` / `NotoSansTC-VF.ttf` / `NotoSansJP-VF.ttf` /
  `NotoSansKR-VF.ttf` 多语言回退；`JetBrainsMono-VF.ttf`（代码，CJK 回退上述 Noto）。
  文件均在
  `packages/slh_ui/pubspec.yaml` 的 `flutter.fonts` 声明，许可证为 SIL OFL 1.1（完整
  文本在 `packages/slh_ui/assets/fonts/OFL-*.txt` 与
  [third-party-notices](third-party-notices.md)）。不依赖 Windows/macOS/Linux
  系统字体是否安装，测试也加载同一打包资产（不再指向系统字体路径）。
- 输入和发送在 360 宽窄屏同样可用；窄屏仍为底部导航三面板。真实 UI 不再使用
  “输入占位”和“输入失效就假装”的旧交互；空态仅在没有连接/没有消息时保留欢迎区。
- 浏览器/Flutter 测试以 `MockClient` / `FakeModelGateway` 驱动全部状态；另做一次
  不进入自动测试的真实云端多轮截图探针（用户提供临时 key），覆盖真实 4 个回合、
  2 个子代理、2 次工具调用与 4 段 provider thinking，并生成六张 3840×2160 截图
  （浅/深上下、右栏滚动、思考/工具展开），见 `docs/quality.md`。

### 3.6 第 5 步策略真实接线（已完成，待确认）

- **配置**：`slh_domain` 的 `ContextStrategyConfig` 含 `rollingSummaryEnabled`、
  `summaryThresholdRatio`、`keepRecentMessages`；工具输出策略为
  `ToolOutputTruncationPolicy(enabled,maxCharacters)`。低层默认关闭；app bootstrap
  在用户确认后默认启用工具截断（30/30 配对）与滚动摘要（normal-v6 gate_met，
  `SLH_SUMMARY=0`/`SLH_TOOL_TRUNC=0` 可关闭）。
  稳定前缀是 R3 不变量，无关闭开关（否则是假开关/破坏契约）。
- **滚动摘要**：两个公共 gateway 均提供 `createContextManager(config,budget,systemPrompt)
  -> ContextManager`；内部构造真实 `HarnessContextManager`（vendor 类型不越过
  `src/harness`），`summarizer` 复用同一 provider client。`ChatConnection` 只携带
  `contextManagerFactory` 闭包；`ChatController` 在每轮 assemble 前调用
  `maybeCompress([...workingHistory,userMessage], priorUsage)`，成功完成才把压缩后的
  工作历史（含 harness 真实摘要消息）作为 `_completedHistory`；失败/取消不提交。
  同一策略的 manager 跨轮保留以校准 provider-reported usage；切换策略懒重建。
  上游 `compact` 是混合算法：stage-1 本地确定性清理旧工具结果（若有），
  stage-2 用同一个 provider `ModelClient` 发起摘要请求（system prompt 要求保留目标、
  事实、ID、未决任务；摘要输出上限 1024 tokens），只有摘要不可用/仍超限时
  stage-3 才本地丢弃最旧轮次。摘要调用 usage 不属于主请求 usage 记录。
  `HarnessContextManager` 用私有 `_PreservingSummaryModelClient` 包装摘要 client：
  只对 `You compress conversations.` 摘要请求替换为更严格的保真 system prompt
  （路径/参数/字段名/错误码/禁止项逐字保留在 Exact constraints 小节），普通对话
  请求原样透传；不改 vendor 源码。normal-v2 试跑中实际应用摘要 4/4 通过，但摘要
  变长导致多数记录 fail-closed 不应用；gate 已要求实际应用覆盖，摘要仍默认关闭。
  后续加入确定性原文 digest（本地正则从旧消息抽取路径/赋值/错误码/禁止项/格式词，
  作为摘要流末尾文本追加，不经过模型生成；上限 24 条）+ 摘要消息后的回答保真提醒。
  normal-v6 中摘要/截断应用覆盖均 6/6、硬回退 0、gate_met；用户随后确认启用滚动
  摘要，app bootstrap 默认开启（`SLH_SUMMARY=0` 可关闭）。
  质量试跑发现上游摘要失败时会回退 stage-3 丢旧消息；`HarnessContextManager` 现为
  fail-closed：开启摘要但结果无摘要且消息减少时返回原历史、`wasCompressed=false`，
  宁可由 assembler 报超预算也不提交破坏性压缩（adapter 测试锁定）。
- **R4 工具输出**：`ToolOutputTruncator` 公共纯 Dart 类；关闭逐字不变，启用时去除
  ANSI/尾空白/过多空行，超过 `maxCharacters` 保留头 65%/尾 35% 并带省略标记。
  `HarnessModelGateway` 用 `_TruncatingSubagentTool extends SubagentTool` 在真实
  `delegate_task` 结果进入父请求前应用动态策略（读闭包当前值，不修改上游源码）。
- **真实仪表盘**：`ChatController` 用实际 `AssembledPrompt` 计算 `lastComposition`
  （稳定前缀/对话历史/滚动摘要/工具输出/总 prompt，本地估算，历史含 framing），
  并把 `CompressionResult.beforeTokens/afterTokens/tokenDelta` 存入
  `lastCompression`；未运行/未触发/未生成显示相应诚实状态，负节省写“增加”。
- **UI**：`ContextPane` 策略卡为真实 `ConsumerWidget`；滚动摘要/工具截断开关直接调
  `ChatController.updateStrategyConfig`，阈值/保留条数/字符上限在对话框编辑后应用；
  进行中请求禁用变更。切换只在内存，重启回到当前 app bootstrap 默认（用户确认
  normal-v6 后滚动摘要与工具输出截断默认开启；`SLH_SUMMARY=0`/`SLH_TOOL_TRUNC=0`
  可关闭）；低层配置仍安全默认关闭。
- **质量门**：用户批准总体下降 ≤3%、关键约束零回退。10 任务×3 重复真实试跑：
  normal-v6：baseline 29/30（一次自身波动）、truncation/summary/combined 均
  30/30、硬回退 0、策略应用覆盖 6/6，gate_met（一次运行、无 seed）；用户随后
  确认摘要默认启用。fail-closed + 保真提示 + 256 摘要上限 + 本地确定性 digest +
  回答保真提醒已落地；历史失败与限制见 `docs/quality.md` §4。

### 3.7 未来可插拔能力（用户 2026-12-20 指示；未实现）

MCP、ACP、多 agent、后台任务、长期 memory、轨迹系统已登记为未来候选，提案见
[docs/tasks/pluggable-capabilities.md](tasks/pluggable-capabilities.md)。架构约束：
每项须是默认关闭的可插拔 capability（manifest/权限/scope/版本），未启用零 prompt、
零工具 schema、零后台活动；按需发现/加载/授权，禁止把全部说明塞进稳定 system
前缀；每项有独立 token/调用/并发预算与真实可观察开关；vendor/协议类型只能留在
adapter，不越过现有防火墙。当前五步与第一阶段两模型验证不实现、不启用任何一项；
未来进入须单独确认步骤、任务/ADR 和模型质量回归。

**最小可对话 CLI** 在 app 的 composition root：`apps/slh_app/bin/slh_chat.dart`。
它在 app 内构造上述 gateway、`HarnessPromptAssembler`、SLH 的 `Budget` /
`SessionState` / `Message`，消费 `ModelGateway.stream` 的 `ModelEvent`，逐块写出
文本、在终止事件显示 provider-reported usage 或“未知”，在 `ModelFailed` 时显示
错误。`--provider` 只有 `openai`（默认）与 `anthropic`；交互模式输入 `:quit` 退出，
Ctrl+C 通过 `CancelToken` 取消进行中的流。CLI 只从环境变量或 `--api-key-env`
指定的变量读 key，从不打印 key、不落盘。默认稳定 system 指令为
`You are a helpful assistant.`，可用 `--system` 替换；没有额外策略或工具提示。

自动化测试在 `test/providers/` 用 `MockClient.streaming` 注入 OpenAI Responses /
Anthropic 的标准 SSE 与 HTTP 错误，验证公开 gateway 构造出的 URL、请求头、请求体、
流式文本、usage 与错误映射。真实请求只在显式的手动冒烟中发生；结果记录与未验证项
见 [docs/quality.md](quality.md)。第 4 步未改动 `slh_domain` / `slh_contracts` 接口。

### 3.8 夜间 P2 安全窄版本（2026-12-20 进行中）

- `apps/slh_app`（composition root）新增 `assets/model_profiles.json`、
  `assets/prompts/prompt_profiles.json`、`lib/src/model_profiles.dart` 与
  `lib/src/prompt_assets.dart`：只解析公开模型 id/窗口/开关编码和环境变量名。
  `SLH_PROFILE` 选择档案，显式 `SLH_*` 覆盖；缺少 endpoint/版本化 prompt 返回未配置，
  不会回退到公网；无 profile 保留 legacy。真实 URL/key 仍只在本地环境变量；这两个
  资产不放 adapter/vendor 类型。
- `HarnessPromptAssembler`/`HarnessContextManager`/gateway 只新增字符串参数
  `summaryPromptInstructions`，用于把版本化摘要提示传过 firewall；没有 vendor 类型
  暴露。稳定系统前缀与摘要动态区仍由既有 `AssembledPrompt`/R3 契约分离；模型 profile
  的 `promptProfile=cloud_strong.v1` 固定版本，default 稳定文本/摘要文本与原实现相同。
- `slh_domain` 新增纯 `src/capabilities/capability_skeleton.dart`（无 IO/Flutter/vendor）：
  manifest 强制默认关闭、分层 switch resolver 与硬预算账本 `CapabilityBudgetLedger`；
  当前无 capability 安装、无协议依赖、无 UI 开关。真实连接、工具或后台执行仍必须等
  后续单独确认；此处只是最小安全模型，不为假想扩展提高 UI/依赖成本。

## 4. 目录结构

当前已存在的文件如下；标为“后续”的目录只约定归属，不提前创建空壳。

```text
slh/
├── apps/
│   └── slh_app/
│       ├── lib/main.dart                 # 读取环境配置并注入 ChatConnection 的 ProviderScope
│       ├── lib/src/chat_bootstrap.dart   # env → 仅 OpenAI Responses / Anthropic gateway
│       ├── bin/slh_chat.dart             # 第 4 步最小流式 CLI（composition root）
│       ├── test/app_smoke_test.dart / chat_bootstrap_test.dart # 入口 + 策略 env 默认/阈值
│       ├── android/ ios/ linux/ macos/ windows/  # 已生成平台壳；无 web/；HarmonyOS 后续
│       └── pubspec.yaml
├── packages/
│   ├── slh_domain/
│   │   ├── lib/slh_domain.dart           # 导出全部纯 Dart 领域类型
│   │   ├── lib/src/tokens/               # token_count / budget / usage
│   │   ├── lib/src/conversation/         # message / session_state
│   │   ├── lib/src/prompt/               # assembled_prompt
│   │   ├── lib/src/context/              # compression_result / context_strategy_config
│   │   ├── lib/src/model/                # sealed model_event
│   │   ├── lib/src/cancellation/         # cancel_token
│   │   └── test/                         # 10 个测试文件（34 个纯 Dart 用例）
│   ├── slh_contracts/
│   │   ├── lib/slh_contracts.dart        # 只导出三个接口
│   │   ├── lib/src/                      # prompt_assembler / context_manager / model_gateway
│   │   └── test/contracts_test.dart      # Fake 组合契约测试（2 例）
│   ├── slh_adapters/
│   │   ├── lib/slh_adapters.dart         # 导出 PromptAssembler + provider gateways + ToolOutputTruncator
│   │   ├── lib/src/harness/
│   │   │   ├── harness_model_gateway.dart       # Runner/events/ModelClient 适配（内部）
│   │   │   ├── harness_context_manager.dart     # 异步 compact + usage 校准（内部）
│   │   │   ├── harness_prompt_assembler.dart    # 公共：稳定前缀与摘要动态区
│   │   │   ├── slh_token_estimator.dart         # 独立启发式，不伪装 tokenizer
│   │   │   └── providers/                       # 公共 provider gateways（第 4 步）
│   │   │       ├── openai_responses_gateway.dart
│   │   │       ├── anthropic_gateway.dart
│   │   │       ├── openai_reasoning_compat_client.dart # 仅 SSE reasoning_text→summary 帧规范化
│   │   │       └── gateway_validation.dart
│   │   ├── lib/src/strategies/tool_output_truncator.dart # 第5步 R4 公共确定性截断器
│   │   ├── test/harness/                # 29 个 adapter 测试（含真实 SubagentTool/思考/截断/fail-closed/原文 digest）
│   │   ├── test/providers/              # 11 个标准 API/推理兼容/manager factory 测试
│   │   └── test/strategies/             # 4 个 R4 清洗/头尾截断测试
│   └── slh_ui/
│       ├── lib/slh_ui.dart               # 只导出 UI 公共 API
│       ├── lib/src/slh_app.dart          # MaterialApp 根
│       ├── lib/src/chat/                 # ChatConnection（注入）与 ChatController/ChatState
│       ├── lib/src/theme/                # 双主题 token、ThemeData、主题模式状态与切换按钮
│       ├── lib/src/workspace/            # 三栏/输入、思考/工具折叠、完整语法高亮、真实用量/子代理卡
│       └── test/                         # 4 个测试文件 + support，22 个 UI/状态/高亮/策略用例
├── docs/
│   ├── architecture.md                   # 本文
│   ├── conventions.md                    # 命名与编码细则
│   ├── quality.md                        # 验证与质量回归
│   ├── ui-design.md                      # Prism / Lightfield UI 设计规范
│   ├── roadmap.md                        # 步骤、状态与待确认项
│   ├── assets/workspace-pc-16x9.png      # PC 16:9 参考快照（3840×2160）
│   ├── assets/workspace-pc-16x9-dark.png # PC 16:9 深色参考快照
│   ├── assets/workspace-pc-16x10.png     # PC 16:10 参考快照（3840×2400）
│   ├── assets/workspace-pc-16x10-dark.png
│   ├── assets/workspace-phone.png        # 手机 1:2 参考快照（1080×2160）
│   ├── assets/workspace-phone-dark.png
│   ├── assets/chat-live-pc-16x9-light-top.png    # 真实云端对话，浅色上半屏 3840×2160
│   ├── assets/chat-live-pc-16x9-light-bottom.png # 浅色下半屏（可见 composer）
│   ├── assets/chat-live-pc-16x9-dark-top.png     # 深色上半屏
│   ├── assets/chat-live-pc-16x9-dark-bottom.png  # 深色下半屏
│   ├── assets/chat-live-pc-16x9-light-context-bottom.png # 右栏滚动到底部证据
│   ├── assets/chat-live-pc-16x9-light-expanded.png       # 真实思考/工具折叠行展开后的证据
│   └── decisions/
│       ├── 0001-agentic-harness-distribution.md
│       ├── 0002-async-compaction.md
│       ├── 0003-provider-scope.md
│       └── 0004-cloud-subagents.md
├── tool/check_architecture.dart          # 导入防火墙检查
├── analysis_options.yaml                 # 全仓共享的严格分析设置
├── pubspec.yaml                          # Dart pub workspace 根
├── README.md                             # 给人看的总入口
├── AGENTS.md                             # 给编码代理的工作规则
└── docs/design-principles.md                  # 工程宪法
```

后续的 `packages/slh_storage/` 只在实现持久化时创建。它和 `slh_adapters` 同属基础
设施，不放进 `slh_ui`，也不把 drift 生成的类暴露给上游。

## 5. 运行时的预期流向

下面是最终方向，具体调用顺序以第 2 步的接口契约为准：

```text
用户动作 → UI（Riverpod 状态）
         → contracts（assembler / context / gateway）
         → adapters（harness / OpenAI Responses / Anthropic）
         → OpenAI / Anthropic / 本地 Strata（通过兼容端点）
         → 领域事件流 ModelEvent → UI 流式渲染
         → 真实 usage / 本地估算 → 透明面板 → 持久化（后续）
```

只有 `slh_app` 负责选择哪个 adapter 实现、把哪个实现注入 Provider。`slh_ui` 接收
接口与领域对象，不负责创建网络客户端或打开数据库。未来若引入 Rust 性能模块，它只能
藏在 contracts 之后的实现里，不能成为 UI 的依赖。

## 6. 已确定的关键选择

- **目标平台**：桌面为 Windows 10/11、macOS 27+（仅 Apple Silicon / M 系列）、
  Ubuntu 26.04+；移动为 Android、iOS，以及后续支持的 HarmonyOS。Web 不支持，仓库
  不保留 `web/` 平台壳，也不作为兼容目标。第 1 步已生成前五个平台壳；HarmonyOS
  的平台壳与工具链等后续确认后再加。
- **跨端框架**：Flutter 展示层 + Dart 内核；`material_ui` 作为官方 UI 包。
- **状态**：Riverpod 管理界面与聊天状态：当前面板、主题、`ChatConnection` 注入、
  `ChatState`（消息、流式状态、真实 usage、子代理）。对话只存在内存；无持久化。
- **存储**：drift 存会话、历史、配置；secrets 走系统 keychain。尚未实现。
- **消息格式**：SLH 的 `Message`（user / assistant / tool 的纯文本）与 `ModelEvent`
  已定义；harness adapter 映射 user/assistant 的纯文本，拒绝 tool 消息。`ModelEvent`
  另有可选的 `ModelSubagentStarted/Progress/Finished` 非终止观测（ADR 0004）。
  没有存储表或持久化。
- **模型 provider**：只支持 OpenAI Responses 与 Anthropic Messages 两种标准 API。
  本地 Strata 使用 OpenAI Responses 兼容端点和可配置 API root，不新增第三种
  provider/协议。UI 与 CLI 都能发真实请求；云端连接可开启前台子代理，本地 loopback
  默认关闭。直接文本后的 provider-reported usage 显示在右栏与消息脚注。
- **地基依赖**：`agentic_harness` 已按第 3 步真实 API 锁定 `2.2.0`，用 pub 精确版本、
  不用 submodule；理由和替代路径见 [ADR 0001](decisions/0001-agentic-harness-distribution.md)。
- **外部设计参考地基**：[IstiN/flutter_agent_harness](https://github.com/IstiN/flutter_agent_harness)
  （MIT，2026-12-20 查阅快照）只用来对照提示资产、压缩触发/分层、模型部署配置和
  摘要来源安全；不是依赖、不复制代码、不改变本架构边界。见
  [reference-foundations.md](reference-foundations.md) 与
  [references/flutter-agent-harness.md](references/flutter-agent-harness.md)。
- **平台壳**：由 Flutter 生成器维护；业务实现不写进这些目录。

## 7. 尚未落实与待确认事项

以下事项记录在 [路线图](roadmap.md) 的待确认区，不在实现里默假定案：

- 平台范围已确认（见上文与 [设计原则](design-principles.md#目标平台)）：不再保留
  Web 目标。HarmonyOS 的接入时间、方式、工具链和最低版本在启动前另行确认；当前不
  提前生成壳或添加依赖。
- macOS 27+ / M 系列、Ubuntu 26.04+ 等系统与架构边界尚未写成 Xcode/CI 的硬约束，
  需要随对应平台打包步骤落实并在对应主机上验证。
- 应用包标识目前是生成器默认的 `dev.slh.*`，上架前需要替换为正式标识；应用图标、
  发布渠道也尚未定。
- 持久化、安全存储、GitHub Actions 打包和压缩质量回归套件在五步主计划中的落点，
  待用户确认。
- C4 受控输入：用户 2026-12-21 已确认 **C（A、B 都做，全部授权）**，ADR 0010
  已接受。LH-95 交付 domain `SlhInputApprovalBroker` + UI panel/CLI prompt +
  `browser_interact`（隔离 headless，逐调用审批，拒绝零动作）；LH-96 新增 Windows UIA
  `desktop_interact`（显式 hwnd + 进程 allowlist + Invoke/SetValue，逐调用审批）。

## 8. 代码工具与多语言 LSP 现状（LH-22…LH-196，2026-12-21）

- 代码工具在 `packages/slh_adapters/lib/src/code/`：`workspace_read_only_tools.dart`
  是纯 Dart 的 workspace/编辑/bash/项目检查/部分 LSP 工具实现；`observation_tools.dart`
  是显式 `SLH_OBSERVE=1` 的只读浏览器/桌面观察；工具只经 `SlhAgentTool` 暴露，不
  把第三方类型带出 adapters。
- `language_server_client.dart` 是共享 LSP stdio/JSON-RPC 传输与查询实现；
  `language_server_registry.dart` 是可信 server 注册表。按扩展名选择
  languageId/server；内置 Dart、Go（gopls）、C/C++（clangd）、Rust
  （rust-analyzer）、Python（pyright-langserver）、TypeScript/JavaScript
  （typescript-language-server）presets，并允许用户进程环境 `SLH_LSP_SERVERS`
  添加任意语言 server（ADR 0008）。工作区文件/模型输入不能提供 command/args/env。
- LH-22 把只读 `code_symbols`、`code_definition`、`code_references`、
  `code_hover` 多语言化；LH-23 继续把只读 `code_completion` 与
  `code_workspace_symbols`（可选 `path` seed，省略默认 Dart）多语言化；LH-24
  再把只读 `code_diagnostics`（非 Dart 显式文件、单 server）与 `code_actions`
  纳入。共享连接会等待 didOpen 后目标 URI 的首个 `publishDiagnostics`（空列表
  也算完成），解析为 `LspDiagnostic`；非 Dart `code_actions` 用该诊断 context。
  Dart 仍用 `$/analyzerStatus` readiness；其他 server 用 capability 门与
  timeout/cleanup，workspace symbol 在非 Dart 可先发有界 documentSymbol barrier，
  不等待 Dart 私有通知。LH-25 把 `code_format` / `code_rename_preview` /
  `code_rename_apply` 也接入注册表（真实 `textDocument/formatting` / `rename`）；
  写路径仍要求显式 edit、read-before-edit/hash、UTF-16 range 校验、原子写/
  read-back/失败回滚、restore_file；仍不应用 resource ops/任意 WorkspaceEdit、
  不支持全仓格式化。LH-26 用真实 pyright/TypeScript5/rust-analyzer 补齐 Python/
  TS/Rust preset 验证，并修复 `publishDiagnostics` 的跨 server URI 规范化
  （仅内部 key）、非 Dart client capabilities（publishDiagnostics/completion/
  codeAction/rename/formatting）、Rust `experimental/serverStatus` quiescent 等待、
  以及 Windows LSP 进程树 taskkill 清理。LH-27 在可信 `SLH_LSP_SERVERS` 配置上
  增加可选 `settings`（workspace/configuration section 应答）和
  `wait_for_server_status`（自定义 quiescent readiness）；settings 不写盘/不入
  日志或 prompt。LH-28 在省略 workspace symbols 的 `path` 时按固定顺序探测
  根 manifest（Dart/Go/Rust/Python/TypeScript/C/C++）选择 server，并为非 Dart
  选浅层同扩展源文件作 seed；全部缺失回退 Dart；manifest 命中但 server 不可用
  fail-closed。LH-29 让非 Dart `code_diagnostics` 支持目录/无 paths manifest
  自动扫描（匹配扩展、`_walk` 有界、去重/排序、单 server/调用、最多20文件，
  超限/零匹配 error）；显式非 Dart 文件仍优先决定 server，Dart 与非 Dart 混合
  拒绝。LH-30 为多文件非 Dart 诊断复用单 server 会话：一次 initialize、逐文件
  didOpen 等首个 publishDiagnostics（Rust 首文件 quiescent 一次），仍受总
  timeout/≤20 文件/单 server 限制。LH-31 的 opt-in `all_languages` 可在一次
  `code_diagnostics` 调用内按可信注册表将多个非 Dart server 文件分组，组内复用
  单会话批量诊断，组间共享 timeout/max_items/20k 输出预算（Dart 仍不混组，默认
  false 旧行为不变）。LH-32 为 `run_check` 新增内部只读
  `test_failure_parser.dart`（仅四个内置 test check id），证据 JSON 可选
  `test_summary` 与输出有界 `test_summary:`/`failed_tests:`，不改 exit code/
  attempts/timeout/background/generic hints。LH-33 把该 parser 扩展到
  node-* 且 kind 含 test 的输出：Jest、Vitest、Node 内置 spec/TAP（其它 reporter
  →null）。LH-34 给 `run_check` 加可选 `test_filter`：仅四个内置 test check，
  通过 POSIX 单引号 argv 追加原生 runner filter；evidence
  `executed_command`/可选 `test_filter`；不改默认命令/超时/后台行为。不要把
  LH-34 误读为“所有语言的所有能力均已完成”。LH-35 扩展 `project_checks`
  根 manifest 发现：.NET 项目文件、pom.xml、build.gradle(.kts) 与 Gradle wrapper
  优先级；仅产生检查 id/命令，不改 run_check/过滤器/摘要解析。LH-36 为
  `dotnet-test` 增英文/中文计数与 xUnit 失败名摘要（`test_failure_parser.dart`）。
  LH-37 将 `test_filter` 扩到 dotnet/maven/gradle（`--filter`/`-Dtest=`/
  `--tests`）；Maven/Gradle 本机未运行，dotnet 已真实 pass/fail 验证。LH-38 从
  package.json 脚本体识别 Node --test/Jest/Vitest，经 npm（`--`）或 pnpm
  （直接）转发原生过滤参数；yarn/bun/未知脚本不支持。LH-39 run_check 为每个
  capture 保存独立 attempt 日志与可选 test_summary（带时间/路径），backgrounded
  不伪造；顶层仍最终尝试。LH-40 以 ignored 临时工具真实执行 Maven 3.9.11 与
  Gradle 9.9.4（Java 25 需 9.9.4）验证 maven-test/gradle-test 的 filter
  pass/fail；LH-41 为 maven-test/gradle-test 增失败计数/失败名 test_summary
  （pass-only 无计数→null）。LH-42 发现根/build 已配置 CTestTestfile（multi-config
  加 `-C Debug`）并支持 ctest-test 的 `-R` filter。LH-43 为 ctest-test 增失败计数/
  失败名 test_summary（默认 console；pass/fail/mixed 真实样本验证）。LH-44 新增只读
  `code_implementation`（真实 `textDocument/implementation`，Dart/Go 实测）。
  LH-45 增 `code_type_definition`（真实 `textDocument/typeDefinition`；Go 实测，
  Dart 测试位置为空）。LH-46 增 `code_signature_help`（真实
  `textDocument/signatureHelp`；Dart 调用点签名/参数/文档/active 索引实测）。
  LH-47 增 C4 只读 `browser_screenshot`（隔离 headless PNG、OS temp artifact、
  PNG header/size/sha256 校验；不输入/不改 workspace）。LH-48 增只读
  `code_call_hierarchy`（prepare + incoming/outgoing calls 一层；gopls 实测）。
  LH-49 增只读 `code_document_highlights`（单文件 text/read/write 高亮；Dart
  实测）。LH-50 以真实 TypeScript/pyright 复验新增工具；capability 缺失按门
  fail-closed，不改产品行为。
  LH-51 增只读 `git_log`（workdir/path 过滤；max_items；16000 有界）。
  LH-52 增只读 `git_show`（显式 rev 的 patch/stat；24000 有界；arg 安全）。
  LH-53 增只读 `git_blame`（行范围/作者/日期/文本；16000 有界；真实 git 实测）。
  LH-54 为 `browser_screenshot` 增 full_page（CDP 完整可滚动高度，≤16384px；
  仍只读 PNG）。
  LH-55 为 `code_call_hierarchy` 增可选 max_depth 1..3 多层树（节点预算/祖先
  环保护；depth1 兼容）。
  LH-56 为 `git_diff` 增可选 `stat_only`（只返回 diffstat；旧 patch 行为不变）。
  LH-57 增只读 `code_type_hierarchy`（prepare + supertypes/subtypes；gopls 实测）。
  LH-58 为 `browser_screenshot` 增 selector（CDP 元素 bounding box；与
  full_page 互斥）。
  LH-59 增只读 `git_branch_list`（本地分支/current/hash/upstream；workdir）。
  LH-60 修复 selector 非法 CSS 诊断（exceptionDetails→Invalid CSS selector）。
  LH-61 增只读 `code_selection_range`（selectionRange 嵌套语法范围链；gopls 实测）。
  LH-62 增只读 `code_folding_range`（foldingRange 折叠区域；gopls 实测）。
  LH-63 `git_diff` 增可选 `rev`（commit/branch/tag 比较；兼容 staged/stat_only）。
  LH-64 `git_branch_list` 增 `include_remotes` 与 detached HEAD 提示。
  LH-65 增只读 `git_tag_list`（本地标签/目标短 hash/objecttype/日期/主题）。
  LH-66 增只读 `code_inlay_hints`（gopls hints 设置、范围/预算/稳定排序）。
  LH-67 `git_diff` 增可选 `name_only`（仅变更路径；与 stat_only 互斥）。
  LH-68 增只读 `git_merge_base`（left/right、--all、full hash、有界输出）。
  LH-69 `git_log` 增可选 `author`/`grep` 单行过滤。
  LH-70 `git_log` 增可选 `since`/`until` 日期过滤（交由 git 解析）。
  LH-71 `git_diff` 增可选 `ignore_whitespace`（--ignore-all-space）。
  LH-72 `git_show` 增可选 `name_only`/`ignore_whitespace`。
  LH-73 多模态：`MessageImage`/`Message.images`、网关/ContextManager/OpenAI
  Responses/Anthropic 图片传导、只读 `read_image`、`browser_screenshot` 自动
  附 PNG、CLI `--image`；本地 Qwen 视觉 strict13/13 + 两个真实工具循环。
  LH-74 多模态 UI/能力补齐：composer 图片选择/预览/移除、图片-only发送、用户
  气泡显示、历史图片复用与 image token composition；`supportsImages`→
  `visionEnabled`（`SLH_VISION` 覆盖）；app 注入 `chatImagePickerProvider`
  （Windows Win32 原生选择器 + Linux/macOS fallback 未实测）；CLI 交互
  `/image`/`/images`/`/clear-images`。
- LH-75 为没有内置 manifest 预设的语言新增可信进程环境
  `SLH_PROJECT_CHECKS`（ADR 0009）：`trusted_project_checks.dart` 严格解析
  `checks[]` 的 `id`/`kind`/`command`/可选 `manifest`（64KiB、64 项、未知字段/
  坏类型/控制字符/越界路径/重复 id 全部 fail-closed）。`project_checks` 在
  本次发现目录（根或 `workdir`）相对解析 manifest：不存在则跳过，存在但非普通
  文件或符号链 escape 则 error；新增项与当前内置 id 冲突时 error。`run_check`
  继续走真实 bash/timeout/后台/attempts/日志/evidence，`source` 标明
  `SLH_PROJECT_CHECKS`；自定义项不接受 `test_filter` 或内置摘要 parser。
  命令源只来自用户进程环境/嵌入覆盖，不读工作区；未设置时旧行为不变，无新依赖。
- LH-76 在 `language_server_client.dart` 增加 `LspDocumentLink`/`LspCodeLens`
  及 `readDocumentLinks`/`readCodeLenses`（按 range 排序、严格 range/类型校验；
  resolve 仅在 `codeLensProvider.resolveProvider=true` 时对前 `max_items` 项发，
  返回的 command 永不执行，arguments/data 不输出）。`workspace_read_only_tools.dart`
  的 `code_document_links` 与 `code_lenses` 仅在 edit 工具面注册，沿用可信
  registry/扩展名路由和每调用新起 server；不写文件、不改 `_observedHashes`；
  输出≤12000，target 仅是展示字符串，不抓取/读取目标。非 Dart 初始化能力补
  `codeLens.resolveSupport` 与 `documentLink.tooltipSupport`，无新依赖/prompt。
- LH-77 为 WorkspaceEdit 解析增加 `LspWorkspaceEdit` 与 `LspResourceOperation`：
  分离 text edits 与 create/rename/delete 资源操作，严格校验 URI/options/kind；
  `code_rename_preview` 与 `code_actions` 只读展示资源操作（有界/不访问目标），
  `code_rename_apply` 遇任何资源操作在任何写入前整体拒绝；普通文本编辑的
  read-before-edit/hash/原子写/回滚不变，未实现资源操作应用。
- LH-78 在 `trusted_project_checks.dart` 的 `kind:"test"` 自定义项增加可选
  `test_filter_template`（单行≤4096、恰好一个 `{filter}`，畸形 fail-closed）；
  `run_check.test_filter` 用既有 `_bashSingleQuote` 替换占位符并记录展开后的
  `executed_command`，不提供 filter 时仍用原 `command`；无自动摘要/新执行来源。
- LH-79 在 `language_server_registry.dart` 为可信 `SLH_LSP_SERVERS` server 增加
  可选 `manifest_files`（1–16 个相对 marker 文件，路径归一/长度/控制字符/跨
  server 小写去重校验）；`_detectManifestServer` 先检查自定义 markers（存在但
  server 不可用明确 error），保留原内置固定优先级；`code_workspace_symbols`
  省略 path 与 `code_diagnostics` 目录/no paths 自动使用。marker 只做存在性
  判断，不提供命令、不新增工具/prompt/schema/权限。
- LH-80 给非 Dart `codeAction` 客户端能力补 `dataSupport` 与
  `resolveSupport.properties:[edit,command]`；`readCodeActions(maxResolutions)`
  对 `codeActionProvider.resolveProvider=true` 且缺 edit/command/资源操作的 action
  按序只读调用 `codeAction/resolve`（由 `code_actions.max_items` 限额），非对象
  结果 fail-closed；仍只展示、不执行 command/不应用 edit，arguments/data 不输出。
- LH-81 为 `readDocumentLinks` 增加 `maxResolutions` 与受
  `documentLinkProvider.resolveProvider` 门控的只读 `documentLink/resolve`：仅
  target 缺失的 link 按序补齐，结果须为对象；补 target/tooltip 但不显示 data、
  不打开/抓取 target；无 provider 保持 `(none)`。
- LH-83 为 `LspCompletionItem` 增加严格 documentation/additionalTextEdits 计数
  解析，并为非 Dart `completionItem` 声明 `resolveSupport`；`readCompletion`
  在 `completionProvider.resolveProvider=true` 时有界只读调用
  `completionItem/resolve`，非对象 fail-closed；工具只展示文档/额外编辑数量，
  data/编辑文本不输出，不应用/不写文件。
- LH-84 新增纯 Dart `coverage_lcov.dart` 与 edit 工具面只读
  `coverage_summary`：workspace 内已有 LCOV（≤8MiB）解析 SF/DA/BRDA、按文件
  去重并汇总/最差优先展示，不打开 SF 引用源文件、不运行 coverage 工具/不写文件；
  外部 SF 仅 basename 脱敏，畸形 fail-closed，readonly 集合不暴露。
- LH-85 新增纯 Dart `coverage_go_profile.dart`；`coverage_summary` 检测首非空行
  `mode:` 后解析有界 Go coverprofile（mode/块 bounds/statements/count 校验、
  同 range 去重、≤5000文件），报告 statement 覆盖与≤8 uncovered blocks；路径只作
  标签不打开/不运行 Go，外部路径脱敏，readonly 不暴露。
- LH-86 新增纯 Dart `coverage_python_json.dart`；`coverage_summary` 对首非空
  `{`/`[` 的 JSON 严格解析 coverage.py files/summary（int≥0、hit≤found、可选
  branches、missing_lines≤5000文件），报告 statement/branch 覆盖及≤12 uncovered
  lines 样本；不打开/不运行 Python，路径只作展示并脱敏，畸形 fail-closed。
- LH-87 新增纯 Dart `coverage_istanbul_json.dart`；`coverage_summary` JSON 分派
  对 Istanbul coverage-final 逐文件严格解析 statementMap/s（区间并/差集→line
  覆盖、≤12 uncovered）与成对 branchMap/b（arm counts），≤5000文件、路径脱敏、
  不打开/不运行 JS/TS 工具，畸形 fail-closed；LCOV/Go/coverage.py 语义不变。
- LH-88 在 `coverageSummary` 共享入口对 UTF-8 解码文本仅剥离一个前导 BOM 后再做
  Go/JSON/LCOV 分派与解析；报告 SHA-256 仍按原始 bytes，后续校验不变。
- LH-89 为 `code_workspace_symbols` 增加 opt-in `all_languages`：扫描源文件为每个
  有匹配文件的可信 server 选 seed，顺序调用既有单-server 查询并共享 max_items/
  timeout/输出预算；默认 false 与显式 path/manifest 单-server 行为不变。
- LH-90 的 `run_check` 正常最终路径在 evidence 中记录派生 `flaky`（passed 且
  attempts>1），仅 flaky 时 human 输出标注；不改 attempts/退出码/摘要/日志，
  background 分支不写假 flaky。
- LH-91 为 `all_languages` 增加真实 Dart LSP + gopls 的跨语言回归测试；
  生产代码、schema、description 与权限不变。
- LH-92 将 `coverage_summary` 共享单报告硬上限从 2 MiB 提升到 8 MiB
  (`maxCoverageReportBytes`)；声明长度/实际读取检查同步，其它有界与只读校验
  不变。
- LH-93 新增纯 Dart `coverage_cobertura_xml.dart`（无 XML 依赖、拒绝 DTD/
  未授权实体）与 `coverage_summary` `<` 分派：解析 Cobertura class filename 下
  line hits/condition-coverage，行/分支有界汇总，不访问源文件，畸形 fail-closed。
- LH-94 仅为 `coverage_summary` Cobertura/BOM 测试补充边界断言；生产架构不变。
- LH-95 新增 domain `input_approval.dart`（`SlhInputApprovalBroker`）作为
  UI/CLI 与受控输入工具之间的逐调用审批 seam；适配器 `createControlledInputTools`
  提供 `browser_interact`（`SLH_BROWSER_INTERACT=1` 显式总闸，隔离 headless，
  审批后 click/fill/press/清理；工具本身不写 workspace）；`ChatConnection`/`ChatState`
  /controller/ConversationPane 与 CLI 交互终端安装审批面并渲染/确认；新 v11 prompt。
  Windows UIA 输入（B）在 LH-96。
- LH-96 的平台 FFI 窄层 `win32_desktop.dart` 增 `Win32UiaTarget`/`Win32UiaLookup`/
  `findWin32UiaTargets`/`performWin32UiaAction`/COM 会话（InvokePattern/ValuePattern）；
  `createControlledInputTools` 增 `desktop_interact`（显式 hwnd、进程 allowlist、唯一
  精确匹配、审批后执行、20s isolate、COM释放）；app bootstrap/CLI gate 接入同一 broker/v11。
- LH-97 仅加固 `browser_interact` 测试（fill 替换/非法 selector/1s timeout 清理/跨域
  最小页）；生产架构不变。
- LH-98 仅扩展 desktop_interact 测试探针与 fail-closed 测试（password/read-only/
  disabled）；生产架构不变。
- LH-99 修复 `_Win32UiaSession.lookup` 的 visited 节点预算/子节点预算与 COM
  sibling 释放顺序；仍为 UIA 语义输入同一架构，无新接口/依赖。
- LH-100 在 browser_interact 成功输出路径增加 fill 文本原文/常见编码变体的
  单 pass `<redacted>` 过滤（final URL/title/AX names）；无接口/依赖变化。
- LH-101 仅新增同源 query 编码脱敏 E2E 测试；生产架构不变。
- LH-102 窄 FFI 平台层新增 user32 IsIconic 绑定/public isWin32WindowMinimized；
  desktop_interact 审批前/批准后显式拒绝最小化窗口，不恢复/激活；无新依赖。
- LH-103 `_runBash` Windows 临时脚本名追加密码学随机 32位 nonce，避免多隔离/
  并发同 pid+微秒碰撞覆盖；状态机/工具语义不变。
- LH-104 仅新增批准后最小化窗口竞态 test（测试 FFI user32 ShowWindow 操作探针）；
  生产架构不变。
- LH-105 bash 大输出 spill 文件名追加共享 Random.secure 的32位 nonce，避免并发
  时间戳覆盖；工具语义/阈值不变。
- LH-106 run_check evidence 文件 base 追加同共享 secure nonce，避免并发同 check
  覆盖 stdout/stderr/attempt/evidence 文件；工具语义/schema不变。
- LH-107 checkpoint id base 追加同共享 secure nonce，修正 fallback 累积；
  manifest/schema/读写语义不变。
- LH-108 performWin32UiaAction 入口与 lookup 后各加 IsIconic guard，平台层拒绝
  最小化窗口动作；只读 lookup/工具接口不变。
- LH-109 仅新增批准后标题变化的真实竞态测试（测试 FFI SetWindowTextW）；
  生产架构不变。
- LH-110 domain approval broker 在 await handler 后拒绝已 dispose/cancel 的
  迟到批准；工具/UI/CLI/schema 不变。
- LH-111 ChatController.startNewSession 先 settle pending approval denied 再取消/
  重置 session；UI 状态生命周期修复，无外部接口变化。
- LH-112 domain approval broker 用 surface generation/handler identity 拒绝清除/替换
  后旧 pending handler 的迟到批准；无外部 API 变化。
- LH-113 仅 UI 测试 fake ApprovalGateway 增加 forwardCancel 开关与无 cancel token
  的新会话 pending 回归；生产架构不变。
- LH-114 ChatController 结算清 pending 引用，send finally 按 assistant identity
  限制 stream_ended 结算所有权；UI 状态生命周期加固，无外部接口变化。
- LH-115 仅探针新增标准 SCROLLBAR/移除 EDIT WS_VSCROLL 并新增真实 offscreen
  UIA target 测试；生产架构不变。
- LH-116 browser_interact URL schema maxLength2048/控制字符 pre-approval 校验，
  审批 target singleLine；无新接口/依赖。
- LH-117 共享 URL ASCII 控制字符 helper，4个只读浏览器观察工具 URL 同增
  ≤2048控制字符 pre-launch 校验与 schema maxLength；无接口/依赖变化。
- LH-118 desktop_interact 对审批显示字段 singleLine/clip（窗口标题200/其他主要
  字段120），selector/动作/UIA匹配不变；无新接口/依赖。
- LH-119 browser_interact opt-in screenshot:true 仅click/press计划：审批后CDP抓
  有界PNG临时artifact并附MessageImage；fill计划pre-approval拒绝；无新依赖。
- LH-120 observation_tools 的文本截断 helper 避免拆分 UTF-16 代理对；snapshot
  DOM 截断改走安全 helper；无新接口/依赖。
- LH-121 workspace_read_only_tools 新增安全 head/tail 截断 helper 并用于 bash
  摘要/输出、LSP 单行描述、working_set 动态上下文；无新接口/依赖。
- LH-122 ToolOutputTruncator/LSP stderr/test parser/workspace 剩余直接截断路径
  使用文件内安全 head/tail；无新接口/依赖。
- LH-123 win32_desktop 窗口标题与 slh_quality report answer 截断改用代理对安全
  head；其余直接 substring 审计分类；无新接口/依赖。
- LH-124 只读 browser_screenshot 三路径 artifact 名加 Random.secure 32bit
  nonce；无新接口/依赖。
- LH-125 browser_interact screenshot artifact 在失败/超时后清理本次登记或晚到
  路径，成功保留；无新接口/依赖。
- LH-126 新增内部 ScreenshotArtifactTracker 独立封装（lib/src/code，1文件；
  架构扫描74→75）；observation_tools 使用它；无公共导出/新依赖。
- LH-127 browser_interact 在审批前调用 resolveBrowserExecutable 预检；缺失
  fail-closed 零审批，有浏览器行为不变；无新接口/依赖。
- LH-128 仅新增真实 browser screenshot→HarnessModelGateway→fake model 下一轮
  ImageBlock 集成测试；无生产/接口/依赖变化。
- LH-129 domain SlhInputApprovalRequest 构造器强制显示字段边界/单行/长度；
  无新依赖/存储/接口字段；broker 审批状态机不变。
- LH-130 desktop_interact selector 改用 `_hasAsciiControl` 拒绝全部 ASCII 控制
  字符并更新文案；无新接口/依赖。
- LH-131 browser_interact click/fill selector 改用 `_hasAsciiControl`；URL检查复用
  helper；无新接口/依赖。
- LH-132 domain ModelToolCallFinished/ChatToolCall 增加 host-only images；gateway
  adapter structured 传递经验证的 memory 图像、gateway→event→UI展开显示；无新依赖/存储/模型提示。
- LH-133 仅新增 UI controller 历史回归测试：host-only tool images 保留在
  assistant entry.toolCalls，不进入后续出站 prompt/tool-role 消息；无生产变化。
- LH-134 `_toolResultImages` 明确 Uint8List/List<int> 分支直接传递，避免额外
  整图复制；无接口/依赖/行为变化。
- LH-135 新内部 `screenshot_png_bounds.dart` helper（架构75→76）统一四条浏览器
  截图路径正尺寸/≤16384px；无新导出/依赖/权限。
- LH-136 同文件新 `hasValidPngIhdrHeader`（完整≥33字节/长度13/IHDR）；4条路径
  替换旧24-byte header检查；无新文件/导出/依赖/权限。
- LH-137 `hasValidPngIhdrHeader` 增 IHDR CRC32（私有256项表）；无新文件/
  导出/依赖/权限；仍不验证像素 payload。
- LH-138 只读 browser_screenshot 可选 selector 改用 `_hasAsciiControl`；新增
  pre-launch test；无新文件/导出/依赖/权限。
- LH-139 desktop_interact/Win32UIA 新增 TogglePattern.Toggle（toggle，无value）；
  schema enum/审批/平台三处一致；fixture真实checkbox两次切换测试；无新依赖/权限/类型导出。
- LH-140 desktop_interact/Win32UIA 新增 SelectionItemPattern.Select（select，
  无value）；schema enum/审批/平台一致；fixture真实radio BM_GETCHECK测试；无新依赖/权限/导出。
- LH-141 仅测试稳定化（handoff输出轮询/gopls显式60s/screenshot一次超时重试）；
  无生产代码/接口/依赖变化。
- LH-142 desktop_interact/Win32UIA 新增 ExpandCollapsePattern.Expand/Collapse
  （expand/collapse，无value）；schema enum/审批/平台一致；真实COMBOBOX打开
  状态和collapsed调用证据（展开后重复代理限制如实记录）；无新依赖/导出/权限。
- LH-143 desktop_interact/Win32UIA 新增 SelectionItemPattern.AddToSelection/
  RemoveFromSelection（无value）；真实multiselect LISTBOX GETSELCOUNT 1→2→1回归；
  无新依赖/导出/权限。
- LH-144 新 platform/win32_desktop_screenshot.dart（arch76→77）GDI窗口捕获+PNG编码；
  新只读 desktop_screenshot（Windowsonly/observe tools，hwnd显式，temp artifact+
  MessageImage）；无新依赖/网络/workspace写。
- LH-145 仅新增截图PNG像素内容解码回归测试（ZLibDecoder/多样不透明像素）；
  无生产代码/接口/依赖变化。
- LH-146 仅新增截图失败路径测试（最小化/stale hwnd拒绝且无新temp artifact）；
  无生产代码/接口/依赖变化。
- LH-147 desktop_screenshot GDI RECT改Int32支持负屏幕坐标；真实probe移到
  (-120,120)截图成功测试；无新依赖/接口/权限。
- LH-149 仅新增真实4并发desktop_screenshot artifact路径互异/PNG有效回归；
  无生产代码变化；LH-148 scroll调查未实现已回滚。
- LH-150 新platform/win32_desktop_key.dart（arch77→78）PostMessageW单键Enter/
  Tab/Escape；新gated desktop_send_key（desktopRawKeys=true）逐调用审批；app两
  composition点接入；无新依赖/存储/网络/文本/坐标/全局hook。
- LH-151 新platform/win32_desktop_mouse.dart（arch78→79）GetClientRect+PostMessageW
  左键客户端坐标消息；gated desktop_click(hwnd,x,y)逐调用审批；无新依赖/全局hook。
- LH-152 新platform/win32_desktop_text.dart（arch79→80）WM_CHAR UTF16文本；gated
  desktop_type_text有界/审批/脱敏，无新依赖/剪贴板/IME/全局hook。
- LH-153～159：desktop_click 增 left/right/middle 与 optional left double_click；
  新 desktop_drag、desktop_scroll 四方向；真实Win32故障/状态回归；无新文件/依赖。
- LH-160～168：仅测试稳定性与证据（probe teardown任务树清理、project_checks/
  workspace后台job/真实LSP temp清理重试）；不改变生产能力。LH-166 browser fill
  空字符串经公开有界fill清除可编辑字段；无新依赖。
- LH-163～176：browser_interact 增 double_click、right_click、hover、drag(selector,
  to_selector)、press 导航/Space/PageUp/PageDown 键、scroll_down/up/left/right、
  fill空清除；app仍只gated browser_interact；真实headless自建页事件/scrollTop/
  scrollLeft/dragged证据；无新文件/依赖。
- LH-150～174 的所有desktop raw工具在既有desktopInteract+有效allowlist gate中
  由app组合；可选参数与描述增长数值见对应quality/tasks。完整第三方应用/平台/
  模型质量证据仍未完成，不把切片当完整CUA。
- LH-177 language_server_registry 新增可信内置预设JSON/CSS-LESS-SCSS/HTML，复用
  既有通用LSP工具/预算/隔离契约，外部server可选安装/不随包/不联网拉取。
- LH-178 新增 C# csharp-ls preset（SLH_CSHARP_LS_PATH）；temp真实符号/诊断/hover
  证据，外部工具不随包，缺server不注入。
- LH-180 新增 YAML yaml-language-server preset（SLH_YAML_LANGUAGE_SERVER_PATH）；
  真实temp符号/零诊断证据；五处旧availability反例改用.unknown，未弱化断言；
  非随包依赖，F#试验未启用风险见tasks/quality。
- LH-181 新增 Bash/Shell bash-language-server preset（SLH_BASH_LANGUAGE_SERVER_PATH,
  `start`）；temp真实符号/零诊断证据；非随包依赖。
- LH-183 新增 PHP intelephense preset（SLH_PHP_LANGUAGE_SERVER_PATH, --stdio）；
  temp真实符号/零诊断证据；外部许可/工具不随包/vendor。
- LH-185 domain新增ADR0012 capability manifest Map严格decoder（未知字段/类型/
  枚举/长度预算/重复拒绝）；LH-186又有纯domain受限JSON reader（重复键/深度/节点/
  UTF8/代理拒绝）；LH-187在显式opt-in edit工具集加只读 manifest audit(path)，app/CLI
  edit+observe+env gate；canonical containment/≤64KiBUTF8/摘要sha不泄漏raw内容，
  不安装/启用/执行，完整C6宿主仍未启用。
- LH-188 domain trace_record.dart新增ADR0013元数据TraceRecord/六种kind/来源枚举，
  不含raw内容字段；无capture/sink/replay/UI/工具，trace方向仍Proposed。
- LH-189纯domain TraceRecord map codec：snake_case bounded元数据编码+严格解码，
  拒绝未知/跨kind/坏类型/非UTC Z；无JSONL文本/文件sink/capture/replay。
- LH-190纯domain trace JSON单行codec：≤4KiB、CRLF/多值拒绝、重复顶层key含转义
  别名拒绝，Map严格decoder复用；无文件sink/capture/replay/真实事件接线。
- LH-191纯domain trace批次decoder：≤2000记录/UTF8总≤1MiB、索引严格递增、
  安全行号错误；无文件sink/stream读取/capture/replay UI/真实事件。
- LH-192 adapters library primitive readTraceMetadataFile(path)：显式本机普通文件
  ≤1MiB严格UTF8/CRLF、复用批decoder；非模型tool，无writer/capture/replay UI/app接入。
- LH-193 Windows-first writer primitive writeNewTraceMetadataFile：显式新路径、
  temp exclusive/flush/rename不覆盖、≤2000记录/≤1MiB；非model tool/无自动捕获/
  replay UI；其他平台当前Unsupported。
- LH-195 app `OptInTraceCapture`并chat_bootstrap接入：仅env opt-in+显式新路径
  wrap，默认无包装/无文件，close导出并在失败传播；无CLI/轮转/UI回放。
- LH-196 recorder内存保留≤2000记录/≤1MiB，超限不增index并计dropped、不破坏流转发；
  无rotation/分片/完整会话导出保证。
- LH-194 strategies/trace_metadata_recorder.dart显式opt-in decorator转发ModelGateway
  events，旁路有界metadata modelRequest/tool lifecycle/modelUsage/sessionClosed；
  无raw text/result/error存储；未接app/自动capture/文件写/replay UI。
- 其他代码能力（read-before-edit/hash/原子写、统一 bash/Job Object、checkpoint、
  worktree、observation 等）的实现与证据仍以 [README](../README.md)、
  [roadmap.md](roadmap.md)、[quality.md](quality.md) 为准；本页不再重复增长。
