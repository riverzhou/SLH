# 路线图与确认门

> 更新时间：2026-12-20  
> 当前状态：第 1–4 步已获用户确认；第 5 步 **已完成，待用户确认**。已落地真实
> 可配置的滚动摘要、R4 工具输出截断、真实分项上下文仪表盘与策略设置 UI。用户已
> 确认总体通过率允许下降最多 **3%**、关键约束零回退；R4 工具输出截断通过
> 30/30 配对后已在应用默认启用。最新 normal-v6 中 summary/combined 均 30/30、
> 应用覆盖 6/6、硬回退 0，gate_met（一次运行、无 seed，统计上不宣称绝对稳定）；
> 用户已确认启用滚动摘要，app bootstrap 现默认开启（`SLH_SUMMARY=0` 可关闭），
> 低层 `ContextStrategyConfig` 仍安全默认关闭。没有配置持久化或 Keychain。
> 用户另于 2026-12-20 指示第一阶段只验证云端 `deepseek-v4.1-flash` 与本地
> `qwen4-35B-A3B`（Strata）：用户已补全本地接口与模型信息，配置卡进入 `testing`；
> 2026-12-20 本地 baseline 冒烟10/10、**cloud_strong transfer 四 arm×3重复
> 全部30/30、应用6/6、gate_met**；A/B 对照已记录；本地摘要默认启用待用户确认，
> profile 运行时分支/提示档仍未实现。
> 用户亦于 2026-12-20 要求将 MCP、ACP、多 agent、后台任务、长期 memory、轨迹
> 纳入**可插拔未来能力**考虑（默认关闭/按需加载/硬 token 预算/真实开关）：设计
> 提案已落盘 `docs/tasks/pluggable-capabilities.md`，未排期、未实现、未启用。

## 1. 工作方式

严格按用户给定顺序推进，一次只做一步：

1. 开始前读原则、架构、规范与质量要求。
2. 只实现当前已确认的步骤；写完代码、测试和同次文档。
3. 运行本步要求的检查并如实记录，更新本页状态。
4. 汇报结果与限制，停下等待用户明确确认；确认前不开展下一步。

如果实现选择与指令冲突，不自行“折中”，先说明冲突和理由。

## 2. 五步主计划

| 步骤 | 状态 | 范围 | 完成时应有的证据 |
| --- | --- | --- | --- |
| 1 | **已完成（已确认）** | Flutter 可执行工程与五个平台壳（Windows、macOS、Ubuntu `linux`、Android、iOS）；HarmonyOS 后续支持、Web 不支持且已移除；`slh_domain` / `slh_contracts` / `slh_adapters` / `slh_ui` 分层；Prism / Lightfield · Iris / Midnight Iris 的 PC/手机两档双主题界面壳（桌面三栏 / 手机底部导航）；工程与 UI 设计文档 | 工作区解析、导入边界检查、静态分析、widget/入口测试、Windows 构建；README、AGENTS、原则、架构、UI 设计、规范、质量与 ADR 一致；用户确认 UI 90 分并授权进入第 2 步 |
| 2 | **已完成（已确认）** | 三个防火墙接口 `PromptAssembler`、`ContextManager`、`ModelGateway` 的完整 Dart 定义；配套领域模型 `TokenCount`、`Budget`、`Usage`、`Message`、`SessionState`、`AssembledPrompt`、`CompressionResult`、sealed `ModelEvent`、`CancelToken` | contracts/domain 零 Flutter、零厂商依赖；不可变复制/校验与公开文档注释；纯 Dart 领域与契约组合测试（29 + 2）通过，覆盖 token 来源、预算、不可变、R3 前缀稳定、取消与 ModelEvent；公共入口导出清楚；相关文档同改。第 3 步经用户批准把 `maybeCompress` 改为异步，见 [ADR 0002](decisions/0002-async-compaction.md) |
| 3 | **已完成（已确认）** | 严格对照实际安装的 `agentic_harness 2.2.0`，把 Runner / AgentRun.events / sealed RunEvent / ModelClient / ContextManager 适配到 SLH 接口 | 精确版本与 lockfile；只改 adapter、vendor 类型只在 `src/harness` 内；24 个 adapter 测试覆盖请求映射、流式文本、usage 来源、错误、取消、拒绝与长度终止、上游三阶段压缩和校准；上游未修改 |
| 4 | **已完成，待确认** | 只做 OpenAI Responses 与 Anthropic Messages 两个标准 provider gateway；本地 Strata 通过 OpenAI Responses 兼容端点接入；最小流式 CLI；用户追加：高密度真实对话 UI（252/308 三栏、DSH 式统一图标时间线、真实输入/流式/usage、实时估算与累计平均推理速度、右栏复核排序与溢出滚动、完整 highlight.js 语法高亮、provider 思考与真实工具调用默认一行折叠可展开）与云端可选前台子代理（本地默认关闭） | 10 个 provider mock-HTTP/推理兼容测试、26 个 harness 测试（含真实 `SubagentTool`/思考）、36 个 adapter 测试、20 个 UI/状态/高亮测试、31 个 domain 测试；真实云端 UI 探针完成 4 回合、8 条消息、2 个子代理、2 次工具调用和 4 段思考，累计平均 70.2 tok/s，并生成 6 张 4K 截图；详见 [docs/quality.md](quality.md) |
| 5 | **已完成，待确认** | 稳定 system 前缀（R3 不变量）、滚动摘要、工具输出截断；策略开关与阈值；Token 预算仪表盘与真实上下文构成 | 已落地：策略控件、真实 ContextManager/R4 截断器、真实分项构成与压缩计数；用户确认 3% 总体下降、零硬回退门槛（30 条观察允许 0 失败）；normal-v6：summary/combined 30/30、覆盖 6/6、硬回退 0、gate_met（一次运行、无 seed 的统计限制）；用户已确认启用摘要，app bootstrap 默认开启滚动摘要与工具输出截断（`SLH_SUMMARY=0`/`SLH_TOOL_TRUNC=0` 可关闭），低层配置仍安全默认关闭；105 测试通过 |

### 第 1 步的范围说明（历史）

第 1 步交付时建立的是可运行骨架：

- `slh_contracts`、`slh_domain`、`slh_adapters` 当时只有包与公共入口占位，没有提前
  定义接口或伪 adapter；接口与领域模型已由随后的第 2 步补齐。
- `agentic_harness`、drift、`flutter_secure_storage` 当时都尚未加入依赖。
  前者等第 3 步按真实 API 精确锁定；后两者等对应功能步骤。
- UI 中“尚未接入”“尚未估算”“—”等是诚实占位，不是功能，也没有真实数据。

### 第 2 步的范围说明

- `slh_domain` 已实现纯 Dart 领域类型：`TokenCount`（本地估算/后端回报两种来源）、
  `Budget`、`Usage`、`Message`、`SessionState`、`AssembledPrompt`、
  `CompressionResult`、sealed `ModelEvent` 与 `CancelToken`。
- 第 2 步交付时 `slh_contracts` 只依赖 `slh_domain`，导出三个接口：
  `PromptAssembler.assemble`、`ContextManager.maybeCompress`、
  `ModelGateway.stream` / `countTokens`，签名与第 1 步冻结方向一致；其中
  `maybeCompress` 已按用户批准在第 3 步改为异步。
- 第 2 步交付时**没有**引入 `agentic_harness`、Flutter、drift 或任何 HTTP/
  模型 SDK；`slh_adapters` 当时仍是空入口，没有真实 adapter、模型请求或可运行的
  压缩实现。
- 领域测试与契约组合测试都是纯 Dart；测试里用 Fake 只用于验证接口可组合，不进入
  `lib/`，不冒充生产实现。

### 第 3 步的范围说明

- `packages/slh_adapters/pubspec.yaml` 写死 `agentic_harness: 2.2.0`，由根
  `pubspec.lock` 锁定 hosted 来源与校验和；没有 submodule、Git 依赖、浮动范围或
  `dependency_overrides`。实际下载到本机 pub cache 的上游源码未修改。
- `HarnessModelGateway` 在 `src/harness` 内使用真实 `Runner.run`、`AgentRun.events`、
  sealed `RunEvent`，通过私有包装观察 `ModelClient.stream` 的 `MessageStop` 原因；
  每次只运行一个无工具的纯文本回合，Runner 自带 context policy 被禁用。取消会
  relay 到上游 `CancelToken` 并以 `ModelCancelled` 结束；错误、usage、长度上限、
  拒绝均有映射测试。`RunError` + `RunCompleted(error)` 只产生一个终止失败事件。
- `HarnessContextManager` 在 `src/harness` 内调用真实异步
  `ContextManager.compact`（包括可选 summarizer），使用
  `rawEstimate` / `estimate` / `noteRequest` / `noteUsage`。前后计数是本地估算；
  上游摘要作为 user 消息留在 `messages`，`summary` 保持 null。校准只接受
  provider-reported prompt 数；锚点是发出历史的 raw estimate，属于近似桥接，调用方
  需要在拿到报告 usage 后再次调用 `maybeCompress`。
- `HarnessPromptAssembler` 是从公共入口导出的 SLH 实现：稳定前缀字节不变、滚动
  摘要只在动态区、超预算抛 `StateError`。`SlhTokenEstimator` 是独立的确定性本地
  启发式，不伪装 tokenizer。`HarnessModelGateway` / `HarnessContextManager` 仍留在
  内部；第 4 步通过只收 SLH/Dart 配置的 provider gateway 暴露模型调用，第 5 步再
  暴露策略用的 ContextManager。**vendor 类型没有进入 contracts、domain、UI 或 app**。
- 24 个 adapter 测试全部用脚本化 `FakeModelClient` 或假上游输入，不发起真实 HTTP、
  请求。**没有**真实会话 UI、持久化、token 仪表盘；这些不因第 3 步 adapter 通过测试
  而已经存在。
- 真实 API 冲突的契约调整已获用户明确批准：`ContextManager.maybeCompress` 改为
  `Future<CompressionResult>`；同时补充 `FinishReason.refusal`。详见
  [ADR 0002](decisions/0002-async-compaction.md)。

### 第 4 步的范围说明

- 用户确认第 3 步后明确新范围：**模型接口只支持 OpenAI（首选 Responses API）与
  Anthropic 标准 API**；本地推理使用 Strata；用用户临时提供的云端兼容端点测试。
  详见 [ADR 0003](decisions/0003-provider-scope.md)。本地后端范围已按该 ADR 收口。
- 公共入口只新增 `OpenAiResponsesGateway` 与 `AnthropicGateway`（都实现
  `ModelGateway`，都提供 `close()`）。OpenAI 走
  `POST {baseUrl}/responses`，默认 `https://api.openai.com/v1`；Anthropic 走
  `POST {baseUrl}/v1/messages`，默认 `https://api.anthropic.com`，发送标准
  `anthropic-version` 头。两者复用 `agentic_harness 2.2.0` 的
  `OpenAiResponsesClient` / `AnthropicClient`，没有再写 SSE 解析器。
- 本地 Strata 不增加第三种 provider/协议：用 `OpenAiResponsesGateway` 的
  `baseUrl` 指向本地 Responses 兼容端点（文档示例
  `http://127.0.0.1:8080/v1`）；模型 ID、端口、可选 key 全部可配置。只有 loopback
  允许明文 HTTP，其他主机必须 HTTPS；本机没有安装/运行 Strata 或本地模型，因此
  Strata 实机冒烟未执行。
- 最小 CLI 是 `apps/slh_app/bin/slh_chat.dart`：`--provider` 只有 `openai` /
  `anthropic`，默认 `openai`；逐块写出 `ModelEvent` 文本，结束时显示
  provider-reported usage 或未知；支持单条 prompt、stdin 交互多轮与 Ctrl+C
  `CancelToken` 取消。它默认的稳定 system 指令只有
  `You are a helpful assistant.`（R1：只购买助手角色基线；`--system` 可替换，随时
  可回退），没有策略或工具提示。密钥只从环境变量/`--api-key-env` 读取；测试和文档
  中只有临时占位，真实测试 key 未写入仓库。
- provider 自动化测试在 `packages/slh_adapters/test/providers/`：10 个纯 Dart 用例，
  用 `MockClient.streaming` 构造标准 Responses / Anthropic SSE 与 401 错误，验证
  URL、请求头、请求体、流式文本、finish reason、usage、错误、loopback/key 规则，
  以及 `enableThinking` 的 reasoning 请求和非标准 `reasoning_text.delta` 规范化；
  不访问网络。adapter 总测试数 26 + 10 = 36（含真实 `SubagentTool` 与思考/工具事件
  映射的 harness 测试）。
- 真实冒烟仅使用用户临时提供、允许测试的云端口：先探测标准
  `GET /v1/models`、非流式 `POST /v1/responses`，再通过 CLI 走
  `--provider openai --model deepseek-v4.1-flash --base-url ...` 的流式 Responses，
  分别验证单条与两轮 stdin。usage 由后端报告；key 不出现在输出/文档/仓库。没有
  OpenAI 官方 `api.openai.com` live key，也没有 Anthropic live key，故两者官方
  端点未实测，不把兼容代理算作官方端点验证。
- 第 4 步后用户继续要求参考 DSH 做高密度 UI 并用云端实聊；已实现真实 Flutter
  多轮流式对话、可用 composer、新会话、取消、错误、真实预算/usage 卡和真实子代理卡。
  UI 配置仍通过环境变量（暂无设置页）；未做持久化、Keychain、完整策略/仪表盘。
- 用户在收尾阶段要求“本地一般只有一个会话、不开子代理；兼容云端要支持子代理及 UI
  显示”，并在冲突询问中选择本回复同时实现。据此修订 R5：仅云端可选前台有界
  子代理（ADR 0004）；本地 loopback 强制关闭；仍不做 handoff、后台子代理、MCP、
  其他工具或后台常驻 agent。
- 真实云端 UI 探针：模型 `deepseek-v4.1-flash`、用户临时兼容端点、4 轮 8 条消息、
  2 个真实子代理、2 次工具调用、4 段 provider thinking 与 1 个真实 Dart 代码围栏；
  右栏显示 provider-reported usage、累计平均 70.2 tok/s 与 2 个完成子代理。截图与
  具体数值见 `docs/ui-design.md` §15.1 / `docs/quality.md`。官方 OpenAI、Anthropic
  与本地 Strata 实机仍未 live 验证。

### 第 5 步进行中的实现说明（2026-12-20）

- **稳定前缀**：`HarnessPromptAssembler` 始终逐字节保留 system 前缀。R3 禁止关闭
  稳定前缀，因此它不是可关闭开关，UI 显示“固定启用”；不为满足“每项可开关”而做
  破坏契约的假开关。滚动摘要与工具输出截断是两项真正可开关、可调阈值的策略。
- **滚动摘要**：`ContextStrategyConfig`（domain）保存开关、触发阈值与最近保留条数；
  两个公共 gateway 提供 `createContextManager(...)`，内部用真实
  `HarnessContextManager` 构造返回公共 `ContextManager`。`ChatController` 在每轮
  assembler 前调用 `maybeCompress([...workingHistory,userMessage], priorUsage)`，
  成功完成后才把压缩后的工作历史（含真实摘要）提交为下一轮历史；UI 可见消息不改。
  provider-reported 的上一轮 prompt usage 会传入校准，本地零值仅作占位。
- **工具输出截断（R4）**：`ToolOutputTruncator` 在启用时去除 ANSI、行尾空白与多余
  空行，超出字符上限时保留头 65% / 尾 35% 并写入明确省略标记；关闭时逐字不变。
  云端 `delegate_task` 的 `SubagentTool` 用子类包装，在工具结果进入父请求前读取当前
  策略并截断（不修改上游源码）。
- **策略设置 UI**：右栏策略卡显示真实状态；滚动摘要/工具截断的 `Switch` 调
  `ChatController.updateStrategyConfig`；阈值、保留条数、字符上限在“调整阈值”
  对话框中编辑并应用。进行中的请求禁止修改；切换后下一次请求重建 ContextManager。
- **仪表盘**：`AssembledPrompt` 的本地总计拆分为稳定前缀、对话历史、滚动摘要、
  工具输出；`lastComposition` 由实际 prompt 与相同本地估算器计算。压缩卡展示
  `CompressionResult.beforeTokens → afterTokens` 和实际节省（仅本地估算、可为负时
  明确写“增加”）。未知/未组装显示“—”，不填假零。
- **默认**：`SLH_SUMMARY` 默认关闭；`SLH_TOOL_TRUNC` 在用户确认 3% 门槛且
  R4 通过 30/30 配对后默认开启（`SLH_TOOL_TRUNC=0` 可关闭）；
  `SLH_SUMMARY_THRESHOLD`、`SLH_SUMMARY_KEEP`、`SLH_TOOL_MAX_CHARS` 可配。不得在
  质量回归与用户批准门槛前把压缩默认打开或宣称质量不降。
- **窗口用足**：app bootstrap 的 `SLH_CONTEXT_WINDOW` 默认设为已测试模型显示的
  **1,000,000**（其他模型按实际最大窗口覆盖）；唯一扣除是本轮输出预留
  `SLH_MAX_OUTPUT_TOKENS=1024`，`availablePromptTokens=998,976`。滚动摘要阈值
  默认 **1.0**（UI 50–100%），不在 80% 提前压缩；摘要默认仍关闭。
- **门槛与结果**：用户已确认总体通过率允许下降 ≤3%、关键约束/路径/参数/格式
  零回退。v2（压力阈值）与 v3（正常阈值 0.50）真实试跑均显示摘要/组合不达门槛，
  摘要继续默认关闭；`docs/quality.md` §4 仍是硬要求。当前只证明策略真实接通、
  数字可复算、R4 截断通过配对，以及摘要在正常阈值下仍有原文忠实度回退。
- **首次真实试跑（2026-12-20，证据不足但有回退信号）**：新增
  `apps/slh_app/bin/slh_quality.dart` 与 5 任务语料，同模型对照四个 arm：run2
  baseline 5/5、truncation 5/5、summary 3/5（2 个硬回退，可能受 256 输出预算
  耗尽混淆）、combined 4/5；样本少于拟议 10 个、未获用户批准阈值/成本。
  原始报告保存于 `tool/quality_reports/`。结论：不满足零回退门槛，保持默认关闭；
  扩样/提高输出预算/复跑与用户确认门槛仍是第 5 步剩余工作。
- **按建议扩样复跑（2026-12-20，v2）**：10 个任务 × 4 arm × 3 重复，窗口 2048、
  maxOutputTokens 1024，主请求 33,577 tokens 未触及 30,000/重复上限。baseline
  30/30、truncation 30/30（0 硬回退）、summary 21/30（9 硬回退）、combined
  20/30（10 硬回退）；gate_not_met。失败为摘要阶段未产出可用摘要后触发上游
  stage-3 丢弃旧事实（有 TTFT、completion<1024，非预算耗尽）。已修复为
  fail-closed：开启摘要但无摘要且会丢消息时返回原历史，不提交破坏性压缩。
  summary/combined 仍默认关闭；用户确认 3% 总体下降门槛后，truncation 单独通过
  （0% 下降、0 硬回退）并已设为应用默认开启。报告：
  `tool/quality_reports/2026-12-20-v2-3x.json`。
- **正常阈值复跑（2026-12-20，v3 normal）**：新
  `tool/quality_corpus_normal.json`（10 任务，长历史英文扩写、阈值 0.50、保留 2、
  3 重复）baseline 30/30、truncation 30/30、summary 27/30（3 硬回退、下降 10%）、
  combined 27/30（3 硬回退、下降 10%）；按 3% 门槛 gate_not_met。失败为摘要后的
  精确原文/字段忠实度改写（`refresh_skew_seconds=45`→`45`、`patch production`→
  paraphrase、字段 `timeout`→`timeout_ms`）。摘要仍默认关闭，下一步改进摘要原文/
  格式忠实度后再复跑；报告 `tool/quality_reports/2026-12-20-normal-3x.json`。
- **保真摘要试跑（2026-12-20，normal-v2）**：adapter 包装摘要请求加入逐字保留原文
  的保真 system prompt；实际产出的摘要 4/4 通过，但多数长历史记录摘要变长后无法
  容纳并被 fail-closed 返回原历史（summary 仅 3/6、combined 1/6 实际应用）。runner
  gate 已补“策略必须实际应用”覆盖检查，重算 normal-v2 为 gate_not_met；摘要仍
  默认关闭，下一步需让保真摘要稳定在预算内再复跑。truncation 目标 6/6 实际生效且
  通过，继续默认开启。报告：`tool/quality_reports/2026-12-20-normal-v2-3x.json`。
- **阈值口径纠正**：30 条配对观察下 `floor(30×3%)=0`，因此 3% 与 0% 等价；一条
  失败=3.33%>3%。runner 已显式输出 `overallFailures`/`allowedOverallFailures`；
  hard constraint 仍零容忍。下一步若要给总体 3% 实际容错，需至少 34 条配对观察
  （建议 ≥100 个更独立任务）或由用户指定允许的整数失败数。
- **保真摘要 320 输出上限（2026-12-20，normal-v3）**：摘要实际应用覆盖提升到
  summary 4/6、combined 4/6（仍不足）；baseline 30/30、truncation 30/30、
  summary 29/30（1 硬回退、下降 3.33% >3%）、combined 30/30；gate_not_met。
  摘要仍默认关闭；下一步改进摘要提示/预算控制与重复覆盖，不能靠放宽阈值。
  报告：`tool/quality_reports/2026-12-20-normal-v3-3x.json`。
- **256 极限压缩负结果（2026-12-20，normal-v4）**：summary 28/30（2 硬回退、
  下降 6.67%、应用 2/6）、combined 28/30（应用 3/6），比 v3 更差；已回退 v3
  提示/320 上限，摘要仍默认关闭。报告：
  `tool/quality_reports/2026-12-20-normal-v4-3x.json`。
- **确定性原文 digest（2026-12-20，normal-v5）**：摘要模型沿用 v3 保真提示、上限
  256，并在摘要流末尾追加本地抽取的路径/参数赋值/错误码/禁止项/JSON 原文 digest；
  summary 29/30、combined 29/30，应用覆盖均 **6/6**，仅剩最终回答把精确值写成
  数字的问题；gate_not_met（1 失败 > 3% 等效允许 0 失败）。
- **回答保真提醒（2026-12-20，normal-v6）**：在摘要消息后追加“精确值必须按字符串
  逐字复制、不能去掉前缀或转数字”。同 normal 语料：baseline 29/30（自身一次波动）、
  truncation 30/30、summary 30/30、combined 30/30；三 arm 硬回退 0、摘要应用 6/6、
  工具截断应用 6/6；按 30 条观察允许 0 失败，gate **gate_met**。报告
  `tool/quality_reports/2026-12-20-normal-v6-3x.json`；一次运行且无 seed，统计上
  不宣称绝对稳定。滚动摘要仍默认关闭，等用户看结果后确认是否启用。

## 3. 原 MVP 中不在五步清单里的项目

这些是原始指令的 MVP 或纪律要求，但不能擅自塞进当前步骤或当作已经完成。五步完成后
或与某一步天然相关时，由用户确认落点和顺序：

- 用 drift 持久化会话、历史和配置（属于 MVP）。
- 本地推理运行时已明确为 Strata，并已通过 OpenAI Responses 兼容端点作为第 4 步的
  接入目标；不再保留其他本地后端或 provider 的角色。
- `flutter_secure_storage` 保存 API Key；密钥不进 drift 或日志。
- GitHub Actions 多目标构建/打包：Windows、macOS、Ubuntu、Android、iOS，以及后续
  支持的 HarmonyOS；不用为 Web 建目标。
- 压缩质量回归语料的来源、门槛和运行方式（必须随第 5 步策略落地，不能省）。
- 工具调用透明化、确认和撤销（UI 原则与 v1 能力边界需在工具进入前明确）。
- 深色主题、富文本/代码高亮等视觉增强：只有进入范围才加依赖，当前不做。

第 1 步没有替用户决定这些项的优先级。

## 4. 已确认的平台范围

用户于 2026-12-19 明确，项目名称为 **Super Light Harness（SLH）**，支持矩阵为：

| 类别 | 平台 | 支持要求 |
| --- | --- | --- |
| 桌面 | Windows | Windows 10/11 |
| 桌面 | macOS | macOS 27+，仅 Apple Silicon（M 系列） |
| 桌面 | Ubuntu | Ubuntu 26.04+ |
| 移动 | Android | 支持目标，最低版本待定 |
| 移动 | iOS | 支持目标，最低版本待定 |
| 移动 | HarmonyOS（鸿蒙） | 计划后续支持；启动时间、接入方式和最低版本后续再定 |
| Web | — | **不支持**；不生成 Web 平台壳，不作为兼容或发布目标 |

第 1 步已生成 Windows、macOS、`linux`（对应 Ubuntu）、Android、iOS 五个平台壳，
并移除了 Web 平台壳与元数据。HarmonyOS 尚未生成平台壳或引入工具链。macOS 27+ /
M 系列、Ubuntu 26.04+ 等版本与架构约束目前写入文档及打包要求，除移除 Web 外未在
第 1 步改动平台的构建配置；应随对应打包步骤落实并验证。

## 5. 待用户确认

1. **第 5 步完成确认**：用户已批准总体通过率下降 ≤3%、关键约束零回退；normal-v6
   summary/combined 均 30/30、覆盖 6/6、硬回退 0，gate_met，用户已确认启用摘要。
   app bootstrap 现默认开启滚动摘要与工具输出截断；低层构造仍安全默认关闭。
   一次运行/无 seed 的统计限制已记录，若要更高置信度可追加重复试验，不阻塞本步。
2. **应用标识**：`dev.slh.slh_app` / `dev.slh.slhApp` 是 Flutter 生成时的占位；上架
   前需要正式组织标识、应用图标和发布渠道。产品名称已是 Super Light Harness，平台
   壳默认文件名仍是 `slh_app`。
3. **剩余 MVP 项的顺序**：drift 持久化、密钥存储、CI 打包、根质量语料分别在何时做。
4. **压缩质量语料与运行方式**：云端 v6/r2 与本地 B transfer 四 arm×3重复均
   gate_met；A/B 对照见质量报告。本地摘要默认启用仍待用户确认；原则上的硬约束
   不放宽，更多中文/长上下文/独立样本验证待排期。
5. **HarmonyOS 落点**：用户已确认“可以晚点支持”；具体启动步骤、最低版本和所用
   Flutter/HarmonyOS 工具链在启动前单独确认，不提前引入。
6. **后台任务列表**：第 1 步已加入“后台任务”空态卡（`尚无任务 / 待接入`，见
   [docs/ui-design.md](ui-design.md) §9.1），并确认它不是新的后台常驻 agent。
   真实任务执行器、调度、取消/重试、并发、重启/退出语义与所需 adapter/工具层
   尚未排入五步；用户已将其纳入可插拔未来能力候选（见 §7），需确认步骤/设计后
   实现，当前不要提前启用 `agentic_harness` 后台任务或加假开关。
7. **第一阶段本地模型信息（B）**：用户已提供接口、模型 ID、窗口/输出、reasoning
   映射与凭据环境变量名（密钥值不入库）；2026-12-20 已通过真实 gateway baseline
   冒烟与 cloud_strong transfer 四 arm×3重复（均 gate_met）；本地摘要默认启用待
   用户确认。见
   [local-qwen4-35b-a3b-strata.md](config/models/local-qwen4-35b-a3b-strata.md)。

## 6. 第一阶段：二模型能力档案与 A/B 验证（A/B 各自 gate_met，本地默认待确认）

用户 2026-12-20 指示：先集中验证两个模型，A=云端 `deepseek-v4.1-flash`，B=本地
`qwen4-35B-A3B`（Strata 推）；模型提示词/能力需区分，A/B 可切换对照；全部工作
要求落盘文档。本阶段不是把未经验证的云端提示直接下发给本地模型。

| 文档 | 作用 |
| --- | --- |
| [docs/tasks/model-capability-profiles.md](tasks/model-capability-profiles.md) | 思考、假设、分层设计、工作分解、验收与风险 |
| [docs/config/README.md](config/README.md) | 配置文档系统规则、固定字段、秘密边界与切换命令 |
| [cloud-deepseek-v4.1-flash.md](config/models/cloud-deepseek-v4.1-flash.md) | A 云端配置卡（已保存，normal-v6 证据） |
| [local-qwen4-35b-a3b-strata.md](config/models/local-qwen4-35b-a3b-strata.md) | B 本地配置卡（`testing`：接口/baseline冒烟通过，cloud_strong transfer 四 arm×3重复 gate_met；默认待确认） |
| [ab-testing.md](config/ab-testing.md) | 模型 A/B、提示档 transfer、报告命名与独立 gate 协议 |
| [reference-foundations.md](reference-foundations.md) | 参考地基：运行时 `agentic_harness` 与外部设计参考 `flutter_agent_harness` 并列 |
| [references/flutter-agent-harness.md](references/flutter-agent-harness.md) | 参考仓库快照、许可/边界、压缩触发/提示资产/来源安全启示 |

当前状态：

- **文档阶段完成**：配置系统、云端配置卡、本地占位卡、A/B 协议与任务分析已落盘；
- **代码未进入 profile 分档实现**：当前 `_PreservingSummaryModelClient`/bootstrap
  仍是全局保真实现与云端确认后的默认（bootstrap 默认摘要/截断开启）；配置卡定义
  `cloud_strong`/`local_small` 是目标档位，不假称已按模型运行；
- **本地 B 已接入、transfer 质量门通过、默认待确认**：用户 2026-12-20 提供 `$SLH_STRATA_BASE_URL`
  OpenAI Responses、模型 `qwen4-35b-a3b-ud-iq4_xs`、窗口262144、模型 maxTokens65536、
  reasoning max→xhigh、`STRATA_API_KEY`；真实 SLH gateway baseline 冒烟10/10通过；
  `cloud_strong` transfer 四 arm×3重复均30/30、硬回退0、应用6/6、gate_met
  （`phase1-B-qwen4-35b-a3b-transfer-2026-12-20.json`）。A/B 对照记录见
  `tool/quality_reports/phase1-AB-summary-2026-12-20.md`：A/B 各自 gate_met，B 延迟
  明显更高（描述性）。本地摘要默认仍待用户确认；确认前仍需显式 `SLH_SUMMARY=0`，
  当前 bootstrap 全局默认不按 profile 分支；私有LAN明文HTTP需
  `SLH_ALLOW_PRIVATE_HTTP=1` 显式opt-in；更大语料/中文/长上下文仍待测；
- **A 端稳定性复测（2026-12-20）**：同代码/同 normal v2026-12-20.3/同条件第二轮，
  `phase1-A-deepseek-v4.1-flash-2026-12-20-r2.json` 四 arm 均 30/30、硬回退 0、
  摘要/截断应用 6/6、gate_met，主请求 36,916 tokens；两轮 gate_met（v6 与 r2），
  仍属无 seed 有限重复，不宣称统计确定，不替代本地 B 验证。
- **下一步**：用户确认本地摘要默认（B transfer 已 gate_met）；之后更新 profile 默认
  文档/（必要时）运行时按 profile 分支，再按目标架构进入已确认的下一阶段。更大
  语料、多语言、长上下文/默认1.0阈值与更多重复稳定性仍需后续验证。

完成判据、待用户输入与回滚见任务文档 §8–§10 及各配置卡。

## 7. 插拔扩展能力候选（用户 2026-12-20 指示；仅设计，未排期）

用户明确把 **MCP、ACP、多 agent、后台任务、长期 memory、轨迹系统** 纳入考虑，
要求插拔式、开关丰富、功能丰富但短小高效，不能把所有说明常驻塞进提示词。
完整提案见 [docs/tasks/pluggable-capabilities.md](tasks/pluggable-capabilities.md)：

- 统一原则：每个能力是可选 capability（manifest/版本/权限/scope/作为插件安装卸载），
  默认关闭；关闭时零 prompt、零工具 schema、零后台活动；按需发现/加载/授权；
  每能力有 `maxPromptTokens` / `maxToolSchemaTokens` / 调用/并发/输出预算；开关分
  全局/profile/会话/任务四级且真实可观察；不把扩展内容写进稳定 system 前缀；
- MCP connector、ACP（已确认 = **Agent Communication Protocol**）协议 adapter
  （规范版本/A2A 迁移路线仍待确认）、可选多 agent
  编排、后台任务执行器、可替换长期 memory、本地优先轨迹/观测分别登记了边界、
  安全/privacy、先决条件和待确认问题；
- 建议排期（未确认）：先做能力开关/预算宿主骨架与本地轨迹，再长期 memory、
  MCP、后台任务、多 agent、ACP；每项单独确认步骤、任务/ADR、质量与开关；
- 当前五步与第一阶段两模型验证范围不变：不新增依赖、不建存储/假 UI、不启用任何
  上述扩展，也不往现有保真摘要/系统提示塞这些能力的通用说明。

## 8. 需求基线与整体目标架构（2026-12-20 文档已落盘）

- [docs/requirements-baseline.md](requirements-baseline.md)：把用户到目前为止的总宗旨
  （效率、效能、快速、节省）、产品边界、第 1–5 步实现/质量事实、第一阶段两模型
  验证、六类未来可插拔能力、质量/安全/开放决定收束为需求总账。
- [docs/target-architecture.md](target-architecture.md)：未来整体架构设计——薄内核 +
  可插拔外环；Model Profile Registry、Prompt Registry/Composer、Context & Budget
  Engine、Capability Host、gateway/协议边界、数据/配置/密钥平面、UI 开关、端到端
  回合流水线、安全/质量指标、参考取舍、P0–P9 建议路线与待确认项。
- 核心总宗旨已写入 [docs/design-principles.md](design-principles.md) §0：**效率、效能、
  快速、节省**为最高总目标；效能/安全是硬底线，效率/快速/节省是持续优化目标，
  不能用质量换 token 或靠常驻功能膨胀提示词。
- 这两份文档是需求/设计基线，不代表新代码或新能力已实现；后续实现仍按本路线图
  逐项确认，先文档/ADR/质量门。

### 8.1 用户夜间自动目标：P2 安全窄版本（2026-12-20 进行中）

- 用户授权自动执行并给定边界：runtime model profile（`SLH_PROFILE` +
  `apps/slh_app/assets/model_profiles.json`）、版本化提示资产
  `cloud_strong.v1`、capability manifest/开关层级/预算账本纯 domain 骨架；
  本地 Qwen 摘要默认开启已获批准；云端真实回归总上限 150k tokens（本轮未调用）；
  可自动 commit，**push/tag 必须等用户明确指令**（写入 design-principles/AGENTS）。
- 当前进展/验证记录见 `docs/quality.md` §4.15；配置用法与覆盖优先级见
  `docs/config/README.md`。未安装 MCP/ACP/后台/多 agent/记忆/轨迹能力，无假 UI
  开关、无新增外部依赖；未作新的质量回归结论。

## 9. 变更本页的规则

- 开始某步时把状态改为“进行中”；完成验证后改为“已完成，待确认”；只有用户明确确认
  才进入下一步。
- 未验证的平台与能力保留为未验证，不用其他平台的构建结果替代。
- 路线变化时同步 README、相关规范/ADR 与 `AGENTS.md`，不要只改这张表。
