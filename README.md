# Super Light Harness（SLH）

一个本地优先的大模型 harness 客户端：推理交给现成引擎，SLH 把力气花在
**用刚好够用的上下文让本地模型有效工作**，并把这笔有限的注意力预算变得可见、可控。

> **当前进度：第 1–4 步已确认；第 5 步进行中。** 远端只接 OpenAI 标准 Responses
> API 与 Anthropic 标准 Messages API，本地 Strata 使用同一对 gateway 的兼容端点。
> 第 5 步已接入真实可配置的滚动摘要、R4 工具输出截断、真实分项上下文仪表盘与
> 策略设置 UI。用户已确认总体通过率下降门槛 3%（关键约束/路径/参数/格式零回退）；
> R4 工具输出截断通过 30/30 配对后已在应用默认启用；滚动摘要最新 normal-v6 达到
> 30/30、覆盖 6/6、0 硬回退、gate_met（一次运行、无 seed，统计上不宣称绝对稳定），
> 已获用户确认并在 app bootstrap 默认开启（`SLH_SUMMARY=0` 可关闭）。
> 已有本地设置持久化（JSON）与 Windows DPAPI 密钥保险箱；其他平台的系统密钥库适配器
> 尚未实现，会诚实显示环境变量可用/安全存储不可用。
>
> 2026-12-20 用户另立第一阶段模型工作流：只验证云端 `deepseek-v4.1-flash` 与本地
> `qwen4-35B-A3B`（Strata）。思考/任务范围见
> [docs/tasks/model-capability-profiles.md](docs/tasks/model-capability-profiles.md)；
> 配置卡与秘密边界见 [docs/config/README.md](docs/config/README.md)，A/B 协议见
> [docs/config/ab-testing.md](docs/config/ab-testing.md)。本地 Qwen/Strata 接口、
> 模型/窗口/凭据环境变量名已收到（配置卡 `testing`）；真实 gateway baseline 冒烟
> 10/10（1 重复），完整四 arm×3 重复与 A/B 待跑。分模型 profile 运行时分支/提示资产
> 尚未实现，本地验证前摘要仍须显式 `SLH_SUMMARY=0`；私有 LAN 明文 HTTP 需显式
> `SLH_ALLOW_PRIVATE_HTTP=1` opt-in。
> 需求总账见 [docs/requirements-baseline.md](docs/requirements-baseline.md)，未来整体
> 架构/预算/插件边界/分阶段设计见 [docs/target-architecture.md](docs/target-architecture.md)；
> 核心总宗旨是 **[效率、效能、快速、节省](docs/design-principles.md#0-总宗旨与总目标不可动摇)**。

## 为什么是 SLH

本地 3B–7B 模型跑得慢，瓶颈是算力，不是 API 账单。每多塞一段无关上下文，都可能让
首 token 更慢、召回更差。SLH 不造模型、不做推理引擎，只做两件承重的事：

1. **精简 harness**：稳定的 system 前缀、滚动摘要、工具输出截断、按预算决定发送什么。
2. **透明的 UI**：显示本轮 prompt、压缩省下的 token、真实缓存命中与上下文构成；
   策略可开关、阈值可调，模型想读写文件或执行命令时要说明意图并可确认/撤销。

行动优先级是：**省 token > 精简提示词 > 六端一套 Dart 代码 > UI 精美透明 >
长期可演进**。冲突时高优先级胜出，完整规则见
[docs/design-principles.md](docs/design-principles.md)。

## 支持平台

| 类别 | 目标平台 | 要求与当前状态 |
| --- | --- | --- |
| 桌面 | Windows 10/11 | 已生成平台壳；Windows 10 22H2 上 Release 构建通过，Windows 11 未在本机验证 |
| 桌面 | macOS 27+ | 仅 Apple Silicon（M 系列）；已生成平台壳，当前 Windows 主机未构建 |
| 桌面 | Ubuntu 26.04+ | 已生成 Flutter `linux` 平台壳；仅面向该基线，未构建验证 |
| 移动 | Android | 已生成平台壳，未做构建验证 |
| 移动 | iOS | 已生成平台壳，当前 Windows 主机未构建 |
| 移动 | HarmonyOS（鸿蒙） | 计划后续支持；当前未生成平台壳、未引入工具链 |
| Web | 不支持 | 已移除 Web 平台壳，不作为发布或兼容目标 |

第 1 步保留了 Flutter 桌面设备名 `windows`、`macos`、`linux`；其中 `linux` 平台壳
对应的受支持系统只有 Ubuntu 26.04+。macOS 27+、M 系列，Ubuntu 26.04+ 和 HarmonyOS
的系统/架构约束目前是支持政策与打包要求，除移除 Web 外尚未改各平台的构建配置；
打包步骤必须落实并验证这些边界。HarmonyOS 的接入方式和最低版本后续再定。

## 现在有什么

- 一个 Flutter 可执行应用，已生成 Windows、macOS、Ubuntu（`linux`）、Android、iOS
  五个平台壳；HarmonyOS 计划后续支持，Web 不支持且平台壳已移除。
- `slh_domain` 与 `slh_contracts` 已落地：`TokenCount`、`Budget`、`Usage`、`Message`、
  `SessionState`、`AssembledPrompt`、`CompressionResult`、sealed `ModelEvent`、
  `CancelToken`，以及 `PromptAssembler`、`ContextManager`、`ModelGateway` 三个接口。
- `slh_adapters` 已引入 `agentic_harness: 2.2.0`（精确版本、hosted、无 submodule）：
  `HarnessModelGateway` 通过真实 `Runner.run` / `AgentRun.events` / sealed `RunEvent`
  流式转发纯文本回合；`HarnessContextManager` 调用异步 `ContextManager.compact`
  并接入 provider-reported usage 校准；`HarnessPromptAssembler` 负责稳定前缀、
  动态摘要和 SLH 本地 token 估算。厂商类型只在 `lib/src/harness/` 内出现。
- 公共入口只导出两个只接收 SLH/Dart 配置的 provider gateway：
  `OpenAiResponsesGateway`（默认 `https://api.openai.com/v1`，支持把
  `base-url` 指向本机 Strata 的 `http://127.0.0.1:8080/v1`）与
  `AnthropicGateway`（默认 `https://api.anthropic.com`）。内部复用 `agentic_harness` 的
  `OpenAiResponsesClient` / `AnthropicClient` 真正流式请求；没有把 vendor 类型泄漏到
  contracts、domain、UI 或 app。
- 最小可对话 CLI：`apps/slh_app/bin/slh_chat.dart` 逐块输出，支持单条 prompt 和
  交互式多轮，Ctrl+C 取消当前流，usage 明确标出 provider-reported 或未知。密钥只从
  环境变量读取，不写入文件或日志。
- 高密度真实对话 UI：会话栏 252 / 上下文栏 308 / 消息列最大 1080；多行输入框、
  真实发送/停止、新会话、流式 Markdown 正文、错误/取消状态；右侧显示真实
  上下文预算、会话 usage、上下文构成与真实子代理状态。无模型或未知 usage 正常
  降级为“未配置 / 尚未估算 / 未知”，不伪造数字。
- 对话区采用 DSH 式统一图标时间线：用户、思考、真实工具调用与助手回复共用固定
  `22px` 图标栏 + `7px` 间距的内容列，所有小图标从同一 x 轴开始；用户 prompt 为
  左对齐 `mintWash` 行，不再是左右交替气泡；具体测试断言四类 leading icon 同 x。
- 推理速度统计：生成中显示实时估算（本地估算可见输出 tokens ÷ 自请求开始的耗时），
  完成后显示累计平均（provider-reported 输出 tokens ÷ 端到端耗时）与首 token 等待、
  最近请求总耗时；每条助手回复的脚注同时显示端到端耗时与该轮平均 tok/s。
  速度包含等待与网络耗时，不是纯 decode 数字；未知显示“—”。
- 右侧按复核优先级固定排序：**上下文预算 → 推理速度 → 子代理 → 会话用量 →
  上下文构成 → 省 token 策略 → 后台任务**。面板标题固定，卡片区独立滚动并带常驻
  滚动条；文字过长时换行/省略，不把卡片撑出横向溢出。
- 云端可选前台子代理（用户确认后新增）：只有云端连接可开启 `delegate_task`
  （上游 `SubagentTool`，独立上下文、前台等待、一级深度）；本地 Strata loopback
  默认强制关闭。右侧“子代理”卡只显示真实事件的任务状态、进度与结果摘要。
- 第 5 步策略已接通：稳定前缀由 R3 契约始终保留（不是可关闭的假开关）；滚动摘要
  与工具输出截断是实际开关，阈值/保留条数/字符上限在“调整阈值”对话框中可改。
  每轮 assembler 前经真实 `ContextManager.maybeCompress`，成功完成后提交压缩后的
  工作历史；只读说明/失败不污染历史。启用截断后，云端 `delegate_task` 的模型面
  工具结果在进入父请求前按 R4 清洗/保留头尾并写省略标记；关闭时逐字不变。
- 压缩机制不是纯本地删消息：SLH 经真实 `ContextManager` 调上游 `compact`，依次为
  ①本地确定性清理旧工具结果（若有）→ ②**同一 provider 模型调用**生成摘要，
  SLH 保真包装将输出上限设为 256 tokens、要求逐字保留约束，并在摘要流末尾追加
  本地确定性抽取的原文 digest（路径/参数赋值/错误码/禁止项/JSON 词）及回答保真
  提醒 → ③只有摘要不可用/仍超限时才本地丢弃最旧轮次。为避免第 ③ 步静默删事实，SLH
  在请求摘要却没有摘要且会减少消息时 fail-closed 返回原历史，不提交破坏性压缩。
  摘要器使用同一个云端 `ModelClient`，摘要调用 usage 不并入主请求 usage。
- 上下文仪表盘显示真实本轮分项：稳定前缀、对话历史、滚动摘要、工具输出（本地
  估算，历史含消息开销）；策略卡显示真实压缩前后本地计数与实际节省，未触发/
  未生成/关闭分别显示，不填假零。所有策略和压缩状态只在内存；重启恢复应用默认
  （工具截断开启、滚动摘要关闭）。
- 对话正文使用维护中的 **`flutter_markdown_plus 1.1.0`**（原官方 `flutter_markdown` 的
  续作，GFM：表格、引用、任务列表、嵌套列表、链接、强调、删除线等）并保留自研
  `pre` 代码块 builder 接入 `highlight_fork 1.1.0`。中文 UI 与代码字体为随包发布的
  OFL 资产（Noto Sans + Noto Sans SC/TC/JP/KR + JetBrains Mono，覆盖主要西方语言、
  简中/台繁/日/韩），不依赖系统字体。
- Markdown 代码块使用完整语法引擎：`highlight_fork 1.1.0`（精确版本，Dart 3 的
  highlight.js 11 移植）注册 **194 个语法**，覆盖 Dart、TypeScript、Python、Rust、
  Go、C/C++、Java、SQL、Bash、PowerShell、HTML/CSS、YAML、JSON 等；scope 映射为
  19 类主题感知 token（关键字、内建、类型、函数/类标题、字符串、数字、注释、
  meta、属性、标签、变量、运算符、增删改等），未知/缺省语言自动检测并以普通文本
  兜底。代码使用随包 JetBrains Mono，中文回退随包 Noto Sans SC/TC/JP/KR；
  中文注释和字符串不会变方块。转义/着色都在本机完成，不把代码发送给第三方高亮服务。
- 思考与工具调用默认折叠：云端连接默认请求 provider 的 thinking/reasoning summary
  （`SLH_THINKING=0` 关闭，本地 loopback 默认不请求、可用 `SLH_THINKING=1` 显式开启），
  只显示模型实际返回的思考文本；每条助手回复先给一行可点击的思考预览，再给一行
  真实工具调用（名称、状态、摘要），点击后展开思考正文或工具名称/完整输入/结果。
  没有 provider 思考文本就没有思考块，不从回答里猜隐藏思维链。
- 一个已可运行、随宽度自适应的界面壳：采用 **Prism / Lightfield · Iris / Midnight
  Iris** 双主题——浅色珠光鸢尾与深色午夜鸢尾；桌面参考 16:9 / 16:10，宽屏三栏
  （会话 / 对话 / 上下文）；手机参考 1:2，用底部导航保留三个面板。不另做中屏/平板专版。
- 一份可执行的 [UI 设计规范](docs/ui-design.md)：设计哲学、原则、方法论、视觉 token、
  组件、动效、可访问性、实施方案与验收标准；当前壳已按它重构。
- 上下文检查器里有「后台任务」列表卡：当前是“尚无任务 / 待接入”的诚实空态，不运行
  真实任务也不放假任务。执行器、取消/重试和持久化尚未实现，详见 UI 设计规范 §9.1。
- Riverpod 管理当前面板选择和主题模式（浅 / 深）；主题切换按钮真实可用，内置在
  对话页顶栏，手机三个面板也各有入口。主题选择持久保存在本机设置文件，重启保留。
  配置/存储步骤接入。
- 导入防火墙的自动检查，以及 widget / 入口冒烟测试。
- 面向人、编码代理和长期维护的完整文档。

真实模型调用已通过 CLI 与 Flutter UI 的手动云端冒烟；已有界面内模型/密钥设置对话框、本地设置持久化与 Windows DPAPI 密钥保险箱（其他平台安全存储暂未适配）；
Keychain/安全存储、后台任务执行或平台打包工作流。滚动摘要已按 normal-v6 与用户
确认默认开启（证据/限制见 `docs/quality.md` §4.10）；后台任务、MCP、ACP、多 agent、
长期 memory、轨迹已登记为未来插拔能力候选（见下方文档地图），当前未实现。
本地推理目标是 Strata，通过 OpenAI Responses 兼容端点使用上面的
OpenAI gateway；子代理仅云端开启。本地 Strata 实机、OpenAI 官方端点与 Anthropic
官方端点的 live 测试未完成，不能把兼容端点的冒烟算成它们通过。
消费方式见 [ADR 0001](docs/decisions/0001-agentic-harness-distribution.md)，接口
调整见 [ADR 0002](docs/decisions/0002-async-compaction.md)，provider 范围见
[ADR 0003](docs/decisions/0003-provider-scope.md)。

## 最小流式命令行（第 4 步）

```bash
# 远端 OpenAI 标准 Responses API（默认 API root，模型与 key 按你的账户填写）
export SLH_API_KEY="你的 key"       # 不要写进仓库文件
dart run apps/slh_app/bin/slh_chat.dart --provider openai --model <model-id>

# 自建/兼容的 OpenAI Responses endpoint（base URL 是 API root，不是完整 endpoint）
dart run apps/slh_app/bin/slh_chat.dart --provider openai \
  --model <model-id> --base-url https://your-host.example/v1

# 本地 Strata（模型 ID 以你启动的 Strata 为准；loopback 无认证时不需要 key）
dart run apps/slh_app/bin/slh_chat.dart --provider openai \
  --base-url http://127.0.0.1:8080/v1 --model <strata-model-id>

# 交互模式直接启动；输入 :quit 退出。Ctrl+C 取消当前进行中的请求。
# 其他远端：--provider anthropic，默认调用 Anthropic 标准 Messages API。
```

完整选项见 `--help`。CLI 的默认稳定 system 指令是 `You are a helpful assistant.`
（只为纯对话建立最基本的助手角色，不包含任何省 token 策略或文件/工具指令）；可用
`--system` 替换。`--context-window` 与 `--max-output-tokens` 是本地预算输入，未配置
tokenizer 时不冒充精确 tokenizer 计数。本地 Strata 通过上述 `--base-url` 示例接入。
真实 UI 对话使用环境变量注入（暂无设置页）：

```bash
# 云端（OpenAI Responses / Anthropic 二选一；远端默认开启前台子代理，可设 SLH_SUBAGENTS=0）
SLH_PROVIDER=openai SLH_MODEL=<model-id> SLH_API_KEY=<key> flutter run -d windows
# 本地 Strata（localhost 端点；子代理始终关闭）
SLH_PROVIDER=openai SLH_BASE_URL=http://127.0.0.1:8080/v1 SLH_MODEL=<strata-model-id> flutter run -d windows
```

可选环境变量：`SLH_BASE_URL`、`SLH_SYSTEM_PROMPT`、`SLH_CONTEXT_WINDOW`
（默认 **1,000,000**，即已测试云端模型显示的最大窗口；其他模型请设为该模型的真实最大窗口）、
`SLH_MAX_OUTPUT_TOKENS`（默认 1024）、`SLH_SUBAGENTS=0` 关闭云端子代理、
`SLH_THINKING=0` 关闭思考请求（本地默认关闭，可设 `SLH_THINKING=1`）。部分 OpenAI
兼容网关使用非标准 `response.reasoning_text.delta`，适配器会把它规范成上游可解析的
reasoning summary 事件；思考仍只来自 provider 实际返回。API Key 只从环境变量读取；
UI 不把它写入文件或日志。

第 5 步策略环境变量（也可在运行后从右栏策略卡调整开关与阈值；开启滚动摘要后
卡片内直接有“会话长度触发压缩”滑块，拖动即时更新并显示约多少 tok 触发；
重启恢复应用默认）：

- **滚动摘要默认开启**（用户确认 normal-v6 `gate_met` 后批准；低层
  `ContextStrategyConfig` 仍安全默认关闭）；`SLH_SUMMARY=0` 可关闭；
  `SLH_SUMMARY_THRESHOLD=1.0`（可用 0.5–1.0，默认用尽可用窗口：只从最大窗口里
  预留给本轮输出）、
  `SLH_SUMMARY_KEEP=6`（最近保留条数 1–1000，UI 对话框 2–20）。
- **工具输出截断默认开启**（用户确认 3% 门槛后依据 30/30、0 硬回退的配对结果）；
  `SLH_TOOL_TRUNC=0` 可关闭；`SLH_TOOL_MAX_CHARS=8000`（256–24000，UI 滑块
  1,000–24,000）。

质量回归进展（2026-12-20 v2）：10 个任务 × 4 arm × 3 重复，baseline 30/30、
truncation 30/30、summary 21/30、combined 20/30；在用户批准的零硬回退 + 总体下降
≤3% 门槛下，summary/combined **未通过**；
失败为摘要阶段未产出可用摘要后上游回退丢弃旧事实（非输出预算耗尽）。已加
fail-closed：开启摘要但无可用摘要且会丢消息时返回原历史，不提交破坏性压缩。
summary/combined 默认关闭；truncation 单独通过并已按用户批准设为应用默认开启。
报告见 [tool/quality_reports](tool/quality_reports/README.md)。

正常阈值复跑（normal 语料，阈值 0.50，10 任务 × 4 arm × 3 重复）：baseline 30/30、
truncation 30/30、summary 27/30（3 硬回退，10% 下降）、combined 27/30（10% 下降）；
3% 门槛仍未通过（失败为精确原文/字段名被改写）。摘要继续默认关闭；下一步改进
摘要提示的原文与格式忠实度后再以同一语料复跑。

随后给摘要请求加入逐字保留路径/参数/字段名的保真 system prompt 再跑 normal-v2：
实际产出的摘要 4/4 通过，但多数摘要变长后容纳不下，被 fail-closed 返回原历史
（summary 仅 3/6、combined 1/6 实际应用）。gate 已补策略应用覆盖校验，重算
normal-v2 为 gate_not_met，摘要仍默认关闭；下一步需让保真摘要稳定在预算内。
报告见 [quality_reports](tool/quality_reports/README.md)。

口径注意：30 条配对观察下 `floor(30×3%)=0`，3% 与 0% 等价；1 条失败是 3.33%。
hard constraint 始终零容忍。要让 3% 真正允许 1 条总体失败，至少需要 34 条配对观察
（更推荐 ≥100 个独立观察）；runner 现显式记录 `overallFailures` /
`allowedOverallFailures`。

保真提示再加 **320 输出上限** 的 normal-v3 复跑：baseline 30/30、truncation 30/30、
summary 29/30（1 次硬回退、下降 3.33%）、combined 30/30；摘要实际应用覆盖
summary 4/6、combined 4/6，仍不足。gate 判 gate_not_met，摘要继续默认关闭；
仍需更好的摘要提示/预算控制与更多重复。报告见同一目录。

再测试 256 tokens 极限压缩（normal-v4）结果更差：summary / combined 均 28/30、
6.67% 下降、实际摘要覆盖仅 2/6 与 3/6；部分最终回答声称“记录里没有事实”。
该尝试已回退到 v3（保真提示 + 320 上限）；摘要仍默认关闭。报告保留在
[quality_reports](tool/quality_reports/README.md)。

随后按建议做结构性保真（normal-v5/v6）：给摘要流追加**本地确定性原文 digest**
（路径/参数赋值/错误码/禁止项/JSON 词，不经模型生成），模型摘要上限 256；再在摘要
消息末尾加入“精确值必须按字符串逐字复制、不能转数字或去掉参数前缀”的回答规则。
normal-v6：baseline 29/30（自身一次波动）、truncation 30/30、summary **30/30**、
combined **30/30**；三 arm 硬回退 0、摘要应用 **6/6**、工具截断应用 6/6，按 30 条
观察的 3% 门槛（允许 0 失败）判 **gate_met**。用户已确认后切换 app bootstrap
默认开启（`SLH_SUMMARY=0` 可关闭）；一次运行、无 seed，不宣称统计上绝对稳定。

## 界面预览

下面截图来自 2026-12-19 的真实云端多轮：UI 经真实 `ModelGateway` 收到 **4 个回合、
8 条消息、2 次真实 `delegate_task` 子代理、2 次真实工具调用与 4 段思考文本**，
模型为 `deepseek-v4.1-flash`（用户临时提供的兼容端点）。浅/深主题各截取线程的
顶部与底部，证明内容多于一屏；截图里是实际保存到 `ChatState` 的消息、usage、
thinking、toolCalls 和子代理状态，不是静态摆拍。

### 浅色 Iris

线程顶部（从首条消息开始）：
![真实云端对话，浅色上半屏](docs/assets/chat-live-pc-16x9-light-top.png)

线程底部（最后一轮与 composer）：
![真实云端对话，浅色下半屏](docs/assets/chat-live-pc-16x9-light-bottom.png)

### 深色 Midnight Iris

线程顶部：
![真实云端对话，深色上半屏](docs/assets/chat-live-pc-16x9-dark-top.png)

线程底部：
![真实云端对话，深色下半屏](docs/assets/chat-live-pc-16x9-dark-bottom.png)

四张线程截图均为 3840×2160（1920×1080 逻辑、2× 渲染）。第 1 步的
`workspace-*.png` 六张仍是旧空态壳的历史文件；当前界面以这里的真实对话截图为准。
四条助手回复都显示默认折叠的单行思考预览（如 `思考过程 …`）；前两轮各有一次默认
折成单行的真实 `delegate_task` 工具调用。右下角是真实 Dart 代码块的彩色高亮截图，
由完整 grammar 渲染，代码中的中文注释和中文字符串也能正常显示（CJK 字体回退）。
右侧可见真实 provider-reported usage（最后轮 prompt 1,263、completion 196、
cache 896）、本地预算 16,384、累计 prompt 5,185 / completion 1,774
（4/4 已回报）、累计平均推理速度 **70.2 tok/s**（最近首 token 1.4s / 总耗时 1.7s）、
2 个已完成子代理。每轮回复脚注显示该轮耗时与平均速度，例如最后轮
`端到端 1.7s · 平均 115.0 tok/s`。

[查看右栏滚动到卡片底部的高清截图](docs/assets/chat-live-pc-16x9-light-context-bottom.png)。
[查看真实思考/工具调用点击展开后的高清截图](docs/assets/chat-live-pc-16x9-light-expanded.png)。

输入区后续追加了 **1px 主题淡分隔线**，把文字输入与底部模型/系统状态行分开：
[查看浅色细节（测试渲染）](docs/assets/composer-divider-light.png) ·
[查看深色细节（测试渲染）](docs/assets/composer-divider-dark.png)。

> 六张 `chat-live-*.png` 完整会话截图拍摄于第 5 步策略 UI 接入前；图中右栏
> “滚动摘要/工具输出截断”仍显示旧的“待接入”，当前真实开关、阈值对话框与
> 本轮上下文分项以上面文字和 [UI 设计规范](docs/ui-design.md) v1.10 为准，
> 下一轮真实云端截图会刷新这组旧图。首次公开提交前已将截图左下角模型卡片中的
> 真实模型 endpoint 原文遮挡（仅该行脱敏，其余截图内容保留）。

### 本地 Qwen 深色 4K 实拍（2026-12-20）

真实 SLH gateway 连接本地 `qwen4-35b-a3b-ud-iq4_xs`/Strata（`reasoning=max→xhigh`，
`maxOutputTokens=8192`）的 Midnight Iris 深色截图，3840×2160：

- [Dart LRU 代码任务](docs/assets/local-qwen-code-task-dark-16x9.png)：代码块、
  语法颜色、中文注释/列表；实际耗时 184.8s、TTFT 172.5s、prompt 108 / completion
  6,675、端到端 36.1 tok/s。
- [GFM Markdown 任务](docs/assets/local-qwen-markdown-task-dark-16x9.png)：
  标题、强调/删除线/链接、引用、嵌套/编号/任务列表、3列表格、bash 代码块；实际
  耗时 25.4s、TTFT 18.1s、prompt 211 / completion 810、端到端 31.9 tok/s。

> **截图内容仅为 Markdown 渲染样例**：图中“SLH 本地模型接入手册”由本地 Qwen 生成，
> 其中模型自行编造的 `python -m slh.cli ...` 等命令不是本项目提供的接口，不能当作
> SLH 真实文档使用。SLH 的 UI 是 Flutter、工具与 CLI 是 Dart；该截图只用于展示
> Harness 对模型输出的 GFM 渲染与推理速度，不代表这些示例命令可执行。

截图不含真实模型 endpoint（左下只显示“本地 Strata · LAN”）。此前浅色 4K 图保留在
同目录 `local-qwen-*-task-16x9.png`。临时截图探针已删除，不属于自动测试。

## 架构一眼看懂

```text
apps/slh_app               平台壳 + 组装根（只负责选择与注入实现）
    │
    ├──> packages/slh_ui           Flutter 展示与界面状态
    │           │
    │           ▼
    ├──> packages/slh_contracts    三个防火墙接口
    │           │
    │           ▼
    ├──> packages/slh_domain       纯 Dart 领域模型与规则（零厂商依赖）
    │
    └──> packages/slh_adapters     实现层（第 3 步起；唯一可碰 agentic_harness）
                    │
                    └──> lib/src/harness/  ──>  agentic_harness / 本地推理引擎
```

UI 和业务代码永远只认 SLH 自己的类型与三个接口：
`PromptAssembler`、`ContextManager`、`ModelGateway`。任何 adapter、数据库驱动或
推理 SDK 都只能藏在接口之后。详细依赖表、目录结构和检查规则见
[docs/architecture.md](docs/architecture.md)。

## 开始开发

环境基线（第 1–3 步实际验证所用）：Flutter 3.50.1 stable、Dart 3.14.0、Windows 10。

```bash
# 在仓库根解析整个 workspace
flutter pub get

# 导入边界、静态分析与格式检查
dart run tool/check_architecture.dart
flutter analyze
dart format --output=none --set-exit-if-changed apps/slh_app/lib apps/slh_app/bin apps/slh_app/test packages tool

# Flutter 测试要从各包自己的目录运行，才能正确带上 material_ui 的测试资产
(cd packages/slh_domain && dart test)
(cd packages/slh_contracts && dart test)
(cd packages/slh_adapters && dart test)
(cd packages/slh_ui && flutter test)
(cd apps/slh_app && flutter test)

# 在 Windows 上启动当前界面壳
(cd apps/slh_app && flutter run -d windows)

# 只读帮助；不发网络请求
dart run apps/slh_app/bin/slh_chat.dart --help
```

在 macOS 27+（M 系列）或 Ubuntu 26.04+ 主机上把设备名 `windows` 换成 `macos` /
`linux`；移动端需先连接设备或模拟器。更完整的命令和验证边界见
[docs/quality.md](docs/quality.md)。产物中的应用标识 `dev.slh.*` 和平台壳文件名
`slh_app` 仍是生成器占位，上架前需替换。

## 目录与规范

```text
apps/slh_app/        可执行 Flutter 应用：平台壳、main、组装根
packages/
  slh_domain/        纯 Dart 领域模型与规则（第 2 步已落地）
  slh_contracts/     三个防火墙接口（第 2 步已落地）
  slh_adapters/      agentic_harness 适配 + OpenAI Responses / Anthropic 网关
  slh_ui/            主题、响应式三栏壳、面板、界面状态
docs/                架构、UI 设计、命名、质量、路线图、ADR
tool/                导入边界检查
```

命名与放置规则：包名 `slh_` 前缀加 `snake_case`；Dart 文件和目录用 `snake_case`，
类型用 `UpperCamelCase`，缩写按普通单词处理；接口直接用角色名，适配实现用技术/来源
前缀；每个包只有 `lib/<package>.dart` 是公共入口，细节放 `lib/src/`；按领域概念
建目录，不建万能的 `utils/` / `common/`。完整表格与例子见
[docs/conventions.md](docs/conventions.md)，必须遵守的骨架写在
[docs/design-principles.md](docs/design-principles.md) 第 5 节。

## 文档地图

| 文档 | 读者 | 内容 |
| --- | --- | --- |
| [AGENTS.md](AGENTS.md) | 编码代理 / 贡献者 | 工作前读什么、不能碰什么、命令、步骤纪律、完成定义 |
| [docs/design-principles.md](docs/design-principles.md) | 所有人 | 产品优先级、R1–R6 上下文规则、防火墙、UI 事实、目录命名骨架、工程纪律 |
| [docs/architecture.md](docs/architecture.md) | 开发者 / 评审 | 分层职责、依赖图、导入规则、当前目录、未来扩展位置 |
| [docs/ui-design.md](docs/ui-design.md) | 设计 / 前端 / 评审 | Prism / Lightfield 设计哲学、原则、方法论、视觉系统、响应式、组件、动效、实施与验收 |
| [docs/conventions.md](docs/conventions.md) | 开发者 | 命名、目录归属、Dart/Riverpod、依赖、文档、测试布局 |
| [docs/quality.md](docs/quality.md) | 开发者 / 评审 | 自动检查、分层验证、token 数据口径、压缩质量回归、完成定义 |
| [docs/roadmap.md](docs/roadmap.md) | 所有人 | 五步状态、确认门、尚未排入的 MVP 项、待确认事项 |
| [docs/requirements-baseline.md](docs/requirements-baseline.md) | 所有人 | 截至 2026-12-20 的需求总账：总宗旨、已实现基线、第一阶段模型验证、未来插拔能力、质量/安全/开放决定 |
| [docs/target-architecture.md](docs/target-architecture.md) | 架构 / 评审 | 未来整体架构：薄内核+可插拔外环、模型 profile/提示资产、上下文与预算引擎、六类能力、存储/安全、阶段路线与参考取舍 |
| [docs/tasks/model-capability-profiles.md](docs/tasks/model-capability-profiles.md) | 维护者 / 评审 | 第一阶段两模型（云端 DeepSeek / 本地 Qwen-Strata）能力档案、分档提示与 A/B 验证任务分析 |
| [docs/config/README.md](docs/config/README.md) | 测试 / 维护者 | 模型配置文档系统：规则、固定字段、秘密边界、当前两模型卡、环境变量切换 |
| [docs/config/ab-testing.md](docs/config/ab-testing.md) | 测试 / 评审 | A/B 模型对照与四 arm 策略回归协议、提示档 transfer、独立 gate、报告命名 |
| [docs/reference-foundations.md](docs/reference-foundations.md) | 所有人 | SLH 的参考地基：运行时依赖 `agentic_harness` 与外部设计参考 `flutter_agent_harness` 并列、快照/许可/边界 |
| [docs/references/flutter-agent-harness.md](docs/references/flutter-agent-harness.md) | 维护者 / 评审 | 对 IstiN/flutter_agent_harness 的阅读笔记：提示资产、双通道压缩触发、确定性/LLM 分层、来源安全及其对 SLH 的启发 |
| [docs/references/open-source-harness-prompt-and-code-system-research.md](docs/references/open-source-harness-prompt-and-code-system-research.md) | 维护者 / 设计 / 评审 | 2026-12-20 四家开源 Harness（Qwen Code、DeepSeek Harness、OpenCode、Flutter Agent Harness）提示词系统与代码开发系统系统调研：快照证据、机制对照、SLH prompt 分层设计、统一 bash/MSYS2、代码工具/测试/PC 自动化路线 |
| [docs/tasks/pluggable-capabilities.md](docs/tasks/pluggable-capabilities.md) | 维护者 / 评审 | 六类未来插拔能力（MCP、ACP、多 agent、后台任务、长期 memory、轨迹）的开关/预算/安全/排期提案 |
| [ADR 0001](docs/decisions/0001-agentic-harness-distribution.md) | 维护者 | 为什么 `agentic_harness` 使用 pub 精确版本而不是 submodule |
| [ADR 0002](docs/decisions/0002-async-compaction.md) | 维护者 | 真实异步压缩 API 引起的签名调整与 `refusal` 语义 |
| [ADR 0003](docs/decisions/0003-provider-scope.md) | 维护者 | 只支持 OpenAI Responses / Anthropic；本地 Strata 通过兼容端点接入 |
| [ADR 0004](docs/decisions/0004-cloud-subagents.md) | 维护者 | 本地默认单会话；云端可选前台有界子代理，修订 R5 |
| [ADR 0005](docs/decisions/0005-private-lan-http-opt-in.md) | 维护者 | 可信私有 LAN 的本地 Strata 明文 HTTP 需显式 opt-in；云端仍必须 HTTPS |
| [docs/third-party-notices.md](docs/third-party-notices.md) | 维护者 | `agentic_harness`、`highlight_fork`、`flutter_markdown_plus`、`markdown` 的 BSD/MIT 声明与 Noto/JetBrains Mono 字体的 SIL OFL 1.1 全文 |

## 设计规则速览

- **R1** 每条 prompt 变更都要回答“新增的 token 换来了什么具体行为改善？”
- **R2** 每轮请求前先查预算，超阈值才压缩；策略可开关、阈值可配。
- **R3** system prompt 稳定前缀逐字节稳定；会变的信息放动态区。
- **R4** 工具输出超长只保留头尾，去无用空白/ANSI/重复，并标记截断。
- **R5** 默认单 agent；多 agent 作为显式、默认关闭、按预算/收益验证的可插拔能力考虑，不常驻主提示。
- **R6** 压缩只删废话；路径、参数、关键报错、格式约束等承重信息原样保留。

压缩改动必须有同批任务的前后质量回归；没有门槛和证据时不默认启用、不宣称质量不降。
未知的 token 数字显示“尚未估算”，绝不拿 0、随机数或“理论上省了”冒充事实。

界面设计采用 **Prism / Lightfield · Iris / Midnight Iris**：浅色以珠光鸢尾、紫白
光场、深鸢尾预算仪表与珊瑚暖光建立记忆点；深色是独立调校的午夜紫墨配色，而不是
简单反色。两套主题都由同一组语义 token 驱动；具体规则和验收清单见
[docs/ui-design.md](docs/ui-design.md)。

## 参与方式

1. 先读 [AGENTS.md](AGENTS.md) 和当前 [路线图](docs/roadmap.md)。
2. 只做当前已获确认的一步；完成、验证、同步文档后汇报并等待确认。
3. 发现指令、原则或实现冲突时先停下说明，不自行换方案、不加非目标依赖。

## 许可证

Super Light Harness 的原创代码与文档采用 **GNU General Public License v3.0 only
(GPL-3.0-only)**；完整许可证文本见仓库根 [LICENSE](LICENSE)。

第三方依赖与字体仍分别适用各自的原许可证，不会被重许可为 GPL：`agentic_harness 2.2.0`
与 `highlight_fork 1.1.0`（MIT）、`flutter_markdown_plus 1.1.0` 与 `markdown 7.4.0`
（BSD-3-Clause）、随包 Noto Sans/SC/TC/JP/KR 与 JetBrains Mono 字体（SIL OFL 1.1）。
完整版权/许可文本见 [docs/third-party-notices.md](docs/third-party-notices.md)，随包
字体许可在 `packages/slh_ui/assets/fonts/OFL-*.txt`。应用图标、组织标识与发布渠道尚未定案。
