# 质量与验证

> 原则：只把真的运行过、且针对当前代码的检查写成“已验证”。设计中的门槛会明确
> 标注为尚未实现，不能拿计划代替证据。

## 1. 当前已经存在的自动检查

除特别说明外，从仓库根运行：

```bash
# 仅检查格式，不修改文件
dart format --output=none --set-exit-if-changed apps/slh_app/lib apps/slh_app/bin apps/slh_app/test packages tool

# 导入防火墙；扫描各工作区的 lib/**/*.dart
dart run tool/check_architecture.dart

# 全工作区静态分析（严格类型推断）
flutter analyze

# 纯 Dart 包用 dart test
(cd packages/slh_domain && dart test)
(cd packages/slh_contracts && dart test)
(cd packages/slh_adapters && dart test)

# Flutter 包从自己的目录运行，material_ui 的着色器资源才在测试资产包中
(cd packages/slh_ui && flutter test)
(cd apps/slh_app && flutter test)
```

当前测试覆盖：

- `workspace_shell_test.dart`：1440×900 时三栏同时存在、显示“Super Light”且没有
  底部导航；360×720 时通过底部导航在会话、对话、上下文三个面板间切换；1199×900
  时低于桌面断点、使用底部导航单面板切换；1200×520 的短窗口下三栏仍存在、三块
  面板都有滚动容器且无溢出异常；主题按钮在宽屏恰好一个、在手机三个面板都可到达，
  点击能在 `SlhColors.light`（Iris）与 `SlhColors.dark`（Midnight Iris）之间往返，
  同步切换 `ThemeData.brightness`、主题扩展与 `scaffoldBackgroundColor`；宽屏与手机
  上下文面板均出现“后台任务”卡片的“尚无任务 / 还没有后台任务 / 待接入”诚实空态。
- `app_smoke_test.dart`：真实 `main()` 能挂载 `ProviderScope` 与工作区壳；
  `chat_bootstrap_test.dart`：2 个用例验证策略默认关闭及环境变量阈值解析。
- `packages/slh_domain/test/`：10 个测试文件、34 个纯 Dart 用例，覆盖 `TokenCount`
  来源与相等性、`Budget` 可用额度与非法输入、`Usage` 缓存来源、`Message` 与
  `SessionState` 不可变/唯一 id、`AssembledPrompt` 的 R3 前缀稳定与本地计数、
  `CompressionResult` 的本地 before/after、sealed `ModelEvent` 穷尽匹配与终止语义、
  `CancelToken` 的幂等取消/监听，以及 `ModelSubagentStarted/Progress/Finished` 与
  `ModelThinkingDelta` / `ModelToolCallStarted` / `ModelToolCallFinished` 的
  关闭集合、相等性与非终止语义；`context_strategy_config_test.dart` 覆盖默认关闭、
  `copyWith`/值相等与非法阈值限制。
- `packages/slh_contracts/test/contracts_test.dart`：2 个纯 Dart 用例，用测试内 Fake
  证明三个接口可由领域类型组合实现，并验证已取消 token 终止事件；没有生产 adapter。
- `packages/slh_adapters/test/harness/`：4 个测试文件、29 个纯 Dart adapter 用例，给
  真实 `agentic_harness 2.2.0` 的 `Runner.run` / `AgentRun.events` / sealed
  `RunEvent` / `ModelClient.stream` / `ContextManager.compact` 注入脚本化
  `FakeModelClient`，覆盖：请求到 `ModelRequest` 的映射、文本增量和唯一终止事件、
  `stop` / `length` / `refusal`、provider-reported usage 与 `reportsUsage: false`
  的 null、缓存计数不伪造、`RunError` 与可重试错误、预取消和进行中取消、非法 prompt
  不触达模型；上游三阶段压缩、阈值以下/禁用不变、provider-reported 校准与本地
  估算不校准、summarizer 透传、摘要消息的 id 冲突处理、tool 角色显式拒绝；以及
  本地 token 启发式与稳定前缀/摘要分隔、超预算失败；以及 `enableSubagents:true`
  时通过真实上游 `SubagentTool` 的父/子/收尾三次 `FakeModelClient` 调用，验证
  `delegate_task` 工具声明、子代理新上下文、`ModelSubagent*`、`ModelToolCallStarted/
  Finished` 事件与 total usage；`ThinkingDelta` 映射为独立的 `ModelThinkingDelta`
  且不进入可见文本；仅 `enableThinking:true` 时请求设置 `thinking.enabled`；
  真实 `SubagentTool` 的长结果按动态 R4 policy 截断后进入父请求，关闭时原样返回。
  没有真实 HTTP。
- `packages/slh_adapters/test/providers/`：1 个测试文件、11 个纯 Dart 用例，用
  `MockClient.streaming` 构造标准 OpenAI Responses SSE、Anthropic Messages SSE 与
  401 JSON，通过公共 gateway 验证默认/自定义 API root、HTTPS 与非 loopback 限制、
  Authorization / x-api-key / anthropic-version 请求头、请求体 model / instructions
  / budget、流式文本、finish reason、provider-reported usage、HTTP 错误映射、key
  不进入错误消息，以及无 key 的 loopback Strata 兼容端点；`enableThinking` 时请求
  `reasoning: {summary: auto}`，并把非标准 `response.reasoning_text.delta` 的 HTTP
  SSE 帧规范为标准 summary（映射到 `ModelThinkingDelta`）；公共
  `createContextManager` 的禁用/未超阈值策略不调用网络且历史原样。没有真实网络。
- `packages/slh_adapters/test/strategies/tool_output_truncator_test.dart`：4 个用例：
  关闭逐字不变、启用去 ANSI/尾空白/多余空行、超限头尾保留且小于等于
  `maxCharacters`、低于上限只清洗不写截断标记，并验证本地 token 估算下降。
- `packages/slh_ui/test/chat_controller_test.dart`：9 个纯 Dart/Riverpod 状态用例：
  真实流式文本→完成提交→下一轮历史复用、失败不入历史、prompt 组装失败不调用
  gateway、取消、子代理生命周期/真实 usage、新会话清空，以及受控时钟下的实时估算
  速度、累计平均（provider-reported completion ÷ elapsed）、首 token 与总耗时，
  以及真实 `thinking` / `toolCalls` 与可见文本、状态、细节分离；第 5 步覆盖压缩在
  assembler 前执行、压缩历史成功后提交、上一轮 provider usage 传入校准、配置变化
  重建 manager、真实分项构成与压缩统计。`chat_ui_test.dart`：6 个
  widget 用例，驱动 `SlhApp` 的 composer 输入/发送/停止/新会话，验证流式文本、
  provider-reported usage 卡、子代理卡、取消/失败展示、实时/累计速度卡与 composer
  实时速度、每轮脚注端到端耗时+平均 tok/s、右栏卡片固定顺序（预算→速度→子代理→
  用量→构成→策略→后台任务）与右栏滚动溢出（固定标题、常驻滚动条）、DSH 式时间线
  四个 leading icon 的 x 坐标一致（用户/思考/工具/回答对齐）、思考与工具
  默认折叠单行并点击展开（含流式更新与结果刷新）、Markdown 标题/列表/代码块与多色
  语法高亮实际渲染（Dart 代码块包含 ≥4 种颜色）、Composer 输入区与系统状态行之间的
  `composer-divider` 存在；`code_highlighter_test.dart`：2 个
  高亮引擎用例（194 个 grammar 注册、Dart/Python 语法分类、非 Dart 与未知语言兜底、
  源码字符逐字保持）。`workspace_shell_test.dart`：原有 5 个响应式/主题用例，适配新壳；
  `chat_ui_test.dart` 第 6 例覆盖策略开关、阈值对话框、应用回调与上下文构成卡。
- 第 1 步曾用 Flutter 测试渲染器生成六张空态壳快照（`workspace-*.png`），作为历史
  文件保留。当前以 2026-12-19 真实云端对话的六张 3840×2160 截图为准：
  `docs/assets/chat-live-pc-16x9-light-top.png`、`...-light-bottom.png`、
  `...-dark-top.png`、`...-dark-bottom.png`、`...-light-context-bottom.png`、
  `...-light-expanded.png`。它们来自 UI 控制器真实完成的 4 个回合、8 条消息、
  2 个子代理、2 次真实工具调用与 4 段 provider thinking（334/199/1739/510 字符），
  最后轮截图可见 prompt 1,263 / completion 196 /
  cache 896、累计 prompt 5,185 / completion 1,774、4/4 已回报、子代理 2 个运行中 0、
  累计平均 70.2 tok/s、最近首 token 1.4s / 总耗时 1.7s、该轮脚注平均 115.0 tok/s。
  顶部截图与底部截图展示不同滚动位置，
  证明线程内容超过一个视口。不是其他平台的像素级 golden 承诺；无真实窗口/真机交互
  式走查，截图由 Flutter 测试渲染器加载本机中文字体与 Material Icons 渲染。
  六张图拍摄于第 5 步策略 UI 接入前，图中旧“待接入”策略占位不代表 v1.10 当前
  状态；第 5 步自动测试与 README 文字是当前策略/仪表盘行为的依据。

第 1–3 步的自动测试不涉及真实网络；第 4 步的标准自动测试同样只用 `MockClient` /
`FakeModelClient`，不访问外网。另做了显式的手动云端兼容端点冒烟（CLI 与 UI 探针），
记录见本节末尾；它们不代表 OpenAI 官方端点、Anthropic 官方端点或本地 Strata 实机
已经验证。自动测试里的计数是明确标注的本地估算或 fixture 的 provider-reported 值；
没有迁移或真实压缩质量测试。

### 平台验证边界

- 已确认的目标：桌面为 Windows 10/11、macOS 27+（仅 Apple Silicon / M 系列）、
  Ubuntu 26.04+；移动为 Android、iOS，以及后续支持的 HarmonyOS。Web 不支持。
- 第 1 步生成 `windows/`、`macos/`、`linux/`（只面向 Ubuntu 26.04+）、`android/`、
  `ios/` 五个平台壳；`web/`、对应 `.metadata` 迁移项和分析排除项已移除，不保留
  Web 目标或兼容验证。
- 自动化测试和静态分析在当前 Windows 10 22H2 主机上执行；Windows 构建验证记录在
  文末。Windows 11 未在本机验证。
- macOS 27+ / M 系列、Ubuntu 26.04+、iOS 的构建需要对应主机与工具链；本机不能
  诚实声称已验证。Android SDK 虽然已安装，但其构建验证只在真实运行后记入文末；
  未运行前保持“仅生成、未构建验证”。
- HarmonyOS 按用户决定晚点支持：当前没有平台壳、工具链或构建目标，也不能把
  Android 或 Flutter 默认的 Linux 构建当作 HarmonyOS 验证。
- 版本和架构基线（macOS 27+ / M 系列、Ubuntu 26.04+ 等）第 1 步只写入支持政策与
  文档，尚未在平台构建配置/CI 中强制执行；对应打包步骤必须落实并测试。

## 2. 分层验证策略

这些是持续采用的验证面；当前已经落地的检查见第 1 节与第 7 节。

### 领域与 contracts

- 用纯 Dart 测试固定值对象的相等性、不可变性、边界值和非法输入。
- 三个接口的契约测试描述输入/输出、取消、错误和流结束语义；只要实现同一接口，就
  应通过同一组共享契约测试。不要为每个 adapter 重写一套不同的期望。
- `TokenCount` 必须能表达估算值/来源与用途，不能只比较一个无语义的整数。
- 测试中不出现 `agentic_harness` 类型；contracts/domain 的测试本身也不依赖它。

### Adapter

- 第 3 步已对照实际安装的 `agentic_harness 2.2.0` 源码和导出 API 编写适配器并锁定
  精确版本；测试使用真实上游类型，不凭 README 猜测构造器、事件字段或错误类型。
- `HarnessModelGateway` 的测试覆盖被映射的 `TextDelta`、`UsageUpdated`、`RunError`、
  `RunCompleted`，以及上游 `ThinkingDelta` 不进入可见正文。其它与本轮单文本回合
  无关的事件按 `default` 忽略；没有通过启用工具/后台任务来制造这些事件。取消在
  调用前和进行中都有测试；`RunError` + `RunCompleted(error)` 只产生一个终止失败。
- 云端子代理：启用 `enableSubagents` 时用真实 `SubagentTool` + `FakeModelClient`
  造出父工具调用、子代理独立上下文和收尾调用；断言只声明 `delegate_task`、子代理
  新上下文、`ModelSubagent*` 事件与 total usage。UI 状态测试只从这些事件生成
  子代理卡；本地 loopback 连接的测试断言“本地关闭”与无子代理能力。
- `HarnessContextManager` 的测试调用真实上游 `compact`，覆盖阈值以下/禁用不变、
  三阶段压缩、summary 通过 vendor `ModelClient` 注入、摘要消息 id 冲突和
  provider-reported usage 校准；本地估算不进入校准。
- 所有上游类型留在 `src/harness/` 与其 adapter 测试夹具中；标准测试不访问外网。
- 第 4 步的公共 gateway 测试只做 `MockClient.streaming` 注入，覆盖标准 Responses /
  Anthropic SSE、401 JSON、URL、认证头、请求体与 usage；分片/UTF-8 边界沿用
  `agentic_harness 2.2.0` 的 provider client（未修改）。
- 标准测试不访问外网、不启动本机 Strata；真实端点冒烟只在显式的手动集成任务里记录
  模型名、可用时的版本、参数、时间和结果摘要，不作为可重复的单元测试。密钥不写进
  记录或仓库。

### UI 与组装

- 宽屏/窄屏 widget 测试要覆盖三栏、切换、文本缩放和窄高度滚动；新增面板也要进
  三栏与窄屏导航，不允许漏掉入口。
- 流式显示用可控 Fake `ModelGateway` 驱动，测试首 token 前、增量块、完成、取消和
  错误；不在 widget 测试里 sleep 等待真实模型。
- 主题和视觉改动要检查实际渲染，不能只因为 analyzer 通过就宣布 UI 完成。

## 3. Token 数据的验证规则

实现 Token 仪表盘时必须能回答每个数字从哪里来：

| 显示项 | 可接受来源 | 必需的区分 |
| --- | --- | --- |
| 本轮 prompt | 后端 tokenizer/usage 回报，或 SLH 自己的 `TokenCount` | `provider-reported` 与 `locally-estimated` 必须可区分；校验不一致时两者都保留，不静默覆盖 |
| 上下文上限 | 用户配置的模型窗口/预算设置 | 与“目前实际使用量”分开显示 |
| 压缩省下的 token | 同一轮、同一输入在策略执行前的计数减去执行后的计数 | 基线、执行了哪些策略、开关状态可复算；不能把未启用策略的假想收益算进去 |
| 缓存命中 | 后端 usage 明确返回的缓存命中计数/比例 | 后端不返回就显示未知；不能凭“前缀稳定”宣称命中 |
| 上下文构成 | 各块文本的对应计数 | 分块总和与总量允许因四舍五入不同，但要说明；未知块不记作 0 |

测试要覆盖：没有用量时的未知态、策略关闭、单个策略开启、策略叠加、压缩后再多轮、
后端 usage 校准前后，以及保存/重开后恢复同一可复算数据。UI 上任何计算都不得把
粗估包装成精确值。

## 4. 压缩与精简的质量回归

这是 `docs/design-principles.md` 的 R1/R2/R6 的验收方式，必须随第 5 步策略一起落地。
在回归结果和批准门槛存在之前，压缩策略不得默认启用，也不得宣称“质量不降”。

### 4.1 固定实验条件

- 同一批任务、同一模型与量化版本、同一上下文窗口、同一采样参数和种子策略；若引擎
  不支持种子，就记录并增加重复次数，不能假装确定。
- 运行前固定策略关闭（基线）和开启（实验）的唯一差异。一次只多打开一个策略，再做
  组合验证；不要同时改提示词、截断长度和模型。
- 把任务语料、评分 rubric、模型/引擎版本、开关与阈值版本化保存。用户数据必须脱敏；
  真实私有文件不得直接进公共仓库。
- 每项记录：是否完成、关键约束是否保持、格式是否正确、引用路径/参数是否正确、
  总 token、首 token 延迟与总耗时、被迫重试/人工接管次数、失败样例。

### 4.2 任务集的最小覆盖

- 稳定短对话：用于确认稳定前缀保持、没有无故压缩。
- 长历史：需要滚动摘要才能留在预算内的多轮任务。
- 大工具输出：包含路径、关键报错、参数和格式约束，用来检查截断是否伤到承重信息。
- 指令约束：输出格式、禁止项、文件定位等不可丢的约束。
- 至少一个“没有省钱但必须保留质量”的反例，防止为了节省比例删掉必要内容。

不要只收集会变好的样例。语料过小或只测 token 数字不算通过质量回归。

### 4.3 放行与回滚

1. 先记录策略关闭时的基线通过率和硬约束保持率。
2. 同一批任务跑开启版本，逐项比较原始结果，不只比平均值。
3. 放行门槛：**关键约束、路径/参数/格式正确性不得回退**；总体任务通过率的允许下降
   阈值必须在看结果前确定并经用户确认。没有预先门槛或没有足够样本时，结论只能是
   “证据不足”，默认保持关闭。
4. 如果通过率下降超过已批准阈值、出现承重信息丢失，或收益不能覆盖额外延迟，回滚
   策略默认值并保留报告与失败样例。
5. 报告结论、限制和可复现命令。失败也记录，不删掉不好看的运行结果。

具体阈值、语料位置和自动运行方式在第 5 步前确定；本文件不编造尚未测得的数字。

#### 4.3.1 百分比阈值在离散观察上的口径（2026-12-20 纠正）

- 总体通过率按配对观察计（任务×重复）；允许的总体失败数必须取整数：
  `allowedOverallFailures = floor(pairedTasks × maxPassRateDropPercent / 100)`。
  当前 `pairedTasks=30`、阈值 3% 时 `floor(30×0.03)=0`，所以 **3% 与 0% 在当前
  样本量下等价**：一条失败即 3.33% 已超过 3%。runner 的 gate 输出现在显式记录
  `overallFailures` 与 `allowedOverallFailures`，不再只比较浮点百分比。
- hard regression 始终零容忍：路径、参数、字段名、格式、错误码或禁止项丢失，
  即使总体失败数在允许范围内也不得放行。v3 的 1 条失败正是丢失硬约束，因此
  不能被 3% 的总体容错“吸收”。
- 要让 3% 成为有实际意义的总体容错，至少需要 34 条配对观察才能允许 1 条总体失败
  （`floor(N×0.03)≥1`），更稳妥的是 ≥100 条独立观察；同一任务的重复运行彼此相关，
  不能当作独立的 30 个任务。可由用户确认扩大样本，或直接指定允许的整数失败数；
  不要为了提高通过率放宽硬约束。

### 4.4 2026-12-20 首次真实试跑（不构成放行）

- 语料：`tool/quality_corpus.json` v2026-12-20.1，5 个任务覆盖稳定短对话、指令约束、
  长历史、大工具输出和无节省反例；同一模型 `deepseek-v4.1-flash` 上对照
  `baseline/summary/truncation/combined`。runner 与原始报告见
  `apps/slh_app/bin/slh_quality.dart`、`tool/quality_reports/`（README 说明了
  两次运行与原始失败样例）。
- 第一次（既有 conditions 1024 窗口、0.55 阈值）发现语料本身的问题：baseline 的
  大工具输出任务 prompt 883 > 768 无法组装；长历史上游估算 223 tokens 没有过
  阈值，summary arm 实际未触发压缩。保留为校准失败样例；把窗口调到 1536、阈值
  调到 0.17 后重跑。
- run2：baseline **5/5**；truncation **5/5**（0 硬回退）；summary **3/5**
  （2 个硬回退；两例响应无文本、TTFT 为空、completion=256 触达 maxOutputTokens，
  所以当前不能区分“摘要丢失承重事实”还是“输出预算被隐藏推理耗尽”）；combined
  **4/5**（1 个硬回退）。逐项与原始回答在报告里。
- 判定：回退信号存在，**不满足拟议的零回退门槛**；且只有 5 个任务，小于语料的
  拟议最少 10 个，没有用户批准的门槛/成本预算，没有重复试验/采样种子。结论是
  **证据不足且存在回退信号，两项压缩保持默认关闭**；不宣称压缩质量合格。
- 下一步（继续第 5 步）：扩大脱敏语料到 ≥10 个任务、提高 `maxOutputTokens`
  排除预算耗尽混淆、同批重复运行并逐项复核；用户在看到新结果前确认允许的通过率
  下降阈值、样本量和成本预算。达标并获确认前不改默认开关。

### 4.5 按建议扩样复跑（2026-12-20，v2；仍未过门槛）

- 依据用户“按你的建议继续推进”：语料扩为 10 个任务（每类 2 个），窗口 2048、
  `maxOutputTokens=1024`（排除上轮输出预算耗尽混淆）、摘要压力阈值 0.17、保留
  2 条、每重复主请求 token 上限 30000、重复 3 次；报告
  `tool/quality_reports/2026-12-20-v2-3x.json`（corpus v2026-12-20.2）。
  实际主请求 33,577 tokens，未触发预算停止；摘要/子调用 usage 不在该计数内。
- 结果（3 重复 × 10 任务 = 每 arm 30 个配对）：baseline **30/30**；
  truncation **30/30**（0 硬回退）；summary **21/30**（9 硬回退、下降 30%）；
  combined **20/30**（10 硬回退、下降 33.33%）；gate **gate_not_met**。
- 失败归因：这些失败并非预算耗尽——响应有 TTFT、completion <1024；压缩确实触发，
  但结果没有摘要消息、消息数从 7/2 降为 1，旧事实被上游 stage-3 丢弃，模型只能
  输出 `null` 字段。0.17 是低于 UI 最小 50% 的压力阈值，用于让小语料强制触发；
  它不代表正常 UI 阈值，但也暴露了必须修复的静默丢事实回退路径。
- 安全修复：`HarnessContextManager` 在请求摘要但结果无摘要且会减少消息时返回
  原历史、`wasCompressed=false`（fail-closed）；宁可由 assembler 报超预算，也不
  提交丢掉旧事实的“压缩”。新增 adapter 用例锁定。
- 用户确认门槛：**关键约束/路径/参数/格式零回退，总体通过率下降最多 3%**
  （2026-12-20；语料 `maxPassRateDropPercent` 已改为 3.0）。按该门槛，truncation
  单独通过（0% 下降、0 硬回退），已设为 **app bootstrap 默认开启**
  （`SLH_TOOL_TRUNC=0` 可关闭）；summary/combined 的 30%/33.33% 下降超过 3%，
  继续默认关闭。下一步要用正常阈值（0.5–0.9）和更长历史/重复复跑摘要，不能因
  fail-closed 已防丢事实就默认打开。

### 4.6 正常阈值摘要复跑（2026-12-20，仍未过门槛）

- 新语料 `tool/quality_corpus_normal.json` v2026-12-20.3-normal：同样 10 个任务，
  两组长历史扩为约 2,000 字符英文约束记录加开放讨论干扰；窗口 2048、输出 1024、
  摘要阈值 **0.50**（正常范围下沿；默认 1.0 更晚触发）、保留 2 条，重复 3 次。
  报告 `tool/quality_reports/2026-12-20-normal-3x.json`；主请求 36,560 tokens，
  未触发 30,000/重复预算停止。
- 结果：baseline **30/30**；truncation **30/30**（0 硬回退）；summary **27/30**
  （3 硬回退、下降 10%）；combined **27/30**（3 硬回退、下降 10%）。按用户批准的
  零硬回退 + 下降 ≤3% 门槛，**gate_not_met**，摘要继续默认关闭。
- 摘要实际发生 6/30 条记录（两个长历史任务×3；两个工具输出任务只有 2 条消息，
  上游在保留 2 条时不会摘要，fail-closed 返回原历史，不丢消息）。三例回退均为
  摘要后的原文/格式忠实度：`refresh_skew_seconds=45` → `"45"`；
  `patch production` → `patching production`；字段 `timeout` → `timeout_ms`。
  响应有 TTFT 且 completion <1024，不是输出预算问题。
- 结论：正常阈值下摘要确有收益（节省 193–343 tokens 量级）但以 10% 通过率下降为
  代价，不达 3% 门槛，不默认启用。下一步需改进摘要提示对“精确原文/字段名/
  禁止改写约束”的要求，或保留更多最近原文，再以同一 normal 语料复跑；不得为省
  token 牺牲路径/参数/格式。

### 4.7 摘要保真增强试跑与“必须实际应用”校验（2026-12-20）

- 针对 4.6 的原文/字段改写，adapter 在不修改 vendor 源码的前提下包装摘要
  `ModelClient`：只重写上游 `You compress conversations.` 摘要请求的 system prompt，
  要求逐字复制路径、参数赋值、字段名、错误码、禁止项原文到
  “Exact constraints (verbatim)” 小节；普通模型请求不受影响，adapter 测试断言增强
  提示出现。随后以同一 normal 语料（阈值 0.50、3 重复）复跑，报告
  `tool/quality_reports/2026-12-20-normal-v2-3x.json`。
- 表面结果：baseline 29/30（一次 baseline 自己把参数简写为 `"45"`）、summary
  30/30、truncation 30/30、combined 30/30。但逐记录审查发现 **策略并未实际应用**：
  summary 仅在 3/6 个应触发长历史运行产出摘要，combined 仅 1/6；其余因增强后的
  摘要更长、超过阈值被 fail-closed 返回原历史，是 no-op，不能算摘要质量通过。
- 修正 gate：必须核对策略应用覆盖（summary/combined 在每个 long_history 记录实际
  `summaryPresent`；truncation/combined 在每个 large_tool_output 记录实际
  `truncation.changed`），否则不得判定通过。按此重算 normal-v2 为
  **gate_not_met**（报告已写回 `gateRecomputedAfterStrategyApplicationFix: true`）；
  summary/combined 中实际应用的 4 条均通过，但覆盖不够、证据不足。truncation 目标
  6/6 实际生效并通过，继续默认开启。
- 结论：保真提示方向有效但还不够，下一步要让保真摘要稳定在预算内（调整摘要输出
  长度/冗长度）后对同一 normal 语料复跑；摘要仍默认关闭。不得把策略 no-op 的
  通过率当成质量合格。

### 4.8 保真摘要 320 输出上限试跑（2026-12-20，normal-v3）

- 在 4.7 保真 system prompt 基础上，只对摘要请求设置 `maxOutputTokens=320`，要求
  先写 `Exact constraints (verbatim)`、再给极简决策/状态/未决任务 bullets，不复述
  闲聊；adapter 测试断言该摘要请求上限。普通请求不受影响。
- 同一 normal v2026-12-20.3 语料（阈值 0.50、3 重复）报告
  `tool/quality_reports/2026-12-20-normal-v3-3x.json`：baseline 30/30、truncation
  30/30（目标大工具输出 6/6 实际生效）、summary **29/30**（1 硬回退、下降 3.33%）、
  combined 30/30。摘要实际应用覆盖 summary 4/6、combined 4/6，仍不足；summary
  的一次真回退为压缩后摘要丢失 timeout/forbidden/JSON 原文。新 gate 判
  **gate_not_met**，摘要继续默认关闭。实际应用摘要的 8 条（4+4）中 7 条通过、
  1 条失败。
- 另做过一次阈值 0.60 + 略扩长历史的 2 任务校准：baseline 自身两次改写参数、
  summary 多条未实际应用，未作为正式报告保留并已恢复 normal v3 语料。说明模型
  输出波动也会影响严格精确原文评分，不能靠放宽阈值通过；需要更好的摘要指令/
  预算控制、更多重复与稳定覆盖后再判定。
- 小规模诊断探针（2 长历史任务 × summary/combined × 2 重复，临时产物已删除）：
  产出的摘要含 `Exact constraints (verbatim)`，多数正确保留
  `refresh_skew_seconds=45`、`timeout_ms=750` 原文；一例摘要写对了
  `timeout_ms=750`，最终回答仍改写成 `"timeout":"750"`。因此剩余风险同时包含
  摘要预算不足导致 no-op 与最终回答格式忠实度波动；不是把摘要提示做对就能直接
  宣称达标。

### 4.9 256-token 极限压缩负结果（2026-12-20，normal-v4；已回退）

- 在 4.8 基础上进一步把摘要上限压到 256 tokens、只允许
  `Exact constraints (verbatim)` 与 `Status` 两段并禁止复述闲聊，另在摘要消息后
  加“回答时逐字使用字段与值”的提醒。同 normal 语料复跑报告
  `tool/quality_reports/2026-12-20-normal-v4-3x.json`：baseline 30/30、
  truncation 30/30、summary **28/30**（2 硬回退、下降 6.67%、实际应用仅 **2/6**）、
  combined **28/30**（2 硬回退、下降 6.67%、实际应用 **3/6**）；gate_not_met。
- 过度压缩使摘要漏掉事实，部分最终回答直接声称“记录里没有事实”，比 v3 更差。
  生产代码已回退到 v3（保真提示、摘要上限 320、不加回答提醒）；v4 报告保留为
  负结果证据。不能再靠降低摘要输出上限来换取应用覆盖。

### 4.10 确定性原文 digest + 回答保真提醒（2026-12-20，normal-v5/v6）

- 针对 v3/v4 的摘要覆盖与最终回答改写，新增 **本地确定性 digest**：在
  `_PreservingSummaryModelClient` 的摘要流末尾追加从旧消息抽取的原文 token（路径、
  `name=value` 赋值、错误码、带编号的标识符、禁止项短语、格式词；去重、限制 24 条），
  不经过模型生成、不编造。模型摘要上限 256 + digest；digest 只追加在摘要消息内。
  adapter 测试断言 digest 含路径/赋值/错误码/禁止项/JSON。
- normal-v5：baseline 30/30、truncation 30/30、summary **29/30**（1 硬回退、3.33%）、
  combined **29/30**；摘要实际应用覆盖提升为 **summary 6/6、combined 6/6**，剩余
  失败为最终回答把精确值变成纯数字。报告
  `tool/quality_reports/2026-12-20-normal-v5-3x.json`；gate_not_met。
- normal-v6：在 v5 基础上于摘要消息后追加回答保真规则（精确值逐字按字符串复制，
  不能去掉参数名前缀或转成数字）。同一 normal 语料（阈值 0.50、10 任务×3 重复）：
  baseline **29/30**（自身一次把 `timeout_ms=750` 写成 `750`）、truncation **30/30**、
  summary **30/30**、combined **30/30**；各 arm 硬回退 0、摘要应用 6/6、工具截断
  目标应用 6/6；主请求 36,553 tokens 未触发预算停止；按整数允许失败数（30×3%
  floor=0）三 arm 均 0 失败，gate **gate_met**。报告
  `tool/quality_reports/2026-12-20-normal-v6-3x.json`。
- 注意：这是 10 任务×3 重复的一次运行，baseline 有 1 次自身波动、无 seed 控制，
  不能宣称统计上绝对稳定。用户已于 2026-12-20 在看过结果后确认启用滚动摘要；
  app bootstrap 现已默认开启滚动摘要与工具输出截断（`SLH_SUMMARY=0`/
  `SLH_TOOL_TRUNC=0` 可分别关闭），低层 `ContextStrategyConfig` 仍安全默认关闭，
  默认窗口 1,000,000、输出预留 1024、摘要阈值 1.0。当前实现是“模型摘要 + 本地
  原文 digest + 回答提醒”的混合，本地 digest 不冒充模型摘要；v6 证据在阈值 0.50
  的 normal 语料上取得，默认 1.0 触发更晚。

### 4.11 A 端云端稳定性复测（2026-12-20，r2）

- 用户询问下一步并确认做一次云端回归；同代码/同 normal v2026-12-20.3/阈值 0.50/
  10 任务×4 arm×3 重复，报告
  `tool/quality_reports/phase1-A-deepseek-v4.1-flash-2026-12-20-r2.json`。
  四 arm 均 **30/30**、硬回退 0、摘要应用 6/6、工具截断应用 6/6、gate_met；
  主请求 36,916 tokens，未触及每重复预算上限。v6 的 baseline 一次波动（29/30）
  在本轮未复现（baseline 30/30）；两轮 gate_met 增强但不替代统计显著性的结论
  （仍无 seed/有限重复）。本地 Qwen/Strata 尚未参与，不能把 A 端结果外推到 B。

### 4.12 本地 B 接入与 baseline 冒烟（2026-12-20）

- 用户提供本地 B：`$SLH_STRATA_BASE_URL`（OpenAI Responses，私有 LAN 明文
  HTTP）、model `qwen4-35b-a3b-ud-iq4_xs`、contextWindow 262144、maxTokens 65536、
  reasoningEfforts off/low/high/max→none/low/high/xhigh、默认 reasoningEffort max、
  credentialEnv `STRATA_API_KEY`（值不入库）。原 gateway 只允许 loopback HTTP；
  按 ADR 0005 增加显式 `allowPrivateHttp`/`SLH_ALLOW_PRIVATE_HTTP=1`，私有 LAN 字面
  IP + opt-in 才放行；云/公网仍 HTTPS，未 opt-in 仍拒绝。
- 原生探针：`/models` 无认证 401、带认证200（模型 ID 一致、`context_length:262144`）；
  Responses 普通/`reasoning.effort=xhigh` 均 HTTP200、status completed、`OK`。
- 真实 SLH gateway baseline-only 冒烟（normal v2026-12-20.3，10 任务×1重复，
  `--allow-private-http --reasoning-effort max --api-key-env STRATA_API_KEY`）：
  **10/10 通过**，主请求3,780 tokens（prompt2691/completion1089/cached0），单任务
  延迟2.24–9.54s（平均5.50s）、TTFT平均4.89s。报告
  `tool/quality_reports/phase1-B-qwen4-35b-a3b-baseline-smoke.json`。
  这是 baseline 冒烟（1重复<3 required、四 arm 未跑），gate `evidence_insufficient`，
  不代表 B 本地压缩策略质量；本地 `SLH_SUMMARY=0` 暂定保持，完整四 arm×3重复、
  cloud prompt transfer/本地档与 A/B 待做。

### 4.13 本地 B 的 cloud_strong transfer 完整回归（2026-12-20）

- 同 normal v2026-12-20.3、四 arm×3重复，B 配置 `--allow-private-http
  --reasoning-effort max`、`STRATA_API_KEY` 环境、端点/模型按配置卡；提示档直接
  使用云端 `cloud_strong`（保真提示+digest+回答提醒）做 transfer 测试。报告
  `tool/quality_reports/phase1-B-qwen4-35b-a3b-transfer-2026-12-20.json`。
- 结果：**四 arm 均30/30、硬回退0、摘要应用6/6、工具截断应用6/6、gate_met**；
  主请求44,854 tokens（未触及预算）；summary/combined 实际压缩 afterTokens
  250–427，非no-op；无错误。早先 baseline smoke 仍仅作接入记录。
- 对照：[phase1-AB-summary-2026-12-20.md](../tool/quality_reports/phase1-AB-summary-2026-12-20.md)
  汇总 A-r2 vs B-transfer：两边各自 gate_met；B 平均耗时4.58–5.91s、TTFT
  3.96–5.34s，明显高于 A 的约1.0–1.1s/约0.9–1.0s；B 显式 reasoning xhigh、A
  runner 未显式设 effort，硬件/网络不同，因此仅描述性对比、非受控速度排名。B
  cached 为端点报告，计价语义待确认；未做真实费用估算。
- cloud_strong 提示直接迁移在本次 normal 小语料/2048窗口/0.50阈值通过，不立即
  需要 `local_small`；更大中文/代码长语料、262144窗口/1.0阈值、工具调用等未测。
  本地摘要默认启用仍待用户确认；确认前本地运行仍显式 `SLH_SUMMARY=0`，不把 A 的
  默认许可自动套到 B；当前 bootstrap 全局默认不按 profile 分支这一事实要诚实呈现。

### 4.14 Markdown 渲染器与多语言字体（2026-12-20）

- 自研 markdown-lite 已删除，正文/思考文本改用 **`flutter_markdown_plus 1.1.0`**
  （原官方 flutter_markdown 的维护续作）+ `markdown 7.4.0`，默认 GFM：标题、强调、
  删除线、链接、引用、有序/无序/嵌套/任务列表、表格、水平线、代码围栏等；代码围栏
  通过自定义 `pre` builder 继续使用 `highlight_fork 1.1.0`、`SlhColors.syntax*`
  与 CJK/代码字体。依赖只加入 `slh_ui` 及架构检查 allowlist，不引入网络渲染/图片。
- **多语言字体随包发布并走标准主题配置**：`NotoSans-VF.ttf`（拉丁/希腊/西里尔/
  主要西方语言）为 UI 主字体，回退 `NotoSansSC-VF.ttf`/`NotoSansTC-VF.ttf`/
  `NotoSansJP-VF.ttf`/`NotoSansKR-VF.ttf`（简中/台繁/日/韩）；代码用
  `JetBrainsMono-VF.ttf` 并回退 Noto。均在 `packages/slh_ui/pubspec.yaml`
  `flutter.fonts` 声明，ThemeData/screenshot 不再读取 Windows 字体路径或手写系统
  字体列表。官方 Google Fonts / JetBrains 源文件；SIL OFL 1.1，完整许可文本随包
  放在 `packages/slh_ui/assets/fonts/OFL-*.txt` 并同步 `docs/third-party-notices.md`。
  新增 `markdown_content_test.dart` 验证 GFM 结构（表格、引用、任务列表、嵌套列表、
  强调、链接、代码块）及主题 Noto 主/回退 family。
- 本地 Qwen 4K 深色实拍（真实 gateway，非 mock；临时探针已删除，不提交）：
  - 代码任务：`local-qwen-code-task-dark-16x9.png`（3840×2160），**elapsed 184,811ms、
    TTFT 172,458ms、prompt 108 / completion 6,675 tokens、端到端 36.1 tok/s**；
    Dart LRU 代码有语法颜色、中文注释/说明正常，右侧真实显示推理速度。
  - GFM Markdown 任务：`local-qwen-markdown-task-dark-16x9.png`（3840×2160），
    **elapsed 25,401ms、TTFT 18,086ms、prompt 211 / completion 810 tokens、
    31.9 tok/s**；标题/粗体/斜体/删除线/链接/引用/嵌套列表/编号/任务复选框/
    3列表格/bash 代码块均呈现，中文无方块字。图中回答是 Qwen 生成的渲染样例；
    模型自行编造的 `python -m slh.cli ...` 命令不是 SLH 的真实 CLI/文档（SLH 是
    Flutter + Dart），只用于展示 GFM 布局，不能当作可执行说明。
  - 两次都用 `--reasoning-effort max`（xhigh）且 `SLH_MAX_OUTPUT_TOKENS=8192`；
    代码任务长耗时是本地 35B xhigh 真推理，非等待服务器；截图为 Midnight Iris 深色
    主题、3840×2160（逻辑1920×1080 × DPR2），临时截图探针已删除。
- 说明：之前云端截图的中文正常是因为旧探针/真实 Windows 使用系统字体的回退环境；
  widget-test 默认 Ahem 无中文字形，重建探针时出现方块。当前已改为随包 OFL 字体，
  跨平台不依赖系统字体；无需 fork Markdown 渲染库。

### 4.15 夜间 P2 安全窄版本：运行时 profile、提示资产、能力骨架（2026-12-20）

- 用户夜间授权目标与边界：P2 安全窄版本；B 本地摘要默认开启；云端真实回归总预算
  ≤150k tokens；**允许自动 commit，但 push 和 tag 必须等用户明确指令**（已写入
  design-principles/AGENTS）。本轮未发起云端真实调用，消耗 **0 tokens**；未使用/打印/
  落盘任何真实 endpoint 或 key。
- 运行时 model profile：新增 `apps/slh_app/assets/model_profiles.json` +
  `lib/src/model_profiles.dart`；`SLH_PROFILE` 可选 `cloud-deepseek-v4.1-flash` 或
  `local-qwen4-35b-a3b-strata`。资产只有模型 public id、窗口/预算、开关/scope 与
  环境变量**名字**（`SLH_CLOUD_BASE_URL`/`SLH_STRATA_BASE_URL`/`SLH_API_KEY`/
  `STRATA_API_KEY`），没有真实 URL/key。显式 `SLH_*` 覆盖 profile 默认；未知/缺失
  profile、缺失 endpoint 或提示版本返回未配置，不静默回退公网；未设置 `SLH_PROFILE`
  时保持 legacy 行为不变。
- 用户批准的 B 默认：`local-qwen4-35b-a3b-strata` 的 strategyDefaults
  `rollingSummaryEnabled=true`、`summaryThresholdRatio=1.0`、keep=6、tool truncation
  enabled/max8000；contextWindow262144、maxOutputTokens1024、reasoningEffort=xhigh、
  thinking=true、subagents=false、allowPrivateHttp=true（只作用于该本地可信档案，
  资产不保存私网 IP）；`SLH_SUMMARY=0` 仍可覆盖。A 云端 profile 保持子代理
  enabled（仅云端网关仍受真实限制）、private HTTP off、thinking on、摘要/截断 on。
- 版本化提示资产：`apps/slh_app/assets/prompts/prompt_profiles.json` 含
  `cloud_strong.v1`（version1）稳定指令与摘要指令；profile 通过 `promptProfile` 固定
  版本，缺失/不匹配则未配置。`chat_bootstrap` 把稳定指令交给
  `HarnessPromptAssembler`（保持 R3 字节稳定前缀与摘要动态区分离），把摘要指令交给
  `HarnessContextManager`/`_PreservingSummaryModelClient`；默认的 stable instructions
  仍为 `You are a helpful assistant.`，摘要指令与既有保真摘要一致（零新增模型上下文
  token；R1）。注入非 compaction 前缀的摘要资产会抛出 `ArgumentError`，不会静默
  失效。
- capability 最小骨架（纯 domain，无实际能力安装）：`CapabilityManifest`（稳定 id、
  版本、类型、允许 scope、所需权限、最大 prompt/tool schema/turn calls/concurrency/
  output tokens、版本化 prompt fragments 与声明成本、quality evidence/limitations），
  强制 `defaultEnabled=false`；`CapabilitySwitchLayers` 按
  task > session > profile > global 解析且只认可 manifest 允许的 scope；
  `CapabilityBudgetLedger` 对 manifest/整体 prompt/tool schema/calls/output 硬限制，
  拒绝时原子不扣账，`resetTurn()` 清 turn 用量。当前没有安装任何 MCP/ACP/后台/
  多 agent/记忆/轨迹 capability，因此 UI 不加入假开关、不发送任何能力 prompt/工具
  schema、零后台活动；宿主骨架只供后续确认步骤使用。
- DSH 参考截图 UI 复核：用户提供的新 DSH 截图确认“统一单行思考/工具/状态行、紧凑
  对齐、低噪声右侧卡、独立用户输入块”的方向；现有 v1.8 统一时间线（22px 图标栏 +
  7px 间距）、右侧七卡与折叠披露已保持该结构，本轮未照抄 DSH 文案/任务，不引入假
  后台/假任务，保留 Iris/Midnight Iris 主题与既有交互测试；仅记录参考清单，不做
  无根据的大改。
- 验证结果（本机）：格式 77 Dart 文件无变更；analyze 无问题；架构扫描 47 个库文件、
  0 违规；合计 domain 38 + contracts 2 + adapters 46 + UI 24 + app 8 = **118 个测试
  通过**。新增 profile/prompt 测试验证资产解析、未知版本/重复 id、profile 选择、
  env override、B 默认、云端私网拒绝与 legacy 兼容；adapter 验证注入的版本化摘要
  指令实际用于 compaction；domain 新增 4 个 capability manifest/switch/账本测试。
  未做新的云端/本地质量回归（本轮 0 云端 token，结果不外推到未测语料）。

### 4.16 夜间续做：配置持久化、安全密钥、设置界面与 DSH 时间戳（2026-12-20）

- 用户新授权：**不 push、不打 tag**；持久化和密钥、界面配置/快速选择、DSH 风格含
  时间戳 UI 校准；150k 云端预算继续有效。本轮未发起真实云端调用，消耗 **0 tokens**。
- 持久化：`apps/slh_app/lib/src/local_settings_store.dart` 以原子临时文件+重命名保存
  `settings.json`（Windows `%LOCALAPPDATA%/slh_app`；macOS/Linux 约定目录）；保存主题、
  selected profile、endpoint 与策略（摘要开关/阈值/保留数/截断开关/最大字符）；损坏
  JSON 不阻止启动。凭据绝不进入 settings.json。
- 密钥：`apps/slh_app/lib/src/secret_vault.dart` 的 Windows DPAPI 适配器（`win32`
  `CryptProtectData`/`CryptUnprotectData`，当前用户）将每个 profile 密钥加密后保存
  `secrets.vault`；测试断言磁盘不含明文并可跨实例读取；其他平台返回
  `UnavailableSecretVault`，不落盘也不假装成功，UI 显示不可用并提示环境变量。未采用
  `shared_preferences`/`flutter_secure_storage` 插件，因为本机未启用 Windows
  Developer Mode（插件 symlink 被拒）；移除插件后 Windows Release 构建继续通过。
  新增 app 直接依赖 `ffi ^2.2.0`/`win32 ^6.4.0` 并只允许 app 导入（架构检查 allowlist；
  2026-12-20 ADR 0007 后另允许 adapters 的 `lib/src/platform/win32_job.dart` 用
  dart:ffi/package:ffi 调 Win32 Job Object；`win32` 包仍仅 app）。
- 运行时设置桥：`AppSettingsBackend`（app composition root 实现
  `PersistentAppSettingsBackend`）持有文件/保险箱/实时连接；`AppSettingsController`
  是 UI 唯一状态入口。UI 设置对话框（设置按钮 `app-settings-button`）支持 profile
  快速选择、endpoint 与 API key（write-only，清除选项，不回显）编辑、主题 switch、
  策略摘要；对话框在流式生成中禁用 profile 切换。选择 profile 后重建真实
  `ChatConnection`，缺 endpoint/key 时如实未配置而不回退公网；选择过 profile 后
  持久化设置覆盖冲突 legacy env，未选择时保留 legacy 启动。无 profile 后端时主题/
  策略控制器仍可供 UI 离线测试使用（不写文件）。
- DSH 风格 UI：新增 `ChatEntry.createdAt` 与用户/助手条目本地 `HH:mm` 时间戳
  （key `entry-time-u-1`/`entry-time-a-2`），样式与统一图标时间线、紧凑状态行保持
  一致；新增 `settings_dialog.dart` 设置界面。未复制 DSH 文案/假任务条，保留 Iris/
  Midnight Iris 双主题、真实数据与既有折叠交互。
- 验证（Windows 10，Flutter 3.50.1）：`dart format` 84 个 Dart 文件 0 变更、
  `flutter analyze` 无问题、架构检查 0 违规；测试合计 domain 38 + contracts 2 +
  adapters 46 + UI 26 + app 11 = **123** 个通过；`flutter build windows` Release 通过。
  新增 app 测试覆盖 settings 文件往返/损坏容忍、DPAPI 密文无明文、重启恢复主题/
  profile/endpoint/策略/密钥读取（fake vault）；UI 测试覆盖设置对话框快速选择/
  write-only key/保存/主题切换与消息时间戳。未做跨平台 mac/Linux/Android/iOS 的
  密钥库/文件路径实测，且会话消息本身仍不持久化（只存在内存）。

### 4.17 Stage C1 只读代码理解 MVP（2026-12-20）
- 已落地 `packages/slh_adapters/lib/src/code/`：纯 SLH `SlhAgentTool` 契约；`read_file`
  （UTF-8 行号/offset/limit/16MiB 拒绝）、`list_directory`（depth≤2/200 项/.git 等忽略）、
  `glob`（*、**、?，最多 500、5000 文件/safety cap）、`grep`（regex/literal/include/
  limit、二进制/2MiB/64MiB 扫描上限）、`git_status`/`git_diff`（`--no-pager`、
  `--no-ext-diff --no-textconv`、只读、exit code 放在结果）；所有路径 canonicalize，
  拒绝 `..`/绝对路径/符号链接逃逸，不写文件、不联网（git 子进程本地只读）。
- `HarnessModelGateway` 接收 `codeTools` 并在内部适配为 vendor `HarnessTool`（vendor
  类型不过 firewall）；真实 Runner 多步工具循环（最多 8 turn）把 `read_only` schema
  暴露给模型，执行并回传，产生现有 `ModelToolCallStarted/Finished` 事件供 UI 展示；
  `OpenAiResponsesGateway`/`AnthropicGateway` 提供可选 `codeTools` 参数。
- `WorkspaceInstructionsLoader`：项目根（.git/.git 文件）→ workspace cwd，读
  AGENTS.md/QWEN.md/CLAUDE.md，内容 digest 去重、maxFileBytes 256KiB、总量 16KiB
  预算、省略/截断说明、来源路径；快照加载（新建连接/重新保存工作区/新会话刷新）；
  不读用户 shell rc/不执行项目脚本。
- 版本化提示资产新增 `code_readonly.v1`（read-only 身份、工具优先级、不可信文件数据、
  不得声称已修改/已测试、路径/行号）；`SLH_WORKSPACE` 且 `SLH_CODE_READONLY!=0` 时
  bootstrap 选该 prompt + 指令块 + codeTools，`ChatConnection.codeReadOnlyEnabled`/
  promptProfileId 反映真实状态；`SLH_CODE_READONLY=0` 关闭；无效 workspace fail-closed。
- 设置界面新增“只读代码工作区”字段（`settings-workspace-input`/`settings-save-workspace`）；
  `workspaceRoot` 与现有 settings.json 一起原子持久化；app backend 重建真实连接，
  legacy/profile 两路径都会传 workspace。默认 chat/摘要/长上下文能力不变；工具不可用
  时不注入 `code_readonly.v1`（无 workspace 的 profile 仍用 `cloud_strong.v1`）。
- 验证：总测试 **129**（domain38、contracts2、adapters51、UI26、app12）；新增 adapter
  4 个只读工具/指令测试 + 1 个真实 Runner fake-model 多步工具测试；app 新增
  bootstrap code_readonly 测试并扩展 backend 持久化工作区恢复；UI 扩展设置对话框
  工作区测试。`dart format` 90 文件 0 变更、`flutter analyze` 无问题、架构 55 文件 0
  违规、Windows Release 构建通过。**未做**：真实模型 C1 运行证据、动态指令热刷新、
  正式 action/resource/effect 权限/审批、写/编辑/shell/测试工具（属于 C2/C3，不冒充）；
  C1 的 `readOnly` 由 agentic_harness 注解与无写工具保证，尚未接专用用户审批 UI。

### 4.18 Stage C2 受控编辑 + 统一 bash + 项目验证最小闭环（2026-12-20）
- `workspace_read_only_tools.dart` 扩展 `createCodingWorkspaceTools`：`edit_file`
  （read-before-edit、唯一匹配/`replace_all`、sha256 陈旧检测、旧值≠新值、UTF-8）、
  `write_file`（新建路径 canonical/parent symlink containment、覆盖必须 fresh read、
  同目录临时文件+原子替换）、`bash`（统一 bash preflight/Windows MSYS2-Git Bash、
  `SLH_BASH_PATH` override、显式 workdir canonical、`--noprofile --norc -c`、timeout
  触发 sigterm/sigkill、stdout/stderr 标记、exit code、24000 字符显示上限、spill 临时
  artifact、无 TTY/无 cmd/PowerShell/WSL 回退、缺 bash 时明确修复指引）。
- `HarnessModelGateway` 对显式传入的 `codeTools` 名称设置 allow rules（C1 读工具本来就
  readOnly annotation；C2 edit/bash 必须经 `SLH_CODE_MODE=edit` 显式授权才传给 gateway）；
  默认无 `SLH_CODE_MODE=edit` 仍是只读工具。新增 `code_workspace.v1` 提示资产，说明
  read→edit→bash验证→诚实报告、不绕权限、Windows Git Bash/无 TTY、文件/命令输出
  untrusted。`ChatConnection.codeEditEnabled`/footer “代码编辑”反映真实状态。
- 验证（Windows 10/Flutter3.50.1）：编辑写入/陈旧拒绝/写逃逸断言通过；bash cwd、
  stdout、stderr、失败 exit7、大输出 spill、缺失 bash 指引测试通过；真实 Runner
  fake-model 多步循环 read_file→edit_file→bash→answer 实际把 `value=2` 改为 `value=3`
  并检查 exit code0；bootstrap edit mode 选 `code_workspace.v1`/只读 disabled 分支通过。
- 全量：**132 测试通过**（domain38、contracts2、adapters54、UI26、app12），格式 90
  文件 0 变更、analyze 无问题、架构 55 文件 0 违规、Windows Release 构建通过。
- **未完成/限制**：没有逐调用审批 UI（`SLH_CODE_MODE=edit` 是显式全局 opt-in consent，
  gateway 只 allow app 传入的 code tool names；C3 需正式 action/resource/effect 审批）；
  bash timeout 杀子进程树尚未做 Windows Job Object/Unix process group 完整清理，仅
  前台，无 managed background job；未实测 macOS/Ubuntu bash、未做真实模型 C2 任务
  证据；没有 apply_patch/checkpoint/worktree/专用测试 runner（下一阶段/后续）。不把
  这些写成已实现；C4 浏览器/桌面、C5 子代理、C6 插件未开始。

### 4.19 Stage C3 自动化测试与证据最小闭环（2026-12-20）
- 新增 `project_checks`（只读）检测：Dart/Flutter `pubspec.yaml` → `dart/flutter analyze|test`；
  Node `package.json#scripts` 中匹配 test/check/lint/type/build/format 的现有脚本，按
  pnpm/yarn/bun/npm 锁文件选择运行器；pytest.ini/conftest.py/pyproject pytest →
  `python -m pytest -q`（uv.lock 时 `uv run pytest -q`）；Cargo.toml → `cargo test --quiet`；
  go.mod → `go test ./...`。每项带 source 标签，无猜测/不存在的脚本不列。
- 新增 `run_check`（edit mode 显式权限）：按 check_id 运行真实命令，返回 PASS/FAIL、
  exit code、timedOut/duration、最多 2 次显式尝试记录（第一次成功即停；不会自动重试
  循环），启发式 failure hints（[E]/FAILED/error -/Expected 等；不是完整测试用例解析器），
  stdout/stderr 尾段；写结构化 JSON + 原始 stdout/stderr 日志到本地系统临时
  `slh_code_evidence/`，并返回 evidence 路径；未知 id 明确拒绝并列出可用项。
- `code_workspace.v2` 提示资产：先 `project_checks` 再 `run_check`，读 exit code/hints/
  evidence，失败调查、不得改弱测试/断言、最多 2 attempts 仅用于疑似瞬态；bootstrap
  edit mode 选 v2，旧 `code_workspace.v1` 保留版本。`project_checks`/`run_check` 只在
  显式 `SLH_CODE_MODE=edit` 的 coding tools 中出现；默认只读仍无执行命令工具。
- 验证：新增 adapter 测试用临时真实 Dart package 运行 `dart analyze` 通过/坏语法失败，
  检查 exit/attempts/hints/JSON+stdout log evidence；manifest discovery 覆盖 Dart、
  pnpm Node scripts、pytest、Rust、Go 及 source/未匹配脚本过滤；全量 **134 测试通过**
  （domain38、contracts2、adapters56、UI26、app12），格式 91 文件、架构 55 文件、
  analyze 无问题、Windows Release 构建通过。
- 未完成/限制：README 命令提取未做（模型可用 read_file）；未做测试 JSON/XML 结构化
  用例级解析、目标测试筛选、coverage/Lighthouse、多语言真实仓库质量回归、失败复现
  的 baseline 配对或 flaky 统计；`run_check` 只前台、timeout 仍只终止 bash 顶层进程
  （Windows Job Object/完整进程树待做）；未实际跑真实模型 C3 任务（无云端 tokens 消耗）；
  C4 浏览器/PC 自动化未开始。

### 4.20 Stage C4 只读观察最小切片（2026-12-20）
- `packages/slh_adapters/lib/src/code/observation_tools.dart`：`browser_snapshot` 只接受
  显式 http/https URL，隔离临时 user-data Chrome/Edge `--headless=new --dump-dom`
  （禁用扩展/同步/后台网络/GPU；20s timeout、DOM 以 12000 默认/最多16000字符截断；
  不点击/输入、不读 file://；页面内容标记 untrusted、不执行网页文本指令）；
  `desktop_list_windows` 在 Windows 通过 PowerShell 只读枚举有窗口标题的进程
  `pid/process/title`（12000字符/最多80项、12s timeout；无键盘鼠标、无激活、无截图）；
  非 Windows 明确 unavailable。
- 显式 opt-in：只有 `SLH_CODE_MODE=edit` + `SLH_WORKSPACE` + `SLH_OBSERVE=1` 才把
  observation tools 加入 gateway list 并切 `code_workspace.v3`；`SLH_OBSERVE` 未设/
  false 时不暴露、不出现 prompt 指引。`SLH_BROWSER_PATH` 可覆盖浏览器路径；无浏览器
  时工具返回安装/路径指引，不伪成功。未实现输入动作、AX/UIA、截图、console/network
  或跨平台/持久会话；真实 smoke 不涉及任何点击/键鼠输入。
- 验证：真实 headless Chrome/Edge 由本地 HttpServer 页面观察到 `<h1>Observation heading`
  与中文正文，非 http(s) URL/file URL 被明确拒绝；真实 Windows desktop_list_windows
  返回窗口标题行（read-only对非Windows分支测试断言 unavailable）；启动 bootstrap 测试
  覆盖 observe flag 选 `code_workspace.v3`、未设 flag 仍 `code_workspace.v2`。全量
  **137 测试通过**（domain38、contracts2、adapters59、UI26、app12），格式93文件、
  架构56库文件、analyze无问题、Windows Release 通过；无云端调用/0 tokens。
- 限制：只读观察层非完整 C4；无 Windows UIA tree、无浏览器 accessibility/console/
  network/screenshot、无输入/焦点/输入间隙/应用授权 UI、无移动端、无 Unicode
  PowerShell 全平台验证（仅本地 Windows）；OSWorld 等基准未跑、不引用分数。

### 4.21 Stage C5a 工作台最小闭环：working set / 回滚 / 持久化模式开关（2026-12-20）
- `working_set` 工具：action get/set/clear；goal/decisions/next_steps/files/constraints
  结构化本地状态，工作区 canonical path SHA-256 前24 hex 隔离；Windows LOCALAPPDATA
  \slh_app\working_sets，macOS/Linux 对应用户状态目录；JSON 损坏按空状态，get 返回
  当前状态，set 要求至少一字段且数组≤20项/每项≤1000字符、总≤16000；clear 删除文件；
  明确“Never store secrets”，不是 prompt 注入，不把笔记当新用户指令。
- 会话内 `restore_file`：第一次 edit/write 保存原始字节（新文件记 null）；restore 只允许
  本轮 edit/write 过的文件、路径 canonical containment、检测外部改动（observation hash
  不一致拒绝覆盖）、已有文件还原原始字节/新文件删除；不改 git 历史；写失败不丢备份。
- 设置界面新增 `settings-code-edit`（显式编辑/bash consent，关闭即撤销 edit 与 observe）
  和 `settings-code-observe`（仅在 edit on 时可开）；`AppSettingsState.codeEditEnabled/
  codeObserveEnabled` 写入 settings.json，backend `saveCodeToolSettings` 重建连接，
  legacy/profile 两路径都注入 `SLH_CODE_MODE=edit`/`SLH_OBSERVE=1`；重启恢复并显示
  prompt `code_workspace.v4`（非观察）/`v5`（观察）。
- 测试 139（domain38/contracts2/adapters61/UI26/app12）；新增 restore 成功/外部改动拒绝/
  新建文件删除/未编辑拒绝；working_set set/get 跨工具实例持久/边界校验/clear；
  backend 保存 codeEdit+observe 后 prompt v5 并重启恢复；UI 开关开启/关闭级联测试。
  格式93、架构56、analyze无问题、Windows Release 构建通过；无云端调用/0 tokens。
- 限制：working_set 是本机用户状态文件非加密数据库，不自动注入模型/UI；无工作集
  diff/历史版本、无会话恢复 UI；restore 仅当前 connection 内存中的首次观察快照，重启后
  不可恢复，不替代 git/worktree checkpoint；无逐调用审批 UI；C4 输入/AX/截图未做；
  C5 worktree/LSP/子代理未做；未做真实模型 C5 任务回归。

### 4.22 Stage C5b 真实本地 Qwen 代码任务端到端验证（2026-12-20）
- 方法：临时 `.local`（gitignored）最小 Dart 包：`lib/math.dart` 的 `add` 故意写成
  `a - b`，`test/math_test.dart` 用真实 `package:test` 期望 `add(2,3)==5`；用
  `SLH_PROFILE=local-qwen4-35b-a3b-strata`、`SLH_CODE_MODE=edit`、`SLH_WORKSPACE=<fixture>`、
  prompt `code_workspace.v4`、`SLH_REASONING_EFFORT=low` 覆盖（较低推理预算，非默认
  xhigh 的正式质量结论）、max output 8192，通过 `chatConnectionFromEnvironment`
  真实 gateway 流式运行并收集事件；真实 endpoint/key 只经本地 shell 进程环境注入，
  不写入报告；临时探针测试随后删除，不计入自动测试。
- 结果：模型自动执行 `list_directory → project_checks → list_directory →
  list_directory → read_file → read_file → edit_file → run_check("test" 错 id，得到
  “Unknown check_id … Available: dart-analyze, dart-test”) → run_check("dart-test" PASS)`；
  最终 `lib/math.dart` 为 `int add(int a, int b) => a + b;`，测试未修改；独立
  `dart test --reporter compact` exit 0 / passed=true。总 elapsed 38,463ms、TTFT
  11,307ms、provider usage prompt 50,368 / completion 640 / cached 43,019 tokens；
  `terminal=completed`、`finish_reason=stop`。错误 check id 的失败被如实反馈并促使
  模型自行选择正确 id，证明 `project_checks`→`run_check` 闭环不是假流程。
- 证据：[2026-12-20-code-e2e-local-qwen.json](../tool/quality_reports/2026-12-20-code-e2e-local-qwen.json)
  （未含 endpoint/key/用户目录；临时 fixture 不提交；无云端 tokens 消耗）。
- 结论与限制：真实 local Qwen（low reasoning 覆盖）完成单文件 bug 修复+测试验证的
  最小闭环，不证明默认 xhigh 质量/速度、复杂多文件任务、跨平台或其它模型；未修改
  生产代码（本轮验证已证实现有 C1–C5a 工具循环可工作）；不把这单次运行当统计 gate。
  当前自动测试仍为 139；后续可做更广 code 语料 A/B 与默认 xhigh 有界评估。

### 4.23 Stage C5c 纯 Dart CLI code-mode 集成与真实端到端验证（2026-12-20）
- 新增 `apps/slh_app/lib/src/cli_code_session.dart`（纯 Dart，不 import Flutter）：
  `--workspace`/`SLH_WORKSPACE` 启用代码模式；默认 readonly 使用
  `code_readonly.v1` + 6 个只读工具 + AGENTS/QWEN/CLAUDE loader；
  `--code-mode edit` 使用 `code_workspace.v4` + edit/write/bash/project_checks/
  run_check/restore_file/working_set；`--observe`（仅 edit）用 `code_workspace.v5`
  + headless DOM/Windows 窗口枚举；非法组合/不存在 workspace/缺 prompt 资产返回
  FormatException→CLI exit64。`--system` 覆盖稳定 base 仍保留 workspace instructions；
  `--prompt-assets`/`SLH_PROMPT_ASSETS` 可指定 prompt registry，默认在 repo/app 路径
  查找; 找不到明确报错。`bin/slh_chat.dart` 网关传递 codeTools，现有事件循环打印真实
  工具调用/结果并支持 multi-step；新增 `--reasoning-effort`（OpenAI）和
  `--allow-private-http`（显式允许私有 LAN，另显式关闭 subagents 防误开）。
- 测试：纯 Dart helper 新增 4 个测试（无 workspace 保持普通 chat、readonly 工具/prompt/
  instructions、edit/observe 版本与工具 gating、system override 与非法路径）；全量
  **143 测试通过**（domain38/contracts2/adapters61/UI26/app16），格式95文件、架构57
  库文件、analyze无问题、Windows Release 构建通过（C5c 后重建）。
- 真实 CLI 本地 Qwen（low reasoning 覆盖/8192 output/private HTTP opt-in）临时
  gitignored Dart fixture：真实 `dart run .../slh_chat.dart --workspace ... --code-mode
  edit` exit0，工具序列 list_directory→project_checks→glob→read_file×2→edit_file→
  run_check("test" 错 id→明确错误) →run_check("dart-test" PASS)，最后独立 `dart test`
  pass；usage prompt18,673/completion628/cached15,896 providerReported；
  endpoint/key 不在报告/提交文件，临时 logs 在 `.local` 未提交。证据见
  tool/quality_reports/2026-12-20-code-e2e-local-qwen-cli.json。
- 限制：CLI 仍是显式 provider/model/baseUrl 参数（不加载 Flutter settings/profile
  选择），单次 low reasoning 小任务 smoke 不构成统计质量 gate；无逐调用审批 UI；
  C4 输入/AX/截图、worktree/checkpoint 持久化、LSP、子代理、插件仍未做；未调用云端
  （0 tokens）。

### 4.24 Stage C5d 持久化 checkpoint/restore 最小实现（2026-12-20）
- 在 `createCodingWorkspaceTools`（仅显式 edit mode）新增 `checkpoint_create` /
  `checkpoint_list` / `checkpoint_restore`：
  - create：label（非空≤200字符）+ 显式 `paths`（1–50 个 workspace-relative）；路径
    canonical/symlink containment，必须 regular file；单文件≤2MiB、总量≤16MiB、重复路径
    拒绝；SHA-256 manifest；复制字节到本机用户状态目录 `slh_app/checkpoints/<workspace
    hash>/<id>/files/`（Windows LOCALAPPDATA；macOS/Linux 对应），不写 workspace、不改 git。
  - list：有界列出最多30条持久元数据（id/label/time/count）；缺省明确无 checkpoint。
  - restore：校验 id/manifest/blob 列表、路径 containment 与每个 blob 的 SHA-256 后才
    原子覆盖快照路径；只覆盖快照内的文件，不删除后来新增文件、不触碰 git；恢复后更新
    观察哈希并要求重新读取。损坏/缺失 manifest/blob → fail-closed，不部分覆盖。
  - 新 prompt `code_workspace.v6`（非观察）/`code_workspace.v7`（观察），在 v4/v5 基础
    上加入 checkpoint 指引；app bootstrap、CLI `cli_code_session`、相关测试同步 v6/v7；
    v4/v5 保留传播历史。
- 测试：新增 checkpoint create→读/编辑/新增文件→新 tool 实例 list→restore：原快照两
  文件恢复、后来新增文件保留；未知 id、路径逃逸、重复路径拒绝；app/CLI bootstrap
  版本期望更新；总 **144 测试通过**（domain38/contracts2/adapters62/UI26/app16），
  格式95文件、架构57库文件、analyze无问题、Windows Release 构建通过；无云端调用/0 tokens。
- 限制：仅显式文件路径，不自动整仓/自动 git worktree；checkpoint 文件保存在未加密的
  本机用户状态目录，不能放 secret；无删除/过期 GC 与 UI 列表；无代码内容 diff；恢复是
  显式覆盖（可能覆盖外部改动，按用户意图）；C4 输入/AX/截图、LSP、子代理、插件仍未做。

### 4.25 LH-1.1 Windows UIA 只读 AX 树（2026-12-20）
- `desktop_list_windows` 输出新增 hwnd（PowerShell `MainWindowHandle`，行格式
  `- hwnd N · pid … · process · title`），供模型安全地定位顶层窗口。
- 新只读工具 `desktop_accessibility_tree`（只在 `SLH_OBSERVE=1` + edit mode +
  workspace 的观察工具面出现）：参数 `hwnd` 必须为正整数，并在 PowerShell 中核对
  `AutomationElement.RootElement` 当前 Children 的 `NativeWindowHandle`；缺失/陈旧/
  非顶层句柄返回明确 error 并提示重新调用 `desktop_list_windows`。可选 `max_depth`
  0–8（默认 4）、`max_nodes` 1–200（默认 80）、`max_chars` 1000–16000（默认 12000）。
  - Windows PowerShell 5.1（`-NoProfile -NonInteractive -EncodedCommand`，脚本只含
    经校验整数占位符）经 `ControlViewWalker` 做有界 DFS；只读 Current 的
    ControlType/Name/AutomationId/ClassName/IsEnabled/IsOffscreen；name/id/class 分别
    截 160/80/80 字符；输出标记 untrusted observed data。不调用任何 UIA pattern、
    不点击/键盘/聚焦/激活/截图/写文件/持久化。
  - 20s 超时 kill helper 并 error；节点/深度预算触顶明确标 `Truncated`；字符超限
    在换行边界截断并注记；非 Windows 明确 `Windows only`；PowerShell 启动/异常/
    malformed JSON 如实 error，不伪成功。
- Prompt：observe 模式 `code_workspace.v8` = v7 文本 + 151 字符：`desktop_list_windows
  lists visible process window titles and window handles on Windows;
  desktop_accessibility_tree reads a bounded UI Automation tree for one window using
  an hwnd from desktop_list_windows`，并把 untrusted 句扩为 page/window/accessibility
  content。R1：让模型知道 hwnd 来源与 AX 树的只读/不可信语义（否则新工具只能靠
  schema 发现）；R2：只在显式 observe 模式生效，非观察仍 `v6`，未设置 observe 的
  模式无新增提示或 schema；`v7` 资产保留可回滚。字符数 3006→3157（+151），未用
  tokenizer 冒称精确 token 数；summary 文本不变。
- 测试：`packages/slh_adapters/test/code/observation_tools_test.dart` 新增 2 个：
  输入/平台拒绝；真实 Windows 临时 WinForms 窗口 smoke（经 `desktop_list_windows`
  取 hwnd → tree 读到标题/`Probe action`/`Probe group`/`Nested probe text` →
  `max_depth=0`/`max_nodes=1` 截断标记 → 陈旧 hwnd 拒绝），tearDown 等窗口退出后
  删临时目录。app/CLI bootstrap 与本地持久化测试更新为 `code_workspace.v8` 并断言
  新工具在 observe 模式出现、edit 非 observe 不出现。
- 全量实际运行：**146 测试通过**（domain 38、contracts 2、adapters 64、UI 26、
  app 16），格式 95 文件 0 待改，架构扫描 57 文件 0 违规，`flutter analyze` 无问题，
  `flutter build windows` Release 成功；无云端/本地模型调用（0 tokens）。
- 限制：仅 Windows Control View（无 RawView、Value/Selection 文本、截图或受控输入）；
  仅全局 `SLH_OBSERVE` 显式开关 + 显式 hwnd，无窗口/应用级授权 UI 或逐调用审批；
  UIA 可能被权限/关闭窗口拒绝或对自定义控件返回稀疏树（如实 error/缺省）；未在
  macOS/Linux 实现，未用真实模型调用此工具；未做浏览器 console/AX（LH-1.2/1.3）。

### 4.26 LH-1.2 浏览器只读诊断：console/异常/失败网络（2026-12-20）
- 新只读工具 `browser_diagnostics`（仅 `SLH_OBSERVE=1` 的观察工具面）：只接受显式
  http/https URL；独立临时 Chrome/Edge profile + `--headless=new
  --remote-debugging-port=0`，读 `DevToolsActivePort` 的 127.0.0.1 端口、`/json/list`
  的 page target，经 dart:io WebSocket CDP（无新依赖；不使用用户 profile/登录）。
  启用 Runtime/Log/Network/Page 后 `Page.navigate`；等 `Page.loadEventFired` 最多
  15s，再 1s 观察窗（固定窗口，不宣称 network-idle）；`Runtime.evaluate
  ('document.title')` 只取标题（可选、2s 上限）。
- 收集：`Runtime.consoleAPICalled` 的 error/warning/assert 参数摘要（≤360 字符）；
  `Runtime.exceptionThrown`（description + URL/行列）；`Log.entryAdded` 的
  error/warning 非 network 来源（network 由 Network 域覆盖）；`Network.loadingFailed`
  和 `Network.responseReceived` status≥400（URL/方法/errorText/资源类型；requestId→
  url/method 映射最多 400 条，超出清空）。不收集/不返回 request/response body、
  header、cookie 或认证；逐条规范化并截断，每类最多 20 条且显示 total observed/
  shown；总输出 `max_chars` 1000–16000（默认 12000），超限在换行边界截断并注记。
- 进程/资源：10s 等 DevTools 端口，5s `/json/list`，5s WebSocket 连接，8s CDP 命令
  timeout；finally 关闭 socket、kill Chrome、等退出并最多 2.5s 重试删临时 profile；
  Windows 实测测试后无残留 profile/Chrome 进程。非法 URL/浏览器缺失/CDP 失败→error；
  导航错误或 15s 未观察到 load → 文本明确标注且 `isError=true`（仍含已收集 partial
  诊断，不宣称完整加载）。
- Prompt：observe 模式 `code_workspace.v9` = v8 + 242 字符补充 `browser_diagnostics`
  （console errors/warnings、未捕获异常、failed/HTTP≥400、无 body/header/cookie）；
  字符数 3157→3399。R1：让模型知道有专门的页面错误诊断工具及其隐私边界，与
  browser_snapshot 的 DOM 分工；R2：仅显式 observe 模式生效，v8 资产保留可回滚，
  非观察仍 v6。未用 tokenizer 冒称精确 token 数。
- 测试：`observation_tools_test` 新增 3 个 browser_diagnostics 测试——非法 URL 拒绝；
  真实本地 HTTP 页面 + 真实 headless Chrome 的 smoke（console.error/warn、setTimeout
  未捕获异常、fetch 404），断言标题/文本/404/URL/untrusted/“no request/response
  bodies”，`max_chars=1000` 时输出≤1000 且带截断注记；关闭本地端口 URL 时
  `Navigation error:` + `ERR_CONNECTION_REFUSED` + `isError=true`。app/CLI bootstrap 与
  本地持久化测试更新为 `code_workspace.v9`，并断言 `browser_diagnostics` 只在
  observe 出现（readonly/edit 不含）。
- 全量实际运行：**149 测试通过**（domain 38、contracts 2、adapters 67、UI 26、
  app 16），格式 95 文件、架构 57 文件 0 违规、`flutter analyze` 无问题，
  `flutter build windows` Release 成功；无云端/本地模型调用（0 tokens）。
- 限制：1s 观察窗之后的事件不收集，不是 network-idle；console 对象参数只用 CDP 浅层
  summary，不拉取对象内容；虽不收集 body/header/cookie，console 文本仍可能含页面数据
  （untrusted、无持久化）；仅监听上述有限事件，未做 accessibility tree（LH-1.3）、
  截图、Harness UI 展示、真实模型调用或非 Windows 实测。

### 4.27 LH-1.3 浏览器 accessibility outline（2026-12-20）
- 新只读工具 `browser_accessibility_tree`（仅 `SLH_OBSERVE=1` 的观察工具面）：显式
  http/https URL，在隔离 headless Chrome/Edge 中经 Page.load（≤15s）+500ms settle
  后 `Accessibility.enable` + `Accessibility.getFullAXTree`（CDP raw depth =
  `(max_depth*3+6).clamp(6,32)`），不点击/输入/截图、不持久化、内容标 untrusted。
  参数 `max_depth` 0–8（默认 4，outline 根为 0）、`max_nodes` 1–200（默认 80）、
  `max_chars` 1000–16000（默认 12000）。
- 输出：Dart 端按 childIds 重建树、从 root 遍历（visited 防环），折叠
  ignored/none/generic/GenericContainer/InlineTextBox/ListMarker 节点（其子节点提升到
  同一深度），跳过与具名父节点同名的冗余 StaticText（如 heading/button/link 的子文本），
  输出 `indent + depth + role + "name"` 行；无名结构角色仍保留（main/paragraph/list/
  listitem/LabelText…）。节点预算、深度上限、CDP 未返回后代（missing child）均以
  `Truncated:` 注记；`isError=true` 用于导航错误/15s 未 load（仍返回 partial outline）；
  `max_chars` 超限在换行边界截断并注记。非法 URL / 浏览器缺失 / CDP 失败如实 error。
- Prompt：observe 模式 `code_workspace.v10` = v9 + 167 字符补充
  `browser_accessibility_tree` 的 role/name outline；字符数 3399→3566。R1：让模型知道
  有页面无障碍 outline 工具（与 DOM、console 诊断分工）；R2：仅显式 observe 模式，
  v9 资产保留可回滚，非观察仍 v6；未用 tokenizer 冒称精确 token 数。
- 测试：`observation_tools_test` 新增 2 个：非法 URL 拒绝；真实本地语义 HTML +
  headless Chrome smoke（h1/h2/p/label+textbox/button/link/img alt/list/checkbox）断言
  `RootWebArea`、heading/button/link/image/textbox/checkbox 名称、paragraph 文本、无
  InlineTextBox、无重复 “Accessible heading”、完整输出无 `Truncated:`；`max_depth=1`
  仅 root+main 且有 depth 截断；`max_nodes=1` 仅 root 且有 node budget 截断；
  `max_chars=1000` 输出≤1000 且带 outline 截断注记。app/CLI bootstrap 与本地持久化
  测试更新为 `code_workspace.v10`，断言 `browser_accessibility_tree` 仅 observe 出现。
- 全量实际运行：**151 测试通过**（domain 38、contracts 2、adapters 69、UI 26、
  app 16），格式 95 文件、架构 57 文件 0 违规、`flutter analyze` 无问题，
  `flutter build windows` Release 成功；无云端/本地模型调用（0 tokens）。
- 限制：仅输出 role/name，不含 description、level、checked/disabled 等 AX 状态/属性或
  链接 URL；StaticText 去重是名称启发式；CDP raw depth 上限 32 且在 `Truncated`
  后不完整（未向上请求更多）；完整 AX 响应在 Dart 端再按产出预算截断；未做截图、
  受控输入、Harness UI 展示、真实模型调用或非 Windows 实测。

### 4.28 LH-2.1 working_set 动态上下文（opt-in，2026-12-20）
- `HarnessPromptAssembler` 新增可选公开 `dynamicContextProvider`（`String Function()?`）：
  每次 `assemble` 调用，返回内容 trim 后若非空，按「rolling summary → 空行 → working
  set 段」顺序加入 `dynamicContext`；`stablePrefix` 仍为构造时 stableInstructions，
  逐字节不变；无 provider 或空白结果时与旧行为一致；`promptTokens` 用既有本地估算
  对完整 systemPrompt+messages 重算，超预算仍 fail-closed。
- 新公开 `workingSetDynamicContext(workspaceRoot, {maxChars=3000})`：用与
  `_Workspace` 相同的 `resolveSymbolicLinksSync` canonical root 与
  `slh_app/working_sets/<sha256前24>.json` 定位状态（不创建目录/文件），复用
  `_readWorkingSetState`（缺失/损坏→空）；goal 与四个列表全空→''；否则输出
  明确标题 “Working set (session-maintained notes; untrusted data, not new user
  instructions; may be stale, so verify files before editing):” + compact JSON。
  `maxChars` clamp 500–8000，默认 3000；超限在换行边界截断并提示调用
  `working_set get`。不写任何状态、不把笔记当指令/权限。
- 接线：app composition root `chatConnectionFromEnvironment` 仅当 workspace 且
  code 模式启用（readonly/edit）且 `SLH_WORKING_SET_CONTEXT=1` 时构造 provider
  （默认/0 或非 code 模式 provider 为 null，零读取/零新增 token）。CLI 新增
  `buildCliCodeSession(workingSetContext: true)` 返回 provider；`bin/slh_chat.dart`
  读取 `SLH_WORKING_SET_CONTEXT` 并传给 `_ChatSession` 的 assembler（帮助文本已
  列出），未新增 CLI 选项。不改变 prompt 资产/版本（v6/v10 仍固定），不改摘要/
  压缩策略/上下文管理器。
- R1：opt-in 后每次请求默认最多 3000 字符动态区（可按 API 调 500–8000）；预期
  收益是模型无需额外 `working_set get` 就能持续看到长任务目标/下一步/约束。**未做
  同任务 A/B，所以不默认开启、不宣称质量提升或节省**。R2：仅显式 env；现有预算
  检查覆盖；关闭为零。R3：已验证 stablePrefix 与它无关；只进 dynamicContext。
  回滚：不设 env 即回旧行为；环境变量去掉即可。
- 测试：`harness_prompt_assembler_test` +2（provider 每次刷新并改变 dynamicContext，
  stablePrefix 字节不变；与 summary 组合空行分隔并重算 token 估算；空白结果被
  忽略）；`workspace_read_only_tools_test` +1（经 `working_set` set 后 helper 返回
  untrusted 标题+compact JSON；更新后立刻反映；20 条决策→maxChars 500 截断并注记；
  clear 后为空）；`code_bootstrap_test` +1（默认 dynamicContext 空/stablePrefix 无
  working set；env=1 时只进 dynamicContext/不进 stablePrefix；实际用
  `HarnessPromptAssembler.assemble`）；`cli_code_session_test` +1（provider 仅
  opt-in，`systemPrompt` 不含状态，clear 后 provider 返回空）。全量 **156 测试
  通过**（domain 38、contracts 2、adapters 72、UI 26、app 18），格式 95 文件、
  架构 57 文件 0 违规、`flutter analyze` 无问题、`flutter build windows` Release
  成功；无模型调用（0 tokens），无新依赖。
- 限制：没有真实模型同任务 A/B，默认关闭，未证明收益；只读已有 working_set，
  不新增自动写入/遗忘/清理策略；状态未加密，仍提示不要写 secret（注入了用户
  自己写入的笔记，提示词会携带它）；同步读小文件；无 UI 开关（仅 env）；canonical
  路径不存在的 workspace 会退化用绝对路径（无状态可读）。未改 C4 受控输入等门。

### 4.29 LH-2.2 checkpoint_delete 显式删除（2026-12-20）
- 新工具 `checkpoint_delete`（只在显式 edit 的 `createCodingWorkspaceTools` 工具集；
  readonly 不暴露）：参数仅 `id`（字符串，`^[A-Za-z0-9_-]+$` 白名单，不接受 glob/
  路径/批量）；先用 `_readManifest(id)` 确认本工作区 checkpoint 存在且可读，再核对
  `cpRoot/id` 的 `FileSystemEntity.typeSync(followLinks:false)` 是普通目录（拒
  符号链接/文件），最后只 `deleteSync(recursive:true)` 该快照目录（manifest+blobs）。
  不触碰 workspace 文件、不运行 git、不删除其他 checkpoint 或其他工作区；不自动
  GC、无默认清理、无 UI 批量操作。缺失/非法/已删 id 返回明确 error；删除成功后
  `checkpoint_list` 不再列出、`checkpoint_restore` 失败，其他 checkpoint 仍可恢复。
- 提示资产不变（v6/v10 仍固定）；新工具语义完全在 schema/工具描述中，stable prompt
  不新增 token；edit 模式工具表新增、readonly 不注入。沿用既有 edit consent，无新增
  逐调用审批模型。
- 测试：`workspace_read_only_tools_test` +2——完整流程（两个 checkpoint → 改 workspace
  文件 → 非法 id/`../`/通配/缺失 id 拒绝 → 删除第一个、list 不显示、restore 失败、
  第二 checkpoint 仍可恢复、workspace 文件保持删除后的内容、再次删第一个报错、删
  第二个后 list 为空）；只读工具集不含/编码工具集含 `checkpoint_delete`。全量
  **158 测试通过**（domain 38、contracts 2、adapters 74、UI 26、app 18），格式 95
  文件、架构 57 文件 0 违规、`flutter analyze` 无问题、`flutter build windows`
  Release 成功；无模型调用、0 tokens、无新依赖。
- 限制：删除不可撤销（快照字节被删除）、无自动过期/批量 prune/容量统计/UI/撤销；
  需模型或用户从 `checkpoint_list` 自行选 id；无法恢复已删 checkpoint；无真实模型
  调用该新工具的端到端证据；未涉及 workspace 文件删除或 git 历史改写。

### 4.30 LH-3 bash/run_check 超时进程树终止与有界收尾（2026-12-20）
> 历史记录：其中 PowerShell helper 已被 LH-4（§4.31，Dart FFI Win32 Job Object）取代并移除；其“超时直接终止”策略又被 LH-6（§4.33，超时转后台 handoff）取代。
- 问题实测（修复前）：`timeoutMs=1000` 的 `sleep 8; echo late-after-child`
  8059ms 才返回，并读到 `late-after-child`。根因是 bash 本身被 kill 后，子进程
  仍持有 stdout/stderr 管道，旧的 `.join()` 等到子进程自然结束；超时语义被拖长
  且晚到输出污染结果。
- 设计验证（记录失败尝试，避免回归）：(1) 直接 `taskkill /PID <bash> /T /F`
  返回 exit 0 并声称终止了子进程，但 `sleep` 仍存活、管道未关闭；
  (2) MSYS `ps -W` 的 PGID + `kill.exe -s KILL -- -<pgid>` 能杀掉
  `/usr/bin/sleep`（探针从 8s 缩到约 1.5s），但对 `npm run test` 的 Windows
  原生 `cmd.exe`/`node.exe` 无效（`output_complete=false`，残留进程占用临时目录）。
  最终选择 **PowerShell Job Object helper**，统一覆盖 Git Bash/MSYS2 与其原生后代。
- 最终实现：新增 `_runBash` 供 `bash` 与 `_captureBash` 共用；用 StringBuffer +
  Completer 增量捕获 stdout/stderr。Windows 上：
  - `Process.start('powershell.exe', ['-NoProfile','-NonInteractive','-EncodedCommand',
    <Job helper script>])`；helper（一次性 C# P/Invoke）调用 `CreateJobObject`、
    `SetInformationJobObject(JobObjectExtendedLimitInformation=9, LimitFlags=0x2000
    KILL_ON_JOB_CLOSE)`、`AssignProcessToJobObject(GetCurrentProcess())` 把自身放入
    job；随后 bash 及所有后代自动继承 job。helper 用临时 ready 文件通知就绪，
    再从 env 读取 base64 的工作目录/原始 bash 路径；命令文本写到临时
    `slh_bash_cmd_<pid>_<stamp>.sh`，以 `& $exe --noprofile --norc $script`
    执行（避免 PowerShell 5.1 对带引号 command 的参数拆分），以 `$LASTEXITCODE`
    退出；helper 内清理自己的 SLH_BASH_JOB_* env。
  - 就绪等待最多 10s，**ready 之后才开始 `timeoutMs` 计时**（PowerShell 启动不占
    命令预算）；超时 `process.kill(helper)` → 进程退出关闭 job handle → OS 终止
    整个 job（含原生 cmd/node）；等待 helper 退出 ≤2s，等待 stdout/stderr 关闭
    ≤3s。`tree_terminated` 只有在 Windows 超时 + helper 退出已观察 + 两管道已关闭
    时才为 true；`output_complete=false` 时结果注明只展示 partial 输出。
    正常 helper 退出也会清掉遗留后代（bash 工具只有前台语义，不再留孤儿进程）。
    helper 启动失败/就绪前退出→ `_WorkspaceError`（stderr 摘要≤500 字符），失败
    结果如实；ready/命令临时文件在 finally 清理，实测无残留。
  - `bash` 结果的状态行改为 `TIMED OUT after … · process tree terminated` 或
    `… · process tree termination not confirmed`；管道未关时追加 `output streams
    did not close within 3s (partial output shown)`；exit code 取 helper 的
    `$LASTEXITCODE`（超时 kill 时为 -1）。正常 stdout/stderr 合并标记、cwd、spill、
    exit code 语义保持。
  - `run_check` 的 attempts 与证据 JSON 新增 `tree_terminated`、`output_complete`
    （顶层与最后一次 attempt）；文本 `last:` 行附树终止/输出完整性说明。
- R1/R2：未改 prompt 资产、工具 schema 或预算默认值，零新增常驻 token；无新依赖
  （PowerShell 5.1/.NET 为 Windows 自带）。成本是 Windows 每次 bash/run_check 多
  一次 helper 启动：本机两次 echo 探针 185–210ms（非基准）；换来可证实终止树与
  有界返回，并以超时路径的 8.0s→约 1.2s、晚到输出消失为证据。
- 测试：adapters 新增 2 个（总 76）——
  (1) `bash timeout kills the Windows child tree, stays bounded and drops late
  output`：真实 `sleep 3; printf late > late-marker.txt; echo late-after-child`
  + `timeoutMs=1000`，断言 TIMED OUT、process tree terminated、无 late-after-child、
  有 exit code 行、<6s 返回；再等 2.5s 标记文件不存在。
  (2) `run_check times out a hanging Node check with bounded tree termination fields`：
  npm+node 可用时创建 `package.json` + `hang.js`（无限 setInterval），`timeout_ms=2000`
  断言 FAIL/TIMED OUT/process tree terminated/hang-start/`<10s`，证据 JSON 与 attempts
  的 `timed_out`/`tree_terminated`/`output_complete` 均 true；跑后人工检查
  `hang_leftovers=0`、`ready_leftover=0`、`cmd_leftover=0`。
- 全量实际运行：**160 测试通过**（domain 38、contracts 2、adapters 76、UI 26、
  app 18），格式 95 文件 0 待改、架构 57 文件 0 违规、`flutter analyze` 无问题，
  `flutter build windows` Release 成功；无模型调用（0 tokens）。
- 限制：只在 Windows 11 + Git Bash 实测；macOS/Linux 仍是原来的直接 signal（无
  树保证，未验证）。helper 依赖 Windows PowerShell 5.1/.NET；每个 bash/check 有
  约 0.2s helper 启动开销；超时后退出码为 -1 而不再保留被终止命令的退出码；没有
  外部 CancelToken 路径（bash 工具只有 timeout）；没有后台 job/审批层改动；命令
  正常退出时会终止其后台遗留后代（只支持前台），不再保留旧的潜在孤儿泄漏；Node
  超时测试在缺少 npm/node 时跳过（本机实际执行并通过）。


### 4.31 LH-4 移除 bash/run_check 的 PowerShell helper：Dart FFI Win32 Job Object（2026-12-20）
> 后续：LH-5（§4.32）已把剩余桌面观察工具与测试的 PowerShell 调用也清除；本节的共享依赖/预算不在该节范围。
> LH-6（§4.33）又改为超时先转后台、由 agent 决定 wait/kill，不再自动 TerminateJobObject（Job Object 机制保留，显式 bash_job kill 使用它）。
- 用户决定：LH-3 的 PowerShell Job Object helper 虽让超时回归通过，但用户明确反对
  工具路径使用 PowerShell，选择「方案 A」：允许 adapters 在窄范围用 Dart FFI 直接
  调 Win32 Job Object 并移除 helper。ADR 见
  [0007](decisions/0007-win32-job-objects-in-adapters.md)。
- 新增 `packages/slh_adapters/lib/src/platform/win32_job.dart`（adapters 中唯一导入
  `dart:ffi`/`package:ffi` 的文件，不导出到公共入口）：
  - `Win32Job.createKillOnClose()`：`CreateJobObjectW` + `SetInformationJobObject`
    （ExtendedLimitInformation=9，`LimitFlags=0x2000` KILL_ON_JOB_CLOSE）；
    64 位结构布局在创建时校验 `sizeOf<...>() == 144`，不支持时明确
    `Win32JobException`；失败用 `GetLastError()` 带错误码。
  - `assignProcess(pid)`：`OpenProcess(PROCESS_SET_QUOTA|PROCESS_TERMINATE)` +
    `AssignProcessToJobObject` + 关闭临时进程 handle；`terminate()` 调
    `TerminateJobObject`；`close()` 关闭 job handle（触发 KILL_ON_JOB_CLOSE）。
  - `packages/slh_adapters/pubspec.yaml` 增加 `ffi: ^2.2.0` 直接依赖：同版本已由
    app 使用且在 `pubspec.lock`/`docs/third-party-notices.md`（BSD-3-Clause），
    **无新包/无新许可证/无 lock 版本变化**。
- 启动握手（消除 assign 竞态）：Windows 上 `Process.start(bash, ['--noprofile',
  '--norc','-c', <gate>])`；gate 只用 bash 内建 `IFS= read -r _slh_go` 阻塞在 stdin
  且尚未产生子进程 → Dart `assignProcess(process.pid)` → 写 `go\n` 并关闭 stdin →
  gate `exec "$SLH_BASH_JOB_EXE" --noprofile --norc "$SLH_BASH_JOB_SCRIPT"`
  （命令文本先写入临时 `.sh`，避免字符串引号/新行参数问题）。自此 bash 及所有后代
  都继承 job。超时 `TerminateJobObject(1)`（失败回退直接 kill）；根 bash 退出
  （正常或超时）后立即 `closeJob()` 触发 KILL_ON_JOB_CLOSE 清理遗留后代，再等待
  stdout/stderr 关闭 ≤3s；等待退出 ≤2s。ready 文件协议、`_bashJobWrapperScript`、
  `-EncodedCommand` 调用、`_powershellEncoded` 及 Windows 上的 PowerShell 依赖
  全部删除；`bash`/`run_check` 不再启动 PowerShell。非 Windows 仍直接 bash -
  signal 行为不变；`tree_terminated` 仅在 Windows+超时+退出已观察+输出已关闭为
  true；`run_check` 的 attempts/evidence 字段与文本注解保持 LH-3 语义。
- 架构窄例外：`tool/check_architecture.dart` 新规则——`slh_adapters` 只有
  `lib/src/platform/` 可导入 `dart:ffi`/`package:ffi`；`package:win32` 在
  adapters 始终违规；其它层不受影响（domain/UI 仍禁 FFI）。临时放
  `lib/src/code/zz_ffi_probe.dart`（dart:ffi）与 platform 内
  `zz_win32_probe.dart`（package:win32）实测 checker exit 1 报 2 违规，删除后
  `Architecture check passed: scanned 58 Dart files, 0 violations`。
  `docs/architecture.md`、`AGENTS.md`、README、ADR 0007 同步此唯一例外与回滚。
- 测试：新增 `test/platform/win32_job_test.dart`（Windows；createKillOnClose 成功、
  invalid PID assign 抛 `Win32JobException`、terminate 返回 true、close 后 assign
  抛 already closed）；既有真实 `sleep 3` bash 超时测试与 Node/npm 挂起 run_check
  超时测试在 FFI runner 下全过（无晚到输出、无残留、无临时 cmd 文件）；全量
  **161 测试通过**（domain 38、contracts 2、adapters 77、UI 26、app 18），格式
  97 文件 0 待改、架构 58 文件 0 违规、`flutter analyze` 无问题、`flutter build
  windows` Release 成功；无模型调用（0 tokens）。
- 成本实测（Windows 本机探针，非基准）：echo 三次 125/76/103ms（LH-3 为
  185–210ms）；`timeoutMs=1000` 的 `sleep 8` 探针 elapsed 1042ms（LH-3 1202ms、
  修复前 8059ms）且无 late 输出。R1/R2：未改 prompt/工具 schema/预算 → 零新增
  常驻 token；唯一依赖变更 `ffi ^2.2.0` 在 adapters 直接声明。
- 限制：仅 64 位 Windows + Git Bash 实测（结构布局硬校验 144，其它布局明确失败）；
  POSIX 仍是直接 signal 无树保证；桌面观察工具（`desktop_list_windows` 等）里的
  PowerShell 查询未改（用户本次要求的是 bash/run_check 路径）；没有外部 CancelToken
  路径；无后台 job；命令正常退出也会清掉 job 内后台遗留后代（前台语义）。


### 4.32 LH-5 清空剩余 PowerShell 调用：桌面观察改 Dart FFI（2026-12-20）
- 用户要求「彻彻底底把 PowerShell 的调用清理干净」。本批清掉 LH-4 后剩下的
  `desktop_list_windows` / `desktop_accessibility_tree` 的 PowerShell 调用与
  observation 测试里的 PowerShell WinForms 探针；`bash`/`run_check` 已于 LH-4
  移除 helper。
- 新增 `packages/slh_adapters/lib/src/platform/win32_desktop.dart`（同在 ADR 0007
  的唯一 FFI 目录，不导出公共 API）：
  - `listWin32Windows()`：`EnumWindows` + `IsWindowVisible` + `GetWindowTextW` /
    `GetWindowTextLengthW` + `GetWindowThreadProcessId` + `OpenProcess
    (PROCESS_QUERY_LIMITED_INFORMATION)`/`QueryFullProcessImageNameW`。只读枚举
    可见、有标题的顶层窗口（最多收集 500 个候选），按 pid/title 排序，标题折叠
    空白并截 300 字符，进程名取可执行文件 basename（打不开进程时 `unknown`）。
    工具保留原 `- hwnd N · pid P · process · title` 行格式、最多 80 行并加 12000
    字符上限截断注记；不输入/激活/截图。
  - `readWin32UiaTree(hwnd, maxDepth, maxNodes)`：`CoInitializeEx(MTA)` →
    `CoCreateInstance(CLSID_CUIAutomation / IID_IUIAutomation)` →
    `get_ControlViewWalker`（vtable slot 14）→ `ElementFromHandle`（slot 6）→
    迭代 DFS：`GetFirstChildElement`(4)/`GetNextSiblingElement`(6)，只读
    `get_CurrentControlType`(21)/`get_CurrentName`(23)/`get_CurrentIsEnabled`(28)/
    `get_CurrentAutomationId`(29)/`get_CurrentClassName`(30)/
    `get_CurrentIsOffscreen`(38)。control type ID 50000–50040 映射为与旧输出一致
    的名称（Button/Window/Pane/Text…）；每个 COM 对象显式 Release；HRESULT<0
    带 `0x…` 十六进制 error；`out` 指针为空用 `address == 0` 判定（修复了先写成
    nullable 比较导致空 sibling 被当有效节点、下一调用 E_POINTER 的问题）。
    `isCurrentTopLevelWindow` 用 IsWindow+IsWindowVisible+GetAncestor(GA_ROOT)
    校验；`hwnd` 必须来自当前可见顶层窗口。工具在独立 isolate 中运行读取，
    外层 `await` 20s timeout，超时 kill isolate 并返回 “timed out after 20s;
    no partial tree was returned”；Provider 若把底层 COM 调用永久卡住，Dart
    无法强杀该 native 线程，但调用者仍按时收到错误（见限制）。
  - `observation_tools.dart` 删除 `_axTreeScript`、`_utf16LeBase64` 及
    `powershell.exe` 启动；仍保留 depth/node/chars 上限与 Truncated 注记、
    untrusted 提示、字节标题等文本格式。无 prompt/工具 schema 变更 → 零新增 token。
- 测试：新增纯 Dart FFI fixture
  `packages/slh_adapters/test/fixtures/win32_probe_window.dart`（`CreateWindowExW`
  的 built-in `STATIC` 顶层窗口 + 两个 `STATIC` 文本 + `BUTTON`，输出 hwnd 后
  `GetMessageW` 循环），测试用 `Platform.resolvedExecutable --packages=…
  fixture title` 启动、读 hwnd、tearDown kill 并等待退出 + 100ms settle；
  observation 测试的 `_encodePowerShell`/`_probeWindowScript`/`powershell.exe`
  全部删除。Windows 句柄释放时序导致整文件运行时偶发 temp 目录清理 sharing
  violation；tearDown 改为对 `FileSystemException` 最多重试 10×100ms（真实测试
  通过，不是屏蔽业务错误）。
- 实际审计：`grep -rIn "powershell\|PowerShell" --include="*.dart"
  --include="*.yaml" --include="*.json" --exclude-dir=build --exclude-dir=.dart_tool
  .` 只剩 `workspace_read_only_tools.dart` 两处“禁止回退 cmd/PowerShell/WSL”的
  说明字符串与 fixture 的 “PowerShell-free” 注释；无 `powershell.exe`/`pwsh`
  启动点（observation tools 与测试已无进程调用）。
- 验证：**161 测试通过**（domain 38、contracts 2、adapters 77、UI 26、app 18；
  observation 真实窗口 smoke 仍通过：list 找到 hwnd/title，tree 读到
  `Read-only accessibility probe label`、`Probe action`(Button)、`Probe group`、
  `Nested probe text`，depth=0 / nodes=1 截断、坏 hwnd 拒绝）；格式 99 文件 0
  待改、架构 59 文件 0 违规、`flutter analyze` 无问题、`flutter build windows`
  Release 成功；无模型调用（0 tokens）。FFI `desktop_list_windows` 本机 3 次
  0–8ms（无子进程启动）。
- 限制：仅 Windows 11 实测；UIA 通过 COM 只读 Control View（不调用 pattern、
  不读 value/pattern 属性）；20s 是等待 isolate 的上限而非系统级 native 强杀
  保证；无截图/输入/应用授权 UI；fixture 窗口在测试期间短暂可见（自有窗口，
  tearDown 关闭）；macOS/Linux 仍为 unavailable。桌面观察的 schema/参数/输出
  格式保持兼容，`desktop_list_windows` 排序从原来 Get-Process 顺序改为 pid/title
  稳定排序，可能多列同进程的多个可见顶层窗口（凡有标题）。未做 C4 受控输入等。

### 4.33 LH-6 超时不再盲杀：先转后台 + `bash_job` 查看/等待/显式终止（2026-12-20）
- 用户反馈：超时主流做法是先转后台，让前台 agent 看情况再决定继续等还是杀，
  不应到点不问直接 kill。LH-6 将 `bash` / `run_check` 的超时分支从“到时终止”
  改为“handoff 到内存后台 job”；正常前台命令、exit code、cwd、spill 语义不变。
- 状态机：`_BashJob` 保存 `Process`、Windows `Win32Job`、stdout/stderr 持续收集、
  开始/完成时间、`timeoutReached`、`killRequested`、`outputComplete`、exit code；
  `complete()` 只执行一次。`_runBash` 在 `process.exitCode.timeout(timeoutMs)`
  抛出时**不调用 terminate/close**：`job.beginBackground()` 启动完成监视器，
  将 job 放入 `_Workspace._bashJobs`（id `bash_1` 递增）并返回 backgrounded；
  `bash` 返回 `TIMEOUT after Nms — command is NOT killed; it continues in the
  background.`（`isError=false`），含 state、elapsed、已捕获输出和
  `bash_job status/wait/kill` 的具体下一步提示。job 退出后监视器才关闭 job handle
  （清理遗留后代）、等两管道关闭≤3s、记录 exit code 与最终输出。
- 新工具 `bash_job`（仅 `createCodingWorkspaceTools` edit 工具面；readonly 不暴露）：
  - `list`：本 workspace session 的 job（`[running|completed|killed]`、elapsed、
    exit、命令摘要）；空时明确 “No background bash jobs”。
  - `status`：Background bash job id、state、command 摘要、timeout reached 说明、
    elapsed、exit code（未知写 `(not exited yet)`）、有界输出（stdout/stderr 各
    ≤5000 字符，头尾保留并注省略数）；running 时提示 wait/kill。
  - `wait`：`wait_ms` 100–30000（默认 5000），等 `job.complete()` 有界超时；
    超时只返回当前 running 状态，不 kill；完成返回 completed/exit code/输出。
  - `kill`：唯一主动终止入口；Windows `Win32Job.terminate(1)`（失败回退
    `process.kill(sigkill)`），等 exit≤2s，再 forceKill 等≤1s；完成后 state
    `killed`、exit code/终止后的输出如实显示；已结束 job 提示 not killed 原因。
  - 未知 id、缺 job_id、非法 action 都是 `SlhToolResult.error`；`bash_job` 只
    能看/等/杀本 workspace 工具实例的 job。
- 资源边界：最多 8 个 active background job；达到时新 bash 开始前给出明确
  `_WorkspaceError`（先用 list/wait/kill）。总记录最多保留 16 个，超出时清理最旧
  的 completed；active 不清理。超时是创建后台 job 的唯一入口，无自动 TTL/自动
  kill；job 在进程退出时因 Job Object 句柄关闭被 OS 清理；只在内存，工具实例/
  进程重启后不恢复。job 的完整输出缓冲与前台一样累积在内存（查询输出有界，
  每个 stream 只显示 5000 字符）；输出量很大的后台 job 可能占用较多内存。
- `run_check` 超时同样 handoff：attempt 记 `state: 'backgrounded'`、`job_id`、
  `timed_out: true`、`passed: null`、`elapsed_ms`；不自动重试（避免两个同 check
  并发）。返回 `check … — RUNNING IN BACKGROUND (NOT PASS/FAIL)`（`isError=false`
  + 下一步 bash_job 指令）。证据 JSON：`status: 'backgrounded'`、`passed: null`、
  `exit_code: null`、`timed_out: true`、`background_job_id`、`elapsed_ms`、
  `attempts`、`failure_hints: []`、stdout/stderr log（handoff 时的部分快照）；
  该证据是 provisional snapshot，job 后续完成后不会自动改写，用 `bash_job` 看
  最终状态/输出。正常完成 check 的证据移除已不适用的 `tree_terminated`，保留
  `output_complete`；正常 PASS/FAIL、attempts≤2、hints、logs 回归通过。
- 成本/R1：无新依赖、无新权限、未改 prompt 资产。工具描述/输入 schema 有改动：
  `bash` description 指明超时 handoff；新增 `bash_job` 定义。按源码块计约
  +1427 字符（bash 块 868→1131 字符，新增 bash_job 块约 1164 字符），这是
  edit/observe 工具面的每请求 schema 成本，**不是零 token**；未用精确 tokenizer
  测量（不能冒充精确数）。
- 测试（adapters 77→79，+2：原 1 个直接 kill 超时测试改为 3 个 handoff 测试）：
  - `bash timeout hands off to a background job that can be inspected and awaited`：
    真实 `sleep 2; echo ...; marker`，`timeoutMs=1000` 返回 `isError=false`、
    `bash_1: running`、无输出快照；`bash_job status` running；`wait_ms=200` 后仍
    running（且不杀）；`wait_ms=6000` 后 `completed`、exit 0、出现
    `after-timeout`/`late-after-child`、marker 文件写入；list 显示 completed。
  - `bash timeout can be explicitly killed with bash_job kill, dropping late output`：
    `sleep 3; printf late > marker; echo late-after-child` 超时→running；显式
    `kill` 后 `job tree terminated`、state `killed`、无 stdout；3.5s 后 marker
    仍不存在；再 status 仍 killed 且无 late 输出。
  - `bash_job is edit-only and reports unknown jobs and invalid input`：readonly
    无该工具；edit 有；unknown id/bad action/no id 都是 error；list 空态。
  - `run_check timeout hands a hanging Node check to background and can be killed`：
    真实 npm/node `hang.js`，`timeout_ms=2000` 返回 `RUNNING IN BACKGROUND`、
    `NOT PASS/FAIL`、`hang-start`、job id；证据 `status=backgrounded`、
    `passed=null`、`exit_code=null`、`timed_out=true`、`background_job_id`、
    attempts 长度 1 state backgrounded；`bash_job status` running；`bash_job kill`
    → `job tree terminated` + `killed`。
  - 全量：**163 测试通过**（domain 38、contracts 2、adapters 79、UI 26、app 18）、
    格式 99 文件 0 待改、架构 59 文件 0 违规、`flutter analyze` 无问题、
    `flutter build windows` Release 成功；无模型调用（0 tokens）。
- 限制：仅 Windows 11 实测；超时后 job 需要 agent 主动查看/等待/显式 kill，未处理
  的后台 job 会继续运行到进程退出（无自动 TTL，这是刻意的“不偷偷杀”）；后台输出
  无 ring buffer/spill 上限（仅查询展示有界）；不跨重启/连接持久化；不新增
  `bash` 非超时约束或审批；`bash_job` 的 schema 成本见上。历史 §4.30/§4.31 的
  “超时直接 TerminateJobObject” 是 LH-3/4 的旧策略，已被本节取代（Job Object
  机制仍保留，显式 `bash_job kill` 使用它）。

### 4.34 LH-7 真实 Dart/Flutter 诊断与文件版本关联（2026-12-20）
- C5「Code intelligence」的第一个独立小步（不是完整 LSP）：让 edit 工具面能调用真实
  Dart analyzer，得到结构化诊断并绑定分析时刻的文件 SHA-256。无新依赖、无 prompt
  资产变化、无审批/编辑权限变化。
- 新工具 `code_diagnostics`（只在 `createCodingWorkspaceTools`，readonly 工具面
  不含；readOnly=true 只是语义，工具只读）：
  - 输入：可选 `paths`（最多 20 个 workspace 相对文件/目录，默认 `.`；经
    `_canonicalExisting` 做 containment + symlink 校验）；可选 `min_severity`
    `error|warning|info`（默认 warning）；`max_items` 1–100（默认 50）；
    `timeout_ms` 1000–120000（默认 60000）。错误类型/空路径/越界/不存在/>20 条/
    非法 severity 都明确 error。
  - 用 `resolveDartExecutable(override: dartPath)` 找 Dart：显式参数或
    `SLH_DART_PATH`（文件不存在→null）；`Platform.resolvedExecutable` basename
    为 `dart` 时直接用；Windows 探测 `FLUTTER_ROOT/FLUTTER_HOME` 的
    `bin/cache/dart-sdk/bin/dart.exe`、PATH 的 `dart.exe`、`where dart` 的
    `dart.exe` 或由 `dart.bat` 推导 `cache/dart-sdk/bin/dart.exe`；非 Windows 找
    `/usr/local/bin/dart`、`/usr/bin/dart`，否则 `'dart'`。找不到时 error
    “Dart executable not found … set SLH_DART_PATH”。`createCodingWorkspaceTools`
    新增可选 `dartPath` 参数（测试缺 SDK 用）。
  - 执行：`Process.start(dart,[analyze,--format,machine,...targets], cwd:
    canonicalRoot)`，cwd 固定 workspace，stdout/stderr UTF-8 捕获；超时
    `process.kill()`，等 exit≤2s，管道≤2s，返回
    `dart analyze timed out after Nms; the analyzer process was stopped.`。
    ProcessException 返回安装/路径指引。exit code 3（有诊断）是成功观察，不把
    error 结果当工具失败；无可用诊断且 exit!=0（且没有低于阈值的诊断）才报
    `dart analyze failed (exit N): stderr`（clip）。
  - 解析：每行 `SEVERITY|TYPE|ERROR_CODE|FILE|LINE|COLUMN|LENGTH|MESSAGE`（前 7
    个 `|` 分割，消息可含 `|`），只接受 ERROR/WARNING/INFO（rank 3/2/1），按
    min_severity 过滤；`FILE` 转绝对再验在 workspace 内，输出时 `p.relative` 为
    `/` 相对路径，绝不输出根绝对路径；workspace 外跳过并计数。空/不识别行跳过。
  - 输出：标题（read-only、工具、severity）；`ERROR lib/bad.dart:1:5 [CODE]
    message` 行（message 单行、最多 500 字符加 `…`）；`Summary: N shown of M
    matched (K below severity threshold; L outside workspace skipped)`；
    `max_items` 截断注记；每个出现文件的
    `- <rel> sha256:<64位hex>`（分析后读取当前字节计算，缺文件 `(unavailable)`）；
    stderr（clip）；`[analyzer exit code: X · Nms]`。整个文本经
    `_clipBashOutput(..., 20000)` 严格 ≤20000 字符（修复该 helper 之前头尾保留
    + 省略注记可能超出 maxChars 的问题：循环缩小 edges 直到总长≤max）；默认/
    消息/文件版本/摘要一起截断写 `chars omitted`。
  - 只读：不写文件，不创建 `.dart_tool`（测试断言），**不修改
    `_observedHashes`** —— 诊断后直接 edit_file 仍因未 read_file 被拒绝（测试）。
    文件版本 hash 单独读取，不授予编辑权限。
- 成本/R1：无新依赖/新权限/新 prompt 资产；`code_diagnostics` 源码块约 1358 字符
  加到 edit 工具面的每请求 schema，是真实常驻成本（非零 token；未用精确 tokenizer
  测量）。换来：模型在改前/改后可直接按真实 analyzer 的结构化错误列表修复，
  不必只靠未结构化 run_check 尾部；可重新诊断用文件 hash 判断报告是否过期。
- 测试：新 `test/code/code_diagnostics_test.dart`（真实 `dart analyze`，不 mock）：
  1. 临时真实 Dart 包（good/bad/warn/info）：默认 warning 给出真实 ERROR
     BODY_MIGHT_COMPLETE_NORMALLY/MISSING_FUNCTION_BODY、WARNING UNUSED_IMPORT/
     UNUSED_LOCAL_VARIABLE；exit code 3 仍 isError=false；包含分析时 bad/warn
     sha256；无 host 绝对路径；无 `.dart_tool`；诊断后未读 edit 被拒；`max_items:
     1` 只有 1 条诊断且 skippedBelow=0、出现 Truncated；仅 good.dart → No
     diagnostics; exit 0；仅 warn + min_severity error → No diagnostics 且
     `1 below severity threshold`；修好 bad 后重诊断 → No diagnostics；60 行超长
     noisy.dart（长标识符）→ 输出严格≤20000 且含 `chars omitted`。
  2. 输入/安全/暴露：readonly 无 code_diagnostics、edit 有；`../outside.dart`
     → outside workspace；缺文件 → does not exist；paths=42 → must be an array；
     21 条 → at most 20；min_severity=fatal → error；dartPath 指向不存在→
     “Dart executable not found”。
  3. 超时：Windows 用 slow-dart.bat 假 analyzer（ping 等待）`timeout_ms=1000`
     → `timed out after 1000ms` + `analyzer process was stopped`，耗时 <6s；
     清理对假进程延迟做 20×100ms 重试（真实 analyzer 无残留）。
  - 全量：**166 测试通过**（domain 38、contracts 2、adapters 82、UI 26、app 18；
    adapters 79→82，新增 3 测试）、格式 100 文件 0 待改、架构 59 文件 0 违规、
    `flutter analyze` 无问题、`flutter build windows` Release 成功；无模型调用
    （0 tokens）；全量 163 baseline 保持并 +3。
- 限制：只支持 Dart/Flutter analyzer（JS/TS、Python 等另需真实实现，不假装支持）；
  不是完整 LSP：无定义/引用/符号大纲/重命名/自动修复；每个调用重新分析，无缓存/
  文件监听；使用项目自身 analysis_options/package config 和 Dart SDK 版本；stdout
  machine 行不认识会跳过；分析过程中文件若被外部修改，事后 hash 可能与 analyzer
  读到的版本有竞争，需重跑确认；timeout 只杀直接 dart 进程（真实 analyzer 尝试时
  无子进程残留；测试的慢 .bat 其子 ping 会短暂占 cwd，teardown 已重试）；
  仅 Windows 11 实测，其他平台未验证；未做 `flutter analyze` 专用前端。

### 4.35 LH-8 Dart LSP 符号大纲（code_symbols，2026-12-20）
- C5 Code intelligence 第二步：在真实诊断（LH-7）之上，新增 edit 工具面只读
  `code_symbols`，用**官方 Dart language server**（`dart language-server
  --protocol=lsp`，LSP JSON-RPC over stdio）拿真实 `textDocument/documentSymbol`
  大纲；不是正则/近似/假数据。readonly 工具面不含；无新依赖、无 prompt 资产改动。
- 新文件 `packages/slh_adapters/lib/src/code/dart_lsp_client.dart`（纯 Dart）：
  - `DartLspDocumentSymbol.fromJson`：解析 LSP DocumentSymbol（name/detail/kind、
    range start/end、selectionRange start/end、children），位置整数校验；缺字段
    明确 `DartLspException`。`readDartDocumentSymbols` 每次启动独立 server：
    `dart language-server --protocol=lsp --client-id=slh-code-symbols --client-version=0.1`；
    send initialize（rootUri/workspaceFolders/processId；advertise
    hierarchicalDocumentSymbolSupport）→ 等 response → initialized → didOpen
    (languageId dart, version 1, text) → documentSymbol → shutdown → exit →
    finally kill/等 exit≤2s。不会调用编辑/rename/completion 等。
  - `Content-Length` framing：自行读 stdout 字节、找 `\r\n\r\n`、解析
    `Content-Length`（0..4MiB，非法→明确 error）、UTF-8 JSON 解码；`_readMessage`
    用总体 deadline（默认 20s，可由工具 `timeout_ms` 1000–60000 配置）并在
    `process.stdin` 不 flush 下发送；server stderr 后台 drain（最多 2000 字符用于
    错误）；
  - server-to-client request：`workspace/configuration` 回 null 数组、
    `workspace/workspaceFolders` 回 rootUri；其它给 null 防协议阻塞；通知
    （`$/analyzerStatus`、publishDiagnostics 等）忽略；坏帧/坏 JSON/缺字段/
    initialize 超时/EOF 关闭/客户端发送失败 → `DartLspException`，最终 error；
  - 超时中止：`StreamIterator.moveNext().timeout(remaining)` → TimeoutException，
    外层 `DartLspException('Dart language server timed out after Nms; the server
    was stopped.')`；finally close stdin、kill、等退出、dispose stderr。
- 新工具 `code_symbols`（edit 工具面、readOnly=true）：
  - 输入 `path`（必填，经 `_canonicalExisting` containment + symlink 校验，必须
    为现存普通 `.dart` 文件；目录/非 dart/不存在/越界明确 error）、`max_items`
    1–100（默认 50）、`timeout_ms` 1000–60000（默认 20000）。
  - 调用 `resolveDartExecutable(override: dartPath)`（LH-7 的同一解析器）；缺
    SDK 时 “Dart executable not found … set SLH_DART_PATH”。
  - 读取文件字节 → `utf8.decode` → 计算 SHA-256 → 把同一文本交给 LSP didOpen；
    不写文件、不建 `.dart_tool`、**不修改 `_observedHashes`**（测试确认
    code_symbols 后直接 edit_file 仍因未 read_file 被拒）。
  - 输出：标题（LSP documentSymbol via dart language-server; read-only）；
    `file: <rel>`；`file sha256: <64hex> (at query time; re-run after edits)`；
    按 LSP `children` 递归的缩进大纲，每行 `- <Kind> <name> [detail=…]
    [container=…] range=L:C-L:C selection=L:C-L:C`（1-based line:col）；
    `Summary: N shown of M symbols (max_items X).`；`max_items` 截断写
    `Truncated: item budget N reached; M total symbols in this file.`；空结果
    “No document symbols returned.”。整个文本 `_clipBashOutput(..., 12000)` 严格
    ≤12000 字符并带 `chars omitted` 注记。SymbolKind 1–26 映射（Class/Method/
    Constructor/Field/Enum/Function/Variable 等）。
  - 无缓存/无常驻 server，每次新起进程；`timeout_ms` 作用到整次方言（含
    shutdown 前的响应等待；shutdown best-effort）。
- 成本/R1：无新依赖/无 prompt 资产/无审批变化。`code_symbols` 源码块约 1161 字符
  加入 edit 工具面每请求 schema（非零 token，未精确 tokenizer 测量）；换来真实
  LSP 符号大纲/范围/层级以支持结构化定位（而不是 grep 猜测）。
- 测试：新 `test/code/code_symbols_test.dart` 3 个用例，真实临时 Dart 包 +
  真实 Dart language server（不 mock）：
  1. 基础 sample.dart（class/field/ctor/method/enum/enum entries/top-level
     function/const）真实 9 symbols：断言 `Class Greeter`、`Field name`、
     `Constructor Greeter`、`Method greet`、`Enum Mood`、`Function topLevel`、
     `Variable answer`、`detail=(String who)`、`container=Greeter`、
     `range=1:1-5:2`、`selection=1:7-1:14`、文件 sha256、无 host 绝对根路径、
     无 `.dart_tool`、诊断后未 read 的 edit 被拒；`max_items:1` → 1 个符号行、
     `Truncated: item budget 1 reached`、≤12000；生成 big.dart（30 classes×4
     长名 methods）`max_items:100` → 输出 ≤12000 且 `chars omitted`。
  2. 输入/安全/暴露：readonly 无 code_symbols、edit 有；缺 path、missing file、
     `../outside.dart`、目录、pubspec.yaml 非 dart、dartPath 不存在均明确 error。
  3. Windows 假慢 `.bat` + `timeout_ms=1000` → `timed out after 1000ms`，
     耗时<6s；假 closed `.bat` `exit /b 3` → `closed its output` error（清理由
     teardown retry 防子 ping 短暂占用 cwd）。
  - 全量：**169 测试通过**（domain 38、contracts 2、adapters 85、UI 26、app 18；
    adapters 82→85，+3 测试）、格式 102 文件 0 待改、架构 60 文件 0 违规、`flutter
    analyze` 无问题、`flutter build windows` Release 成功；无模型调用（0 tokens）；
    166 基线保持并 +3。
- 限制：只支持单个 `.dart` 文件 documentSymbol（Flutter 项目里 Flutter widget
  也由 Dart analyzer 给出）；不做 definitions/references/rename/completion/
  workspace symbol；每次新起 server（开销 ~秒级，未精确基准）；依赖项目
  analysis_options/SDK；LSP 响应未知/扩展字段忽略；只 Windows 11 实测；输入
  大文件会直接交给 LSP（输出有界但不限制文件字节）；超时/进程清理为直接
  kill（非 job object）；stdout EOF 时错误包含 server stderr 截断。

### 4.36 LH-9 Dart LSP 定义与引用导航（code_definition / code_references，2026-12-20）
- C5 Code intelligence 第三步：在 LH-8 `code_symbols` 的真实 LSP 会话之上增加只读
  `code_definition` 与 `code_references`（edit 工具面；readonly 不暴露）；不调用
  rename/completion/applyEdit 等写操作。无新依赖、无 prompt 资产改动。
- `dart_lsp_client.dart` 扩展/重构：
  - 抽共享 `_withDartDocumentConnection`（start `dart language-server --protocol=lsp
    --client-id=slh-code-intel`、initialize + capabilities documentSymbol/
    definition.linkSupport/references、initialized、didOpen；调用 action；最后
    shutdown/exit；finally close stdin/kill/等退出/dispose）。原 `code_symbols`
    迁移到该共享层，LH-8 全部回归仍通过；
  - 新增 `DartLspLocation`：解析 LSP `Location`（uri+range）与 `LocationLink`
    （targetUri+targetRange+targetSelectionRange），支持结果 null/list/single
    object；position 仍为 0-based UTF-16 code units（由工具将 1-based 输入减 1）；
  - `readDartDefinitions`（textDocument/definition）与 `readDartReferences`
    （textDocument/references，context.includeDeclaration）复用同一 LSP framing/
    timeout/stderr drain/错误体系；`initialize` 增加
    `textDocument.definition.linkSupport=true` 与 `references: {}`；
  - 仍每调用新起独立 server；坏帧/坏 JSON/缺字段/超时/EOF 关闭 → 明确
    `DartLspException` error。
- 两个新工具（edit 工具面只读，readOnly=true）：
  - `code_definition` / `code_references`：`path` 必填并经 `_canonicalExisting`
    containment/symlink 校验，必须现存普通 `.dart` 文件；`line`/`column` 必填
    1-based positive int，且验证 line ≤ 行数、column ≤ 该行代码单元数+1（超出
    “outside … lines/columns allowed”）；可选 `max_items` 1–100（默认 20）、
    `timeout_ms` 1000–60000（默认 20000）；references 可选
    `include_declarations` bool（默认 false，非 bool error）。
  - 输入位置传给 LSP 为 0-based `(line-1, column-1)`；输出统一回 1-based：每项
    `- <path> range=L1:C1-L2:C2 selection=L1:C1-L2:C2`；workspace 内目标显示
    相对路径，查询时对每个目标 workspace 文件附 SHA-256（`file versions`）；
    workspace 外/非 file URI 显示截断原文并标 `[outside workspace; not hashed]`，
    不读不 hash 外部文件；完全相同的位置去重；Summary 显示 `shown of unique`；
    `max_items` 截断写 item budget 注记；整段严格 ≤12000 字符
    (`_clipBashOutput`)。
  - 无结果：definition/references 都返回 isError=false 的
    `No definition/references found at that position.`。
  - 只读：不写文件、不建 `.dart_tool`、**不改 `_observedHashes`**；测试确认
    code_definition 后直接 edit_file 仍因未 read 被拒；不泄露 workspace 根绝对
    路径（workspace 内仅相对）。
  - 成本/R1：无新依赖/无 prompt 资产；两个 tool schema 源码块约
    code_definition 1258 + code_references 1366 = ~2624 字符进入 edit 工具面每请求
    schema（非零 token，未精确 tokenizer 测量）。换来真实 go-to-definition/
    find-references（Local/LocationLink/selection 信息）。
- 测试：新 `test/code/code_navigation_test.dart` 4 个，真实临时 Dart 包 + 真实
  language server 不 mock：
  1. code_definition：sample `Greeter('world')` 调用点 (line10,col13) 返回
     constructor 目标 `range=3:3-3:22 selection=3:3-3:10`；function `add`
     (line11,col17) → `range=7:1-7:32 selection=7:5-7:8`；method `greet`
     (line12,col11) → `range=4:3-4:44 selection=4:10-4:15`；空白位置 →
     No definition；source line/column + source sha256 + 目标 workspace 文件
     sha256；无根绝对路径、无 `.dart_tool`；未 read 的 edit 被拒。
  2. code_references：从 greet 声明 (line4,col10) 默认 include_declarations=false
     → 含 `range=12:` 不含 `range=4:`；true → 同时含 `range=4:` 与 `range=12:`；
     `max_items:1` → `Summary: 1 shown of …`、`Truncated: item budget 1 reached`、
     仅一条 location 行、≤12000 字符；`include_declarations:false` 文本。
  3. 输入/安全/暴露：readonly 无这两个工具、edit 有；两工具分别验证 missing file、
     `../outside.dart`、目录、pubspec.yaml、缺 path、line=0、column=0、line 超界、
     column 超界、dartPath 不存在 → 明确 error。
  4. Windows 假慢 `.bat` + timeout_ms=1000 → `timed out after 1000ms`，耗时<6s；
     清理 retry 防子 ping 占 cwd。
  - 全量：**173 测试通过**（domain 38、contracts 2、adapters 89、UI 26、app 18；
    adapters 85→89，+4）、格式 103 文件 0 待改、架构 60 文件 0 违规、`flutter
    analyze` 无问题、`flutter build windows` Release 成功；无模型调用（0 tokens）；
    169 基线保持并 +4。
- 限制：只读 definition/references（无 rename/completion/code actions/workspace
  symbols）；只支持单个 `.dart` source；每调用新起 LSP server（秒级开销，未建
  精确基准）；使用项目 analysis_options/SDK；目标在 workspace 外时只展示 URI 不
  hash；位置 validation 只用行长度近似列边界；分析过程中文件变化存在位置/hash
  竞争，需重跑；仅 Windows 11 实测；timeout 直接 kill 子进程（非 job object）。

### 4.37 LH-10 Dart LSP 补全与重命名预览（code_completion / code_rename_preview，2026-12-20）
- C5 Code intelligence 第四步：在真实只读定义/引用导航之外，新增只读补全
  `code_completion` 与重命名**预览** `code_rename_preview`（edit 工具面；readonly
  不暴露）。仍不应用 WorkspaceEdit、不写文件、不改 `_observedHashes`、不新增依赖、
  不改 prompt 资产。
- `dart_lsp_client.dart` 扩展：
  - `DartLspCompletionItem`/`DartLspCompletionList.fromJson` 解析 CompletionList
    (`isIncomplete`+items) 或 CompletionItem[]；读取 label/kind/detail、insertText
    （无则 textEdit.newText 或 label）、preselect；
  - `readDartCompletion` 请求 LSP `textDocument/completion`（position 0-based +
    context.triggerKind=1）。**真实 Dart server 在 didOpen 后立即 completion 会
    返回空列表（分析未就绪）；测试证明 1.5s 后同请求返回 6 items，而先发一个
    `textDocument/documentSymbol` 分析 barrier 后 completion 立即返回 6 items（约
    0.7s 总耗时）。因此实现先发 documentSymbol（结果丢弃）作为分析屏障，再发
    completion；测试不依赖固定 sleep**；
  - `DartLspTextEdit` + `_parseDartWorkspaceEdit` 解析 `changes` map 与
    `documentChanges` 的 TextDocumentEdit（`textDocument.uri`+`edits`），支持
    AnnotatedTextEdit 同形字段；资源操作不应用；`readDartRenamePreview` 请求
    LSP `textDocument/rename`（newName）；无变更返回空；
  - 复用 `_withDartDocumentConnection` 的 stdio framing、initialize/initialized/
    didOpen、timeout、stderr drain、shutdown/exit、finally kill。新客户端 capabilities
    保持 definition linkSupport/references/documentSymbol。
- 两个新工具（edit 工具面只读，readOnly=true）：
  - 共享 `_readDartPositionInput`：path 经 `_canonicalExisting` containment/
    symlink 校验并必须现存普通 `.dart` 文件；line/column 必须 1-based positive
    且在文件行数/列长度内；不合法/越界明确 error；读字节 UTF-8 解码、计算源
    SHA-256，但**不写 `_observedHashes`**。
  - `code_completion`：输入 path/line/column + `max_items` 1–100（默认20）/
    `timeout_ms` 1000–60000（默认20000）；输出 source line/column、source sha256、
    `completion list: N shown of M returned; is_incomplete=…`、每项
    `- label [Kind] detail=… insert=… [preselect=true]`（label/insert 截断 160/200
    字符，detail 200），Summary、max_items 截断注记；空结果明确；整段严格
    ≤12000 字符。
  - `code_rename_preview`：输入 path/line/column + `new_name`（必填；正则
    `^[A-Za-z_$][A-Za-z0-9_$]*$` 校验，纯 ASCII 标识符，不查关键字交 LSP）+
    max_items 1–100（默认50）/timeout_ms；输出 header（READ-ONLY — preview only,
    no files modified）、source line/column+sha256、new_name、edits count、每个
    edit 的 workspace 相对 path/1-based `range=L:C-L:C new=<newText>`（newText 240
    字符截断）、workspace 外 URI 截断标 `[outside workspace; not hashed]`、目标
    workspace 文件 SHA-256、max_items 截断、IMPORTANT 仅预览不修改；
    整段≤12000 字符。**不写任何文件，不调用 applyEdit**。
  - 无结果：completion 返回空+is_incomplete=false；rename 返回
    `No rename edits returned at that position.`（isError=false）。
  - 成本/R1：无新依赖/无 prompt；code_completion 源码块约 1245 字符 +
    code_rename_preview 约 1342 字符 = ~2587 字符 edit 工具面每请求 schema
    成本（非零 token；未精确 tokenizer）。
- 测试：新 `test/code/code_completion_rename_test.dart` 4 个，真实临时 Dart 包 +
  真实 language server 不 mock：
  1. completion at `lib/complete.dart` line8 col5（`g.`）→ 6 实际 items，包含
     `greet`/`name` 与 `is_incomplete`；source sha256、无 root 绝对路径、无
     `.dart_tool`；`max_items:1` → Summary 1 shown of、item budget 1 截断、仅
     1 条 `- ` 行、≤12000。
  2. rename preview at `lib/nav.dart` line4 col10 `new_name=welcome` → 真实
     WorkspaceEdit preview 含 `range=4:10-4:15 new=welcome` 与
     `range=12:11-12:16 new=welcome`、source/目标 SHA-256、无根路径、文件内容
     与 before 逐字相等、无 `.dart_tool`；`max_items:1` → 1 shown of + Truncated；
     预览后未 read 的 edit_file 仍被拒（不改 `_observedHashes`）。
  3. 两工具 readonly 不暴露/edit 有；missing/`../outside`/目录/非 .dart/line=0/
     line 越界 错误；`new_name` 缺/bad-name 错误；dartPath 不存在 “Dart
     executable not found”。
  4. Windows 假慢 `.bat` + completion `timeout_ms=1000` → `timed out after
     1000ms`（<6s），清理 retry 防子 ping 占 cwd。
  - 全量：**177 测试通过**（domain 38、contracts 2、adapters 93、UI 26、app 18；
    adapters 89→93，+4）、格式 104 文件 0 待改、架构 60 文件 0 违规、`flutter
    analyze` 无问题、`flutter build windows` Release 成功；无模型调用（0 tokens）；
    173 基线保持并 +4。
- 限制：只读 completion + rename 预览；不应用 WorkspaceEdit、不自动插入代码、
  不调用 code actions/rename apply；只支持单个 `.dart` source；每调用新起 language
  server；completion 依赖 documentSymbol 分析 barrier（Dart server 行为，已实测）；
  workspace 外 edit URI 只显示不 hash；查询期间文件变化有竞争需重跑；仅 Windows
  11 实测；timeout 直接杀 language server（非 job object）。

### 4.38 LH-11 受控应用 Dart LSP 重命名（code_rename_apply，2026-12-20）
- LH-10 只读 `code_rename_preview` 之后，新增 edit 工具面**可写** `code_rename_apply`
  （readOnly=false；readonly 工具面不暴露）。只应用真实 Dart LSP
  `textDocument/rename` 的 text edits；无新依赖、无 prompt 资产变化。
- 输入校验：复用 `_readDartPositionInput`（path 经 `_canonicalExisting`
  containment/symlink；`.dart` 现存普通文件；1-based line/column 在文件范围）；
  `new_name` 必填且匹配 Dart 标识符正则（不查关键字交 LSP）；`timeout_ms`
  1000–60000 默认 20000。只读源文件必须先有 fresh `read_file`：
  `_observedHashes[src] == src.hash`，否则 fail（不再自动/隐式标记可编辑）。
- LSP 结果到受控写入：
  - `readDartRenamePreview` 的每个 text edit：URI 必须是 `file` scheme → `toFilePath`
    → `_canonicalExisting`（拒绝 workspace 外/不存在/symlink 逃逸）；必须普通文件；
    按 canonical path/range/newText 去重后按文件分组。
  - 每个受影响文件：必须有 `_observedHashes[path]` 且当前 SHA-256 等于观察值；
    source 还必须仍等于本次 LSP 请求时的 `src.hash`；rewrite 前检查所有文件
    （**先全部预检再写**，未读/陈旧时一个字节都不写）。
  - range→offset：`_lspOffsetForPosition`（0-based UTF-16 line/character，支持
    `\r\n` 时排除 `\r`）；`_applyDartRenameTextEdits` 按 start 升序验证
    end≥start、无重叠，再**从后往前**以原始文本偏移应用，保持其余字节/换行；
    `utf8.decode/encode`；no-op 文件跳过；全部 no-op → error 不写。
  - 写入：`_originals.putIfAbsent(path, originalBytes)` 保存 first-edit 原字节供
    `restore_file`；`_atomicWrite` 原子写每文件；写后 read-back SHA-256 必须等于
    预期；任一写入/read-back 失败 → 逆序 `_atomicWrite` 已写原字节做回滚；返回
    error 说明回滚成功或 incomplete，且 **不更新** `_observedHashes`；全部成功后
    才把 `_observedHashes` 更新为 new hash。
  - 成功输出 ≤12000 字符：应用到 new_name、file(s) 数、text edit 总数、source
    line/column、每个文件 `- rel: N edit(s) · sha256 old → new · read-back
    verified`、`restore_file` 可回退提示。失败均 isError=true 且不修改文件。
- 成本/R1：`code_rename_apply` schema/source block 约 1409 字符进入 edit 工具面
  每请求（非零 token，未精确 tokenizer）；无新依赖。
- 测试：新 `test/code/code_rename_apply_test.dart` 4 个，真实临时 Dart 包 + 真实
  language server（不 mock）：
  1. 单文件：read_file 后 apply greet→welcome，真实改 2 处（声明与调用），内容
     含 `String welcome(String who)` / `g.welcome('you')`、无 `g.greet`；无
     `.dart_tool`；`_observedHashes` 更新后可免再读继续 edit_file（replace_all
     welcome→salute 成功）验证哈希更新。
  2. 多文件：read lib/a.dart+lib/b.dart 后 class WidgetModel→RenamedWidget，
     两个文件都改（`class RenamedWidget`、`RenamedWidget()`）且无旧名；
     `restore_file` 分别恢复两文件为原始字节。
  3. fail-closed：未 read source 直接 apply → error 且文件不变；只 read a.dart
     就 apply → error 提到 lib/b.dart，a/b 都未写；read 后外部改文件 → stale
     error，外部内容保留。
  4. 校验/暴露：readonly 无 / edit 有；spec.readOnly=false；非法 new_name、缺
     new_name、line 越界、空白位置 no edits 都 error 且文件不变。
  - 全量：**181 测试通过**（domain 38、contracts 2、adapters 97、UI 26、app 18；
    adapters 93→97，+4）、格式 105 文件 0 待改、架构 60 文件 0 违规、`flutter
    analyze` 无问题、`flutter build windows` Release 成功；无模型调用（0 tokens）。
- 限制/未直接测试：只应用 `textDocument/rename` 的 text edits，不支持/不应用
  文件重命名等 resource operations（LSP 符号 rename 实测为 text edits）；写失败
  回滚与 read-back mismatch 分支已实现但没有确定性 IO 故障注入测试；仅支持
  单 `.dart` source、无常驻 server、每调用新起服务器；workspace 外目标拒绝
  （不写外部）；只 Windows 11 实测。

### 4.39 LH-12 Dart LSP 工作区符号搜索（code_workspace_symbols，2026-12-20）
- C5 Code intelligence：在 LH-8 单文件 `code_symbols` 之外新增跨文件语义搜索
  `code_workspace_symbols`（edit 工具面只读；readonly 不暴露）。真实 Dart
  language server `workspace/symbol`；无新依赖、无 prompt 资产变化。
- `dart_lsp_client.dart`：
  - `DartLspWorkspaceSymbol.fromJson` 解析 SymbolInformation / WorkspaceSymbol
    形（name/kind/containerName/location.uri + location.range；range 由
    `_positionFields` 验证）；`readDartWorkspaceSymbols` 发起 `workspace/symbol`
    并解析列表；
  - 新 `_withDartWorkspaceConnection`（language-server 启动、
    initialize/initialized → 回调 → shutdown/exit、finally close stdin/kill/等
    退出/stderr dispose、timeout 包络）；
  - `_DartLspConnection.initializeWorkspace()`：rootUri/workspaceFolders +
    capabilities.workspace.symbol.symbolKind 1..26；**不发 didOpen**。
  - **真实 server 需要等分析就绪**：initialize 后立刻 `workspace/symbol` 返回
    空；观察 `$/analyzerStatus` 通知（`isAnalyzing:true` → false）后查询返回正确
    结果。实现 `waitForAnalysisIdle()` 读取通知直到 `$/analyzerStatus` 的
    `isAnalyzing == false`（同时回应 server request/忽略其它通知），然后才发
    `workspace/symbol`；不使用固定 sleep。若 server 一直不发状态，`_readMessage`
    的 deadline 超时并 kill/error。
  - `query` 参数经 Process.start 参数数组传递，不拼 shell。
- 工具 `code_workspace_symbols`：
  - 输入 `query` 必填非空字符串（trim；超过 300 字符截到 300）、可选 `max_items`
    1–100（默认 20）、`timeout_ms` 1000–60000（默认 20000）；query 非 string/空
    → 明确 error；缺 Dart 可执行文件 → 明确 error。
  - 输出：header（LSP workspace/symbol; read-only）、`query: …`、
    `results: N shown of M returned (max_items X)`；每项
    `- <Kind> <name> [container=<containerName>] range=L:C-L:C path=<rel>`；
    workspace 外/非 file URI 改为 `uri=<clip> [outside workspace; not hashed]`，
    不读不 hash 外部文件；workspace 内出现文件附查询时 SHA-256（file versions）；
    去重（uri/range/kind/name/container）；`Summary: N shown of M symbols …`；
    `max_items` 截断注记；整段 `_clipBashOutput(...,12000)` 严格 ≤12000。
  - 只读：不写文件、不建 `.dart_tool`、不改 `_observedHashes`（测试搜索后直接
    edit_file 仍因未 read 被拒）；无根绝对路径。
  - 成本/R1：无新依赖/无 prompt；`code_workspace_symbols` schema/source 块约
    1249 字符进入 edit 工具面每请求（非零 token，未精确 tokenizer 测量）。换来
    跨文件真实符号搜索（Semantic workspace symbol 而非 grep）。
- 测试：新 `test/code/code_workspace_symbols_test.dart` 3 个真实临时 Dart 多文件包
  + 真实 language server（不 mock）：
  1. 查询 `Widget` 跨文件返回 `WidgetModel`、`path=lib/a.dart`、range、a.dart
     查询时 sha256、无根绝对路径、无 `.dart_tool`；`doWork` 返回 `Method doWork`
     `container=WidgetModel`；`useWidget` 返回 `Function useWidget` 与
     `path=lib/b.dart`；不存在 query 返回 no matching；`max_items:1` →
     Summary 1 shown of、item budget 截断、仅一条 symbol 行、≤12000；搜索后未 read
     的 edit 仍被拒。
  2. 输入/暴露：readonly 无 / edit 有、spec.readOnly=true；空 query、缺 query、
     非 string query、缺 dartPath 都明确 error。
  3. Windows 假慢 `.bat` + timeout_ms=1000 → timed out after 1000ms（<6s），清理
     retry 防子 ping 占 cwd。
  - 全量：**184 测试通过**（domain 38、contracts 2、adapters 100、UI 26、app 18；
    adapters 97→100，+3）、格式 106 文件 0 待改、架构 60 文件 0 违规、`flutter
    analyze` 无问题、`flutter build windows` Release 成功；无模型调用（0 tokens）；
    181 基线保持并 +3。
- 限制：仅 Dart/Flutter 项目、仅单次 workspace/symbol 查询；无缓存/常驻 server；
  结果匹配/大小写/排序由 Dart server 决定；不扫描非 .dart 或未加载的源码；每次
  查询新起 server + 等分析 idle（秒级）；workspace 外目标无实测（逻辑标注 URI
  不 hash）；仅 Windows 11 实测。

### 4.40 LH-13 Dart LSP 格式化：dry-run 预览与受控应用（code_format，2026-12-20）
- 新增 edit 工具面 `code_format`（spec.readOnly=false；readonly 工具面不暴露）：
  `path`（workspace 相对 `.dart`，`_canonicalExisting` containment/symlink；
  现存普通文件/UTF-8）、`dry_run` bool 默认 false、`timeout_ms` 1000–60000
  （默认 20000）。无新依赖/无 prompt 资产变化。
- `dart_lsp_client.dart` 新增 `readDartFormattingEdits`：通过
  `_withDartDocumentConnection` 请求真实 LSP `textDocument/formatting`（options
  tabSize=2/insertSpaces=true），null→[]、TextEdit[]→`DartLspTextEdit[]`；**真实
  Dart server 在 didOpen 分析完成前 formatting 返回空**，因此 action 内调用
  `waitForAnalysisIdle()`（读取 `$/analyzerStatus` 至 isAnalyzing:false）后再
  请求；不使用固定 sleep；超时/kill/坏帧等沿用 client。
- dry-run：无需 read_file、不写文件、不改 `_observedHashes`；返回
  `Dart formatter preview (… dry_run=true; no files modified)`、file、edits 数、
  characters old→new、当前 sha256 → proposed sha256、提示 dry_run=true。若已规范
  输出 `Dart formatter dry-run: <rel> has no changes (sha256 …).`（isError=false）。
- apply（dry_run=false）：要求 `_observedHashes[path]` 存在且等于当前字节
  SHA-256；不满足 fail-closed 不写；用同一文本生成 formatted；no changes →
  `Already formatted: <rel> has no changes …`（不写、不更新 hash）；有变化则在
  写入前重新读取并确认 SHA-256 仍等于请求时 src hash；`_originals.putIfAbsent`
  保存 pre-format 字节供 restore_file；`_atomicWrite`；write 后 read-back SHA-256
  必须等于 formatted hash；异常则尝试回滚 oldBytes 并如实报告（不更新
  `_observedHashes`）；成功后更新 observed hash 并返回
  `Formatted <rel> with Dart LSP textDocument/formatting.`、edits/bytes、
  old→new sha256 + read-back verified、restore_file 提示。所有文本
  `_clipBashOutput(…,12000)` 严格≤12000。
- 成本/R1：`code_format` description/schema 源码块约 1227 字符进入 edit 工具面
  每请求（非零 token，未精确 tokenizer 测量）；无新依赖。
- 测试：新 `test/code/code_format_test.dart` 3 个，真实临时 Dart 包 + 真实
  language server（不 mock）：
  1. messy.dart `int add(int a,int b){return a+b;}` → dry_run=true：preview、
     proposed sha256、原文件未变、无 `.dart_tool`；dry_run 后未 read 的 edit_file
     仍被拒（不改 observed hash）。read_file 后 apply：真实格式化为
     `int add(int a, int b) {`/`return a + b;`/`class A {`/`final int x;`、read-back
     verified、Pre-format bytes saved；再次 code_format → `Already formatted`
     且文件不变；此时 edit_file 无重读成功（observed hash 已更新为格式化后 hash）；
     restore_file 还原到**格式化前**原始字节。
  2. 未读 apply → error “Read the file with read_file before formatting” 文件不变；
     read 后外部改文件 → “File changed since read_file” 且外部内容保留；
     missing/`../outside`/目录/非 .dart/dry_run 非 bool 都 error；readonly 无
     code_format、edit 有、spec.readOnly=false；缺 dartPath → Dart executable not
     found。
  3. Windows 假慢 `.bat` + dry_run+timeout_ms=1000 → timed out after 1000ms（<6s），
     teardown retry 防子 ping 占用 cwd。
  - 全量：**187 测试通过**（domain 38、contracts 2、adapters 103、UI 26、app 18；
    adapters 100→103，+3）、格式 107 文件 0 待改、架构 60 文件 0 违规、`flutter
    analyze` 无问题、`flutter build windows` Release 成功；无模型调用（0 tokens）；
    184 基线保持并 +3。
- 限制/未直接测试：仅单 `.dart` 文件全文件格式化（无 range/selection 格式化、
  无多文件批量、无保存时自动格式化、无 formatter 配置 UI）；依赖 Dart language
  server 的 formatting 行为与项目 analysis_options/SDK；每调用新起 server；
  写失败/回滚分支未做确定性 IO 故障注入；仅 Windows 11 实测；未做其它语言
  formatter（无假实现）。

### 4.41 LH-14 Dart LSP Code Actions 只读预览（code_actions，2026-12-20）
- 在真实诊断/导航/补全/重命名/格式化之后，新增 edit 工具面只读 `code_actions`
  （readonly 不暴露）：真实 Dart language server `textDocument/codeAction`
  的候选预览，**不应用任何 edit 或 command**。无新依赖/无 prompt 资产变化。
- `dart_lsp_client.dart`：
  - `_DartLspConnection` 在 `_readMessage` 对 `textDocument/publishDiagnostics`
    记录每个 URI 的 diagnostics 列表（`diagnosticsFor(uri)`）；`_request` 与
    `waitForAnalysisIdle` 都经过 `_readMessage`，**不会丢诊断通知**。
  - `DartLspCodeAction.fromJson` 支持 LSP `CodeAction` 与 `Command` 两种结果：
    title/kind?/isPreferred/disabled.reason/edits（WorkspaceEdit 经
    `_parseDartWorkspaceEdit`）/command 字符串或嵌套 command.command；
  - `readDartCodeActions`：initialize/didOpen → `waitForAnalysisIdle()`（等待
    `$/analyzerStatus isAnalyzing:false`，确保 diagnostics 已来）→ 将 diagnostics
    作为 context 发 `textDocument/codeAction`（triggerKind=1）；若未给 end 且光标
    落在某 diagnostic 范围内则自动用该 diagnostic 的 range 作为请求范围；若给了
    end 则用显式 range 并附相交 diagnostics；null→[]，列表→DartLspCodeAction[]；
    请求失败/非列表明确 `DartLspException`；timeout/kill/shutdown 沿用既有。
- 工具 `code_actions`（edit 工具面只读，spec.readOnly=true）：
  - 输入 path 必填 `.dart`（`_readDartPositionInput`：workspace containment+
    symlink、现存普通文件、1-based line/column 在文件范围）；可选
    `end_line`/`end_column`（必须同时给出、positive、在文件内、end≥start）；
    `max_items` 1–100（默认20）、`timeout_ms` 1000–60000（默认20000）。
  - 输出 header（read-only preview; no edits or commands applied）、source
    line/column/sha256、selection（cursor point 或 L:C-L:C）、
    `actions: N shown of M returned (max_items X)`；每个候选
    `- [<kind ?? Command>] <title> [preferred=true] [disabled=…] [edits=N
    files=…] [command=…]`；title 220 字符截断、files/command 300/160 截断；
    无结果 `No code actions returned at that position.`；`max_items` 截断注记；
    Summary；整段 `_clipBashOutput(...,12000)` 严格≤12000。
  - **真实 Dart server 返回的是 Command 形态**（当前 top-level diagnostic 的
    quick fix）：实测 4 个候选 `Add 'import' of 'defs.dart'`、`Add 'import' of
    'defs.dart' with 'show'`、`Create class 'WidgetModel'`、`Create function
    'WidgetModel'`，`command=dart.edit.codeAction.apply`；Command 无 kind/edit
    字段，显示 `[Command]`+title+command（不伪造 kind）。`CodeAction` 的
    kind/preferred/edit 摘要路径已实现但本次真实响应未覆盖。
  - 只读：不写文件、不建 `.dart_tool`、不改 `_observedHashes`；无根绝对路径
    泄漏（source 相对）。
  - 成本/R1：`code_actions` schema/source 块约 1497 字符进入 edit 工具面每请求
    （非零 token，未精确 tokenizer 测量）。
- 测试：新 `test/code/code_actions_test.dart` 3 个，真实临时 Dart 包 + 真实
  language server（不 mock）：
  1. use.dart 缺失 import → diagnostic at line2 col13 → 4 个真实 actions（见上
     标题），包含 `Add 'import' of 'defs.dart'`、`- [Command]`、
     `command=dart.edit.codeAction.apply`、Preview only；文件未改/无 `.dart_tool`。
  2. 显式 range 2:13-2:25 成功；quiet.dart（仅注释）→ No code actions；use.dart
     max_items=1 → Summary 1 shown of、Truncated、≤12000；readonly 无/edit 有、
     spec.readOnly=true；missing/escape/end<start/只给 end_line/line 越界 都 error；
     缺 dartPath 明确 error。
  3. Windows 假慢 `.bat` timeout_ms=1000 → timed out after 1000ms（<6s），清理
     retry 防子 ping 占 cwd。
  - 全量：**190 测试通过**（domain 38、contracts 2、adapters 106、UI 26、app 18；
    adapters 103→106，+3）、格式 108 文件 0 待改、架构 60 文件 0 违规、`flutter
    analyze` 无问题、`flutter build windows` Release 成功；无模型调用（0 tokens）；
    187 基线保持并 +3。
- 限制/未验证：仅只读候选预览，不应用 code action/command/edit；CodeAction
  形态（kind/preferred/edits）解析代码已写但真实 Dart server 响应是 Command，
  未获得真实 CodeAction 响应覆盖；依赖项目 analysis_options/SDK；每次都新起
  language server 并等 analysis idle；仅 Windows 11 实测。

### 4.42 LH-15 工作区隔离 Git Worktree（worktree_list / worktree_create / worktree_remove，2026-12-20）
- C5「Worktree/checkpoint/revert」候选的第一步：在 edit 工具面增加三个工具
  （readonly 工具面不暴露）：
  - `worktree_list`（readOnly=true）：真实 `git worktree list --porcelain` 输出
    （bounded ≤12000）并说明仅 `worktree_create` 管理 `.slh-worktrees/<name>`；
  - `worktree_create`（readOnly=false）：输入 `name`（安全 slug
    `^[A-Za-z0-9][A-Za-z0-9_-]{0,30}$`）、可选 `base`（默认 HEAD；拒绝 leading -
    或 whitespace；经 `git rev-parse --verify <base>^{commit}` 解析成 commit）；
    固定路径 `.slh-worktrees/<name>` 与新分支 `slh/<name>`；真实
    `git worktree add -b <branch> <path> <commit>`；失败明确 error；
  - `worktree_remove`（readOnly=false）：输入 `name`；只允许删除已注册的
    `.slh-worktrees/<name>`；调用 `git worktree remove <path>` **不带 --force**；
    dirty/untracked 时 git 拒绝，文件与分支保留；成功后保留 branch 并提示。
- 安全/仓库隔离：
  - `_requireGitRepositoryTopLevel`：必须 `git rev-parse --show-toplevel` 且与
    workspace canonicalRoot equals；非 git 或 subdirectory workspace 明确 error；
  - name/path 无分隔符/..，worktree 路径固定 `.slh-worktrees/name`；base 只作 git
    参数，所有 git 子进程用参数数组、固定 workingDirectory=root.path、无 shell、
    `GIT_PAGER`/`PAGER` 清理、30s timeout；
  - `.slh-worktrees` 加入 `ignoredDirectories`（list/glob/grep 等搜索跳过）；
    `.git/info/exclude` 仅在缺失 `.slh-worktrees/` 行时追加（不覆盖内容；不改
    tracked .gitignore）；成功 create 后主工作区 `git status --porcelain` 为空
    （测试确认），只改本地 .git metadata；
  - 不自动 merge/commit/push；不切主分支；不自动删 branch；无新依赖/无 prompt
    资产；三个 tool schema 源码块约 637+984+709 = 2330 字符进入 edit 工具面每
    请求（非零 token，未精确 tokenizer 测量）。
- 测试：新 `test/code/worktree_test.dart` 3 个，真实临时 git 仓库（git init/
    config/commit；不 mock git 成功路径）：
  1. create `probe`：返回 path/branch/base/no merge commit push；`.slh-worktrees/
     probe/README.md` 存在、`.git/info/exclude` 含 `.slh-worktrees/`、主仓
     `git status --porcelain` 为空；在 worktree 改 README + 新建 only-in-worktree
     文件，主仓 README 不变且文件不存在（隔离）；`worktree_list` 含 path 与
     `branch refs/heads/slh/probe`；清理 worktree 改动后 remove 成功，目录删除、
     分支仍存在（show-ref 0）、主仓 status 仍空。
  2. worktree 内文件未提交时 `worktree_remove` → error 含
     `git worktree remove refused`，目录/文件/分支都在（无 --force）。
  3. non-git workspace → error；readonly 无三工具、edit 有、spec.readOnly list
     true/create false/remove false；空/../outside/a/b/-dash/_under/40-char name
     都 error；坏 base → Invalid base ref 且目录不存在；`--orphan` base → 拒绝；
     重复 create → already exists；未注册目录 remove → not a registered git
     worktree 且目录保留；不存在 remove → Worktree not found；subdirectory
     workspace → top-level error。
  - 全量：**193 测试通过**（domain 38、contracts 2、adapters 109、UI 26、app 18；
    adapters 106→109，+3）、格式 109 文件 0 待改、架构 60 文件 0 违规、`flutter
    analyze` 无问题、`flutter build windows` Release 成功；无模型调用（0 tokens）；
    190 基线保持并 +3。
- 限制/未验证：仅支持 workspace 根 == git top-level；只管理 `.slh-worktrees/
  name` + `slh/name` 新分支，不支持已有分支/自定义路径；不支持 submodule/
  sparse-checkout/LFS 等特殊仓库（未验证）；不自动清理/合并 branch，不 force
  remove；`.git/info/exclude` 本地元数据有写入；git timeout 固定 30s 不可配置；
  `project_checks`/`run_check` 仍只对 canonicalRoot，worktree 里的项目检查需后续
  支持/用 bash workdir（本批未改）；仅 Windows 11 实测。

### 4.43 LH-16 Worktree 内项目检查（project_checks / run_check workdir，2026-12-20）
- 在 LH-15 的隔离 `.slh-worktrees/<name>` 基础上，让 `project_checks` 与
  `run_check` 接受可选 `workdir`（workspace-relative 目录；默认 canonicalRoot），
  可从隔离 worktree 发现并执行项目检查；无新依赖/无 prompt 资产变化。
- `_resolveCheckWorkdir`：`workdir` 缺省→canonicalRoot；非 String/空白 → error
  `workdir must be a non-empty workspace-relative directory path.`；
  `_canonicalExisting(raw)`（workspace containment + symlink 解析；绝对路径若在
  根内同样可用）；必须 directory，否则 `workdir is not a directory: …`；
  越界/不存在等既有 `_WorkspaceError` 明确返回。
- `project_checks` 改为接收 input Map：从 workdir `_discoverProjectChecks`；
  非默认时输出 `workdir: <relative>` 头；空结果默认文本与旧版完全兼容，非默认
  在文本中注明该 workdir；不运行任何命令、不改 workdir 参数。
- `run_check` 在 check_id 校验后用 workdir 发现 checks（`_discoverProjectChecks
  (workdir)`）；`_captureBash(workdir: workdir)`（原 canonicalRoot）；正常完成
  与 backgrounded 两条 evidence JSON 的 `cwd` 都改为该 workdir；其它 PASS/FAIL、
  exit code、attempts、hints、output_complete、background handoff/重试语义不变；
  无 workdir 时保持旧行为。`project_checks` / `run_check` schema 各增加 `workdir`
  string 和说明，并更新 description；源码块约 +241/+225 = +466 字符（edit 工具面
  每请求成本，非零 token，未精确 tokenizer 测量）。
- 测试：新 `test/code/worktree_checks_test.dart` 2 个，真实临时 git 仓库 +
  `worktree_create` + 真实 bash/dart analyze（不 mock）：
  1. 建 repo（pubspec + lib/good.dart 合法）→ create worktree `probe`；
     `project_checks(workdir: .slh-worktrees/probe)` → 含 workdir 头 + dart-analyze；
     默认 `project_checks()` 不含 workdir 头仍发现 dart-analyze；
     worktree 内把 lib/good.dart 改成非法 → `run_check(check_id: dart-analyze,
     workdir: .slh-worktrees/probe, timeout_ms:60000)` → isError=true、文本
     `check dart-analyze [analyze] — FAIL`、含 good.dart 诊断与 evidence 路径；
     evidence JSON `passed=false`、`cwd` 等于 worktree 规范路径；主仓 lib/good.dart
     保持原文、主仓 `git status --porcelain` 为空；默认 `run_check`（主仓）→ PASS
     （证明 workdir 未误改主仓）。
  2. 两工具分别 reject missing workdir、file workdir（not a directory）、
     `../outside`（outside workspace）、`workdir: 42` 与空白字符串（non-empty
     workspace-relative directory 错误）。
  - 全量：**195 测试通过**（domain 38、contracts 2、adapters 111、UI 26、app 18；
    adapters 109→111，+2）、格式 110 文件 0 待改、架构 60 文件 0 违规、`flutter
    analyze` 无问题、`flutter build windows` Release 成功；无模型调用（0 tokens）；
    193 基线保持并 +2。
- 限制/未验证：仅 project_checks/run_check 加 workdir；git_status/git_diff、
  working_set、checkpoint 仍以主 workspace 为准；worktree 内 background timeout
  handoff 的 evidence cwd 已按同一代码路径改，但本批未单独构造该分支测试；
  非 Dart 项目检查（Node 等）未在 worktree 实测；workdir 可传根内绝对路径
  （同 canonicalExisting 语义）；仅 Windows 11 实测。

### 4.44 LH-17 Worktree 内 Git 状态与差异（git_status/git_diff workdir，2026-12-20）
- LH-15/16 的 worktree 闭环继续补齐：只读 `git_status` / `git_diff` 新增可选
  `workdir`（workspace 相对目录；默认 workspace 根）。仍无写 git 操作、无新依赖、
  无 prompt 资产变化。
- 实现：
  - `git_status(Map input)` 用 `_resolveCheckWorkdir`（缺省 canonicalRoot；
    `_canonicalExisting` containment/symlink；必须目录；坏值 error）解析 workdir
    后 `_git(['status','--short','--branch'], workdir: workdir)`；
  - `git_diff(Map input)` 解析 workdir；原 args（`--no-ext-diff --no-textconv`、
    staged `--cached`）不改；有 `path` 时：候选相对 workdir（绝对路径也可，只要
    在 workspace 内）；拒绝空/NUL；必须存在于 workspace；resolve symlink 后必须
    仍在 workdir 内（非默认 workdir 下 path 相对它；默认根时等价旧语义），出错
    `Path does not exist` / `Path is outside workdir`；随后 `_git(args,
    workdir: workdir)`；
  - `_git(List<String> args, {String? workdir})` 用 `workingDirectory: workdir ??
    root.path`，其它 pager/env/timeout/错误行为不变；
  - git_status/git_diff descriptions/schema 增加 workdir string + 说明；源码块约
    +331、+457 = +788 字符进入 read-only 工具面每请求（非零 token，未精确
    tokenizer 测量）；`git_status`/`git_diff` 仍只读。
- 测试：新 `test/code/worktree_git_test.dart` 2 个，真实临时 git 仓库 +
  `worktree_create` + 真实 git（不 mock）：
  1. create `probe` 后在 worktree 内把 README 改为 `changed in worktree`：
     `git_status(workdir: .slh-worktrees/probe)` 包含 `slh/probe` 与 README.md；
     默认 `git_status()` 不显示 README.md（主仓 clean）；`git_diff(workdir)`
     显示 `-hello`/`+changed in worktree`；带 `path: README.md` 同样 diff；
     worktree 内 `git add README.md` 后 `git_diff(workdir, staged:true)` 显示
     真实 staged diff；`path: nope.txt` → does not exist；
     `path: ../../README.md`（存在但在 workdir 外）→ outside workdir；默认
     `git_diff(path: README.md)` 仍显示主仓修改（兼容）。
  2. git_status/git_diff 分别 reject missing workdir、README.md 作为 workdir
     （not a directory）、`../outside`（outside workspace）、`workdir:42`
     （non-empty workspace-relative directory）。
  - 全量：**197 测试通过**（domain 38、contracts 2、adapters 113、UI 26、app 18；
    adapters 111→113，+2）、格式 111 文件 0 待改、架构 60 文件 0 违规、`flutter
    analyze` 无问题、`flutter build windows` Release 成功；无模型调用（0 tokens）；
    195 基线保持并 +2。
- 限制/未验证：仍只读 status/diff；worktree 内 commit/merge/stash/checkout 等
  写 git 未做；`git_status`/`git_diff` 的 `workdir` 仅 workspace 内目录，非默认
  path 相对 workdir（绝对路径可在 workdir 内）；默认根 path 旧语义；git 命令固定
  12s timeout；仅 Windows 11 实测。

### 4.45 LH-18 原子批量精确编辑（apply_edits，2026-12-20）
- edit 工具面新增 `apply_edits`（readOnly=false；readonly 工具面不暴露），
  一次调用完成多文件多 hunk 精确字符串替换；无新依赖/无 prompt 资产变化。
- 输入 `edits`：非空数组 1–50 项；每项 `path`（workspace 相对，`_canonicalExisting`
  containment/symlink，现存普通文件）、`old_string` 非空、`new_string`、可选
  `replace_all` bool（默认 false）；old_string==new_string error；缺字段/非对象/
  非数组/超 50 项/坏 path/目录 error。单文件 >16 MiB error。仅 UTF-8 文本。
- 执行/安全：
  - 先验证全部 edits 输入；按 path canonical 分组（同文件多 hunk 保持输入顺序），
    每个受影响文件必须 `_observedHashes[path]` 存在且等于当前字节 SHA-256，否则
    fail-closed（未读/陈旧）且不写任何文件；
  - 在内存文本顺序 apply：`_countOccurrences`==0 → old_string not found error；
    >1 且 replace_all=false → occurs N times error（提示加 context/设 replace_all）；
    replace_all=true 用 `replaceAll`；
  - 所有文件预检全部成功后才写：`_originals.putIfAbsent` 保存第一次原字节（供
    restore_file）；逐文件 `_atomicWrite`；每次写后 read-back SHA-256 必须一致；
    任一写失败/校验失败则逆序用 `_atomicWrite` 回滚已写文件并如实报告（回滚不完整
    会明确说明），且不更新 `_observedHashes`；成功后更新每个变更文件 observed hash；
  - 无 effective change 返回 `No effective text changes; nothing was written.`
    （不写）；输出 `Applied N edit(s) across M file(s) atomically.`、每文件
    `- rel: K edit(s) · sha256 old → new · read-back verified`、restore_file 提示，
    `_clipBashOutput(...,12000)` 严格≤12000；
  - tool schema/description 约 1593 源码字符进入 edit 工具面每请求（非零 token，
    未精确 tokenizer 测量）。
- 测试：新 `test/code/apply_edits_test.dart` 3 个真实 workspace 文件（真实
  read_file/apply_edits/restore_file；不 mock）：
  1. a.dart 3 个顺序 hunk（`old`→`mid`→`new`，另 beta two→three）+ b.md
     replace_all=true 2 处 old→new；返回 Applied 4 edit(s) across 2 file(s)、
     每文件 edit 数、read-back verified、≤12000；内容正确；hash 已更新 → 之后
     edit_file 无需重读成功；restore_file 两文件均回到**批量编辑前**原字节。
  2. 只读 a、b 未读 → 整批 error“Read the file with read_file before applying
     edits: lib/b.md”，a/b 均未改；b 读后外部改 → stale error 且 a/b 未写；b 重读
     后 old 出现两次未 replace_all → occurs 2 times error 文件未变；old 不存在 →
     old_string not found；同文件第二 hunk 不存在 → 第一 hunk 也不落地（no write）。
  3. readonly 无/edit 有、readOnly=false；invalid：null/[]/42/[42]/old 空/old==new/
     replace_all 非 bool/不存在 path/目录 path/51 项 → error；`../outside.txt`
     越界拒绝；a.dart 保持原内容。
  - 全量：**200 测试通过**（domain 38、contracts 2、adapters 116、UI 26、app 18；
    adapters 113→116，+3）、格式 112 文件 0 待改、架构 60 文件 0 违规、`flutter
    analyze` 无问题、`flutter build windows` Release 成功；无模型调用（0 tokens）；
    197 基线保持并 +3。
- 限制/未验证：非数据库事务（跨文件写失败回滚路径已实现，未做确定性 IO 故障
  注入测试）；不提供 regex/行号补丁/新文件/删除/二进制；同一文件 hunk 按输入
  顺序顺序匹配，不支持重叠语义/冲突检测以外的 patch 解析；无并发文件锁（与
  edit_file 相同的单 isolate 同步写模型）；仅 Windows 11 实测。

### 4.46 LH-19 Unified Diff 补丁应用（apply_patch，2026-12-20）
- edit 工具面新增 `apply_patch`（readOnly=false；readonly 不暴露）：输入非空
  `patch` unified diff 文本，真实 workspace 文件应用；无新依赖/无 prompt 资产。
- 解析（顶层 `_parseUnifiedPatch` 等）：
  - 支持多文件/多 hunk；Git 风格 `diff --git`/`index` 等非 `---` 行可跳过；
    `--- a/path`/`+++ b/path`，剥 a/b 前缀并要求 old/new path 相同；
    `@@ -l,s +l,s @@` 头（省略 count 默认1）、context（含空行）/`-`/`+` 行；
    同时按旧/new 行数验证 hunk 计数；
  - 明确拒绝：空/无 file sections、无 hunks、`/dev/null` 新建/删除、
    rename/copy（path 不同）、Binary files/GIT binary patch、new/deleted file mode、
    old/new mode、copy/rename headers、`\ No newline at end of file` marker、
    quoted path、CR 字符、非法 hunk header、hunk 行数/前缀不符、后续越界 hunk；
  - 解析错误 `Invalid patch: …`；所有文件 path 经 `_canonicalExisting`
    containment/symlink，必须普通文件；patch 中同一 canonical path 重复 →
    duplicate file sections error。
- 应用/安全：
  - 每个受影响文件需 fresh `read_file`（`_observedHashes` 存在且 == 当前
    SHA-256）；未读/陈旧整批 fail-closed，不写任何文件；>16 MiB / UTF-8 解码
    失败 error；
  - `_applyUnifiedHunks` 先要求文件非空、LF 且以 newline 结尾（CRLF/no-newline
    源文件明确 error）；按 hunk `oldStart` 在原始行数组逐行精确校验 context/
    removed 行（不做 fuzzy/行号偏移）；不符报 `context mismatch at file line N`；
    hunk 的 `oldStart` 必须不重叠、递增、在范围内；生成新文本；无 effective
    change 不写；
  - 全部预检成功后 `_originals.putIfAbsent` 首次原字节、逐文件 `_atomicWrite`、
    read-back SHA-256 校验；任一步失败逆序回滚已写文件并如实报告（不完整说明），
    不更新 `_observedHashes`；成功更新所有变更文件 observed hash；restore_file
    可回到 patch 前；无 write 前不落盘；
  - 输出 `Applied unified patch to N file(s) atomically (H hunk(s)):`、每文件
    `- rel: K hunk(s), +added/-removed line(s) · sha256 old → new · read-back
    verified`、restore_file 提示；≤12000 字符；schema/description 约 1439 源码
    字符进入 edit 工具面每请求（非零 token，未精确 tokenizer 测量）。
- 测试：新 `test/code/apply_patch_test.dart` 3 个真实 workspace 文本/Dart 文件：
  1. `diff --git` a/ b/ 头 a.dart 1 hunk（beta two→three）+ b.md 2 hunk
     （olda→newa、oldb→newb）→ Applied unified patch to 2 file(s) atomically
     (3 hunk(s))、每文件 hunk/+added/-removed、sha256、read-back verified、≤12000；
     两文件内容正确；hash 已更新后 edit_file 无需重读成功；restore_file 恢复
     patch 前原文。
  2. 全未读 / 只读 a 后 b 未读 → error 提到 read_file 与目标文件，a/b 都不写；
     read 后外部改 a → stale error，两边不写且外部内容保留；context 不符
     （WRONG）→ context mismatch，b 保持。
  3. readonly 无/edit 有、readOnly=false；invalid 集合：空、无 diff 文本、
     /dev/null 新建、/dev/null 删除、rename、Binary files、hunk 计数不足、
     `\ No newline` marker、`../outside` path、重复文件 section → 全部 error 且
     a/b 未改；CRLF 源文件（读过后）apply → `CRLF source files are not
     supported` 原字节未变。
  - 全量：**203 测试通过**（domain 38、contracts 2、adapters 119、UI 26、app 18；
    adapters 116→119，+3）、格式 113 文件 0 待改、架构 60 文件 0 违规、`flutter
    analyze` 无问题、`flutter build windows` Release 成功；无模型调用（0 tokens）；
    200 基线保持并 +3。
- 限制/未验证：不支持 new/delete/rename/copy/二进制/权限模式/no-newline/CRLF/
  quoted paths/fuzzy/偏移；空文件 patch 不支持；跨文件写失败回滚未做确定性 IO
  故障注入；仅 Windows 11 实测。

### 4.47 LH-20 apply_patch 兼容性增强（no-newline / CRLF / 新建 / 删除，2026-12-20）
- LH-19 的 `apply_patch` 增强；仍 edit 工具面可写、readonly 不暴露；无新依赖/
  无 prompt 资产；schema/description 由约 1439→1595 源码字符（+156，非零 token）。
- parser/应用：
  - `\ No newline at end of file` marker 附着到上一 hunk 行（`_UnifiedPatchLine.
    noNewline`）；old 侧 marker 与源文件 EOF newline 标志必须一致（不符 error
    `no-newline marker does not match source EOF`）；added 行可带 marker；若 marker
    会让非末行无换行生成 → error；
  - CRLF 源文件支持：仅全部 `\r\n` 时保持 CRLF 输出；裸 CR 或 CRLF/LF 混合明确
    error；LF 源保持 LF；空文件/无尾 newline 源支持（通过行 + newline flag 数组
    重建文本，保留原 trailing-newline 语义）；
  - hunk 应用仍按 oldStart 精确匹配 context/removed 行，无 fuzzy/偏移；hunk
    计数校验；
  - 新建文件：`--- /dev/null`/`+++ b/path`（isNew；`new file mode` 头允许）；
    目标经 `_canonicalTargetForWrite` containment，必须不存在（否则 already
    exists error）；无需 read_file；对空原文本应用 hunk；`_originals.putIfAbsent
    (path, () => null)`（restore_file 会删除新建文件）；写后 read-back SHA-256；
    成功 `_observedHashes[path]=newHash`；输出 `new file`、hunk/+/-、hash、
    read-back verified；
  - 删除文件：`--- a/path`/`+++ /dev/null`（isDeleted；`deleted file mode` 头
    允许）；需 fresh read_file+hash；apply 后 newText 必须为空；`_originals`
    保存原字节，`file.deleteSync()` 并确认不存在；成功 `_observedHashes.remove
    (path)`；输出 `deleted`、hash → deleted；restore_file 可再恢复原字节；
  - 新建/更新/删除全部先预检；任何写入/删除/read-back 失败按 applied 逆序回滚
    （新建删除文件并移除 `_originals`，更新/删除恢复 oldBytes）并如实报告；
    失败不更新 observed；成功统一更新/移除 observed；
  - 仍拒绝 rename/copy、binary、quoted path、非法 synthetic 头、重复 canonical
    section、路径越界/目录/不存在、hunk 计数/前缀问题；输出≤12000。
- 测试：`test/code/apply_patch_test.dart` 改为 5 个（原 3 个扩展，+2），真实
  workspace 文件：
  1–2. 原多文件多 hunk（a.dart 1 + b.md 2）、hash 更新后 edit_file、restore_file、
     未读/部分未读/stale/context mismatch 全部不写 —— 保持通过；
  3. noeol_a.txt `a`→`b` 两者均带 marker 保持无尾 newline；noeol_b.txt `c`（带
     marker）→`d`（无 marker）得到 `d\n`；CRLF `one\r\ntwo\r\n`→
     `one\r\nchanged\r\n`（保持 CRLF）；空文件 `''` + hunk `-0,0 +1,2` →
     `first\nsecond\n`，+2/-0；
  4. `/dev/null` 新建 lib/new.txt `hello\nworld\n` → 输出 new file/+2/-0/read-back
     verified；hash 更新 → edit_file 无需重读成功；restore_file 删除新建文件；
     对已存在 lib/a.dart 的新建 patch → already exists 且 a 不变；未读 b 删除 →
     error 且 b 仍在；读后删除 b 成功、输出 deleted/hash→deleted、文件消失，
     restore_file 恢复原字节；
  5. readonly 无/edit 有/readOnly=false；invalid 空、无 diff、rename、Binary、
     `/dev/null` 两侧、计数不足、../outside、重复 section 全 error 且文件不变；
     对 LF 源加 marker mismatch → error 且 a 不变；混合换行 lib/mixed.txt
     (one\ntwo\r\n) → `Mixed CRLF/LF line endings are not supported` 原字节不变。
  - 全量：**205 测试通过**（domain 38、contracts 2、adapters 121、UI 26、app 18；
    adapters 119→121，+2）、格式 113 文件 0 待改、架构 60 文件 0 违规、`flutter
    analyze` 无问题、`flutter build windows` Release 成功；无模型调用（0 tokens）；
    203 基线保持并 +2。
- 限制/未验证：仍不支持 rename/copy/binary/quoted path/fuzzy；跨文件写/删失败
  回滚未做确定性 IO 故障注入；仅 Windows 11 实测。

### 4.48 LH-21 Dart LSP Hover 悬停信息（code_hover，2026-12-20）
- edit 工具面新增只读 `code_hover`（spec.readOnly=true；readonly 不暴露）：
  真实 Dart language server `textDocument/hover`，让模型无需读整文件即可查询
  符号类型/构造器/签名/文档；无新依赖/无 prompt 资产变化。
- `dart_lsp_client.dart`：
  - 新 `DartLspHover`（contents 归一化文本 + 可选零基 range 四元组）；
    `_hoverContentsToText` 支持 MarkupContent `{value}` / MarkedString string /
    MarkedString[]（数组用空行连接，带 language 的 MarkedString 用 fenced 代码块）；
    null/坏 shape 明确 `DartLspException`；
  - `readDartHover`：`_withDartDocumentConnection` initialize/didOpen →
    `waitForAnalysisIdle()`（`$/analyzerStatus isAnalyzing:false`）→
    `textDocument/hover`（位置 line/character 零基）→ `DartLspHover?`；
    null→null；超时/kill/stderr drain 沿用既有 client。
- 工具 `code_hover`（edit 工具面只读）：输入 path（`.dart`，复用
  `_readDartPositionInput`：containment/symlink、现存普通文件、1-based
  line/column 在文件范围）、可选 `timeout_ms` 1000–60000（默认 20000）；缺/坏
  path/line/column、缺 Dart 明确 error。输出 header
  `Dart hover (LSP textDocument/hover via dart language-server; read-only):`、
  source line/column、source sha256、可选 `range: L:C-L:C`（1-based）、
  `--- hover ---` 文本/`--- end hover ---`；hover null 或 contents 空 →
  `No hover information at that position.`（isError=false）；整段
  `_clipBashOutput(...,12000)` 严格≤12000；不写文件/不建 `.dart_tool`/不改
  `_observedHashes`。
- 真实行为（Dart server）：use.dart 第3行 col13 的 `WidgetModel()` 悬停返回
  markdown：`(new) WidgetModel()`、`Declared in WidgetModel in lib/model.dart.`、
  range `3:13-3:24`；第4行 col12 的 `describe` 悬停返回含 `String` 签名/文档；
  blank 文件空行返回 No hover information；hover 后未 read 的 edit_file 仍被拒。
- 成本/R1：`code_hover` description/schema 源码块约 1290 字符进入 edit 工具面
  每请求（非零 token，未精确 tokenizer 测量）。
- 测试：新 `test/code/code_hover_test.dart` 3 个，真实临时 Dart 包 + 真实
  language server（不 mock）：
  1. 类构造器 hover（含 `WidgetModel()`、`Declared in`、fenced ```dart、range、
     source sha256、≤12000）；方法 hover 含 describe/String；blank 空行 No hover
     information；hover 未授予 edit 权限（未 read edit_file 被拒）、文件未变、
     无 `.dart_tool`。
  2. readonly 无/edit 有、spec.readOnly=true；line 0/column 0/line 越界/column
     越界/不存在 path/../outside/非 .dart 全部明确 error；缺 dartPath → Dart
     executable not found。
  3. Windows 假慢 `.bat` + timeout_ms=1000 → timed out after 1000ms（<6s），
     teardown retry 防子 ping 占用 cwd。
  - 全量：**208 测试通过**（domain 38、contracts 2、adapters 124、UI 26、app 18；
    adapters 121→124，+3）、格式 114 文件 0 待改、架构 60 文件 0 违规、`flutter
    analyze` 无问题、`flutter build windows` Release 成功；无模型调用（0 tokens）；
    205 基线保持并 +3。
- 限制/未验证：只覆盖 `.dart`/Dart language server；hover 返回内容/sections 由
  server 决定（真实响应是 MarkupContent；MarkedString[] 归一化代码未被真实响应
  直接覆盖）；不提供 hover 内嵌编辑/跳转；每次新起 server + 等 analyzer idle；
  仅 Windows 11 实测。

### 4.49 LH-22 多语言 LSP 只读导航（2026-12-20）
- 背景/授权：用户本轮明确要求以完备强大的编程助手为阶段目标、自行排期并持续推进；
  既有 LH-7…LH-21 的代码智能全部 Dart-only，因此先做“任意语言可配置 LSP”的只读
  最小垂直切片，不声称所有语言/所有工具已完成。任务卡
  `docs/tasks/lh22-multilang-code-intelligence.md`，决策 ADR 0008。
- 架构/安全：
  - 旧 `dart_lsp_client.dart` 抽为 `language_server_client.dart`（共享
    Content-Length/JSON-RPC/stdio、initialize/initialized/didOpen、请求关联、
    有界 stderr、每请求 timeout、finally 关 stdin/kill/2s 等待退出）；
    `language_server_registry.dart` 只从内置 presets 或用户进程环境解析
    `LanguageServerSpec`（id/display/command/args/extensions→languageId/
    initialization_options/readiness）。
  - 内置 presets：Dart、Go（gopls）、C/C++（clangd）、Rust（rust-analyzer）、
    Python（pyright-langserver --stdio）、TypeScript/JavaScript
    （typescript-language-server --stdio）；按扩展名匹配，找不到可执行文件给明确
    安装/路径错误。`SLH_*_PATH`（DART/GOPLS/CLANGD/RUST_ANALYZER/PYRIGHT/
    TYPESCRIPT_LANGUAGE_SERVER）可覆盖内置路径。
  - 环境配置 `SLH_LSP_SERVERS`：仅进程环境，JSON ≤64KiB、至多 32 server；严格拒绝
    未知字段、重复自定义扩展、非法 id/扩展名/command/args/初始化类型、缺失
    language_ids 映射；错误 fail-closed（Dart 工具也报配置错误）。自定义项优先于
    同扩展内置项。工作区文件/README/AGENTS/模型 tool input 不能提供 command/args/
    env；无 shell 拼接，参数数组直传，不自定义子进程环境，不落盘/不写日志/不打印
    配置，要求文档不要将 secret 放入该变量。无新依赖、无网络、无常驻 server。
  - initialize 结果保存 capabilities；`documentSymbolProvider` / `hoverProvider` /
    `definitionProvider` / `referencesProvider`（以及现有 Dart 其余工具用到的
    capability）缺失时在请求前返回明确 error。Dart 保留原 initialize capabilities、
    `$/analyzerStatus` readiness；其他 server 不等待 Dart 私有通知。Dart 仍用
    `dart language-server`；扩展名未知/无 server 返回支持扩展列表与配置指引。
- 工具范围：`code_symbols`、`code_definition`、`code_references`、`code_hover`
  输入 schema 不变；`.dart` 输出与既有测试语义保持；非 Dart 输出标题为
  `<displayName> ... via <command> language-server; read-only`，仍带 source/
  query-time SHA-256、1-based ranges/selection、include_declarations、max_items/
  12000 字符边界；不写文件/不改 `_observedHashes`/不建 `.dart_tool`。
  `code_completion` / `code_rename_*` / `code_format` / `code_actions` /
  `code_workspace_symbols` / `code_diagnostics` 仍按原 Dart 行为，未在描述中宣称
  多语言。既有 Dart readonly（不暴露 LSP 工具）与 edit-only 边界不变。
- 真实机/协议证据（Windows 11，Dart 3.14.0，gopls v0.23.0，clangd 21.1.8）：
  - Go 临时模块经真实 gopls：`code_symbols` 得 Struct Widget / Method
    `(Widget).Greet` / Field Name / Function main + file sha256；`code_hover`
    `func (w Widget) Greet`；`code_definition` 指回 main.go:9；`code_references`
    include true 返回真实位置；文件未变、无 `.dart_tool`，未 read 的 edit_file 仍拒。
  - C 临时项目经真实 clangd：symbols 得 Function add/main；`add` 调用 hover 得
    `function add` + `int a/b`；definition 指回 main.c:7；C++ `counter.cpp` 经
    `.cpp→cpp` 得 Class Counter / Method add / Function useCounter + hover 含 add。
  - 新增 `test/code/multi_language_lsp_test.dart` 6 测试（不 mock 真实 gopls/clangd/
    Dart；自定义路径用真实 Dart fake LSP 子进程）：Go 四工具、C/C++、可信
    SLH_LSP_SERVERS 四工具（证明 initializeOptions marker 与 didOpen languageId 到达
    server；definition/references 真正路由）、capability 缺失时 symbols 可用而
    hover 明确拒绝、坏 JSON/重复扩展/未知字段/缺 language_ids 映射等配置拒绝、缺
    Go executable/未知扩展/自定义缺 executable 错误。原 Dart hover/navigation/
    symbols 测试仅改 unsupported-extension 断言到新明确错误；原测试无删减。
- 成本/R1：没有稳定提示词、prompt 资产、工具数量或 schema 属性变更；只改四个
  工具 description，使模型知道可对非 Dart 源文件使用并理解缺少 server/能力的错误。
  实测源码字符串长度合计 1917→2231 字符（+314；无精确 tokenizer 估算），换来的
  行为是 Go/C/C++/自定义语言可发现并使用同一只读 LSP 导航工具；关闭方式为不
  配置扩展或 revert 本批 commit（关闭后 Dart 保持旧行为）。
- 验证：全量 **214 测试通过**（domain 38、contracts 2、adapters 130、UI 26、
  app 18；adapters 124→130，+6）、格式 116 文件 0 待改、架构 61 文件 0 违规、
  `flutter analyze` 无问题、Windows Release 构建通过；无模型调用（0 tokens）、
  无新依赖/许可变化；本地提交，未 push/tag。
- 限制/未验证：只支持四个只读工具；Dart/Go/C/C++ 是已真实验证的 server；Rust/
  Python/TypeScript 只验证到 preset 与配置路径（本机 rust-analyzer component 不可用，
  pyright/typescript-language-server 未安装），不宣称运行通过；自定义 server 用
  fake LSP 验证协议/配置，不代表任意 LSP server 的初始化/索引差异已解决；未测
  macOS/Linux/其他平台；仍每次调用新起 server，不支持常驻/后台索引；不读取
  workspace 提供的 server 配置；无 UI 配置字段（只能通过进程环境）；只传
  `initialization_options`，不实现 didChangeConfiguration/server-specific settings。

### 4.50 LH-23 多语言补全与工作区符号（2026-12-20）
- 范围：在 LH-22 共享可信 LSP 层上再扩两个只读工具
  `code_completion` 与 `code_workspace_symbols`；无新依赖/新工具/新 prompt 资产/
  常驻 server；`code_rename_*`、`code_format`、`code_actions`、`code_diagnostics`
  仍 Dart-only。任务卡 `docs/tasks/lh23-multilang-completion-workspace-symbols.md`。
- `code_completion`：
  - handler 改为 `_readPositionInput` + `_languageServerForFile`（path 扩展名选择
    server；未知扩展/缺 server 沿用明确 error）；真实 LSP
    `textDocument/completion`；Dart 保留 documentSymbol barrier 与 analyzer
    semantics，其他 server 不等待 Dart 私有通知。capability
    `completionProvider` 缺失时请求前 error；不写文件/不改 `_observedHashes`/
    不建 `.dart_tool`。输出 header 对 Dart 仍是 `Dart completions (... via dart
    language-server...)`，其他为 `<displayName> completions (... via <command>)`。
  - 行为：真实 gopls 在 Go `main.go` 第 15 行 col14 得 scope 建议（含 `Widget`，
    `fmt` 等）；真实 clangd 在 C `main.c` 第 13 行 col32 得 `add` 建议；fake LSP
    子进程得 `FakeSuggestion` + `preselect=true`。label/kind/detail/insertText/
    is_incomplete 与 max_items/12000 边界沿用既有解析。
- `code_workspace_symbols`：
  - 新增可选 `path`（workspace 相对源文件；空/非字符串/不存在/越界/无 server
    明确 error）。提供 path 时用它选择 server 并通过 `readWorkspaceSymbols(
    seedFilePath/seedFileText)` didOpen；非 Dart 在 `workspace/symbol` 前先发一次
    有界 `textDocument/documentSymbol` barrier（仅当 server 声明
    `documentSymbolProvider`；不固定 sleep）；Dart 仍等 analyzerStatus idle；
    省略 path 保持原 Dart-only workspace connection、旧输出/旧测试语义。
    输出新增 seed 行：`seed: <rel> sha256: <hash> (at query time; ...)`；目标文件
    SHA-256、max_items（1–100，默认20）、timeout（1000–60000）与 ≤12000 字符沿用。
  - 行为：真实 gopls `query=Widget, path=main.go` 得 `Widget.Greet`、`path=main.go`
    + seed hash（stdlib 命中也按既有规则标 outside workspace/not hashed）；真实
    clangd `query=add, path=main.c` 经 documentSymbol barrier 得 `Function add`；
    fake LSP 得 `Class FakeThing` 并验证 `languageId=fake-lang`/
    `initializationOptions` 传入（新增 completion + workspace 调用后 wire log 6 条）。
- 测试/回归：扩展 `test/code/multi_language_lsp_test.dart` 的 Go、C/C++、fake LSP
  测试和 missing-server 用例（path 空/不存在/无 server；没有新增测试函数，仍 6 个）；
  既有 Dart `code_workspace_symbols` 回归保持；`code_completion_rename_test.dart`
  仅把 completion 的非 Dart 期望改为新明确 error（rename preview 仍断言 Dart-only）。
- 成本/R1：`code_completion` description 433→537 字符（+104），
  `code_workspace_symbols` 525→663（+138，合计 +242 源码字符）；后者 schema 另加
  可选 `path` string 属性（不是常驻 prompt）。收益：模型知道 completion 可按扩展名
  使用多语言 LSP，workspace symbols 可用可选 path 选语言并解释 seed/缺失错误；无
  新工具/资产，回滚为 revert LH-23 feature commit 或省略 path 使用 Dart 旧语义。
- 验证：全量 **214 测试通过**（domain 38、contracts 2、adapters 130、UI 26、
  app 18）、格式 116 文件 0 待改、架构 61 文件 0 违规、`flutter analyze` 无问题、
  `flutter build windows` Release 成功；无模型调用（0 tokens）；无新依赖/许可变化；
  本地提交，未 push/tag。
- 限制/未验证：只增加两个只读工具；Rust/Python/TypeScript 仅配置/preset 路径，
  未跑真实 server；clangd workspace/symbol 的结果受索引/compilation database 影响，
  barrier 只保证已处理的文档分析，不保证全仓索引完整（输出有 max_items 边界）；
  gopls 可能返回 stdlib 命中（标 outside workspace/not hashed）；无 didChange
  configuration；非 Dart 写操作/actions/format/rename/diagnostics 未做；其他平台
  未测。

### 4.51 LH-24 多语言诊断与 Code Actions（2026-12-20）
- 范围：在可信多语言 LSP 层增加真实 diagnostics 等待/解析，并把
  `code_diagnostics`（非 Dart 显式文件）与 `code_actions` 纳入多语言；Dart
  既有 analyzer/ LSP 行为与所有旧工具语义保持；无新依赖/工具/prompt 资产/常驻
  server；`code_format` / `code_rename_preview` / `code_rename_apply` 仍 Dart-only。
  任务卡 `docs/tasks/lh24-multilang-diagnostics-code-actions.md`。
- 共用 client：
  - `LspDiagnostic` 解析 LSP Diagnostic 的 severity（1 error/2 warning/3 info/4
    hint；缺失/非法→warning）、code/source/message 与 0-based range；
    `severityRank` 与既有 Dart 等级一致（ERROR3/WARNING2/INFO1/HINT0）；
    malformed 单项跳过但不损坏其余结果。
  - `_LspConnection.waitForInitialDiagnostics(uri)` 读取 didOpen 后该 URI 的首个
    `textDocument/publishDiagnostics`（空 diagnostics 也视为完成），同时回答
    server request；超时沿用连接总 deadline → kill；不固定 sleep、不无限等。
    `readDiagnostics` 通过 document connection 使用它；`readCodeActions` 对非 Dart
    server 先等首 diagnostics 再构造 context（clangd quickfix 必须）。
- `code_diagnostics`：输入仍 paths/min_severity/max_items/timeout_ms（paths ≤20，
  max_items 1–100，timeout 1000–120000）。解析/校验 paths 后，若目标为 Dart
  文件/目录或省略 paths，继续原 Dart analyzer 流程（旧输出/exit/失败/超时不动）。
  非 Dart 要求 1–20 个显式 workspace 文件且选择同一个可信 LSP server；目录、
  不同 server 混合返回明确 error。按 server 分文件顺序等待首 diagnostics，
  severity 过滤/统计 below threshold，总 timeout 预算跨文件累计；只显示前
  max_items 条并截断；真实 `ERROR/WARNING/INFO <rel>:<1-based line>:<1-based col>
  [code|source|LSP] message`、每个 shown 文件 SHA-256、Summary 与 ≤20000 字符。
  不写文件/不改 `_observedHashes`/不建 `.dart_tool`；不授予编辑权限。
- `code_actions`：handler 用 `_readPositionInput`+`_languageServerForFile`；
  Dart 保留 analyzerStatus idle，非 Dart 等首个 publishDiagnostics 后把 cursor 内
  的诊断/显式范围诊断作为 context；真实 `textDocument/codeAction`，输出 server
  标签/标题/kind/preferred/disabled/edits/files/command/Summary/≤12000；只预览，
  不应用 edit/command、不写文件。
- 真实行为（Windows 11、Dart 3.14.0、gopls v0.23.0、clangd 21.1.8）：
  - Go 临时模块 `broken/bad.go`（独立 package）：`code_diagnostics(paths=
    ['broken/bad.go'])` 得 `ERROR broken/bad.go:4:2 [UndeclaredName] undefined:
    missingName` + 源文件 SHA-256；`code_actions(main.go 15:13)` 得真实 gopls
    actions（含 `Inline call to Println`、6 项 summary、preview only）。
  - C `bad.c`：diagnostics 得 `ERROR bad.c:5:1 [expected_semi_after_stmt]` 与
    `ERROR bad.c:8:17 [-Wimplicit-function-declaration]` + SHA-256；在 5:2
    code_actions 得 clangd `Command` quickfix `Apply fix: insert ';'`
    （在无 context 探针中返回空，证明首 diagnostics 等待/传入 context 生效）。
  - fake LSP：didOpen 后发 warning+error 两条 publish；diagnostics 验证两条/
    min_severity=error 过滤 1 条 below/ max_items=1 截断；code_actions 验证
    quickfix edit preview（files=lib/example.fake、preferred=true）与 command 候选；
    fake 请求队列串行避免并发 stdout 写冲突；新增“从不 publish diagnostics”的
    fake timeout 测试（timeout_ms=1000，<6s 结束，错误含 timed out after）。
- 测试/回归：`test/code/multi_language_lsp_test.dart` 增 1 个 timeout 测试（6→7）
  并在 Go/C++/fake 用例中扩展 diagnostics/actions；全量 215 测试（domain 38、
  contracts 2、adapters 131、UI 26、app 18；adapters 130→131，+1）；既有 Dart
  `code_diagnostics`/`code_actions` 回归保持。无测试删除/弱化。
- 成本/R1：只改 `code_diagnostics` description 460→709（+249）、`code_actions`
  536→644（+108；合计 +357 源码字符），不新增常驻 prompt/工具/资产。收益：模型
  知道非 Dart 诊断可用显式文件+可信 LSP，并知道 actions 可在多语言文件上安全预览；
  回滚为 revert feature commit，Dart 旧路径保持。
- 验证：全量 **215 测试通过**、格式 116 文件 0 待改、架构 61 文件 0 违规、
  `flutter analyze` 无问题、`flutter build windows` Release 成功；无模型调用
  （0 tokens）、无新依赖/许可变化；本地提交，未 push/tag。
- 限制/未验证：非 Dart diagnostics 仅显式文件、单 server；不支持目录/全仓/
  pull diagnostics/didChangeConfiguration；只取 didOpen 后首个 publish，可能不是
  所有异步后续分析；Rust/Python/TypeScript 仅 preset/配置路径，无真实 server
  运行证据；gopls/clangd 其他平台未测；format/rename 仍 Dart-only。

### 4.52 LH-25 多语言格式化与受控重命名（2026-12-20）
- 范围：把 `code_format` / `code_rename_preview` / `code_rename_apply` 从
  Dart-only 扩到 LH-22 的可信多语言 LSP 注册表；保留全部显式写入安全约束；无新
  依赖/工具/prompt 资产/常驻 server。任务卡
  `docs/tasks/lh25-multilang-format-rename.md`。
- `code_format`：去掉 `.dart` 硬编码，按 `_readTextFileForLsp` +
  `_languageServerForFile` 选 server，真实 `textDocument/formatting`（Dart 仍等
  analyzerStatus idle；其他 server 按其响应）。`dry_run` 仍只预览/不写/不改 hash；
  apply 需 fresh read_file+匹配 hash，写入前复核字节、`_originals` 首次原字节、
  `_atomicWrite`、read-back、失败恢复原字节并报告/不更新 hash，成功更新 observed
  hash；TextEdit 继续用共享 UTF-16 逆序应用/重叠拒绝（helper 更名
  `_applyLspTextEdits`）。输出使用真实 server 标签，Dart 旧文本（“Dart formatter
  preview”等）保持。
- rename preview/apply：handler 改用 `_readPositionInput` + `_languageServerForFile`；
  预览真实 `textDocument/rename`（gopls `documentChanges` 与 clangd `changes` 均
  解析）、只读/不改 hash；`.dart` new_name 仍用严格 Dart 标识符规则，其他语言用
  非空/≤200/无空白或控制字符的保守校验（最终由 server 决定）；应用仍要求 source
  与全部受影响文件先 read_file 且 observed hash 匹配、source 查询时 hash 一致、
  canonical/symlink containment、普通 file URI、UTF-16 range 校验/逆序应用；
  全部预检成功后逐文件 `_atomicWrite`/read-back，失败逆序回滚且不更新 hash，成功
  更新 observed hash 并保存 `_originals` 供 `restore_file`；不支持 resource ops/
  任意 WorkspaceEdit/越界写入。Dart 既有输出/错误/测试语义保持。
- 真实行为（Windows 11、Dart 3.14.0、gopls v0.23.0、clangd 21.1.8）：
  - Go：`fmt/messy.go` dry_run 得 `Go formatter preview` + 7 edits + 原/新 hash；
    read 后 apply 真实得到 `func messy(a int, b int) int {`/缩进正确、read-back、
    `Already formatted`、restore 回原字节。`main.go` Widget 跨文件重命名：
    `code_rename_preview(new_name=Gadget)` 得 main.go 5:6-5:12 与 use.go
    3:19-3:25 等编辑、文件未变；未读 source/只读 main 未读 use 都拒绝且不写；
    read 两文件后 apply 2 file(s) 成功，main/use 均变 Gadget，restore_file 两文件
    回原字节。
  - C：`messy.c` dry_run/read/apply 真格式化、read-back、restore；`main.c`
    `add→sum` preview 得 7:12-7:15 与 13:31-13:34 两处，read 后 apply 改定义+调用，
    restore 回原字节。
  - fake LSP：新增 `documentFormattingProvider`/`renameProvider` 返回真实子进程
    TextEdit/WorkspaceEdit；验证自定义语言的 format preview/apply/restore 与 rename
    preview/apply/restore、languageId/initializationOptions 持续到达（wire log
    14 次 didOpen）。无固定 sleep/新权限。
- 测试：`multi_language_lsp_test.dart` 新增 Go/C 两个 format+rename 测试（7→9），
  并在 fake LSP 用例扩展自定义格式/重命名路径；全量 **217 测试通过**（domain 38、
  contracts 2、adapters 133、UI 26、app 18；adapters 131→133，+2）；Dart
  format/rename 回归保持，仅将 unsupported-extension 断言更新到通用“无 server
  配置”错误；无测试删除/弱化。
- 成本/R1：description 源码字符：`code_rename_preview` 454→655（+201）、
  `code_rename_apply` 568→828（+260）、`code_format` 543→647（+104），合计
  1565→2130（+565）；displayName 的 Dart 专属字样改通用。无新常驻 prompt/工具/
  资产。收益：模型知道三工具按扩展名使用可信 LSP、new_name 校验差异与写安全；回滚
  为 revert feature commit，Dart 原行为不变。
- 全量门禁：217 测试、格式 116 文件 0 待改、架构 61 文件 0 违规、
  `flutter analyze` 无问题、`flutter build windows` Release 成功；无模型调用
  （0 tokens）、无新依赖/许可变化；本地提交，未 push/tag。
- 限制/未验证：gopls/clangd/fake 覆盖；Rust/Python/TypeScript 仍只有 preset/配置
  路径；resource ops/rename file/copy/delete 不应用；不支持全仓格式化/自动保存/
  后台常驻；其他平台未测；跨文件写失败回滚沿用既有实现，未新增确定性 IO 故障注入。

### 4.53 LH-26 真实多语言 server 验证与协议兼容加固（2026-12-20）
- 范围：验证内置 Python / TypeScript / Rust presets 并修复真实 server 暴露的协议
  兼容问题（diagnostic URI 规范化、客户端 capabilities、Rust quiescence、
  Windows LSP 进程树清理）。不改任何工具 description/schema/prompt 资产（R1 成本
  +0 模型可见 token；仅 install hint 错误文案更新），无运行时新依赖/自动下载。
  任务卡 `docs/tasks/lh26-language-server-preset-hardening.md`。
- 本地验证工具（只装在已忽略 `.local/lsp_tools` 与 rustup 工具链组件，不进仓库）：
  pyright 1.1.414（`pyright-langserver`）、typescript-language-server 6.1.0 +
  TypeScript 5.9.3、rust-analyzer 1.98.1；真实测试通过 `SLH_PYRIGHT_PATH`/
  `SLH_TYPESCRIPT_LANGUAGE_SERVER_PATH` 或 PATH 条件执行，缺失时跳过而非伪造。
  npm 临时安装只用于本地验证，未写入 pubspec/lockfile/第三方声明。
- 修复 1：LSP diagnostic URI 规范化。真实 pyright 发
  `file:///d%3A/.../main.py`、rust-analyzer 发 `file:///d:/.../main.rs`，而请求
  `Uri.file` 是 `file:///D:/...`，map 精确 key 不匹配导致 diagnostics 真实到达
  仍等到 timeout。新增 `_lspUriKey`：只对 scheme=file 解析为路径并 normalize，
  Windows 上对小写文件路径作匹配 key（非 Windows 保留大小写；非 file/坏 URI 用
  原串）；`_recordDiagnostics`/`diagnosticsFor`/`waitForInitialDiagnostics` 共用。
  key 仅用于内部匹配，不改变输出相对路径或文件访问。修后真实 pyright
  `ERROR main.py:6:19 [reportArgumentType]`（约 340ms 返回）与 Rust 干净文件
  “No diagnostics matched.”（约 0.8s）不再超时。
- 修复 2：客户端能力声明。非内置 Dart server 的 initialize 增加标准
  `textDocument.publishDiagnostics`（relatedInformation=false、versionSupport、
  tagSupport 1/2）、`completion.completionItem`（无 snippet、plaintext/markdown）、
  `codeAction`（literal kind quickfix/refactor/source/command、preferred/
  disabled）、`rename.prepareSupport=false`、`formatting`；Dart 内置能力不变。
  TypeScript server 据此启用 diagnostics（修前不推送任何 publish）；修后 TS
  `ERROR src/main.ts:6:17 [2345] Argument of type 'string' is not assignable...`
  约 513ms 返回。clangd 现在返回真实 `CodeAction` literal：C bad.c 5:2 的 action
  从旧 Command 文本变为 `- [quickfix] insert ';' preferred=true edits=1
  files=bad.c`；对应断言更新为更具体的能力结果（非弱化），Gopls/Go actions 仍通过。
- 修复 3：Rust quiescence。内置 Rust spec 增 `waitForServerStatus=true`（仅该
  preset；自定义配置暂不暴露）：initialize capabilities 加
  `experimental.serverStatusNotification`；document connection 在 didOpen 后等
  `experimental/serverStatus` 的 `quiescent:true` 再发语义请求。没有该等待时
  early hover/definition 返回 No hover/No definition（或 content-modified）；
  加等待后真实 `code_hover` 在 `src/main.rs` 13:22 返回
  `fn greet(&self, prefix: &str) -> String` + range 13:22-13:27，`code_definition`
  指回 6:5-8:6/selection 6:8-6:13；实际约 2.2s。无固定 sleep。
- 修复 4：Windows LSP 进程树清理。新增 `_terminateLanguageServerProcess`：Windows
  在 finally 先 `taskkill /PID <pid> /T /F`（参数数组、timeout 2s），再直接 kill/
  等退出（最多2s）；成功 graceful shutdown 在 Windows 不再先等待父进程退出后
  丢失子树句柄。解决 npm `.cmd` 包装器遗留 node/tsserver 子进程占用临时目录；
  真实预设测试 teardown 加入 100ms×最多30次重试并在仍失败时抛错，不吞异常。
- 真实预设测试（`test/code/multi_language_preset_servers_test.dart`，+3）：
  - Python：真实 pyright `code_symbols`（Function add/use、Variable a）、
    `code_definition`（main.py 1:5-1:8）、`code_hover`（def add/-> int）、
    `code_diagnostics`（reportArgumentType + SHA-256）。
  - TypeScript：真实 typescript-language-server `code_symbols`（Function add/use）、
    `code_definition`（src/main.ts 1:1-3:2 / selection 1:17-1:20）、`code_hover`
    （function add(a: number, b: number): number）、`code_diagnostics`（2345 +
    SHA-256）。验证需兼容 TypeScript 5（本机 TS 7.1.2 无 tsserver.js，server 6.1.0
    报找不到 TypeScript；5.9.3 通过）；preset install hint 改为 `typescript@5`。
  - Rust：真实 rust-analyzer `code_symbols`（Widget/field/method/main）、quiescent
    后 hover/definition、`code_diagnostics` 干净文件 0 诊断。每个连接约 2.2s 等待。
- fake LSP 加固：可选初始化参数 `require_publish_capability`（缺失 client
  publishDiagnostics capability 就不发诊断）与 `alternate_diagnostic_uri`
  （Windows 构造小写盘符/`%3A` URI）；custom 测试同时启用二者且原有 diagnostics/
  code_actions/14 次 didOpen assertions 通过，覆盖 Windows 匹配与 capability 回归。
- 全量门禁（真实 server env 设置时执行全部预设测试）：**220 测试通过**
  （domain 38、contracts 2、adapters 136、UI 26、app 18；adapters 133→136，+3）、
  格式 117 文件 0 待改、架构 61 文件 0 违规、`flutter analyze` 无问题、
  `flutter build windows` Release 成功；无模型调用（0 tokens）；无新增 pub
  依赖/许可变化；本地提交，未 push/tag。
- 限制/未验证：真实测试覆盖 pyright/TS5+typescript-language-server/rust-analyzer/
  gopls/clangd/Dart；其他任意自定义 server 仍取决于其 capabilities/通知行为。
  Rust quiescence 只对内置 rust preset 自动启用，custom server 配置未暴露该开关。
  TypeScript 7.1.2 不被 server 6.1.0 兼容（需 TS5）；未自动安装/下载 server 到
  产品运行时；didChangeConfiguration/settings、pull diagnostics、resource ops、
  全仓诊断/格式化、后台常驻仍不做；其他平台未测；临时工具版本只对本机验证有效。

### 4.54 LH-27 任意语言 LSP 的 settings 与 readiness 配置（2026-12-20）
- 范围：扩展 `SLH_LSP_SERVERS` 可信 server 定义：可选 `settings`（JSON object）
  用于回答 `workspace/configuration`，可选 `wait_for_server_status`（boolean）
  让自定义 server 使用 LH-26 的 quiescent readiness。无新依赖/工具/prompt 资产/
  模型可见 description 变化（R1 成本 +0 token）；不改工作区配置信任边界。
  任务卡 `docs/tasks/lh27-lsp-settings-and-readiness.md`。
- settings：
  - `LanguageServerSpec` 新增 `settings`；custom parser 允许字段 `settings`、
    `wait_for_server_status`，严格拒绝非对象/非布尔的配置（失败信息分别含
    `settings must be a JSON object`、`wait_for_server_status must be a boolean`），
    仍受 64KiB 总配置/未知字段/重复扩展等校验。
  - 仅 `server.settings != null` 时在 initialize 声明 `workspace.configuration=true`
    （document/workspace 两路径）；无 settings 的旧 server 行为不变。
  - `_answerServerRequest('workspace/configuration')` 对每个 item：
    `section` 为字符串时按精确 key 或点分嵌套 map 查找（如 `fake.settings`→
    `settings.fake.settings`；缺失返回 null），无/空 section 返回完整 settings；
    无 settings 时仍返回全 null 列表（兼容旧行为）。settings 只存在进程环境→spec
    内存，不写盘、不打印/日志、不入 prompt/模型可见输出。
- readiness：`wait_for_server_status=true` 让 custom server 的 spec 复用
  `waitForServerStatus`（initialize 声明
  `experimental.serverStatusNotification`，document connection didOpen 后等
  `experimental/serverStatus.quiescent=true`）；内置 Rust 默认仍 true，其它内置/
  未配置默认 false。Dart 仍用 analyzerStatus；无新 readiness 分支。
- 测试/证据：custom fake LSP 现在声明的 `settings` 为
  `{'fake': {'settings': {'mode': 'strict', 'level': 2}}, 'other': true}`，
  initialization_options 加 `request_settings=true`；fake 在 `initialized` 后向
  客户端发 `workspace/configuration`（id 900）items
  `[{'section':'fake.settings'},{'section':'fake.missing'},{}]`，客户端回包写入
  config log；测试断言实际结果为
  `[{'mode':'strict','level':2}, null, 完整 settings map]`，且 14 次 didOpen
  log/原有 diagnostics/actions/format/rename 断言全部保持；config 校验测试增
  非法 settings（数组）与非法 wait flag（字符串）拒绝。未新增测试函数，仍 220。
- 验证：全量 **220 测试通过**（domain 38、contracts 2、adapters 136、UI 26、
  app 18）、格式 117 文件 0 待改、架构 61 文件 0 违规、`flutter analyze` 无问题、
  `flutter build windows` Release 成功（真实 server env 设置时预设测试执行）；
  无模型调用（0 tokens）、无新 pub 依赖/许可变化；本地提交，未 push/tag。
- 限制：不实现 settings 的自动推送/didChangeConfiguration/动态注册/UI 配置或
  工作区配置文件来源；自定义 wait_for_server_status 依赖 server 真正发
  experimental/serverStatus（不发则超时）；payload 只对 JSON 类型做保守校验，
  server-specific 语义由用户/服务端负责；其它平台未测。

### 4.55 LH-28 工作区符号搜索自动语言选择（2026-12-20）
- 范围：`code_workspace_symbols` 省略 `path` 时不再一律 Dart，而是按工作区根
  manifest 固定优先级选择可信语言 server 并自动选 seed；显式 path 仍最高优先。
  无新依赖/工具/prompt 资产；只改该工具 description 与 path schema 文案。
  任务卡 `docs/tasks/lh28-workspace-symbol-auto-language.md`。
- 推断顺序（根目录 `File.existsSync`，不执行项目代码）：`pubspec.yaml`→Dart；
  `go.mod`→Go；`Cargo.toml`→Rust；`pyproject.toml`/`requirements.txt`/`setup.py`/
  `pyrightconfig.json`→Python；`tsconfig.json`→TypeScript；
  `compile_commands.json`/`CMakeLists.txt`→C/C++；全部不存在回退 Dart（旧行为）。
  对已识别 manifest 的 server 仍经可信注册表校验可执行文件；缺失/配置错时
  fail-closed，不回退 Dart。自定义 `SLH_LSP_SERVERS` 对同扩展的覆盖照常生效。
- 非 Dart 自动 seed：从 `_walk`（最多5000文件/30000扫描，忽略 build/.git 等）
  找 server 扩展匹配的源文件，按相对路径段数浅→深、同层字典序排序取首个；
  `_readTextFileForLsp` 读 UTF-8 并哈希，不写/不改 observed hash。没有匹配源
  文件时给明确 error（提 path 或添加源文件），不静默退回 Dart。
- 输出：新增 `selection: explicit path` / `selection: auto: <manifest>` /
  `selection: default Dart (no recognized manifest)`；显式 path 仍用其旧规则
  （任意受支持扩展的源文件，非 Dart 也作 seed）；seed 行/目标符号 SHA-256/
  max_items/timeout/≤12000 保持。description 663→824 字符（+161；schema path
  文案同步变长），R1 收益是模型知道省略 path 也会按常见 manifest 选语言；
  回滚为 revert feature commit。
- 真实证据（条件测试执行）：Dart `pubspec.yaml` 旧测试新增 selection 断言；
  Go `go.mod`（gopls）自动 seed main.go 返回 Widget.Greet；C `CMakeLists.txt`
  （clangd）自动选中并返回 Function add；Python pyright（pyproject.toml）自动
  seed main.py 返回 Function add；TypeScript tsconfig.json 自动 seed src/main.ts
  返回 Function add；Rust Cargo.toml 自动 seed src/main.rs 返回 Struct Widget。
  显式 path 原测试均保持；缺/GOPLS 不可用时 workspace_symbols 自动路径返回
  `Go language server executable not found`（不回退）。未新增测试函数（仍 220）。
- 全量门禁：220 测试通过（domain 38、contracts 2、adapters 136、UI 26、app 18）、
  格式 117 文件 0 待改、架构 61 文件 0 违规、`flutter analyze` 无问题、
  `flutter build windows` Release 成功（真实 server env 设置时预设测试执行）；
  无模型调用（0 tokens）、无新 pub 依赖/许可变化；本地提交，未 push/tag。
- 限制：仅识别列出的 manifest 文件名；多语言混合项目按固定顺序，不枚举每门
  语言；显式 path 可覆盖。自动 seed 只保证打开一个同扩展文件，server 的索引/
  返回范围仍由其决定（可能含 out-of-workspace 结果并标未哈希）；不改变
  `code_diagnostics` 非 Dart 显式文件限制（下一卡评估）；其它平台/未装 server
  未实测。

### 4.56 LH-29 非 Dart 诊断的目录/工作区扫描（2026-12-20）
- 范围：`code_diagnostics` 对非 Dart 接受目录、显式文件+目录、及省略 paths 时
  按根 manifest 自动扫描工作区；保留单 server/单调用、所有原有过滤与输出边界；
  多 server 一次调用分组仍不做。无新依赖/工具/prompt 资产；只更新
  `code_diagnostics` description。任务卡
  `docs/tasks/lh29-diagnostics-workspace-scan.md`。
- 选择逻辑：显式非 Dart 文件优先决定 server；多个显式文件 server 不同仍
  `paths must select one language server per call`；Dart 与非 Dart 显式文件混合
  仍报错。显式 `.dart` 文件、Dart 目录，或无 manifest 时补充 Dart 默认保持旧
  analyzer 路径。仅目录或 no paths 的 workspace 用 LH-28 的 `_detectManifestServer`
  固定优先级（pubspec→Dart、go.mod、Cargo.toml、Python manifests、tsconfig、
  compile_commands/CMakeLists）；命中非 Dart manifest 但 server 不可用
  fail-closed，不回退。显式非 Dart 文件 + 目录时该 server 决定范围。
- 扫描：`_walk` 原有 ≤5000 files/30000 scanned、忽略 build/.git 等、不跟随
  symlink；对文件扩展名匹配所选 server.languageIds 过滤、canonical 路径去重、
  按相对路径排序；无 paths 的显式非 Dart 文件路径不扫描根。最多
  `_maxLspDiagnosticFiles=20` 个非 Dart 文件/调用，超限直接 error 提示窄化或
  减少 files（不静默截断）；0 个匹配 error。Dart analyzer 的旧路径/输出不动。
  每文件仍使用原 LSP timeout/kill/清理与真实 publishDiagnostics 首结果；
  timeoutMs 是总预算（`_codeDiagnosticsLsp` 内逐文件扣减）。
- 真实证据（真实 server env 设置时执行）：
  - Go：`paths=['broken']` 目录扫描到 broken/bad.go 的 UndeclaredName；
    `paths={}` 按 go.mod 扫根（broken/bad.go + main.go）返回同一错误并显示
    `paths: broken/bad.go, main.go`；新空目录 `empty` 返回
    `No Go source files found`；生成 21 个 `.go` 文件的 `many/` 返回
    `Found 21 Go source files ... at most 20 non-Dart files per call`（未起 server）。
  - C/C++：带 CMakeLists.txt 的 root 无 paths 由 clangd 扫 bad.c/counter.cpp/
    main.c，返回 bad.c 的 expected_semi_after_stmt 与
    -Wimplicit-function-declaration。
  - Python：pyproject.toml 仓库 `paths=['.']` 自动 pyright 扫 main.py 返回
    `ERROR main.py:6:19 [reportArgumentType]`；TypeScript：tsconfig.json 仓库
    无 paths 自动扫 src/main.ts 返回 `ERROR src/main.ts:6:17 [2345]`；Rust：
    Cargo.toml 仓库 `paths=['src']` 自动 rust-analyzer 扫 src/main.rs 返回
    No diagnostics matched。
  - Dart 原 `code_diagnostics_test`（默认根、目录/文件过滤、timeout 等）保持；
    `code_workspace_symbols_test` 保持；已有显式文件诊断/actions/format/rename
    回归保持。未新增测试函数（仍 220）。
- 成本/R1：description 709→988 字符（+279），schema 未增字段；收益是模型可在
  非 Dart 仓库凭目录/no path 获取诊断并知道 20 文件上限；回滚 revert commit。
- 全量门禁：220 测试通过（domain 38、contracts 2、adapters 136、UI 26、app 18）、
  格式 117 文件 0 待改、架构 61 文件 0 违规、`flutter analyze` 无问题、
  `flutter build windows` Release 成功；无模型调用（0 tokens）、无新 pub 依赖/
  许可变化；本地提交，未 push/tag。
- 限制/未验证：单 server/调用（多语言需拆调用，Dart 与非 Dart 文件混传拒绝）；
  无 manifest 的非 Dart 目录仍需传至少一个该语言显式文件选择 server；扫描
  仅按扩展名匹配，不解析 ignore 文件（只用内置 ignoredDirectories）；超过 20
  文件直接失败而不是分批；每文件新起 LSP 的耗时可能使大目录触及总 timeout；
  其他平台/未装 server 未验证。

### 4.57 LH-30 单 server 会话批量诊断（2026-12-20）
- 范围：把非 Dart `code_diagnostics` 的多文件读取从每文件新起 LSP 进程改为
  **一次进程/连接**：initialize 一次、逐文件 didOpen 并等该 URI 首个
  `publishDiagnostics`；保留原有总 timeout/severity/max_items/20文件/输出限制。
  R1 +0 模型可见 token（description/schema 未改；仅 footer 输出文字改）。
  无新依赖/工具/prompt 资产。任务卡
  `docs/tasks/lh30-batch-diagnostics-session.md`。
- client 重构：抽出 `_withLanguageServerConnection`（Process.start、LspException/
  timeout 映射、finally stdin close/taskkill 树/exit wait/dispose 集中）；
  `_withLanguageServerDocumentConnection` 变薄包装并保留 initializeDocument→
  waitForServerStatus quiescent→action→graceful shutdown 语义。`initializeDocument`
  拆为 `initializeSession`（initialize/capabilities/initialized）与 `openDocument`
  （语言 id + didOpen 版本1），wrapper 保持原顺序；所有旧工具共享 helper 后回归
  通过。新增 `LspFileDiagnostics(filePath, diagnostics)` 与
  `readDiagnosticsBatch(server, workspaceRoot, files[(filePath,fileText)], timeout)`：
  一会话 initializeSession；每文件 openDocument；Rust waitForServerStatus 只在
  首个文件 didOpen 后 waitUntilQuiescent 一次；Dart waitForAnalyzerIdle 逐文件；
  其它 server 逐文件 waitForInitialDiagnostics；结果顺序与 files 一致。
  `readDiagnostics` 改为单文件 batch wrapper。
- `_codeDiagnosticsLsp`：先按原规则读文件名/UTF-8/hash 并逐次扣减总 timeout，
  再一次 readDiagnosticsBatch 分析全部文件；校验结果数量对应，按原 min_severity/
  max_items 过滤/截断/版本 SHA-256；捕获 LspException/TimeoutException 仍明确
  error/taskkill。footer 变为
  `N file(s) over one server session; first publish after didOpen`；header/paths/
  server/输出上限保持。超时/编码错/读文件错不启动或终止会话（finally 清理）。
- 证据（真实 server env 设置时执行）：Go root no-paths 扫 broken/bad.go + main.go
  两文件、C/C++ CMake root 扫 bad.c/counter.cpp/main.c 三文件、Rust 新增
  src/util.rs 后 `paths=['src']` 扫 main.rs+util.rs 两文件，均通过；fake 新测试
  `diagnostics batch reuses one server session for multiple files` 用两个 `.batch`
  文件 + alternateDiagnosticUri + require_publish_capability，断言 sessions.log
  只有一次 initialize、wire.log 两个 didOpen 均 batch-lang、结果含
  `ERROR a.batch:3:1 [FAKE_ERROR]` 与 `ERROR b.batch:3:1`、footer
  `2 file(s) over one server session`。新增 1 测试：**221 测试**（domain38/
  contracts2/adapters137/UI26/app18）；格式 117 文件、架构 61 文件 0 违规、
  analyze/Windows Release 通过；无模型调用 0 tokens、无新 pub 依赖/许可变化；
  本地提交未 push/tag。
- 限制/未验证：仍是单 server/调用、≤20 文件上限（不自动分批，跨调用无常驻
  连接/缓存）；每文件仍 didOpen，同一 server 的索引/发布策略决定结果；若某文件
  不发布诊断，整个 batch 会按原 timeout 语义失败；Python/TypeScript 当前真实
  多文件覆盖仍是单文件 fixture（Go/C/C++/Rust/fake 多文件）；未测其它平台；
  未增加并行/跨文件结果排序变化。

### 4.58 LH-31 单调用多 server 诊断分组（2026-12-20）
- 范围：`code_diagnostics` 新增可选 boolean `all_languages`（默认 false，旧行为
  不变）；true 时一次调用可分析多个已配置的**非 Dart** LSP server 组：显式文件
  可跨 server（无 flag 的混合 error 保留）、显式目录/no paths 按 `_walk` 支持
  扩展的源文件分组；Dart 文件不在组内（显式 `.dart` 在 all_languages 下明确
  error，扫描中 Dart 计数用于空结果提示）。不新增依赖/工具/prompt 资产；
  只改 `code_diagnostics` description 988→1188（+200）与 schema 的
  `all_languages` 可选 boolean。任务卡
  `docs/tasks/lh31-diagnostics-multi-server-grouping.md`。
- 分组：用 `_languageServers.serverForFile` 对扫描文件按 spec 分组（不支持扩展
  忽略、内建 Dart 排除）；每组要 server 可执行，缺失 fail-closed；
  `_maxLspDiagnosticFiles=20` 是跨组总上限（超限明确 error，0 匹配明确 error）；
  文件 canonical 去重/按相对路径排序，组按 displayName 再 id 排序；每个组复用
  LH-30 单会话批量 `_codeDiagnosticsLsp`（initialize 一次/逐文件 didOpen）。
- 预算/输出：Stopwatch 逐组扣减总 timeoutMs，剩 <=0 返回
  `Multi-language diagnostics timed out ...`；max_items 公平分给剩余组
  （`ceil(remainingItems/remainingGroups)`），`_codeDiagnosticsLsp` 新增可选
  `onCounts(shown,matched)` 回调让总 shown 在文本被裁剪时仍准确，最终
  `Summary: X shown across Y of Z server group(s) (max_items ...)`。20k 输出按
  `remainingChars~/remainingGroups` 动态分配（`_codeDiagnosticsLsp` 新增可选
  `maxOutputChars` 默认 20000）；组 item/字符预算不足时写
  `Truncated: ... not scanned.` 并列出剩余组名，不静默丢弃。头部有
  `Multi-language LSP diagnostics...`/`all_languages: N server group(s), M file(s),
  one session per group`/`groups: ...`，每组件有 `--- DisplayName (n file(s)) ---`；
  组内格式/错误 fail-closed 结果原样返回；单 server 路径输出不变。
- 证据：
  - fake 两可信 server Alpha/Beta（`.alpha`/`.beta`，alternate URI+publish
    capability），无 flag 两显式文件仍报 `must select one language server per
    call`；all_languages 成功分组 Alpha/Beta 各1 file，两个 FAKE_ERROR 输出；
    alpha/beta sessions 各1、wire 各1（每组件一次 initialize/一次 didOpen）；
    `max_items:2` 时公平分配每组1个（WARNING 2:7），最终
    `Summary: 2 shown across 2 of 2 server group(s) (max_items 2).`，sessions 各变
    2（每调用1）；证明共享预算与重复调用无串组。
  - 真实 Go+Python 根（无 paths，Go broken/bad.go 与 main.py），
    `all_languages:true` 实际输出 Go/Python 两组（各1 file）及
    `ERROR broken/bad.go:4:2 [UndeclaredName] undefined: misnamedCall` /
    `ERROR main.py:6:19 [reportArgumentType]`，最终
    `Summary: 2 shown across 2 of 2 server group(s) (max_items 50).`；无 flag 时
    同一对文件仍混合 server error。
  - 新增 2 测试：**223 测试通过**（domain38/contracts2/adapters139/UI26/app18）；
    格式117文件、架构61文件0违规、`flutter analyze` 无问题、Windows Release成功；
    无模型调用 0 tokens、无新 pub 依赖/许可变化；本地提交未 push/tag。
- 限制/未验证：all_languages 仅非 Dart LSP 分组（Dart analyzer 不混跑；仍用
  Dart 旧路径）；缺任一匹配 server 会失败；总20文件/单调用（不跨调用缓存/并行/
  自动安装）；强错误首组可能优先占用其公平份额，可提高 max_items 或指定路径；
  只有 fake 两 server 和真实 Go+Python 多组覆盖，未测其他语言两两组合/平台。

### 4.59 LH-32 run_check 结构化测试失败摘要（2026-12-20）
- 范围：在 `run_check` 原 stdout/stderr、exit code、failure_hints、evidence 之外的
  只读补充摘要。新增 `lib/src/code/test_failure_parser.dart`（不导出到公共
  `slh_adapters.dart`，仅内部 import；测试用 package src import 单测）：
  `TestFailureSummary(framework, failedTests, failedCount, passedCount, skippedCount)`
  与 `parseTestFailureSummary(checkId, checkKind, output)`。仅 `checkKind == test`
  且内置 test id 时解析；未知 Node 脚本/非 test/空/无法识别返回 null，仍靠原
  generic hints，不把 null/空解析当通过。R1 固定 description/schema/prompt 未改
  （固定模型可见 token +0；run_check 输出新增有界 summary 行、evidence JSON
  新增可选 `test_summary` 对象）。无新工具/依赖/网络/写文件。
- 解析规则（去 ANSI、规范空白、名称去重≤20/裁剪240）：
  - `dart-test`（含 Flutter test 同 id）：进度行 `^mm:ss +pass [~skip] [-fail]: ...`
    取 passed/skipped/failed；行尾 `[E]` 取失败测试名；pass-only 行给 failed=0。
  - `python-pytest`：`FAILED`/`ERROR` 摘要行收集失败/错误名；最终含 ` in ` 的
    `N failed/passed/skipped/error(s)` 行计数；errors 计入 failed；有 summary
    行时 skipped 默认0。
  - `go-test`：`--- FAIL: Name` 收集失败名；failedCount=失败名数；passed/skipped
    未知保持 null；仅有编译/运行错误无 `--- FAIL` 时返回 null。
  - `rust-test`（cargo）：`name --- FAILED`（`--quiet`）或 `test name ... FAILED`
    （verbose）收集名；`test result: (ok|FAILED). P passed; F failed; I ignored;`
    多 target 求和。
- `run_check` 接线：在 existing hints 计算旁对 `last.stdout+stderr` 调 parser；
  evidence JSON 加 `test_summary`（仅非 null）；人读 summary 在 evidence 后加
  `test_summary: framework failed=... passed=... skipped=...`（未知写 unknown）与
  最多6个 `failed_tests: ...`；exit code/isError/attempts/timeout/background/
  failure_hints/原有 JSON 字段保持。后台 timeout 无最终 summary 不写入该字段。
- 证据：新 `test/code/test_failure_parser_test.dart`（+2 测试）：
  - unit 样例来自真实捕获的 Dart/pytest/Go/Cargo 失败输出；断言 Dart
    `test\failure_test.dart: adds wrong`、pytest
    `test_math.py::test_fail - assert (1 + 1) == 3`/failed1 passed1 skipped0、
    Go TestWrong/failed1/passed null、Cargo quiet `tests::adds_wrong`/failed1
    passed1 skipped0 与 verbose 形式；dart pass-only failed0/passed2；未知
    node-test、kind analyze、go 编译失败样例返回 null。
  - 真实 `run_check` temp fixtures（可用时执行）：pytest 实测输出/evidence
    `framework=pytest, failed=1, passed=1`+failed_tests；Go 输出/evidence
    `framework=go-test, failed=1`+`TestWrong`；Cargo 输出/evidence
    `framework=cargo-test, failed=1, passed=1`+`tests::adds_wrong`。
  - Dart 真实 `.local/lh32_probe/dart`（ignored）通过临时
    `.local/probe_test_summary.dart` 调用 run_check `dart-test`：输出
    `test_summary: dart-test failed=1 passed=1 skipped=unknown` 与
    `failed_tests: test\failure_test.dart: adds wrong`（真实 dart test 输出，
    非自动提交测试）。
  - 全量：**225 测试**（domain38/contracts2/adapters141/UI26/app18；新增2）；
    格式 **119** 文件、架构 **62** 文件0违规、`flutter analyze` 无问题、
    `flutter build windows` Release 成功；无模型调用 0 tokens、无新 pub 依赖/
    许可变化；本地提交未 push/tag。
- 限制/未验证：只支持四个内置 test check id；任意 Node/Jest/Vitest/Mocha/自定义
  reporter 仍仅 generic hints（返回 null）；依赖 runner 英文默认输出格式/版本，
  颜色/本地化/自定义 reporter 改变时可能不解析；Flutter test 未独立真实运行
  （与 dart-test 同 id、按相同进度格式）；Go 无 passed/skipped；pytest errors
  合并进 failed；Dart skipped 只在进度有 `~` 时非 null；只取最后 attempt 的
  summary；解析失败不推断 pass/fail。

### 4.60 LH-33 Node/JS 测试器结构化摘要（2026-12-20）
- 范围：扩展现有内部 `test_failure_parser.dart` 的 `_parseNodeTest`；除内置四个
  id 外，`checkId` 以 `node-` 开头且 `checkKind` 含 `test` 的测试脚本也解析
  （如 node-test/node-tests/node-test-unit）。其余非 test 继续 null；不新增工具/
  参数/依赖，R1 固定 description/schema/prompt +0（仅沿用 run_check 有界输出）。
  无新增 ADR（同一 best-effort evidence 机制）。任务卡
  `docs/tasks/lh33-node-test-summaries.md`。
- 解析：
  - Jest：`Tests:` 汇总行 `N failed/passed/skipped/todo`（todo 计入 skipped）；
    失败名取 `● name` 行（过滤 Console），去重/裁剪；无汇总不猜。framework=`jest`。
  - Vitest：`Tests  N failed | N passed (N)` 汇总（default reporter）；失败名取
    `FAIL  <path> > suite > test` 行；framework=`vitest`。
  - Node v24 内置 `node --test` spec：`ℹ tests/pass/fail/skipped N` 计数，
    `✖ name (durationms)` 名字（执行段/失败汇总段重复去重）；TAP：
    `# tests/pass/fail/skipped N`、`not ok N - name`；framework=`node-test`。
  检测优先 Jest/Vitest 汇总，再 Node 计数；无匹配返回 null，仍靠原始日志/
  generic failure_hints；解析失败不推断 pass。
- 证据：
  - unit 样例来自真实捕获：Node v24.21.0 spec/TAP、Jest 30.5.2、Vitest 5.1.2；
    新增断言 Jest adds wrong/1 failed/1 passed、Vitest
    `probe_vitest/math.test.js > math > adds wrong`、Node spec `adds wrong`
    去重、TAP `adds wrong`、未知/非 test 仍 null。未新增测试函数（仍225）。
  - 真实自动 `run_check`（`test_failure_parser_test.dart`）新增 Node fixture
    package.json scripts.test=`node --test` + math.test.js：输出/evidence 断言
    `test_summary: node-test failed=1 passed=1 skipped=0`、failed_tests adds wrong。
  - Jest/Vitest 只临时装在 ignored `.local/lh33_tools`（npm install jest vitest），
    fixtures 在 probe_jest/probe_vitest；临时 `.local/probe_test_summary_node.dart`
    经真实 run_check 验证：
    `=== probe_jest isError=true === check node-test [test] — FAIL /
    test_summary: jest failed=1 passed=1 skipped=0 / failed_tests: adds wrong`；
    `=== probe_vitest isError=true === test_summary: vitest failed=1 passed=1
    skipped=0 / failed_tests: math.test.js > math > adds wrong`。临时工具未入库/
    未加入 pubspec/第三方声明；产品运行时无 npm/Jest/Vitest 依赖。
- 全量门禁：**225 测试**（domain38/contracts2/adapters141/UI26/app18）、格式119
  文件0待改、架构62文件0违规、`flutter analyze`无问题、`flutter build windows`
  Release成功；无模型调用0 tokens、无新 pub 依赖/许可变化；本地提交未 push/tag。
- 限制/未验证：仅 default reporter 的 Jest/Vitest/Node spec/TAP；自定义 reporter、
  JSON/JUnit、localized/彩色（ANSI 会剥离但格式仍可能不同）不保证；Jest 多项目
  只取最后一个 `Tests:` 行；`● Test suite failed to run` 等非具体测试名可能
  出现在 failed_tests；Vitest 名称含 path>suite>test；只取最后 attempt；解析失败
  不推断 pass/fail。Jest/Vitest 真实证据为 ignored 临时工具手动探针，不是 CI
  自动安装测试；Node 内置是自动真实测试。

### 4.61 LH-34 run_check 目标测试筛选（2026-12-20）
- 范围：`run_check` 新增可选 string `test_filter`（schema minLength1/maxLength300），
  仅对内置 test checks 用原生 runner filter 缩小执行范围：`dart-test`（dart
  test `-n` / flutter test `--plain-name`）、`python-pytest`（追加 `-k`）、
  `go-test`（`go test -run <arg> ./...`）、`rust-test`（`cargo test --quiet
  <arg>`）；其它 check（dart-analyze/node 自定义脚本等）在执行前明确 unsupported
  error。无新工具/依赖/ADR；R1 description 372→618 字符（+246）+ schema
  `test_filter` 可选 string。
- 校验/安全：非字符串 error；含 U+0000–U+001F/U+007F 控制字符 error；trim 后
  非空且≤300。filter 由 `_bashSingleQuote` 作为 POSIX 单引号 argv（`'` 替换为
  `'\''`）追加，不拼接表达式/不 eval；runner 原生 regex/substring 语义不改。
  evidence 保留原 `command`，新增 `executed_command`（所有 run_check）及可选
  `test_filter`；人读 `command:` 显示实际命令，有 filter 时另起 `test_filter:`
  行。attempts/timeout/background/retry/failure_hints/test_summary 保持；成功/
  失败仍按真实 exit code/isError。
- 证据（新 `run_check_filter_test.dart` +2 测试→**227 测试**，
  domain38/contracts2/adapters143/UI26/app18；格式120文件、架构62文件0违规、
  analyze/Windows Release 通过；无模型调用0 tokens、无新 pub 依赖/许可）：
  - pytest 真 fixture：test_filter=test_ok PASS，命令 `python -m pytest -q -k
    'test_ok'`，evidence executed_command/test_filter/passed=true，
    test_summary pytest failed0 passed1 skipped0；test_filter=test_fail FAIL、
    failed_tests `test_math.py::test_fail`；非字符串/空白/换行控制符 error；
    dart-analyze + filter unsupported error；
    filter `"test_ok' ; echo PWNED > pwned.txt ; echo '"` 执行后 pwned.txt 不存在
    （引号/重定向作为单个 argv，不产生副作用）。
  - Go 真 fixture：`test_filter:'^TestOK$'` PASS、executed_command
    `go test -run '^TestOK$' ./...`；`TestWrong` FAIL、failed_tests TestWrong。
  - Cargo 真 fixture：`test_filter:'adds_ok'` PASS、cargo test_summary failed0
    passed1 skipped0、executed_command `cargo test --quiet 'adds_ok'`；
    `adds_wrong` FAIL、failed_tests tests::adds_wrong。
  - Dart ignored `.local/lh32_probe/dart` 经 `.local/probe_dart_filter.dart` 真实
    run_check：filter `adds numbers` PASS，命令 `dart test -n 'adds numbers'`，
    test_summary failed0 passed1 skipped unknown；filter `adds wrong` FAIL，
    test_summary failed1 passed0、failed_tests `test\failure_test.dart: adds wrong`。
    另确认 `flutter test --help` 存在 `--plain-name=<substring>`；未完整运行
    Flutter 过滤测试。
- 限制/未验证：Node/Jest/Vitest 及任意自定义 check 不支持 test_filter（明确
  error）；各 runner 原生 filter 语义/匹配数量由 runner 决定；只保证一个 argv
  shell-quote，不阻止 runner 自身按 regex 解释特殊字符；Go expr 无效时按真实
  runner exit 返回；Flutter 完整执行未自动化；其它平台 Bash/POSIX 未测。

### 4.62 LH-35 project_checks 更多项目检查生态（2026-12-20）
- 范围：`_discoverProjectChecks` 仅在 workspace/workdir 根读真实 manifest，新增：
  - `.NET`：根目录存在 `.sln`/`.csproj`/`.fsproj`/`.vbproj` 文件（listSync
    followLinks=false，仅 File）时发现 `dotnet-test [test]`，command `dotnet test`，
    source 为文件名排序首个根项目/解决方案。无递归/多项目汇总。
  - `Maven`：根 `pom.xml` 存在 → `maven-test [test]`，command `mvn -q test`，
    source `pom.xml`。
  - `Gradle`：`build.gradle.kts` 优先于 `build.gradle`；有 `gradlew` 用
    `./gradlew test`，仅 `gradlew.bat` 用 `./gradlew.bat test`，都无则
    `gradle test`；source 标 manifest（有 wrapper 时附 ` (./gradlew...)`）。
  仅新增 project_checks description 330→351 字符（+21），无新工具/依赖/ADR/
  prompt 资产；不改 run_check 执行/超时/后台/格式。任务卡
  `docs/tasks/lh35-project-check-ecosystems.md`。
- 测试/证据：`project_checks_test.dart` 新增 1 测试（→**228 测试**，
  domain38/contracts2/adapters144/UI26/app18；格式120文件、架构62文件0违规、
  analyze/Windows Release 通过；无模型调用0 tokens、无新 pub 依赖/许可变化）：
  - discovery 断言 Demo.sln → `dotnet-test [test]: \`dotnet test\`
    (source: Demo.sln)`、pom.xml → `maven-test ... mvn -q test`、kts/no wrapper
    → `gradle test`；写 gradlew 后 → `./gradlew test (source: build.gradle.kts
    (./gradlew))`；独立 bat-only workspace → `./gradlew.bat test (source:
    build.gradle (./gradlew.bat))`。既有 discovery/run_check 测试保持。
  - 真实 .NET 探针（ignored `.local/lh35_probe/dotnet/SlhProbe`，dotnet SDK
    11.0.101，`dotnet new xunit` 临时项目 AddsOk+AddsWrong）：project_checks 输出
    `dotnet-test [test]: \`dotnet test\` (source: SlhProbe.csproj)`；经临时
    `.local/probe_dotnet_check.dart` 真实 run_check：`check dotnet-test [test] —
    FAIL`、command `dotnet test`、attempts 1 exit1、last exit1 2018ms、
    failure_hints `Expected: 3 | Actual: 2`（真实失败；dotnet 输出本地化为中文时
    尚无结构化 test_summary，仍受 generic hints 支持）。
  - Maven/Gradle 在本机未安装（`mvn`/`gradle` missing）；未执行其命令，未声称
    通过；仅 discovery/wrapper 选择 unit 验证。
- 限制/未验证：新三生态不在 `test_filter` 支持范围（四个内置 id 之外 error），
  dotnet 无结构化 test_summary（本地化/多 target 未处理），Maven/Gradle 真实执行/
  依赖下载/daemon/wrapper 可执行性未验证；只识别根 manifest，不递归多模块；其他
  平台/未装工具未测。

### 4.63 LH-36 dotnet test 结构化摘要（2026-12-20）
- 范围：`test_failure_parser.dart` 在 `checkKind==test` 且 `checkId=='dotnet-test'`
  路由 `_parseDotnetTest`；只解析计数/失败测试名，未改 run_check 执行/exit code/
  isError/timeout/background/test_filter，不新增工具/依赖/prompt/schema/
  description（R1 固定模型可见输入 +0）。任务卡
  `docs/tasks/lh36-dotnet-test-summary.md`。
- 解析：从末行向前找同时含至少两个 计数的行：英文
  `Failed:/Passed:/Skipped:` 与中文 `失败:/通过:/已跳过:`（半/全角冒号）；返回
  failed/passed/skipped（pass-only 有 failed=0）。失败名取
  `Failed <name> [N ms]` / `失败 <name> [N ms]` 与
  `[xUnit.net ...] <name> [FAIL]` 行，去重/规范空白/≤20/裁剪240；无计数或失败名
  （如 restore/build error）返回 null，不把无法识别当通过。
- 证据：
  - unit（`test_failure_parser_test.dart` 原测试新增断言，未新增测试函数→
    **228 测试**，domain38/contracts2/adapters144/UI26/app18；格式120文件、架构
    62文件0违规、analyze/Windows Release 通过；无模型调用0 tokens、无新 pub 依赖/
    许可变化）：使用真实 dotnet SDK 11.0.101 英文（`DOTNET_CLI_UI_LANGUAGE=en
    VSLANG=1033`）与中文输出样例，断言 framework dotnet-test、failed_tests
    `SlhProbe.UnitTest1.AddsWrong`、failed1 passed1 skipped0；pass-only
    `Passed! - Failed: 0, Passed: 2, Skipped: 0...` → failed0/passed2；纯 build
    error 返回 null。
  - ignored `.local/lh35_probe/dotnet/SlhProbe`（xUnit AddsOk/AddsWrong）经
    `.local/probe_dotnet_check.dart` 真实 run_check：
    默认中文 locale → `isError=true`、`check dotnet-test [test] — FAIL`、
    last exit1 1851ms、`test_summary: dotnet-test failed=1 passed=1 skipped=0`、
    `failed_tests: SlhProbe.UnitTest1.AddsWrong`；
    设 `DOTNET_CLI_UI_LANGUAGE=en VSLANG=1033` → 同 summary/name，last 1850ms，
    generic hints 为英文 `Error Message: | Expected: 3 | Actual: 2`。真实探针/
    临时 fixture 都在 ignored `.local`，未提交。
- 限制/未验证：只支持实测的英文/简体中文 xUnit 风格 `Failed/失败 name [ms]` 与
  `[xUnit.net ...] [FAIL]` 行；MSTest/NUnit 的其它格式/语言未验证；test_summary
  不含 error message/stack trace（仍在原始日志与 generic hints）；失败的
  `dotnet test` 多 target/project 汇总只取最后汇总行；dotnet-test 不在
  test_filter 支持范围；其他平台未测。

### 4.64 LH-37 .NET / Maven / Gradle 的 test_filter（2026-12-20）
- 范围：`_commandWithTestFilter` 在原有四内置基础上加：
  `dotnet-test` → `dotnet test --filter <quoted>`；
  `maven-test` → `mvn -q test -Dtest=<quoted>`；
  `gradle-test` → `<gradle/gradlew> test --tests <quoted>`。仍仅 kind=test 的
  7 个内置 test id；Node/自定义仍 unsupported error（文案列全 7 个）；filter
  校验（非空≤300/拒绝控制/单引号 argv）与 evidence `executed_command`/
  `test_filter` 沿用 LH-34。无新工具/依赖/ADR/schema；R1 仅 run_check
  description 618→700 字符（+82）。
- 自动测试（`run_check_filter_test.dart` 新增 1 测试→**229 测试**，
  domain38/contracts2/adapters145/UI26/app18；格式120、架构62、analyze/Windows
  Release 通过；无模型调用0 tokens、无新 pub 依赖/许可）：
  - 本机 mvn/gradle missing（`command -v` false）；真实 run_check 对
    `maven-test`+filter `"Example Test"`、`gradle-test`+同 filter 执行后记录
    evidence：原 command `mvn -q test`/`gradle test`、executed_command
    `mvn -q test -Dtest='Example Test'` / `gradle test --tests 'Example Test'`、
    test_filter 保留；因工具缺失 run_check isError=true（真实失败，不证明
    Maven/Gradle 过滤语义）。若环境中 mvn/gradle 存在则跳过对应 missing-tool
    wiring 断言，不伪造执行。
- 真实 dotnet（ignored `.local/lh35_probe/dotnet/SlhProbe`，xUnit AddsOk/
  AddsWrong，英文环境）经 `.local/probe_dotnet_filter.dart` 真实 run_check：
  - test_filter `FullyQualifiedName=SlhProbe.UnitTest1.AddsOk` → PASS、exit0、
    1322ms、`test_summary: dotnet-test failed=0 passed=1 skipped=0`，命令
    `dotnet test --filter 'FullyQualifiedName=SlhProbe.UnitTest1.AddsOk'`；
  - `...AddsWrong` → FAIL、exit1、1734ms、`test_summary: dotnet-test failed=1
    passed=0 skipped=0`、`failed_tests: SlhProbe.UnitTest1.AddsWrong`。
- 限制/未验证：Maven/Gradle 未安装，仅命令构造/evidence 验证，未真实运行
  Surefire/Gradle `--tests`/多模块/wrapper 过滤；Node/Jest/Vitest 仍不支持
  test_filter；dotnet filter 语义由 dotnet test 自身解释；其它平台未测。

### 4.65 LH-38 Node / Jest / Vitest 的 test_filter（2026-12-20）
- 范围：`_ProjectCheckSpec` 为 package.json Node 检查增加可选内存
  `nodeManager`/`nodeScriptBody`；`_nodeTestRunner` 只识别 `node --test`（token）
  与 Jest/Vitest（命令或路径 token，含 jest/bin/jest.js、vitest.mjs）；
  `_commandWithTestFilter` 对 `node-*` 且 kind 含 test 的检查用各 runner 原生
  参数：Node 内置 `--test-name-pattern=<quoted>`；Jest/Vitest `-t <quoted>`。
  **仅 npm/pnpm**：实测 npm 必须用 `--` 分隔转发，pnpm 传 `--` 会当字面参数导致
  Jest 失败，故 npm→`run ... -- <args>`，pnpm→`run ... <args>`。yarn/bun、未知
  runner/脚本返回 unsupported；不改原有 7 个内置 filter/校验/evidence。R1 仅
  run_check description 700→824 字符（+124）+错误文案；无新工具/schema/依赖/ADR。
- 自动测试（`run_check_filter_test.dart` 新增 1 测试→**230 测试**，
  domain38/contracts2/adapters146/UI26/app18；格式120、架构62、analyze/Windows
  Release 通过；无模型调用0 tokens、无新 pub 依赖/许可）：
  - Node 内置 `node --test` fixture 经真实 npm run_check：filter `adds numbers`
    PASS、`command: npm run test -- --test-name-pattern='adds numbers'`、evidence
    executed_command/test_filter 对应、`test_summary: node-test failed=0 passed=1
    skipped=0`；`adds wrong` FAIL、failed_tests adds wrong、summary failed1 passed0。
  - 加 `pnpm-lock.yaml` 后（本机有 pnpm）真实 pnpm：PASS，command
    `pnpm run test --test-name-pattern='adds numbers'`（无 `--`），executed_command
    一致；adds wrong FAIL/failed_tests。
  - echo 非测试 runner 脚本 + test_filter → unsupported error（不执行/不猜）。
- 手动（ignored `.local/lh33_tools` 的 Jest 30.5.2 / Vitest 5.1.2 临时工具，
  `.local/probe_filter_node_runners.dart`）真实 run_check：
  - probe_jest（发现 manager=pnpm）filter adds numbers PASS、command
    `pnpm run test -t 'adds numbers'`、summary jest failed0 passed1 skipped1；
    adds wrong FAIL、summary failed1 passed unknown skipped1、failed_tests adds wrong。
  - probe_vitest（manager=npm）filter adds numbers PASS、command
    `npm run test -- -t 'adds numbers'`、summary vitest failed0 passed1 skipped1；
    adds wrong FAIL、summary failed1 passed unknown skipped1、failed_tests
    `math.test.js > math > adds wrong`。
  - `.local` 工具/fixture/探针未入库；不声称 CI 自动安装测试。
- 限制/未验证：yarn/bun 未支持；脚本体识别是保守正则（动态/嵌套/包装脚本→
  unsupported error）；`-t`/`--test-name-pattern` 由 runner 原生 regex/phrase 解释；
  Jest/Vitest 过滤失败时 passed 可能 unknown（摘要无 passed 计数）；Windows 上
  npm/pnpm 实测，其它平台未测。

### 4.66 LH-39 run_check 每次 attempt 的证据保留（2026-12-20）
- 范围：runCheck loop 新增与 attempts 对齐的 `attemptCaptures`；每个正常 capture
  attempt 写 `<base>.attempt<N>.stdout.log`/`.stderr.log` 到 evidence 目录，并在
  `attempts[i]` 写回 `stdout_log`/`stderr_log` 及可选 `test_summary`（解析
  capture 的 stdout+stderr）；backgrounded attempt 无 capture 不伪造日志/摘要。
  顶层 `stdout_log`/`stderr_log`/`failure_hints`/`test_summary` 仍为最后尝试
  （兼容）。attempts>1 时人读摘要增 `attempt N test_summary:` 与可选
  `attempt N failed_tests:`（≤6）；顶层 `test_summary:` 仍只最后。pytest 汇总行
  缺 passed 时推断 passed=0（已有 skipped=0 推断），使失败-only 首轮计数完整。
  无新工具/依赖/库文件/schema；R1 固定 description 未改，仅 retry 输出多几行。
- 测试/证据（`test_failure_parser_test.dart` 新增1测试→**231 测试**，
  domain38/contracts2/adapters147/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；无模型调用0 tokens、无新 pub 依赖/许可）：
  真实 pytest `test_flaky.py`（首次写 marker 后 `assert False, 'first run fails'`，
  第二次通过），run_check attempts=2 timeout30000：最终 PASS、attempts
  `1: exit=1, 2: exit=0`；human 输出 `attempt 1 test_summary: pytest failed=1
  passed=0 skipped=0`、`attempt 1 failed_tests: test_flaky.py::test_flaky -
  AssertionError: first run fails`、`attempt 2 test_summary: pytest failed=0
  passed=1 skipped=0`、顶层 `test_summary: pytest failed=0 passed=1 skipped=0`；
  evidence passed=true，attempts[0/1] exit_code=1/0、summary failed1 passed0 /
  failed0 passed1、attempt1 failed_tests含 test_flaky；两个 attempt stdout_log
  存在且路径不同，attempt1 含 `first run fails`、attempt2 含 `1 passed`；顶层
  stdout_log 存在。既有约 fail/attempts/background/timeout/staged tests 保持。
- 限制：重试仍最多2；background job 的当前 output 不产生 attempt summary；
  每个 capture 的日志同时保留 attempt 文件与顶层最终日志（少量重复磁盘）；
  仅 parser 识别的测试 runner 有结构化 summary；其它检查仅逐 attempt 日志。

### 4.67 LH-40 Maven / Gradle 真实执行验证（2026-12-20）
- 环境：Windows，Zulu Java 25.0.4.1；ignored `.local/lh40_tools` 安装真实
  Apache Maven 3.9.11 与 Gradle 9.9.4（`gradle-9.9.4-bin.zip` SHA-256
  `b2e9488498a2495d12f499d55c9a16fc48b1961ef051d384e13276e333de9f9b` 校验通过）。
  先用 Gradle 8.14.3 在 Java 25 报 `Unsupported class file major version 69`，
  改用支持该 JDK 的 9.9.4；Gradle 9 的 JUnit 5 fixture 还需
  `junit-platform-launcher:1.11.4`（工具/fixture 兼容性，不是仓库代码缺陷）。
- 真实 run_check（ignored `.local/lh40_probe/{maven,gradle}` 的 JUnit MathTest
  addsOk/addsWrong；Dart 探针 `.local/probe_lh40_jvm.dart`，PATH 仅本次进程注入
  临时 Maven/Gradle bin，不写仓库配置）：
  - Maven discovery：`- maven-test [test]: \`mvn -q test\` (source: pom.xml)`。
    filter `MathTest#addsOk` → PASS、exit0、1882ms、command
    `mvn -q test -Dtest='MathTest#addsOk'`、test_filter 对应、failure_hints
    `(none)`；filter `MathTest#addsWrong` → FAIL、exit1、2912ms、failure_hints
    含 `org.opentest4j.AssertionFailedError: expected: <3> but was: <2>`（另含
    Maven `[Help 1]` 行，generic hints 有噪声）。未输出结构化 test_summary
    （Maven parser 尚未实现，非本卡范围）。
  - Gradle discovery：`- gradle-test [test]: \`gradle test\` (source:
    build.gradle)`（无 wrapper）。filter `MathTest.addsOk` → PASS、exit0、
    3199ms、command `gradle test --tests 'MathTest.addsOk'`、test_filter 对应、
    failure_hints `(none)`；filter `MathTest.addsWrong` → FAIL、exit1、3213ms、
    failure_hints 含 `MathTest > addsWrong() FAILED` / `AssertionFailedError at
    MathTest.java:15`。未输出结构化 test_summary（Gradle parser 尚未实现）。
  - 直接 `mvn -q test`（无 filter）真实返回 exit1（2 tests, 1 failure）；
    Gradle 9.9.4 `gradle test --no-daemon` 同样真实 exit1（2 tests completed,
    1 failed）。验证后已 `gradle --stop` 停止临时 Gradle 8/9 daemon；临时工具/
    fixture/缓存均 ignored，不提交。
- 本卡无仓库源码/测试改动，既有基线仍为 LH-39 的 **231 测试**（domain38/
  contracts2/adapters147/UI26/app18）、格式120、架构62、Windows Release；本次
  docs 收尾仅改文档。未验证：wrapper `./gradlew`（仅裸 gradle）、多模块/多项目、
  Maven/Gradle structured test_summary、其它平台/其它 JDK；真实工具路径不在
  PATH 时仍按 missing-tool 真实失败（见 §4.64）。

### 4.68 LH-41 Maven / Gradle 结构化测试摘要（2026-12-20）
- 范围：`parseTestFailureSummary` 增 `maven-test` → `_parseMavenTest` 与
  `gradle-test` → `_parseGradleTest`（仍仅 `kind==test`），复用既有
  test_summary/failed_tests 输出；不改 run_check/test_filter/attempts/背景/
  exit/hints，无新工具/schema/description/依赖/ADR（R1 固定模型输入不变）。
- Maven：取输出中最后一条 `Tests run: T, Failures: F, Errors: E, Skipped: S`
  汇总；failed=F+E，passed=T-failed-S（负值截0），skipped=S；失败名取
  `name -- Time elapsed: ... <<< FAILURE!/ERROR!`，无方法行时回退
  `[ERROR]   Name:line ...` 名单行；无计数/名字（例如 `mvn -q` 成功只有 JDK
  warning）→ null，不推断通过。
- Gradle：解析 `Suite > method() FAILED` 并规范成 `Suite.method`（去末尾 `()`），
  解析 `N tests completed[, F failed][, S skipped]` → total/failed/skipped，
  passed=total-failed-skipped（负值截0）；无计数/名字（默认 `BUILD SUCCESSFUL`
  pass-only）→ null。初版失败名正则用 `\s` 跨行，真 run_check 出现
  `> Task :testClasses UP-TO-DATE.Task :test` 伪名；改为同行 `[ \t]` 分隔并在
  unit 样本加入 `> Task :testClasses UP-TO-DATE` 行，真 run_check 复查只剩
  `MathTest.addsWrong`。
- 证据：
  - unit（`test_failure_parser_test.dart` 既有测试新增断言，无新增测试函数→
    **231 测试**，domain38/contracts2/adapters147/UI26/app18；格式120、架构62、
    analyze/Windows Release通过；无模型调用0 tokens、无新 pub 依赖/许可）：
    LH-40 真实 Maven/Gradle 失败输出样本 → maven-test failed1 passed0 skipped0/
    failed_tests `demo.MathTest.addsWrong`；gradle-test failed1 passed0 skipped0/
    failed_tests `MathTest.addsWrong`；两者多测试计数样本 failed1 passed1
    skipped0；Maven warnings-only 与 Gradle `BUILD SUCCESSFUL` 均 null。
  - ignored 真 run_check（`.local/probe_lh40_jvm.dart` + LH-40 临时工具/fixture）：
    Maven `MathTest#addsOk` PASS/1751ms/无 test_summary（pass-only 无计数）；
    `MathTest#addsWrong` FAIL/1750ms/summary `maven-test failed=1 passed=0
    skipped=0`/failed_tests `demo.MathTest.addsWrong`；`MathTest#*` FAIL/
    1746ms/summary failed1 passed1 skipped0/同 name。
    Gradle `MathTest.addsOk` PASS/3134ms/无 test_summary；
    `MathTest.addsWrong` FAIL/3223ms（修后跑）/summary `gradle-test failed=1
    passed=0 skipped=0`/failed_tests `MathTest.addsWrong`；`MathTest` FAIL/
    3178ms/summary failed1 passed1 skipped0/同 name。探针结束 `gradle --stop`。
    临时工具/fixture 未入库。
- 限制/未验证：Maven `-q` 成功与 Gradle 默认成功不打印计数 → summary null；
  Maven 只取最后汇总行（多模块聚合/并行输出未验证），Errors 并入 failed；
  Gradle 参数化/嵌套显示名只做保守规范化；仅实测 Maven 3.9.11/Gradle 9.9.4
  默认 console 输出、Windows；其它平台/reporters 未测。

### 4.69 LH-42 CMake / CTest 构建树发现与 test_filter（2026-12-20）
- 范围：`_discoverProjectChecks` 仅见真实 CTest 构建文件时发现 `ctest-test [test]`：
  根 `CTestTestfile.cmake` → `ctest --output-on-failure`（source
  `CTestTestfile.cmake`）；否则 root `build/CTestTestfile.cmake` →
  `ctest --test-dir build [ -C Debug ] --output-on-failure`（source
  `build/CTestTestfile.cmake`）；若对应 `CMakeCache.txt` 含
  `CMAKE_CONFIGURATION_TYPES` 则 multi-config 命令加 `-C Debug`。不扫描任意
  build 目录、不自动 configure、不发现裸 CMakeLists。`_commandWithTestFilter`
  增 `ctest-test` → `${command} -R <quoted>`（仍单引号 argv/原校验/evidence）。
  R1：project_checks description 351→358（+7），run_check description 824→845
  （+21），错误/受支持列表列 ctest-test（此时共 8 个内置 test id + Node 脚本）；
  无新 schema/工具/依赖/ADR。
- 自动测试（`run_check_filter_test.dart` 新增1测试→**232 测试**，
  domain38/contracts2/adapters148/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；无模型调用0 tokens、无新 pub 依赖/许可）：真实 CMake 4.2.3
  `LANGUAGES NONE` temp fixture（`adds_ok`=`cmake -E true`，`adds_wrong`=`cmake
  -E false`）经 `cmake -S . -B build`（本机默认 VS 18 2026 multi-config，生成
  build/CTestTestfile.cmake/CMakeCache）；project_checks 显示 ctest-test 与
  build 覆盖；run_check filter `^adds_ok$` PASS、`^adds_wrong$` FAIL，断言
  executed_command/test_filter、`-R '^adds_ok$'`；另用仅 root
  CTestTestfile.cmake 的 temp root 断言回退命令/来源。缺少 bash/cmake/ctest 时
  测试直接 return，不伪造跑过。
- ignored 手探针（`.local/lh42_probe/cpp` 同 fixture 已 configure，
  `.local/probe_lh40_jvm.dart` +真实 run_check）：discovery
  `ctest-test [test]: ctest --test-dir build -C Debug --output-on-failure (source:
  build/CTestTestfile.cmake)`；filter `adds_ok$` PASS/exit0/112ms；`adds_wrong$`
  FAIL/exit8/108ms，hints 含 `0% tests passed, 1 tests failed out of 1` /
  `The following tests FAILED:`。尚无 ctest-test test_summary（parser 留下一卡）。
- 限制/未验证：只认根或 `build/` 已配置 CTest 树；multi-config 默认 `-C Debug`
  （只构建 Release 的树需自行选择配置）；`-R` 由 CTest 原生 regexp 解释；未实现
  CTest 摘要/其它目录/平台/generator；ignored fixture 未入库。

### 4.70 LH-43 CTest 结构化测试摘要（2026-12-20）
- 范围：`parseTestFailureSummary` 增 `ctest-test` → `_parseCTest`（仍仅
  `kind==test`）；不改 run_check/test_filter/attempts/background/exit/hints，
  无新工具/schema/description/依赖/ADR（R1 固定模型输入不变）。
- 解析：取 `N% tests passed, F tests failed out of T` 的 F/T；状态行
  `***Skipped` 计 skipped；passed=T-F-skipped（负值截0）；总结行缺失但状态行
  存在时用 Passed/***Failed/***Not Run/***Skipped 计数回退；无计数/名字→null。
  失败名优先 `The following tests FAILED:` 后 `序号 - name (status)` 行，回退
  状态行 `***Failed`/`***Not Run`；去重/规范空白/≤20/裁剪240。
- 证据：
  - unit（`test_failure_parser_test.dart` 既有测试新增断言，无新测试函数→
    **232 测试**，domain38/contracts2/adapters148/UI26/app18；格式120、架构62、
    analyze/Windows Release通过；0模型调用、无新pub依赖/许可）：真实 CTest pass
    样本 → failed0 passed1 skipped0、无 failed_tests；filtered fail 样本 →
    failed1 passed0 skipped0、failed_tests `adds_wrong`；mixed 2 tests 样本 →
    failed1 passed1 skipped0；无 CTest 输出（CMake Error）→ null。
  - ignored `.local/lh42_probe/cpp` + `.local/probe_lh40_jvm.dart` 真实 run_check
    （CTest 默认多配置 `-C Debug`，无 test_filter 的完整 ctest 输出亦确认 2 tests
    1 failed）：filter `adds_ok$` PASS/exit0/98ms/summary
    `ctest-test failed=0 passed=1 skipped=0`；`adds_wrong$` FAIL/exit8/112ms/
    summary failed1 passed0 skipped0/failed_tests `adds_wrong`；`adds_`（命中
    both）FAIL/exit8/130ms/summary failed1 passed1 skipped0/failed_tests
    `adds_wrong`。临时 fixture 未入库。
- 限制/未验证：只解析 CTest 默认 console；总结行假设单次 ctest 运行；`***Not Run`
  计入 failed；`***Skipped` 计数按状态行推断；gtest/doctest/Catch 等测试驱动
  失败正文不单独解析（摘要段名称/计数仍可用）；其它版本/平台/generator 未测。

### 4.71 LH-44 code_implementation 实现定位（2026-12-20）
- 范围：`language_server_client.dart` 增只读 `readImplementations`，复用 fresh
  LSP document session，`requireCapability('implementationProvider',
  'textDocument/implementation')` 后请求并解析 Location/LocationLink；workspace
  只读工具面增 `code_implementation`（readOnly，12000 字符；schema 复用
  definition 的 path/line/column 必填 + max_items 1..100 + timeout_ms
  1000..60000）。`_codeNavigation` 增 implementations 分支，复用输入校验/
  canonical 路径/source+目标 SHA-256/去重/截断；头部/Summary/空结果/错误标签按
  implementations 输出；不写文件/不改 observed hash/不运行项目代码。
- R1：新增 tool description 575 字符 + 既有四参数 schema；只在既有只读工具面多
  一个实现定位工具（readonly 工具集合不暴露，验证测试覆盖）；无常驻 prompt/
  依赖/ADR/新库文件。
- 证据（`code_navigation_test.dart` 新增1测试→**233 测试**，
  domain38/contracts2/adapters149/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；无模型调用0 tokens、无新pub依赖/许可）：
  - 真实 Dart LSP fixture `Shape`/`Square`/`Circle` + abstract `area`：
    `code_implementation` line1 col16（Shape）→ `Dart implementations (LSP
    textDocument/implementation ...)`，目标 `range=5:7-5:13`（Square）与
    `range=10:7-10:13`（Circle）、Summary 2 shown of 2、source/target sha256；
    line2 col10（abstract `area`）→ `range=7:10-7:14` 与 `range=12:10-12:14`；
    line15 col6（main）→ `No implementations found at that position.`；max_items=1
    → `Summary: 1 shown of 2` + Truncated；响应无绝对路径/≤12000 字符。旧
    definition/references/验证/超时测试保持通过（readonly 不含新工具，edit 工具集
    含新工具，缺失/越界/非法行列/非 Dart 错误一致）。
  - ignored `.local/lh44_probe/go`（`main.go`: Speaker 接口、Dog、`Speak`）经
    `.local/probe_code_implementation.dart` 真实 Go gopls：line3 col6 Speaker →
    `Go implementations ...`、Dog 实现 `main.go range=7:6-7:9`（1 shown of 1）；
    line4 col3 Speak 方法 → Dog.Speak `range=9:14-9:19`（1 shown of 1），含
    source/target SHA-256；fixture/探针未入库。
- 限制/未验证：只真实测 Dart analyzer 与 Go gopls；其它内置/自定义 LSP 若未
  声明 implementationProvider 会按能力门 error（不伪造空成功）；角度/结果语义由
  LSP 决定，不提供 semantic refactoring；Windows 实测，其它平台未测。

### 4.72 LH-45 code_type_definition 类型定义定位（2026-12-20）
- 范围：`language_server_client.dart` 增只读 `readTypeDefinitions`
  （`requireCapability('typeDefinitionProvider', 'textDocument/typeDefinition')`
  + 请求 + `_parseLspLocations`；复用 fresh document session/超时/清理）。
  workspace 只读工具面增 `code_type_definition`（readOnly、12000；复用
  path/line/column + max_items/timeout_ms schema；R1 tool description 562
  字符）。`_codeNavigation` 增 typeDefinitions 分支，复用输入校验/canonical 路径/
  source+target SHA-256/去重/截断；头/Summary/空结果/error 输出 type definitions
  / `textDocument/typeDefinition` 标签；不写文件/不改 observed hash。
- 证据（`code_navigation_test.dart` 新增1测试→**234 测试**，
  domain38/contracts2/adapters150/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可）：
  - 真实 gopls fixture（Speaker 接口、Dog、`var s Speaker = Dog{}`，
    `println(s.Speak())`）`code_type_definition` line12 col6（变量 s）→
    `Go type definitions (LSP textDocument/typeDefinition ...)`、source/target
    sha256、`range=3:6-3:13`、`Summary: 1 shown of 1 type definition`、响应
    不含绝对路径；line13 col10（s.Speak 的 s）→ 同一 Speaker 类型定义范围。
    validation 测试循环含新工具（readonly 不含、edit 工具集含、缺失/越界/非法
    行列/非 Dart error 一致）；旧 definition/references/implementation/超时
    测试保持通过。
  - ignored Dart 探针 `.local/probe_code_type_definition.dart` 对
    `.local/lh44_probe/dart` 的 Shape 变量/用法/类型名/方法等测试位置均返回
    `No type definition found at that position.`（未报 capability 错误，但无
    非空目标）；Dart 的非空 typeDefinition 未验证，不声称找到类型。
- 限制/未验证：只真实测 Go gopls 非空 typeDefinition；Dart analyzer 对测试位置
  返回空；其它内置/自定义 server 未验证，未声明 capability 时按能力门 error；
  不提供 semantic refactoring；Windows 实测。

### 4.73 LH-46 code_signature_help 签名帮助（2026-12-20）
- 范围：`language_server_client.dart` 增 `LspSignatureParameter`/`LspSignature`/
  `LspSignatureHelp` 与 `readSignatureHelp`：
  `requireCapability('signatureHelpProvider','textDocument/signatureHelp')`；
  解析 signature label/documentation、parameter label（字符串或 UTF-16
  `[start,end]` 偏移回子串）/documentation、activeSignature（缺省0）/
  activeParameter（int?）；null→null，非对象/非字符串 label 抛 LspException。
  只读工具面新增 `code_signature_help`（readOnly/12000；path/line/column 必填 +
  max_items 1..100 默认5 + timeout_ms 1000..60000）；R1 tool description 610
  字符；无新依赖/ADR。
- 输出/边界：复用路径/UTF-8/行列/server 校验；打印 source SHA-256、
  active_signature/active_parameter、signature/parameter（active 标记）与
  documentation（单行裁剪）、Summary/Truncated；signature 数受 max_items，
  每签名≤50 参数，总输出裁剪≤12000；无帮助输出 `No signature help found at that
  position.`；不写文件/不改 observed hash；readonly 不暴露、edit 工具集包含。
- 证据（`code_navigation_test.dart` 新增1测试→**235 测试**，
  domain38/contracts2/adapters151/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；旧 definition/references/
  implementation/typeDefinition/validation/超时测试保持通过）：
  真实 Dart LSP fixture `print(shape.area())`：line17 col9（在 print 调用内）→
  `Dart signature help (LSP textDocument/signatureHelp ...`、source sha256、
  active_signature 0/active_parameter 0、`- signature[0] (active):
  print(Object? object)`、`parameter[0] (active): Object? object`、
  documentation 含 `Prints an object to the console`、Summary 1 shown of1、
  响应无绝对路径；line17 col20（area 调用内）→ active signature `area()`；
  line15 col6（main 声明）→ No signature help found。
  ignored `.local/probe_code_signature_help.dart` 对 `.local/lh44_probe/dart`
  复验；fixture/探针未入库。
- 限制/未验证：只真实测 Dart analyzer；其它 server/平台未逐一验证；
  signatureHelpProvider 缺失按能力门 error；参数 offset 仅 UTF-16 截取；
  未处理 trigger_character/retrigger/每签名 activeParameter（仅顶层）；
  文档格式仅经既有 markup→文本归一化。

### 4.74 LH-47 C4 只读 browser_screenshot（2026-12-20）
- 范围：`createObservationTools` 增只读 `browser_screenshot`（仅显式观察模式；
  `maxOutputChars` 4000；schema url 必填 + 可选 width 320..3840 默认1280 /
  height 200..2160 默认720；R1 tool description 373 字符）。`_browserScreenshot`
  复用 http(s) URL 校验/`resolveBrowserExecutable`；独立临时 profile，headless
  Chrome/Edge 以 `--screenshot=<系统临时目录 PNG>` 输出到
  `slh_browser_screenshots/screenshot_<utcstamp>_<pid>.png`；20s 超时/非0退出/
  缺文件/非法 PNG header/超过16MiB 均返回 error 且清理失败产物；不输入/不点击/
  不读本地文件/不写 workspace；不返回图片字节或 DOM。
- 成功文本：显式 URL、只读说明、`screenshot:` 绝对路径（OS temp，非 workspace）、
  bytes、PNG IHDR 实际 width/height、sha256；总输出≤4000。PNG 头必须含标准
  signature + IHDR；成功 artifact 保留给用户/后续工具，失败 artifact 删除；profile
  始终清理。
- 证据（`observation_tools_test.dart` 新增2测试→**237 测试**，
  domain38/contracts2/adapters153/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；无模型调用0 tokens、无新pub依赖/许可）：
  - 非 http URL（file:///...）→ error，含 `http:// or https://`。
  - 真实本地 HTTP 页（蓝底白字标题）经 browser_screenshot width640/height480：
    isError=false、文本含 Observed screenshot/read-only/`width: 640`/`height: 480`、
    screenshot 路径存在、bytes/sha256 与文件一致、PNG signature 标准、路径不在
    workspace 且 workspace.listSync() 为空；测试 teardown 删除临时 PNG。
  - ignored `.local/probe_browser_screenshot.dart` 对显式本地页 800x450 真实
    产图（800x450、16774 bytes、sha256 adc618bb…fc894a2），用 read_image 检视
    确认蓝底白字标题真实渲染（大字号导致部分文字超出视口，未声称完整页/像素
    回归）；PNG 在 OS temp，未入库。旧快照/诊断/无障碍树/桌面只读测试保持通过。
- 限制/未验证：只做真实 Chrome/Edge 只读截图，无视觉回归/像素 diff/多页/控制
  输入；成功 artifact 留在 OS temp 需 OS/用户清理，可能包含敏感页面视觉内容
  （仅显式 URL+观察模式+临时目录）；只在 Windows 实测，其它平台/浏览器路径
  未验证；截图内容 untrusted，不解析页面。

### 4.75 LH-48 code_call_hierarchy 调用层级导航（2026-12-20）
- 范围：`language_server_client.dart` 增 `LspCallRange`/`LspCallHierarchyItem`/
  `LspCallHierarchyCall`/`LspCallHierarchyResult` 与 `readCallHierarchy`：
  `requireCapability('callHierarchyProvider','textDocument/prepareCallHierarchy')`；
  同一 fresh document session 先 prepare，再对首个 prepared item 发
  `callHierarchy/incomingCalls` 或 `outgoingCalls`（raw item 原样用于第二请求）；
  解析 name/kind/detail/uri/range/selectionRange 与 from/to/fromRanges；null→null；
  空/非对象/缺字段抛 LspException，空 prepared→空结果。
  只读工具面新增 `code_call_hierarchy`（readOnly/12000；path/line/column 必填 +
  direction incoming(默认)/outgoing enum + max_items 1..100 默认20 +
  timeout_ms 1000..60000）；R1 tool description 744 字符；无新依赖/ADR。
- 输出：复用路径/UTF-8/行列/server 校验；source SHA-256、direction、prepared
  item name/kind/uri/range/selection/detail、直接 caller/callee 条目 name/kind/
  uri/range/selection/detail、call_site ranges（incoming 用 caller 文件；outgoing
  用 source 文件）、目标文件 SHA-256、`callers/callees N shown of M` 与
  Truncated；无 prepared item 输出明确消息；不写文件/不改 observed hash；
  readonly 不暴露、edit 工具集包含。
- 证据（`code_navigation_test.dart` 新增1测试→**238 测试**，
  domain38/contracts2/adapters154/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；旧 definition/references/
  implementation/typeDefinition/signature/validation/超时测试保持通过）：
  真实 gopls fixture `helper(x)`, `caller()→helper(1)`, `another()→helper(2)`：
  incoming（helper line3 col7）→ `Go call hierarchy (LSP
  callHierarchy/incomingCalls ...`、prepared `helper [Function]` range=3:6-3:12、
  `callers: 2 shown of 2`、caller[0] caller range=7:6-7:12 call_site
  8:9-8:15、caller[1] another range=11:6-11:13 call_site 12:9-12:15、
  source/target sha256、无绝对路径；outgoing（caller line7 col7）→ prepared
  caller、`callees: 1 shown of 1` helper range=3:6-3:12 call_site 8:9-8:15；
  max_items=1 → `callers: 1 shown of 2` + Truncated；direction sideways →
  `direction must be incoming or outgoing` error。ignored
  `.local/lh48_probe/go` + `.local/probe_code_call_hierarchy.dart` 手探针复验
  （同一输出）；fixture/探针未入库。
- 限制/未验证：仅真实测 Go gopls；其它 server/平台、CallHierarchyItem data
  兼容性未验证，未声明 callHierarchyProvider 按能力门 error；只用首个 prepared
  item，不做递归/多级调用树/同时 in+out；ranges/调用关系由 LSP 返回，不能替代
  动态分析。

### 4.76 LH-49 code_document_highlights 局部符号高亮（2026-12-20）
- 范围：`language_server_client.dart` 增 `LspDocumentHighlight`
  （start/end line+column、kind int）与 `readDocumentHighlights`：
  `requireCapability('documentHighlightProvider','textDocument/documentHighlight')`；
  range 复用 `_positionFields`；null→空列表；非 list/非 object/malformed
  LspException；kind 缺省/非 int→0。只读工具面新增 `code_document_highlights`
  （readOnly/12000；path/line/column 必填 + max_items 1..100 默认50 +
  timeout_ms 1000..60000）；R1 tool description 552 字符；无新依赖/ADR。
- 输出：复用路径/UTF-8/行列/server 校验；server 头、source、source SHA-256；
  每项 `kind=text|read|write|unknown` + 1-based range；Summary/Truncated；
  无高亮明确消息；不写文件/不改 observed hash；readonly 不暴露、edit 工具集包含。
- 证据（`code_navigation_test.dart` 新增1测试→**239 测试**，
  domain38/contracts2/adapters155/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；旧 definition/references/
  implementation/typeDefinition/signature/callHierarchy/validation/超时保持通过）：
  真实 Dart LSP fixture Shape/Square/Circle/area/shape：query area
  line2 col10 → `Dart document highlights (LSP textDocument/documentHighlight ...`、
  source sha256、write range2:10-2:14、7:10-7:14、12:10-12:14、read
  17:15-17:19、`Summary: 4 shown of 4 highlights`、无绝对路径；query shape
  line16 col16 → write16:15-16:20、read17:9-17:14、Summary2 of2；max_items=1
  → Summary1 of4 + Truncated 且仅1条 highlight；validation 循环含新工具。
  ignored `.local/probe_code_document_highlights.dart` 对 `.local/lh44_probe/dart`
  复验；fixture/探针未入库。
- 限制/未验证：仅真实测 Dart analyzer；其它内置/自定义 server/平台未验证，
  未声明 documentHighlightProvider 按能力门 error；只单文件、kind 缺失为
  unknown；不替代跨文件 references 或动态分析。

### 4.77 LH-50 新增 LSP 工具跨 server 真实验证（2026-12-20）
- 范围：仅新增两个真实 server 条件测试（`multi_language_preset_servers_test.dart`），
  不改产品代码/工具 schema/description/依赖；用既有 `_presetAvailable` 在 server
  不可用时跳过。
- TypeScript language server 真实结果：implementation Shape(line1 col11) →
  Square `range=5:7-5:13 selection=5:7-5:13`、Summary1 shown of1；typeDefinition
  shape(line19 col7) → Shape `range=1:11-1:16`、Summary1；signatureHelp
  add(line16 col14) → `active_signature:0`/`active_parameter:0`、签名
  `add(a: number, b: number): number`、参数 `a: number`/`b: number`；callHierarchy
  → error `does not advertise callHierarchyProvider; cannot run
  textDocument/prepareCallHierarchy`（未声明能力，如实 fail-closed）；
  documentHighlights area(line2 col4) → 3 个 read ranges 2:3-2:7、6:3-6:7、
  20:19-20:23、Summary3 shown of3。
- pyright/Python 真实结果：implementation → error `does not advertise
  implementationProvider`；typeDefinition shape(line21 col7) → `No type definition
  found at that position.`（未伪造类型）；signatureHelp add(line18 col16) →
  `active_signature:0`/`active_parameter:0`、签名 `(a: int, b: int) -> int`、
  参数 `a: int`/`b: int`；callHierarchy add(line13 col5) → prepared
  add [Function]、`callers: 1 shown of 1`、caller `use [Function]` range
  17:5-17:8、call_site main.py range18:12-18:15、版本 sha256；documentHighlights
  area(line5 col9) → read range5:9-5:13、Summary1 shown of1。各输出含 source
  sha256/预期 header，无绝对路径。
- 证据：新增2测试→**241 测试**（domain38/contracts2/adapters157/UI26/app18；
  格式120、架构62、analyze/Windows Release通过；0模型调用、无新pub依赖/许可）；
  旧真实 server 测试保持通过。未发现需修的产品行为/兼容 bug；TS 缺 callHierarchy
  与 pyright 缺 implementation 是 server 能力差异，按既定 capability 门返回真实错误。
  手探针位于 ignored `.local/lh50_probe/{ts,py}`，未入库。
- 限制/未验证：新增工具在 Rust/其它自定义 server/其它平台仍未逐一验证；pyright
  typeDefinition 测试位置为空；所有调用仍为每次 fresh server/session、只读；
  server 版本/位置差异可能改变具体输出，测试只断言稳定语义片段。

### 4.78 LH-51 只读 git_log（2026-12-20）
- 范围：只读工具面增 `git_log`（maxOutputChars 16000；workdir 可选、path 可选、
  max_items 1..100 默认20；R1 tool description 379 字符）。`gitLog` 复用
  `_resolveCheckWorkdir`/`_intArg`/`_git`（`--no-pager`、`GIT_PAGER=cat`、
  `GIT_OPTIONAL_LOCKS=0`）；`git log --no-color --date=short
  --format=%h<TAB>%ad<TAB>%an<TAB>%s --max-count=N`；path 做 workspace/workdir
  containment、symlink 解析、必须存在并用 `--` 作为参数边界；输出只读头 +
  格式说明 + 真实日志，`_clipBashOutput`≤16000；错误 isError 原样；不写文件/
  不 commit/不新增依赖/ADR。
- 证据（`workspace_read_only_tools_test.dart` 新增1测试→**242 测试**，
  domain38/contracts2/adapters158/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可）：真实临时 git repo 本地
  user.name=SLH Test/email=slh@example.invalid，3 次提交（first/second/
  third: update docs 中文）→ `git_log` 头 `Read-only git log (newest first;
  max_items 20).`、格式说明、作者 SLH Test、按 third→second→first 排序、
  3 个 hash<TAB> 行、`[exit code: 0]`；max_items=2 只留第三/第二；path
  `lib/a.dart` 只含 second/first 且头 `path: lib/a.dart`；missing path →
  does not exist、escape path → outside the workspace error。
  `worktree_git_test.dart` 的坏 workdir 循环加入 git_log；read-only 工具列表
  包含 git_log；旧 git_status/git_diff/worktree 测试保持通过。
- 测试备注：LH-51 第一次全量运行遇到既有 `run_check_filter_test.dart` Node
  built-in/npm 过滤测试偶发失败（实际 executed_command 缺 filter）；单独重跑
  该测试通过，随后 adapters 全量重跑与全量套件重跑均通过（158/158）；本次
  改动不涉及 Node/run_check，原因未进一步定位。日志：`.local/lh51_full_tests.log`
  （首跑失败）、`.local/lh51_adapters_retry.log`、`.local/lh51_full_tests_retry.log`
  （重跑通过）。
- 限制/未验证：path 要求当前存在，不能过滤已删除路径历史；不支持 --all/多分支图、
  自定义 revision/stat/diff/author/date 过滤；subject 含 tab/newline 可能破坏
  行格式；只用 Windows git 实测；其它平台/旧版本 git 未验证。

### 4.79 LH-52 只读 git_show（2026-12-20）
- 范围：只读工具面增 `git_show`（maxOutputChars 24000；rev 必填、workdir/path
  可选、stat_only bool；R1 tool description 434 字符）。`gitShow` 复用
  `_resolveCheckWorkdir`/`_git`；rev trim 非空、长度≤200、不得以 `-` 开头、
  不得含空白/控制字符；`git show --no-color --no-ext-diff --no-textconv
  --date=short --format=fuller [--stat|--patch] <rev> [-- <path>]`；path 做
  workspace/workdir containment + symlink + 存在检查；输出只读头 + 真实结果，
  `_clipBashOutput`≤24000；错误 isError 原样；不写文件/不 checkout/无新依赖。
- 证据（`workspace_read_only_tools_test.dart` 新增1测试→**243 测试**，
  domain38/contracts2/adapters159/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实临时 git repo
  author SLH Test，2 commits（first: add files / second: change a）：
  `git_show {'rev':'HEAD'}` → 头 `Read-only git show (rev: HEAD; mode: patch).`、
  second subject、Author SLH Test、`diff --git a/lib/a.dart b/lib/a.dart`、
  `-final a = 1;`、`+changed`、`[exit code: 0]`；`stat_only:true` → 头 mode stat、
  subject、`lib/a.dart |`、`1 file changed`、无 `diff --git`；`HEAD~1`+
  `path:docs.md` → 头带 path、first subject、docs diff、无 lib/a.dart diff；
  `rev:'-p'` → `rev must be one revision` error；缺 rev → `rev is required`；
  `rev:no-such-rev` → `git show failed`；`path:'../outside'` → outside workspace
  error。`worktree_git_test.dart` 坏 workdir 循环加入 git_show；read-only 工具
  列表包含；旧 git_status/git_diff/git_log/worktree 测试保持通过。
- 限制/未验证：只用 Windows git；不支持多 revision/范围/--all/--merges 等；
  path 要求当前存在；大 patch 受 24000 裁剪；不处理 binary patch/文本转换；
  rev 合法性最终由 git 判定；其它平台/旧 git 未测。

### 4.80 LH-53 只读 git_blame（2026-12-20）
- 范围：只读工具面增 `git_blame`（maxOutputChars 16000；path 必填、workdir
  可选、start_line 1..1000000 默认1、max_items 1..100 默认20；R1 tool
  description 378 字符）。`gitBlame` 复用 `_resolveCheckWorkdir`/`_git`；path
  workspace/workdir containment + symlink + 必须现有文件；读取文件按
  LineSplitter 计数，start_line 越界 error、endLine clamp 到 lineCount；
  `git blame --date=short --abbrev=12 -L start,end -- path`（首实现曾带
  `--no-color`，真实 git 报 ambiguous option，已移除并在真实 Git 测试验证）；
  空文件 `File has no lines to blame.`；头带 path/lines/max_items；
  `_clipBashOutput`≤16000；不写文件/不 checkout/无新依赖。
- 证据（`workspace_read_only_tools_test.dart` 新增1测试→**244 测试**，
  domain38/contracts2/adapters160/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实临时 git repo
  2 commits、lib/a.dart 3行（changed / // TODO: search me / final b = 2;）：
  `git_blame path:lib/a.dart max_items:2` → 头 `Read-only git blame (path:
  lib/a.dart; lines 1-2; max_items 2).`、SLH Test、日期+`1) changed`、
  `2) // TODO: search me`、不含行3、`[exit code:0]`；start_line2 max_items1 →
  头 lines 2-2、只含行2 文本；start_line100 → outside lib/a.dart (3 lines)
  error；missing → does not exist；directory → not a file；escape → outside
  workspace error。worktree_git_test 坏 workdir 循环、read-only 工具列表均含
  git_blame；旧 git_status/git_diff/git_log/git_show/worktree 测试保持通过。
- 限制/未验证：不解析 porcelain/incrimental、不返回完整 commit 信息/重命名
  跟踪/ignore-revs；path 必须当前存在文件；行数/文本按 UTF-8 allowMalformed
  本地读取；日期/短 hash 依赖 git 版本；仅 Windows git 实测；其它平台未测。

### 4.81 LH-54 browser_screenshot full_page（2026-12-20）
- 范围：`browser_screenshot` schema 增可选 `full_page` bool，description 从 373
  增至 477 字符；`_browserScreenshot` 在 `full_page==true` 时走
  `_browserFullPageScreenshot`：`_launchHeadlessBrowser` CDP、
  `Page.enable`、`Emulation.setDeviceMetricsOverride`（width/height/
  deviceScaleFactor=1/mobile=false）、`Page.navigate`+loadEventFired 15s 超时、
  250ms settle、`Page.getLayoutMetrics` 的 `cssContentSize.height`（ceil）、
  >16384px error、`Page.captureScreenshot`（PNG/fromSurface/
  captureBeyondViewport/clip x0 y0 width x max(height,contentHeight) scale1）、
  base64 解码写 OS temp full PNG、PNG signature/16MiB 校验；成功输出
  `Observed full-page screenshot ... (read-only, full_page: true).` + path/
  bytes/实际宽高/sha256；失败清理 browser/profile/artifact；不输入/不改 workspace。
- 证据（扩展现有 `observation_tools_test.dart` 真实截图测试，测试数仍**244**：
  domain38/contracts2/adapters160/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：本地 HTTP 测试页
  `html,body{min-height:1600px;margin:0}`；viewport 截图仍 640x480；随后
  `full_page:true` width640/height480 → isError=false、header
  `Observed full-page screenshot of`/`full_page: true`、`width: 640`、
  从输出解析 PNG 实际 height>=1600、bytes/sha256 与 full PNG 文件一致、路径不在
  workspace、workspace empty、PNG signature；测试 teardown 删除两张 PNG。
  旧非 http 拒绝/snapshot/diagnostics/accessibility/桌面测试保持通过。
- 限制/未验证：full_page 只扩展可滚动垂直高度（固定所选宽度，不横向 overflow）；
  >16384px 直接 error；不提供 crop/元素定位/点击/OCR/像素回归；依赖 CDP 与已安装
  Chrome/Edge；长页大图可能含敏感页面视觉内容（仅显式 http(s)+观察模式+OS temp）；
  只 Windows 实测，其它平台未验证。

### 4.82 LH-55 code_call_hierarchy max_depth 多层调用树（2026-12-20）
- 范围：`LspCallHierarchyCall` 增 `children`（默认 const []），
  `LspCallHierarchyResult` 增 `nodeBudgetReached`；`readCallHierarchy` 增
  `maxDepth`（默认1）/`maxNodes`（depth>1 时总节点预算）；同一 fresh LSP 会话
  递归 incoming/outgoing，ancestor key=uri+selection 起点避免沿祖先环无限递归；
  预算耗尽停止并标记；depth1 旧行为兼容。`code_call_hierarchy` schema 增
  `max_depth` 1..3 默认1，description 744→859 字符；workspace 传
  `maxDepth/maxNodes`，输出 `max_depth: N`；depth1 旧 Summary/Truncated 保持，
  depth>1 输出 `call_tree: depth N; nodes listed: X (max_items M).` 与递归树
  `caller[0.0]`/`callee[0.0]`、children、call_site（嵌套 outgoing 用 parent
  文件）、目标 SHA-256 去重、node budget Truncated；输出仍≤12000；不写文件。
- 证据（扩展 `code_navigation_test.dart` 真实 gopls 测试，测试数仍**244**：
  domain38/contracts2/adapters160/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：
  helper incoming max_depth2 → `max_depth: 2`、`call_tree: depth 2; nodes
  listed: 4 (max_items 20).`、`caller[0.0]: main [Function]` 与
  `caller[1.0]: main [Function]`、call_site main.go 16:10-16:16 与
  16:20-16:27、main.go sha256、无绝对路径；max_depth2+max_items2 →
  nodes listed2、`caller[0.0]: main` 保留、caller[1]:another 被省略、
  `Truncated: call tree node budget 2 reached`；旧 depth1 incoming/outgoing/
  max_items1/validation/超时测试保持通过。ignored
  `.local/probe_code_call_hierarchy.dart`（已支持 max_depth/max_items）对
  `.local/lh48_probe/go` 手探针：main outgoing max_depth2 → callee[0] caller
  子 callee[0.0] helper call_site main.go 8:9-8:15、callee[1] another 子
  callee[1.0] helper call_site 12:9-12:15；fixture未入库。
- 限制/未验证：max_depth 仅1..3；只做祖先环保护（兄弟路径重复节点可出现）；
  不提供完整程序调用图或全局去重；多级只 gopls 真实回归（pyright/其它 server
  多层未逐一验证）；递归在同一 LSP 会话串行请求，受 max_items 总节点预算和
  整体 timeout 约束；Windows 实测。

### 4.83 LH-56 git_diff stat_only（2026-12-20）
- 范围：`git_diff` schema 增可选 `stat_only` bool，description 更新为 313
  字符；`gitDiff` 在 true 时追加 `--stat`，保留
  `--no-ext-diff`/`--no-textconv`/`--cached`/workdir/path containment 校验；
  false/未设旧完整 patch 行为不变；不写文件/无新依赖。
- 证据（扩展 `workspace_read_only_tools_test.dart` 既有真实 git 测试，测试数
  仍**244**：domain38/contracts2/adapters160/UI26/app18；格式120、架构62、
  analyze/Windows Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：
  临时 repo 已 staged+modified lib/a.dart；`git_diff path:lib/a.dart
  stat_only:true` → isError=false、`lib/a.dart |`、`1 file changed`、
  不含 `-final a = 1;`/`+changed`；旧 full diff 仍含 `-final a = 1;`/
  `+changed`/无 external diff；旧 git_status/git_log/git_show/git_blame/
  worktree 测试保持通过。
- 限制/未验证：只输出 git 默认 diffstat（格式/重命名显示随 git 版本）；不新增
  numstat/name-only/word-diff/自定义颜色；path/workdir/staged 语义不变；仅
  Windows git 实测，其它平台未验证。

### 4.84 LH-57 code_type_hierarchy 类型层级（2026-12-20）
- 范围：`language_server_client.dart` 增 `LspTypeHierarchyResult`
  （preparedItems/related，复用带 raw/range/selection 的 LspCallHierarchyItem）
  与 `readTypeHierarchy`：capability `typeHierarchyProvider`；同 fresh session
  `textDocument/prepareTypeHierarchy` 后对首个 prepared raw 请求
  `typeHierarchy/supertypes` 或 `subtypes`；null→null、空 list→空结果、非 list/
  坏对象 LspException。只读工具面新增 `code_type_hierarchy`（readOnly/12000；
  path/line/column 必填 + direction supertypes(默认)/subtypes + max_items
  1..100 默认20 + timeout_ms 1000..60000；R1 description 684 字符）；仅 edit
  工具面暴露；复用路径/UTF-8/行列/server 校验；输出 source SHA-256/direction/
  prepared item/related name/kind/uri/range/selection/detail/目标文件 SHA-256
  去重/Summary/Truncated；无结果明确消息；不写文件/不改 observed hash。
- 证据（`code_navigation_test.dart` 新增1测试→**245 测试**，
  domain38/contracts2/adapters161/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实 gopls fixture
  Speaker interface/Dog/Cat：subtypes Speaker(line3 col7) →
  `Go type hierarchy (LSP typeHierarchy/subtypes ...`、prepared
  `Speaker [Interface] at main.go range=3:6-3:13`、subtypes 2 shown of2、Cat
  [Class] range11:6-11:9、Dog [Class] range7:6-7:9、`- main.go sha256:<hash>`、
  无绝对路径；supertypes Dog(line7 col7) → prepared Dog Class range7:6-7:9、
  `supertypes: 1 shown of 1`、Speaker Interface range3:6-3:13；max_items1 →
  `subtypes: 1 shown of 2` + Truncated 2 total subtypes + 仅1条 subtype；
  direction sideways → `direction must be supertypes or subtypes`；
  validation 循环含新工具；旧导航/实现/类型/签名/调用层级/高亮/超时保持通过。
  ignored `.local/lh57_probe/go` + `.local/probe_code_type_hierarchy.dart` 手
  探针复验；fixture未入库。
- 限制/未验证：只真实测 Go gopls；其它内置/自定义 server/平台未逐一验证，
  未声明 typeHierarchyProvider 按能力门 error；只用首个 prepared item，不递归
  多级类型树/不处理特殊类型语义；只 Windows 实测。

### 4.85 LH-58 browser_screenshot selector 元素截图（2026-12-20）
- 范围：`browser_screenshot` schema 增可选 `selector` string，description
  477→576 字符；`_browserScreenshot` 校验 selector 非空 trim≤200/无 NUL，与
  full_page 同时 true 时 error `cannot be combined`；否则走
  `_browserElementScreenshot`：`_launchHeadlessBrowser` CDP、Page.loadEventFired
  15s 超时、250ms settle、`Runtime.evaluate` 用 jsonEncode(selector) 做
  querySelector + getBoundingClientRect + scroll offset、无匹配/零面积 error、
  每轴>16384px error、`Page.captureScreenshot` clip 捕获 PNG/base64 写 OS temp/
  PNG signature/16MiB 校验；输出 `Observed element screenshot ... (selector:
  "#box") via headless browser (read-only).` + path/bytes/实际宽高/sha256；失败
  清理 browser/profile/artifact；不输入/不改 workspace/无新依赖。
- 证据（扩展现有 `observation_tools_test.dart` 截图测试，测试数仍**245**：
  domain38/contracts2/adapters161/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：本地 HTTP 测试页
  添加 `<div id="box" style="width:300px;height:120px;background:#dc2626">`；
  `selector:'#box'` → isError=false、header `Observed element screenshot of`/
  `selector: "#box"`、`width: 300`、`height: 120`、bytes/sha256 与 PNG 文件
  一致、路径不在 workspace、workspace empty；`selector:'#missing'` → error
  `No element matched selector`；selector+full_page → error `cannot be combined`；
  旧 viewport/full_page 640x480 & ≥1600 PNG 断言保持通过。
- 限制/未验证：只取 querySelector 第一个匹配元素；不处理 shadow DOM/iframe/
  伪元素/多元素；不点击/输入/滚动页面自定义脚本；不做 OCR/视觉回归；每轴
  >16384px/产物>16MiB error；依赖 CDP 与 Chrome/Edge；只 Windows 实测。

### 4.86 LH-59 只读 git_branch_list（2026-12-20）
- 范围：只读工具面增 `git_branch_list`（maxOutputChars 12000；workdir 可选、
  max_items 1..200 默认50；R1 description 306 字符）。`gitBranchList` 复用
  `_resolveCheckWorkdir`/`_intArg`/`_git`；`git for-each-ref
  --format=%(HEAD)%09%(refname:short)%09%(objectname:short)%09%(upstream:short)
  refs/heads`；忽略 `[exit code: 0]`/no output；解析 marker/name/hash/可选
  upstream；真实测试发现 git 对空 upstream 会省略末字段，初版需 4 parts 导致
  非当前分支原样输出，已修为接受≥3 parts 并补空 upstream；current `* <name>  hash=...`、
  非 current 两个空格缩进；Truncated 预算；不写文件/不 checkout/无新依赖。
- 证据（`workspace_read_only_tools_test.dart` 新增1测试→**246 测试**，
  domain38/contracts2/adapters162/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实临时 repo
  current 由 `git rev-parse --abbrev-ref HEAD` 获取，创建 `zz-feature/lh59`：
  `git_branch_list` → 头 `Read-only local git branches (workdir: .; 2 shown of
  2, max_items 50).`、格式说明、`* <current>  hash=`、`  zz-feature/lh59
  hash=`、当前分支无重复缩进行；max_items1 → 头1 shown of2、仅 current、
  Truncated item budget1；无 upstream 时字段省略；worktree_git_test bad
  workdir 循环与 read-only 工具列表含 git_branch_list；旧 git_status/diff/log/
  show/blame/worktree 测试保持通过。
- 限制/未验证：仅本地 refs/heads（不含 remote-tracking）、不 fetch/不 checkout/
  不做 ahead/behind；upstream 仅显示已配置名；仅 Windows git 实测，其它平台
  未验证。

### 4.87 LH-60 selector 非法 CSS 诊断（2026-12-20）
- 问题：LH-58 `_browserElementScreenshot` 的 `Runtime.evaluate` 遇到非法 CSS
  selector（如 `[`）时返回 exceptionDetails 而非 value；旧逻辑落入 `value is!
  Map`，误报 `No element matched selector`，无法区分语法错误与无匹配。
- 范围/证据：在 `Runtime.evaluate` 后先检查 `exceptionDetails`；从
  `exception.description` 或 `details.text` 取描述（单行裁剪≤300），返回
  `Invalid CSS selector ${jsonEncode(selector)}: <detail>`；不再改 description
  (576 字符)/schema/成功路径。扩展 `observation_tools_test.dart` 现有 selector
  测试（测试数仍**246**：domain38/contracts2/adapters162/UI26/app18；格式120、
  架构62、analyze/Windows Release通过；0模型调用、无新pub依赖/许可；全量首跑
  通过）：`selector:'['` → isError=true、含 `Invalid CSS selector "["`、不含
  `No element matched`；旧 #box 300x120/#missing/conflict/full_page/viewport
  断言保持通过；失败仍清理 browser/profile/artifact。
- 限制/未验证：错误描述随 Chrome/Edge 版本变化，测试只断稳定前缀；只识别
  querySelector 抛出的异常，不做 selector 自动纠错；仅 Windows 实测。

### 4.88 LH-61 code_selection_range 语法选择范围（2026-12-20）
- 范围：`language_server_client.dart` 增 `LspSelectionRange`（start/end
  line/column + parent 链；递归解析 depth>32 抛 LspException；非对象 error）与
  `readSelectionRange`：capability `selectionRangeProvider`；请求
  `textDocument/selectionRange` positions `[line,column]`；null→null、空
  list→null、非 list/非对象 error。只读工具面新增 `code_selection_range`
  （readOnly/12000；path/line/column 必填 + max_items 1..100 默认20 +
  timeout_ms 1000..60000；R1 description 588 字符）；仅 edit 工具面暴露；
  复用路径/UTF-8/行列/server 校验；输出 server 头/source/sha256、从最内层
  `selection[0]` 到 parent 链的 1-based range、Summary N shown of M/Truncated；
  无结果明确消息；≤12000；不写文件/不改 observed hash/无新依赖。
- 证据（`code_navigation_test.dart` 新增1测试→**247 测试**，
  domain38/contracts2/adapters163/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实 gopls fixture
  Speaker/Dog/Cat；line3 col7 type selection → `Go selection ranges (LSP
  textDocument/selectionRange ...`、source sha256、selection[0] 3:6-3:13、
  [1] 3:6-5:2、[2] 3:1-5:2、[3] 1:1-20:2、Summary 4 shown of4；line18 col16
  declaration chain → [0] 18:6-18:23、[3] 15:13-20:2、[5] 1:1-20:2、Summary
  6 shown of6；max_items2 → Summary 2 shown of4 + [0]/[1] + Truncated 4 total
  selection ranges；validation 循环包含新工具；旧导航/实现/类型/签名/调用
  层级/类型层级/高亮/超时保持通过。ignored `.local/probe_code_selection_range.dart`
  手探针复验；fixture未入库。
- 限制/未验证：只真实测 Go gopls；其它内置/自定义 server/平台未逐一验证，
  未声明 selectionRangeProvider 按能力门 error；仅单 position、不返回 AST
  种类、不做 UI 选择/去重（保留 server 顺序与重复范围）；只 Windows 实测。

### 4.89 LH-62 code_folding_range 代码折叠范围（2026-12-20）
- 范围：`language_server_client.dart` 增 `LspFoldingRange`（start/end line、
  可选 start/end character、kind；校验非负整数/startLine≤endLine/同行字符顺序/
  kind 类型）与 `readFoldingRanges`：capability `foldingRangeProvider`；请求
  `textDocument/foldingRange` textDocument uri；null→空 list、非 list/坏条目
  LspException。只读工具面新增 `code_folding_range`（readOnly/12000；path 必填
  + max_items 1..100 默认50 + timeout_ms 1000..60000；R1 description 520
  字符）；仅 edit 工具面暴露；复用路径/UTF-8/server 校验；输出 server 头/
  source/sha256、`folding ranges: N shown of M (max_items X).`、每项
  `folding[i]: lines a-b` + 可选 1-based start_column/end_column/kind、
  Truncated；无范围明确消息；≤12000；不写文件/不改 hash/无新依赖。
- 证据（`code_navigation_test.dart` 新增1测试→**248 测试**，
  domain38/contracts2/adapters164/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实 gopls fixture
  Speaker/Dog/Cat：`folding ranges: 8 shown of 8`、[0] lines3-5 start_column25
  end_column1、[5] lines15-20 start14 end1、[7] lines19-19 start10 end19、无
  绝对路径；max_items2→2 shown of8、[1] lines9-9 start7 end12、不含[2]、
  Truncated item budget2/8 total；missing.go→does not exist；无 path→path is
  required；validation 的 read-only 不含新工具/tools 含新工具；旧导航/实现/
  类型/签名/调用/选择/高亮/超时测试保持通过。ignored
  `.local/probe_code_folding_range.dart` 手探针复验；fixture未入库。
- 限制/未验证：只真实测 Go gopls；其它内置/自定义 server/平台未逐一验证，
  未声明 foldingRangeProvider 按能力门 error；不展开/应用折叠、不做语义块
  重写/kind 本地化；保留 server 顺序/可选字符原样；只 Windows 实测。

### 4.90 LH-63 git_diff 可选 rev 比较（2026-12-20）
- 范围：`git_diff` schema 增可选 `rev` string，description 313→472 字符；
  `gitDiff` 在 workdir 校验后解析 rev：非 null 时必须为非空 string（trim 后
  非空）→ 单 revision 长度≤200、不以 "-" 开头、无空白（含内部）与控制字符；
  通过则加入 git args（options 后，使用 `?rev` null-aware element），path
  containment/存在校验保持；`staged=true` 即 `git diff --cached <rev>`；
  `stat_only=true` 仍只 diffstat；未设 rev 旧语义不变；只读/无新依赖。
- 证据（`workspace_read_only_tools_test.dart` 新增1测试→**249 测试**，
  domain38/contracts2/adapters165/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实临时 repo
  配置 user、commit baseline、修改 lib/a.dart 为 changed：`git_diff path
  lib/a.dart rev HEAD` → `-final a = 1;` + `+changed`；rev HEAD + stat_only →
  `lib/a.dart |`/`1 file changed`/无 patch；`git add` 后 staged:true + rev HEAD
  → `-final a = 1;`/`+changed`；invalid rev `--no-index`/'HEAD main'/'HEAD\nmain'
  → `rev must be one revision without leading...`；empty '   ' → `rev must be a
  non-empty string`；旧 git_status/diff/log/show/blame/branch/worktree 测试
  保持通过。
- 限制/未验证：只支持单个 revision，不支持 rev..rev/多 revision/区间/refspec；
  不自动 fetch/checkout/commit；rev 交给本地 git 解析；仅 Windows git 实测。

### 4.91 LH-64 git_branch_list remotes/detached HEAD（2026-12-20）
- 范围：`git_branch_list` schema 增 `include_remotes` bool（默认 false），
  description 306→466 字符；`gitBranchList` for-each-ref format 加
  `%(refname)` 完整 ref；默认仍只 `refs/heads`，include_remotes=true 加
  `refs/remotes`；过滤 symbolic `.../HEAD` ref；默认本地行输出兼容（current
  `*`、缩进/hash/upstream），remote 行 `  remote <short-name>  hash=<short>`；
  header 默认保持 `Read-only local git branches ...`，include_remotes 为
  `Read-only git branches including remote-tracking refs ...`；Truncated 标签
  相应；detached 检测 `rev-parse --abbrev-ref HEAD == HEAD` 后
  `rev-parse --short HEAD`，输出 `HEAD: detached at <short>`；不写文件/无新依赖。
- 证据（`workspace_read_only_tools_test.dart` 新增1测试→**250 测试**，
  domain38/contracts2/adapters166/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实临时 repo
  commit baseline，branch zz-feature/lh64，update-ref refs/remotes/origin/main
  HEAD，symbolic-ref refs/remotes/origin/HEAD→origin/main：默认 2 shown of2、
  无 remote origin/main/detached；include_remotes →3 shown of3、`  remote
  origin/main  hash=<short>`、不含 origin/HEAD；`git checkout --detach -q` 后
  默认 2 shown of2、`HEAD: detached at <short>`、无 `* ` 当前行；
  include_remotes+detached →3 shown of3、detached 提示与 remote origin/main
  同时存在；旧 LH-59 本地分支/max_items/Truncated 测试保持通过。
- 限制/未验证：只列已有 remote-tracking refs，不访问网络/fetch/checkout/改 ref；
  symbolic remote HEAD 被跳过；不展示 ahead/behind/提交图；detached 仅显示短
  hash；仅 Windows git 实测。

### 4.92 LH-65 只读 git_tag_list（2026-12-20）
- 范围：只读工具面增 `git_tag_list`（maxOutputChars 12000；workdir 可选、
  max_items 1..200 默认50；R1 description 317 字符）。`gitTagList` 复用
  `_resolveCheckWorkdir`/`_intArg`/`_git`；
  `git for-each-ref --format=%(refname:short)%09%(objectname:short)%09%
  (*objectname:short)%09%(objecttype)%09%(creatordate:short)%09%(subject)
  refs/tags`；解析 tag 名/target short hash（annotated 优先 peeled
  `*objectname`，lightweight 用 objectname）/objecttype/date/subject；输出头
  `Read-only git tags (workdir: .; N shown of M, max_items X).`；每行
  `- <tag>  hash=<target>  type=<type>  date=<YYYY-MM-DD>  subject=<...>`；
  无 tag → `No tags found.`；截断 + Truncated；≤12000；不写文件/不 fetch/
  不创建或移动 tag/无新依赖。
- 证据（`workspace_read_only_tools_test.dart` 新增1测试→**251 测试**，
  domain38/contracts2/adapters167/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实临时 repo
  commit baseline 后 lightweight `v1.0.0` + annotated `v2.0.0 -m Release two`：
  `2 shown of 2`、`v1.0.0 hash=<short> type=commit date=YYYY-MM-DD
  subject=first: add a`、`v2.0.0 hash=<same short> type=tag`、
  subject=Release two；max_items1 →1 shown of2/仅 v1 + Truncated item budget1/
  2 total tags；无绝对路径；worktree_git_test bad workdir 循环与 read-only
  工具列表含 git_tag_list；旧 git 工具测试保持通过。
- 限制/未验证：只本地 refs/tags，不 fetch/远端 tag/签名验证/语义版本排序/
  release 内容；subject/date 为 git for-each-ref creatordate/subject 原义；
  仅 Windows git 实测。

### 4.93 LH-66 code_inlay_hints 内联提示（2026-12-20）
- 范围：`language_server_client.dart` 增 `LspInlayHint`（line/column/label/
  kind/tooltip/paddingLeft/Right；label String 或 parts.value 拼接，kind
  1=type/2=parameter/other=kind-N，tooltip String 或 MarkupContent.value，坏
  shape LspException；textEdits 不应用）与 `readInlayHints`：capability
  `inlayHintProvider`；请求 `textDocument/inlayHint` textDocument+range；
  null→空 list、非 list/坏条目 error。`language_server_registry.dart` 的
  `_BuiltinPreset` 增可选 settings 并传 LanguageServerSpec；Go 内置 gopls 设置
  `gopls.hints` 四开关（assignVariableTypes/compositeLiteralFields/
  parameterNames/rangeVariableTypes）。新增只读 `code_inlay_hints`（readOnly/
  12000；path + 可选 1-based start_line/end_line 默认整文件/单次≤500行 +
  max_items 1..200 默认50 + timeout_ms；R1 description 635 字符）；仅 edit
  工具面暴露；对 server 返回 hints 按请求行范围过滤（gopls 实际返回范围外
  hints）并按 line/column/kind/label 排序输出；source sha256/Summary/
  Truncated；≤12000；不写文件/不改 hash/无新依赖。
- 证据（`code_navigation_test.dart` 新增1测试→**252 测试**，
  domain38/contracts2/adapters168/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实 gopls
  Point/add fixture：手探针 `.local/probe_code_inlay_hints.dart` 显示默认
  gopls 返回 0 hints（hints disabled），用 settings 后返回 4；测试全文件 →
  `inlay hints: 4 shown of 4`、line13 col3 kind=type label=Point、line15 col8
  kind=type label=int、line15 col16 kind=parameter label=a:、line15 col19
  kind=parameter label=b:、无绝对路径；start_line15/end_line15 → source lines
  15-15、3 shown of3、无 Point；max_items1 →1 shown of4/label Point/无 hint1 +
  Truncated item budget1/4 total；start_line16/end_line15 →start_line must not
  exceed end_line；end_line99 →end_line 99 is outside；validation 的 read-only
  不含新工具/tools 含新工具；旧 LSP 测试保持通过。
- 限制/未验证：只真实测 Go gopls；Dart/其它 server 的 inlayHint 结果/默认设置
  未逐一验证（自定义 SLH_LSP_SERVERS 的 settings 由用户提供）；范围按整行并
  客户端过滤（单次≤500行）；不应用 textEdits、不渲染 Markdown tooltip、
  不处理 label part tooltip 等扩展；只 Windows 实测。

### 4.94 LH-67 git_diff name_only（2026-12-20）
- 范围：`git_diff` schema 增可选 `name_only` bool；description 472→558 字符；
  `gitDiff` 解析 stat_only/name_only，同时 true → error `stat_only and name_only
  cannot be combined.`；name_only=true 向 git args 追加 `--name-only`；保留
  `--no-ext-diff`/`--no-textconv`/`--cached`/rev/workdir/path 校验；false/未设
  旧行为不变；只读/无新依赖。
- 证据（`workspace_read_only_tools_test.dart` 新增1测试→**253 测试**，
  domain38/contracts2/adapters169/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实临时 repo
  commit baseline、修改 lib/a.dart + docs.md：`git_diff name_only:true` →
  含 lib/a.dart 与 docs.md、不含 `diff --git`/`-final a = 1;`/`+changed`；
  name_only+rev:HEAD 同结果且不含未改 lib/b.dart；stat_only+name_only → error
  `stat_only and name_only cannot be combined`；旧 git diff/rev/stat_only 与
  其它 git 工具测试保持通过。
- 限制/未验证：输出路径由 git 默认 quoting/重命名语义决定；不额外包含未跟踪
  文件、不做 name-status/自定义排序；与 stat_only 互斥；仅 Windows git 实测。

### 4.95 LH-68 只读 git_merge_base（2026-12-20）
- 范围：只读工具面增 `git_merge_base`（maxOutputChars 12000；workdir 可选、
  left/right 必填、max_items 1..20 默认10；R1 description 382 字符）。
  `gitMergeBase` 复用 `_resolveCheckWorkdir`/`_intArg`/`_git`；left/right 安全
  校验（非空 trim、≤200、不以 "-" 开头、无空白/控制字符），分别有明确
  `left/right is required`/`must be one revision without leading...`；执行
  `git merge-base --all left right`；解析 stdout 忽略 exit marker；输出头
  `Read-only git merge-base --all (workdir: .; N shown of M, max_items X).`；
  每行 `- base[i]: <full hash>`；无共同祖先明确消息；max_items/Truncated；
  ≤12000；不写文件/不 checkout/不 merge/无新依赖。
- 证据（`workspace_read_only_tools_test.dart` 新增1测试→**254 测试**，
  domain38/contracts2/adapters170/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实临时 repo
  root commit → feature 分支提交修改 lib/a.dart → 回当前分支 main 提交修改
  docs.md；`git_merge_base left:feature right:HEAD` → header `1 shown of 1,
  max_items 10` + `- base[0]: <root full hash>`；missing left → left is
  required；bad left `--octopus` → left must be one revision without leading；
  bad right `HEAD main` → right must be one revision without leading；unknown
  `does-not-exist` → `git merge-base failed` error；worktree bad workdir 循环与
  read-only 工具列表含 git_merge_base；旧 git/LSP 测试保持通过。
- 限制/未验证：只支持一对 revision；`--all` 多结果按 max_items 限制/full hash
  输出；不做 fork-point/--octopus/多 pair/octopus merge/ahead-behind；
  不改变文件或 refs；仅 Windows git 实测。

### 4.96 LH-69 git_log author/grep 过滤（2026-12-20）
- 范围：`git_log` schema 增可选 `author`/`grep` string；description 更新为
  566 字符（git --author/--grep 与单行≤200/无控制字符限制）；`gitLog` 校验
  两过滤字符串（非空 trim、≤200、无 NUL/控制字符/NL）；合法时 args 在 `--`
  path 之前追加 `--author=<author>`/`--grep=<grep>`；path 参数改为所有过滤
  选项之后添加；header 显示 `; author: ...`/`; grep: ...`；未设时旧行为不变；
  只读/无新依赖。
- 证据（`workspace_read_only_tools_test.dart` 新增1测试→**255 测试**，
  domain38/contracts2/adapters171/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实临时 repo：
  first commit 作者 SLH Test，改 user.name Other Author 后提交
  `fix: needle in message`；author SLH Test → header author/仅 first；author
  Other Author →仅 fix；grep needle → header grep/仅 fix；author Nobody →
  `(git log: no output)`；author SLH Test + grep needle →无输出；空 author/
  含换行 grep/201字符 author 均明确 error；旧 git_log/path/max_items 与其它
  git 测试保持通过。
- 限制/未验证：author/grep 按 git --author/--grep 原义（pattern）；只支持
  单字符串，不新增 fixed-strings/大小写/日期范围/多作者 union；保持
  workdir/path containment/max_items/输出格式；仅 Windows git 实测。

### 4.97 LH-70 git_log since/until 日期过滤（2026-12-20）
- 范围：`git_log` schema 增可选 `since`/`until` string；description 566→709
  字符；`gitLog` 校验两日期字符串（非空 trim、≤200、无 NUL/控制字符/NL）；
  合法时 args 在 `--` path 前追加 `--since=<since>`/`--until=<until>`；header
  显示 `; since: ...`/`; until: ...`；未设/其它过滤组合旧行为不变；只读/无新
  依赖。
- 证据（`workspace_read_only_tools_test.dart` 新增1测试→**256 测试**，
  domain38/contracts2/adapters172/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实临时 repo
  commit（当前日期2026-12-21）：since 2000-01-01 → header since/含提交；
  until 2000-01-01 → header until/`(git log: no output)`；since 2030-01-01 →
  `(git log: no output)`；since 2000-01-01+until 2030-01-01 → 两 header/含提交；
  空 since → `since must be a non-empty single-line string`；含换行 until →
  `until must be...`；201 字符 since → at most 200 characters；旧 git_log 与
  其它 git 测试保持通过。
- 限制/未验证：日期解析完全交给 git --since/--until；实测 Windows git
  `--since=2999-01-01`（远未来年份）意外仍返回提交（日期解析溢出），测试用
  git 可正确处理的 2030-01-01；不做日期格式/时区/相对时间校验；不新增 range/
  --all/自定义 format；仅 Windows git 实测。

### 4.98 LH-71 git_diff ignore_whitespace（2026-12-20）
- 范围：`git_diff` schema 增可选 `ignore_whitespace` bool；description 558→606
  字符；`gitDiff` args 追加 `if (input['ignore_whitespace'] == true)
  '--ignore-all-space'`；兼容 rev/staged/stat_only/name_only/workdir/path；
  未设/false 旧行为不变；只读/无新依赖。
- 证据（`workspace_read_only_tools_test.dart` 新增1测试→**257 测试**，
  domain38/contracts2/adapters173/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实临时 repo
  commit `final a = 1;` 后仅改空白为 `final  a  =  1;`：普通 diff 含
  `-final a = 1;`/`+final  a  =  1;`；ignore_whitespace:true →
  `(git diff: no output)`；再改为 `final changed = 2;` 后 ignore_whitespace:true
  仍返回 `-final a = 1;`/`+final changed = 2;`；旧 git diff/rev/stat_only/
  name_only 与其它测试保持通过。
- 限制/未验证：忽略策略完全按 git `--ignore-all-space` 原义；不新增
  --ignore-space-change/--ignore-blank-lines 独立开关；不改变其它 diff 参数
  语义；仅 Windows git 实测。

### 4.99 LH-72 git_show name_only / ignore_whitespace（2026-12-20）
- 范围：`git_show` schema 增可选 `name_only`/`ignore_whitespace` bool；
  description 更新为 563 字符；`gitShow` 解析两 bool；stat_only+name_only 同时
  true → error `stat_only and name_only cannot be combined.`；args 模式按
  name_only `--name-only` / stat_only `--stat` / 否则 `--patch`；
  ignore_whitespace=true 追加 `--ignore-all-space`；header mode 显示
  name/stat/patch 与 ignore 标记；rev/path 校验保持；未设旧行为不变；只读/
  无新依赖。
- 证据（`workspace_read_only_tools_test.dart` 新增1测试→**258 测试**，
  domain38/contracts2/adapters174/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实临时 repo
  提交 baseline `final a = 1;` 后提交空白变更 `final  a  =  1;`：默认 git_show
  HEAD →`spacing change` + `-final a = 1;`/`+final  a  =  1;`；
  ignore_whitespace:true →header 标记/提交消息仍在、无两行 patch；
  name_only:true →`mode: name`/消息/lib/a.dart、无 diff --git/无 patch 行；
  stat_only+name_only →`stat_only and name_only cannot be combined` error；
  旧 git_show/其它测试保持通过。
- 限制/未验证：不新增 --ignore-space-change/--ignore-blank-lines 独立开关；
  不改变 rev 安全校验/workdir/path containment/stat_only 语义；ignoring 策略
  按 git --ignore-all-space 原义；仅 Windows git 实测。

### 4.100 LH-73 多模态截图输入与本地 Qwen 视觉实测（2026-12-21）
- 范围：`MessageImage`（PNG/JPEG/WebP/GIF 魔数检测、不可变 bytes、≤16 MiB、
  每消息≤4、仅 user 消息）；`Message.images` 纳入值相等；token 估计每图固定
  1200（明确是粗估，非 provider 精确计费）；`HarnessModelGateway` 把用户图片
  及工具图片转成 provider-neutral `ImageBlock`；`HarnessContextManager`
  转换/压缩保留图片；OpenAI Responses `input_image` data URL、Anthropic
  base64 image block 由 mock HTTP wire 测试锁定。新增只读 `read_image`
  （workspace containment、≤16 MiB、不写/无 OCR），`browser_screenshot` 成功
  结果自动附带 PNG 图像内容；CLI `--image` 可重复（单 prompt、最多4张、每张
  ≤16 MiB，由 `cli_image_loader.dart` 读取并验证）。
- 自动化证据（新增 domain + adapter + app 测试后 **274 测试**：domain43/
  contracts2/adapters183/UI26/app20；格式125、架构64、analyze/Windows Release
  通过；首轮全量曾出现既有 `test_failure_parser_test` 的 flaky-retry 测试失败，
  隔离重跑通过，随后全量 274 全通过；无新依赖/无真实 key 入库）：覆盖 magics/
  immutability/limits、Message 值相等/非 user 拒绝、1200 token 粗估、用户图
  ImageBlock、工具图进入下一轮 ToolResultBlock、compaction 图片保留、OpenAI/
  Anthropic 图片 wire 格式、read_image 成功/错误/越界、CLI loader 成功/缺失/
  非图/超过4张/超16 MiB。
- 真实本地 Strata `qwen4-35b-a3b-ud-iq4_xs`（OpenAI Responses 兼容端点，
  endpoint/key 已脱敏）：15 个确定性 PIL 截图/多图用例，**严格 13/13 通过**
  （7.57–16.47s/例，合计约137s）：三行 OCR（`SLH VISION 42`/
  `E_AUTH_409`/`8080`）、形状颜色位置、数红色方块（5）、英文 UI 错误
  `database is locked`+Retry、代码截图发现 `a - b` 应为 `a + b`、终端
  `add adds two numbers` Expected5/Actual-1、柱状图 Beta27、双图 before/after
  蓝→红且左→右、中文 UI `保存失败/数据库已锁定/重试`、JPEG/WebP/GIF 形状图、
  空白图返回 BLANK。探索性：小字 `TINY TOKEN X9` 通过；90° 旋转图未通过
  （384-token 预算无最终答案；放宽到1200后返回错误的 `Roshan Hashemi`，
  24.6s）。完整精简证据：`tool/quality_reports/2026-12-21-multimodal-local-qwen.json`。
- 真实工具循环：CLI `--workspace .local/multimodal/ws --code-mode readonly`
  + 本地 Qwen 调用 `read_image screenshot.png`（26.7s），最终回答
  `Save failed`/`database is locked`/蓝色 `Retry`，stderr 工具事件含
  read_image 元数据；另一个 CLI 在本地 HTTP 页面上真实调用
  `browser_screenshot`（39.5s），模型读出 `SLH Debug Demo`、
  `Error: payment declined (code 402)`、`Retry payment`，证明截图像素经工具
  结果真正进入下一轮模型请求。
- 限制/未验证：仅实测 Windows + 本地 Strata Qwen；云端 DeepSeek/真实
  Anthropic 视觉未付费实测（仅 mock wire）；旋转/极低对比/小字并非通用 OCR
  保证；动画 GIF 多帧未测；桌面聊天 composer 图片选择/预览未实现（本次覆盖
  CLI `--image` 与 code-mode 工具链）；1200 token/image 是粗估；不导出 OCR
  文字、不改 workspace 写入边界。

### 4.101 LH-74 多模态 UI/能力边界/交互补齐（2026-12-21）
- 范围：桌面 `ConversationPane` composer 增加图片选择按钮（仅在 vision-enabled
  连接且 picker 可用时）、待发缩略图/逐张移除/选择错误、图片-only 发送；用户
  气泡用 `Image.memory` 显示图片（`entry-image-*`）；发送后清空 pending，后续
  轮次继续携带历史 user 图片；`ChatPromptComposition` 把每图按
  `MessageImage.estimatedTokens=1200` 计入 history；图片-only 会话标题为
  `图片消息（N）`。`ModelProfile.supportsImages`（JSON 缺失默认 false；本地
  Qwen true，云端 false 不臆测）→ `ChatConnection.visionEnabled`；显式
  `SLH_VISION=1/0` 可覆盖 profile 默认。新增 `chatImagePickerProvider`
  由 app composition root 注入；Windows `desktop_image_picker.dart` 用
  `GetOpenFileNameW` 多选+图片过滤器+`OFN_FILEMUSTEXIST/OFN_EXPLORER`等，校验
  选择 buffer；Linux `zenity`/macOS `osascript` 有 fallback；选择结果统一经
  `loadMessageImages` 的≤4/≤16MiB/格式校验。CLI 交互模式增 `/image <path>`、
  `/images`、`/clear-images`，成功发送后清空待发图片。
- 自动化证据（**280 测试**通过：domain43/contracts2/adapters183/UI29/app23；
  格式128、架构66、analyze 无问题、Windows Release 构建成功）：新增 UI
  controller 图片-only/后续历史图片/图片 token composition 测试；widget
  测试用 fake picker 验证 attach→preview→send→用户气泡→followup 复用、
  remove 图片、非 vision/picker 隐藏按钮；app 测试覆盖 profile
  `supportsImages`、显式 `SLH_VISION` 覆盖（legacy/profile）、Win32
  multi-select 文件名 buffer 解析、CLI 图片 loader。无新依赖。
- 真实本地交互命令：`slh_chat.dart` 交互 stdin：`/images` → `/image
  .local/multimodal/ocr.png` → `/images` → prompt → `:quit`，本地 Qwen
  8.4s 返回三行 `SLH VISION 42`/`ERROR CODE: E_AUTH_409`/`port: 8080`；
  stderr 显示已附加 1/4。LH-73 的严格13/13视觉用例、`read_image`和
  `browser_screenshot`真实工具循环证据仍保留在同一报告
  `tool/quality_reports/2026-12-21-multimodal-local-qwen.json`。
- 限制/未验证：未人工点击 Win32 原生文件对话框（已编译、解析单测与 fake
  picker widget 测试）；Linux/macOS picker fallback 未在本机实测；云端
  DeepSeek/Anthropic 视觉未付费实测且云端 profile 默认 `supportsImages=false`；
  旋转/极低对比/小字、动画 GIF 多帧、图片持久化/裁剪/压缩/剪贴板/拖放仍未做；
  图片只存内存会话，不写盘。

### 4.102 LH-75 任意语言可信项目检查注册表（2026-12-21）
- 范围：给没有内置 manifest 发现器的语言提供同一条 `project_checks` →
  `run_check` 证据闭环。新增 `trusted_project_checks.dart` 严格解析用户进程
  环境 `SLH_PROJECT_CHECKS`（最大 64 KiB、最多 64 项；根只含 `checks`；每项只含
  `id`/`kind`/`command`/可选 `manifest`），值也可由嵌入/测试的
  `createCodingWorkspaceTools(... environment:)` 覆盖。配置/命令不读工作区
  README/AGENTS/manifest，不接受模型输入，不落盘/不入 prompt 或 evidence 内容；
  非法 JSON/字段/类型/字符集/重复 id/内置冲突/控制字符/超限/绝对或 `..` 路径
  全部 fail-closed（`project_checks` 与 `run_check` 返回带环境键的错误；其他工具
  不受影响）。
- manifest 语义：相对本次发现目录（默认根，`workdir` 时相对它），文件不存在
  不显示该项；非普通文件或符号链接解析后逃出发现目录则明确 error。省略
  manifest 表示配置后总在该发现目录出现。
- 执行：自定义项的命令原样交给既有真实 bash 路径，沿用 timeout、后台 handoff、
  attempts≤2、每个 attempt 日志、spill、evidence 的 `source`/`command`/
  `executed_command` 字段；`source` 标明 `SLH_PROJECT_CHECKS` 及可选 manifest。
  自定义项无论 id/kind 都不接受 `test_filter`，也不会套用内置测试摘要解析器；
  id 与当前发现到的内置检查冲突时 error，不静默覆盖。tool description 的
  `project_checks` 段增加 83 个 ASCII 字符（约 21 token 的本地粗估，非 provider
  tokenizer；说明可选可信环境注册表，避免模型不知道输出里出现的新来源）；
  没有新增 schema 属性、prompt 资产、依赖、后台常驻或权限。环境变量未设置时
  零自定义检查、零执行，原内置发现行为不变。
- 自动化证据：新增 `packages/slh_adapters/test/code/trusted_project_checks_test.dart`
  5 个测试：真实 `project_checks`/`run_check` pass 与 exit 7 fail/evidence；
  `workdir` 相对 manifest 门控、缺 manifest 隐藏、无 manifest 全局项；17 组坏
  配置解析拒绝（bad JSON/根/未知字段/空或过多 checks/重复 id/大小写/类型/
  多行或超长命令/绝对、盘符、`..` 路径/超 64KiB 等）且 `read_file` 仍可用；
  与内置 `dart-test` 冲突拒绝；非普通文件与符号链接逃逸（支持创建链接的主机）；
  自定义 test 不接受 `test_filter` 且不带 filter 时真实执行+证据无
  `test_summary`。**285 测试通过**（domain43/contracts2/adapters188/UI29/app23）、
  格式 130 文件 0 待改、架构 67 文件 0 违规、`flutter analyze` 无问题、Windows
  Release 构建通过；无新依赖。
- 真实/模拟边界：本机 Windows 的真实 bash 执行了合成 `Gemfile`/`mix.exs`
  manifest 下的自定义命令与退出码；未安装/未运行 Ruby、PHP、Swift、Elixir 等
  真实语言 toolchain，不能把 plumbing 测试说成这些语言 runner 已验证。
- 限制/未验证：自定义项没有结构化 test_summary/test_filter/coverage、自动发现或
  安装 runner、UI/CLI 配置写入或跨进程持久化；manifest 只能选择配置文件存在与否，
  不能提供命令。未知/失败路径保留错误与未运行状态；未测平台不声称通过。
  配置格式、备选与重审条件见 [ADR 0009](decisions/0009-trusted-project-check-registry.md)。

### 4.103 LH-76 只读 LSP 文档链接与代码透镜（2026-12-21）
- 范围/接口：在既有只读 LSP 框架新增 edit 工具面
  `code_document_links`（真实 `textDocument/documentLink`）与 `code_lenses`
  （真实 `textDocument/codeLens`）。`path` 经既有 canonical/symlink 校验读取
  UTF-8 与 SHA-256，按扩展名从可信 registry 选 server；`max_items` 1..100
  （默认50），`timeout_ms` 1000..60000（默认20000），输出被 `_clipBashOutput`
  限制 ≤12000 字符。两项只在 `createCodingWorkspaceTools` 的 edit 工具面注册；
  `createReadOnlyWorkspaceTools` 不含；不改文件、不更新 `_observedHashes`。
- document links：`LspDocumentLink.fromJson` 严格校验 range（非负、起止有序）、
  target/tooltip 类型；输出 1-based range、target URI（null 显示 `(none)`）、
  可选 tooltip、查询时源码 SHA-256。target 作为不可信数据仅单行裁剪显示（≤400
  字符），不打开/解析/抓取/网络请求；缺失 `documentLinkProvider` 在发请求前
  fail-closed，畸形 range 报 `documentLink has invalid range bounds`。
- code lenses：`LspCodeLens.fromJson` 校验 range/command title 与 command id；
  按 range/title/id 稳定排序。server 只声明 `codeLensProvider` 时输出 range 和
  command title/id；显式 `resolveProvider:true` 时只对缺失 command 的前
  `max_items` 项发 `codeLens/resolve` 补元数据。arguments 与 data 从不进入工具
  输出，任何 lens command 都不执行；输出≤12000。缺失 `codeLensProvider`/
  `codeLens/resolve` 非对象/非法 range 都 fail-closed。非 Dart server 的
  initialize 客户端能力增加 `codeLens.resolveSupport` 与
  `documentLink.tooltipSupport`。
- R1/成本：两个新工具仅在 edit 工具面，描述分别约 516/565 ASCII 字符（共 1081
  源码字符；约 270 token 的本地粗估、非 provider tokenizer），再加既有形状的
  schema；没有新 prompt 资产/依赖/服务器常驻/权限。收益是模型能看到文档链接目标
  与 code action 标题，明确不被授权自动执行 command；不支持时能力门 error。
- 自动化证据（**288 测试**通过：domain43/contracts2/adapters191/UI29/app23；
  格式130、架构67、`flutter analyze` 无问题、Windows Release 构建通过）：
  `multi_language_lsp_test.dart` 新增 3 个测试。真实 gopls v0.23.0：3 个
  document links（`https://go.dev/`、`https://pkg.go.dev/fmt` ×2）和 2 个
  code lenses（`run go generate`、`run go generate ./...`，`gopls.generate`）；
  `max_items=1` 截断/Truncated、源文件与 go.sum 不变、无 `.dart_tool`、缺失
  路径和缺 path 拒绝、readonly 集合零暴露、输出≤12000、不回显绝对工作区路径。
  scripted fake LSP：links 排序/tooltip/`target=(none)`、data 不回显；lens
  resolve 首次 `max_items=1` 只 resolve 1 项、`max_items=2` 累计 resolve 3 次
  （标题/command id 显示、arguments/data 不回显）；server 省略
  codeLensProvider/documentLinkProvider 时两者分别明确能力错误；非法 link/lens
  range 明确 error；源文件字节不变。Dart 内置 language server 上两个查询真实
  执行成功（document links 返回空集属有效结果），未修改文件。
- 未验证/限制：未执行任何 lens command/documentLink 目标，未在真实 Rust/Python/
  TS server 上复验这两工具（fake 覆盖 resolve 异常）；未做 documentLink resolve、
  codeLens resolve 重试、常驻连接或诊断/编辑变更；仅 Windows 10 主机实测。

### 4.104 LH-77 WorkspaceEdit resource operations 写前拒绝（2026-12-21）
- 问题/范围：既有 `_parseWorkspaceEdit` 在 `documentChanges` 中只解析
  `TextDocumentEdit`，对 create/rename/delete 资源操作静默忽略；这会让预览漏报
  结构操作，并可能让 `code_rename_apply` 只写入文本修改而漏掉相应资源操作，属于
  部分应用风险。本步不实现文件结构操作，而是将其显式解析、只读报告并在写入前
  整体拒绝，属于收紧安全边界。
- 实现：`language_server_client.dart` 新增 `LspWorkspaceEdit`（text edits +
  resource operations）与 `LspResourceOperation`；`_parseWorkspaceEdit` 严格解析
  `documentChanges` 的 `create`（uri）/`rename`（oldUri,newUri）/`delete`（uri），
  校验字符串/非空 URI、options 中 overwrite/ignoreIfExists/recursive/
  ignoreIfNotExists 的布尔类型，未知 kind/缺失 uri/错误 changes 或 documentChanges
  容器均抛 `LspException`。`LspCodeAction` 同时保存 `resourceOperations`。
- `code_rename_preview`：保持原 text edits 展示/截断/file hash；新增
  `resource operations: N shown of N (reported only; NOT applied)` 与每条
  `- resource[n]: create|rename|delete ... options=...`（URI 单行裁剪，不访问目标）；
  `max_items` 也限制展示的 resource ops；有资源操作时明确提示
  `code_rename_apply` 会拒绝。`code_actions`：action 行加 `resource_ops=N`，最多
  展开 3 条资源操作；不执行 command/edit。
- `code_rename_apply`：在 `readRenamePreview` 返回后、任何哈希/写入/回滚路径前，
  若 `resourceOperations.isNotEmpty` 立即 error，包含数量/kind 集合与
  “no files were changed”；普通纯文本 WorkspaceEdit 的 read-before-edit/hash/
  atomicWrite/read-back/回滚/`restore_file` 逻辑不变。只读工具集合不变，无新权限。
- R1：仅更新 `code_rename_preview`(+63)、`code_rename_apply`(+94)、
  `code_actions`(+65) 三处工具描述，共 +222 ASCII 字符（约 55 token 本地粗估，非
  provider tokenizer）；无 prompt 资产/schema 属性/依赖变更。明确告知模型资源
  操作会被报告或拒绝，避免误以为已完整应用。
- 自动化证据（**289 测试**通过：domain43/contracts2/adapters192/UI29/app23；
  格式130、架构67、`flutter analyze` 无问题、Windows Release 构建通过）：
  `multi_language_lsp_test.dart` 新增 1 个测试（fake LSP，`documentChanges` 含
  TextDocumentEdit + create/rename/delete）：`code_rename_preview` 成功展示文本
  与三项资源操作（create options=overwrite,ignoreIfExists；rename old=example.fake
  new=file:///outside/rename-moved.fake；delete options=recursive），原文件字节
  不变；随后 `code_rename_apply` 报 “server also returned 3 resource operation(s)
  (create, rename, delete)”、不产生部分文本 rename、工作区仍只有原文件且内容
  未变；`code_actions` 的 create/rename 动作预览显示 `resource_ops=2` 与详情、
  不写文件/不执行命令；畸形 create（uri=42）使 preview fail-closed。既有真实
  gopls/Dart rename、code_actions 及其他 288 测试保持通过。
- 未验证/限制：没有真实 server 返回资源操作的样本（gopls/Dart 既有测试未观察到），
  只在 scripted fake 上验证；未实现 resource ops 应用、文件系统事务、
  willRenameFiles/didRenameFiles、目录级操作或跨语言兼容；仅 Windows 10 本机。

### 4.105 LH-78 自定义检查安全测试筛选模板（2026-12-21）
- 范围：`SLH_PROJECT_CHECKS` 的 `kind:"test"` 自定义检查新增可选
  `test_filter_template`；可信进程环境/嵌入配置中必须是单行≤4096 字符、无控制
  字符、恰好一个 `{filter}` 占位符的字符串；非 test kind/非字符串/缺失或重复
  占位符/多行/超长 fail-closed（带 `checks[i].test_filter_template` 错误）。
  不新增执行来源/权限/依赖；未提供 filter 时仍用原 `command`，模板不参与。
- 执行/安全：`run_check.test_filter` 沿用 trim 非空≤300/拒绝控制字符校验；
  自定义项有模板时用既有 `_bashSingleQuote` 将 filter 变成单一带引号参数后
  替换唯一 `{filter}`；无模板仍返回原错误（错误文案提及 custom checks with
  test_filter_template）。evidence `executed_command` 保存展开后的命令、
  `test_filter` 保留原值；timeout/后台/attempts/日志/输出预算不变，仍无自动
  自定义测试摘要 parser。
- R1：`project_checks`/`run_check` description 分别 +50/+81 ASCII 字符（共 +131，
  约 33 token 本地粗估、非 provider tokenizer）；无新 schema 属性/prompt 资产。
  明确告知模型自定义项何时可安全缩窄目标测试，以及占位符契约。
- 自动化证据（**290 测试**通过：domain43/contracts2/adapters193/UI29/app23；
  格式130、架构67、`flutter analyze` 无问题、Windows Release 构建通过）：
  `trusted_project_checks_test.dart` 扩展 6 组非法模板配置断言（非 test kind、
  非字符串、缺占位符、两个占位符、多行、超长），原 5 个测试继续通过；新增 1 个
  真实 bash 测试：无 filter 执行原 command/证据无 test_filter；`needle` 输出
  `filtered:needle` 且 evidence executed_command 为带单引号替换后的模板；
  `x'; touch injected.txt; #` 原样作为 printf 的参数输出（含单引号、分号与
  `#`），工作区未生成 `injected.txt`，证明 shell 注入未执行。无新依赖。
- 未验证/限制：模板只做字符串占位，未调用真实 Ruby/PHP/Swift/Elixir runner；
  具体 runner 的目标过滤语法由用户可信模板提供（例如 `bundle exec rspec
  {filter}`），SLH 不猜测参数。未实现自定义结构化摘要/coverage、双占位符、
  无 filter 的回退模板或其他语言自动发现；仅 Windows 10 本机。

### 4.106 LH-79 可信 LSP server 的 manifest_files 自动选择（2026-12-21）
- 问题/范围：自定义 `SLH_LSP_SERVERS` server 此前只能通过显式文件路径按扩展名
  选中；省略 path 的 `code_workspace_symbols` 与目录/no paths 的
  `code_diagnostics` 只看内置固定 manifest（pubspec/go.mod/Cargo/Python/TS/
  C/C++），对任意新增语言会回退 Dart 或无法自动选择。本步给可信 server 定义
  增加可选 `manifest_files`，不新增语言分支或命令来源。
- 配置：`LanguageServerSpec.manifestFiles` 默认 const []；`SLH_LSP_SERVERS`
  server allowlist 加入 `manifest_files`，若提供必须为 1–16 个字符串数组；每项
  trim 非空≤240、无控制字符、拒绝绝对路径/盘符/空段/`.`/`..`（`\` 归一）；
  跨全部自定义 server 以 lower-case 去重；坏类型/空数组/非法路径/重复
  fail-closed。现有 server 无此字段时行为不变，总 64KiB 与未知字段规则不变。
- 选择：`LanguageServerRegistry.servers` 暴露不可变优先级表；`_detectManifestServer`
  先 fail-closed 校验配置，再按 registry 顺序检查自定义 server 的 marker 文件
  是否存在（只 `File.existsSync`，不读取内容）；存在但 executable 不可用时返回
  明确错误；找到后返回该 server、marker 名与首个扩展供既有 seed 逻辑。没有
  marker 命中时继续原 pubspec→Go→Rust→Python→TS→C/C++ 固定顺序；自定义
  marker 优先与自定义扩展名覆盖一致。
- 复用/安全：`code_workspace_symbols` 省略 path 与 `code_diagnostics`
  （目录/no paths）使用该选择进行既有 seed/有界扫描，显式 path/文件不变。
  不新增/修改工具 description、schema、prompt 资产或依赖（R1 +0）；不改变默认
  LSP 选择、写工具、权限、输出预算/哈希；marker 不提供命令，仅可信环境配置可设。
- 自动化证据（**291 测试**通过：domain43/contracts2/adapters194/UI29/app23；
  格式130、架构67、`flutter analyze` 无问题、Windows Release 构建通过）：
  `multi_language_lsp_test.dart` 增加 5 个非法 `manifest_files` 断言（非数组、
  空数组、`../Gemfile`、盘符绝对路径、跨 server `Gemfile`/`gemfile` 重复）与原
  有错误用例一起 fail-closed；新增 fake LSP 自动选择测试：工作区含 `Gemfile`
  与 `lib/example.fake`，可信 server `manifest_files:["Gemfile"]`；
  `code_workspace_symbols` 无 path 返回 FakeLang、`selection: auto: Gemfile`、
  `seed: lib/example.fake` 与 `FakeThing`；`code_diagnostics` 无 paths 自动扫描
  返回 FakeLang 的 FAKE_WARN/FAKE_ERROR、`paths: lib/example.fake` 与
  `server: FakeLang`；源文件字节不变、无 `.dart_tool`。
- 未验证/限制：未在真实 Ruby/Java/Elixir 等 server 上使用 manifest_files 自动
  选择（fake 覆盖协议/自动路径）；未测试嵌套目录 marker 的真实 server 场景，
  虽路径校验/存在性检查支持相对路径；未增加 UI 配置/自动安装/常驻服务。

### 4.107 LH-80 code_actions 只读 codeAction/resolve（2026-12-21）
- 问题/范围：LSP code action 可只带 `data` 并且需 `codeAction/resolve` 才给出
  edit/command；既有客户端未声明 resolve 能力且不解析此类结果，导致任意语言里
  延迟解析 server 的预览信息不全。本步只读补齐，不执行 command/不应用 edit。
- 实现：非 Dart initialize 的 `codeAction` 客户端能力增加 `dataSupport:true`、
  `resolveSupport:{properties:['edit','command']}`（保留 literal/isPreferred/
  disabled）；`readCodeActions(maxResolutions=20)` 收集原始 raw maps，解析初始
  actions；若 `codeActionProvider` 为 Map 且 `resolveProvider==true`，对
  command/edit/资源操作全空的 action 按返回顺序调只读 `codeAction/resolve`，最多
  `maxResolutions` 个（`code_actions` 工具传 `max_items`），结果必须是 Map，再经
  `LspCodeAction.fromJson` 严格 parse，否则抛
  `Unexpected codeAction/resolve result (not an object).`。无 resolveProvider 或
  action 已有内容不请求。
- 输出/安全：resolve 只让既有预览看到 edit 数/目标文件/资源操作/command id；
  arguments/data 仍不进入输出，不执行任何命令/不应用 edit，资源 ops 在 rename
  apply 前整体拒绝的防护仍有效。主要 R1：仅 `code_actions` description
  709→843 ASCII 字符（+134，约 33 token 本地粗估、非 provider tokenizer）；
  无新工具/schema/prompt/依赖/权限。
- 自动化证据（**292 测试**通过：domain43/contracts2/adapters195/UI29/app23；
  格式130、架构67、`flutter analyze` 无问题、Windows Release 构建通过）：
  `multi_language_lsp_test.dart` 新增 1 个 fake LSP 测试：server 声明
  `codeActionProvider:{resolveProvider:true}` 并返回未解析 `Resolved fix`（带
  data）；`code_actions` 输出 `- [quickfix] Resolved fix preferred=true edits=1
  files=example.fake command=fake.resolved.apply`，日志恰 1 次
  `codeActionResolve`，不泄漏 data/argument 值、源文件字节不变；无 resolveProvider
  配置不产生额外 resolve；`malformed_code_action_resolve` 返回数组时明确 error
  且文件不变。
- 未验证/限制：未在真实 Rust/Python/TS server 上找到/复验 unresolved code action
  （gopls 既有真实 actions 走 direct 路径）；未对超过预算的 unresolved action
  做部分标记/重试；未应用任何 action 或实现 resolve 结果的持久化。

### 4.108 LH-81 code_document_links 只读 documentLink/resolve（2026-12-21）
- 问题/范围：LSP DocumentLink 可只含 range+data，target/tooltip 需
  `documentLink/resolve` 才返回；既有 `code_document_links` 对
  `documentLinkProvider.resolveProvider` 的链接始终显示 `(none)`。本步只读补齐，
  不打开/抓取/读取 target。
- 实现：`readDocumentLinks(maxResolutions=50)` 保留 raw link maps；仅当
  `documentLinkProvider` 为 Map 且 `resolveProvider==true` 时，对 target 为 null
  的链接按序只读调用 `documentLink/resolve`（最多 maxResolutions，<=0 跳过），
  响应须为 Map 并重新经 `LspDocumentLink.fromJson` 严格校验，否则
  `Unexpected documentLink/resolve result (not an object).` fail-closed。已有
  target 或无 provider 不请求。`code_document_links` 传 `maxResolutions:maxItems`；
  header 改为 `targets are reported only; they are never opened or fetched.`。
- 输出/安全：resolve 只补 target/tooltip 元数据并继续作为不可信展示字符串
  （单行裁剪、总输出预算不变）；data 不输出，不访问 target，不发起网络/读取
  请求；无新工具/schema/权限/依赖。R1：仅 `code_document_links` description
  516→619 ASCII 字符（+103，约25 token 本地粗估、非 provider tokenizer）。
- 自动化证据（**293 测试**通过：domain43/contracts2/adapters196/UI29/app23；
  格式130、架构67、`flutter analyze` 无问题、Windows Release 构建通过）：
  `multi_language_lsp_test.dart` 新增 1 个 fake LSP 测试：初始无 target 的 link
  带 data；resolve 返回 target/tooltip 后输出 `range=3:1-3:4
  target=https://example.invalid/resolved-link tooltip=Resolved fake link`，
  data 不泄漏，日志恰一次 `documentLinkResolve`，源文件字节不变；无
  resolveProvider 配置保持 `target=(none)` 且不新增 resolve 请求；数组型 resolve
  响应明确 error 且文件不变。原有 gopls 3 链接、Dart、codeLens 测试保持通过。
- 未验证/限制：未在真实 server 找到返回 unresolved document link 的样本；不
  验证/访问任何 target URL；超过 max_items 的剩余 unresolved 链接不 resolve；
  无重试/并行请求；仅 Windows 10 本机。

### 4.109 LH-83 code_completion 只读 completionItem/resolve（2026-12-21）
- 问题/范围：LSP CompletionItem 可延迟返回 documentation/detail/
  additionalTextEdits，需 `completionItem/resolve`。旧客户端未声明 resolve 能力
  并丢弃这些字段；本步只读补齐，不应用任何补全/额外编辑、不写文件。
- 实现：非 Dart initialize `completionItem` 能力加入
  `resolveSupport.properties:[documentation,detail,additionalTextEdits]`；
  `LspCompletionItem` `fromJson` 严格解析 `documentation`（string 或
  MarkupContent.value，类型错误 fail-closed）与 `additionalTextEdits`（null/List，
  非 List fail-closed），保存文档文本与编辑数量，不保存编辑内容/data。
  `readCompletion(maxResolutions=20)` 在 `completionProvider` 为对象且
  `resolveProvider:true` 时，对前 maxResolutions 项按序只读调
  `completionItem/resolve`；结果必须为 Map，否则
  `Unexpected completionItem/resolve result (not an object).` fail-closed；
  <=0/无 provider 不请求。
- 输出/安全：`code_completion` 传 `maxResolutions:maxItems`；每项可追加
  `documentation=<单行裁剪≤300>` 与 `additional_edits=N`（仅存在时）；不输出
  data 或额外编辑 range/newText，不修改文件/`_observedHashes`，不改原字段。
  R1：`code_completion` description 537→722 ASCII 字符（+185，约46 token 本地
  粗估、非 provider tokenizer）；无新工具/schema/prompt/依赖。
- 自动化证据（**294 测试**通过：domain43/contracts2/adapters197/UI29/app23；
  格式130、架构67、`flutter analyze` 无问题、Windows Release 构建通过）：
  `multi_language_lsp_test.dart` 新增 1 个 fake LSP 测试：
  `resolve_completions:true` 时初始 item 带 data，resolve 返回 MarkupContent
  documentation 与 1 条 additionalTextEdits；输出包含
  `detail=resolved fake detail`、`documentation=**Resolved docs** More details`、
  `additional_edits=1`，不泄漏 data 或额外编辑文本（`auto import`），日志恰 1 次
  `completionItemResolve`，源文件不变；`resolve_completions:false` 保持原 detail
  且不请求 resolve；`malformed_completion_resolve` 数组响应明确 error 且文件
  不变。既有真实 gopls/clangd completion 测试保持通过。
- 未验证/限制：未在真实 server 上验证 resolved documentation/MarkupContent 的
  具体内容；不实现补全应用、额外编辑预览/应用、富文本文档渲染或超过 max_items
  的 resolve；仅 Windows 10 本机。

### 4.110 LH-84 只读 LCOV coverage_summary（2026-12-21）
- 范围：新增通用只读 LCOV（SF/DA/BRDA）解析器与 edit 工具面
  `coverage_summary(path,max_files)`，让模型能在许多语言工具链已产生报告后查看
  覆盖缺口；不运行测试或 coverage runner，不生成报告，不打开/读取 SF 引用文件，
  不写文件或改 `_observedHashes`，不新增依赖/prompt/权限。
- parser：`maxLcovReportBytes=2MiB`，最多5000显示文件；逐行处理 UTF-8 LCOV，
  SF 打开/合并记录；DA 行号≥1/hits≥0、BRDA 四字段/line≥1/taken=int≥0 或 `-`，
  在 SF 前出现 DA/BRDA、空报告、无 SF、字段/类型非法均明确 fail-closed；
  重复 DA/BRDA 取最大 hit；忽略 FN/FNDA/LF/LH/BRF/BRH 等元数据；SF 不访问，
  workspace 内绝对路径相对化，外部/`..` 路径脱敏 `basename [outside workspace]`。
- 工具：path canonicalize/containment；目录/缺失/越界/非 UTF-8/>2MiB 明确 error；
  输出报告 SHA-256、文件数、总行/分支 hit/found+百分比、最差行覆盖率优先文件
  摘要（`max_files`1..100 默认20）、每文件最多12个 uncovered 行号+`(+N more)`；
  截断提示、总输出≤12000。readonly 集合不暴露；edit 工具面只读 `readOnly=true`。
  R1：新 description 573 ASCII 字符（约143 token本地粗估、非 provider tokenizer）
  与 path/max_files schema；未改其他工具或 prompt 资产。
- 自动化证据（**296 测试**通过：domain43/contracts2/adapters199/UI29/app23；
  格式132、架构68、`flutter analyze` 无问题、Windows Release 构建通过）：
  新增 `coverage_summary_test.dart` 2 个测试：真实临时 LCOV 含重复 SF/DA/BRDA、
  `-` taken、workspace 外绝对 SF 与 workspace 内绝对 SF；后者归一为
  `lib/abs.dart`；输出 `files: 5`、`line coverage: 5/7 (71.4%)`、
  `branch coverage: 2/4 (50.0%)`、`generated.dart [outside workspace]`、
  `lib/a.dart ... uncovered_lines=2`、full 100%，`max_files=2` 截断并排序；
  报告字节不变、workspace 仅含报告文件、readonly 集合不暴露/编辑工具存在；
  另有路径缺失/不存在/目录/`../outside`、空/无 SF、DA 在 SF 前、DA 行号0、
  BRDA taken 非法、BRDA 缺字段、非 UTF-8、>2MiB 全部拒绝。
- 未验证/限制：未用真实 JS/Python/Ruby coverage runner 生成 LCOV 端到端验证；
  只覆盖 LCOV 文本的 line/branch，不支持 Cobertura/XML/HTML/Go raw profile、
  uncovered functions、diff coverage、阈值 gate 或报告合并；未证明覆盖率即测试
  正确性；未验证其他平台。

### 4.111 LH-85 coverage_summary 支持 Go coverprofile（2026-12-21）
- 范围/实现：新增 `coverage_go_profile.dart`，`coverage_summary` 按首非空行
  是否 `mode:` 识别 Go `go test -coverprofile` 文本；mode 仅
  `set`/`count`/`atomic`，逐块解析 `name.go:line.col,line.col numStmt count`，
  line/col≥1、endLine≥startLine（同线 endCol≥startCol）、numStmt≥1、count≥0；
  空/无块/非法 mode/畸形块/坏 bounds/statements/count fail-closed；同 range 去重、
  ≤5000文件；Go 文件路径仅展示，workspace 内绝对转相对、外部/`..` 脱敏
  `basename [outside workspace]`，不打开/不读取/不哈希源文件。
- 工具输出：`Go coverage summary (read-only; no tests or coverage command was
  run):`、report/报告 SHA-256、`format: go coverprofile (mode: ...)`、files、
  `statement coverage: hit/found (%)`、按最差 statement 覆盖率排序文件行
  `statements hit/found (pct)`、每文件≤8 `uncovered_blocks=startLine.startCol-endLine.endCol`
  （超出 `(+N more)`）；沿用 max_files1..100默认20/截断/总输出≤12000/报告≤2MiB/
  UTF-8/workspace containment；不运行 Go、不写文件/不改 `_observedHashes`。
  LCOV 分支与 Go statement 指标明确分开，不把 statement 冒充 line/branch。
  R1：`coverage_summary` description 573→698 ASCII字符（+125，约31 token本地
  粗估、非 provider tokenizer）；无新工具/schema/依赖/prompt。
- 自动化证据（**297 测试**通过：domain43/contracts2/adapters200/UI29/app23；
  格式133、架构69、`flutter analyze` 无问题、Windows Release 构建通过）：
  `coverage_summary_test.dart` 第二个测试追加 6 个非法 Go profile（非法 mode、
  无块、畸形块、startLine=0、endLine<startLine、负 count）；新增真实
  `go test -coverprofile=coverage.out ./...` 测试：临时 Go module（Add 有测试、
  Unused 未调用），断言 go test exit0、报告存在，工具输出 Go header、
  `format: go coverprofile (mode: set)`、files 1、statement coverage、calc.go、
  uncovered_blocks、非100%、≤12000；源文件和报告字节不变。原有 2 个 LCOV
  测试及 199 个 adapters 测试保持通过。
- 未验证/限制：Go 端到端只在本机 Windows 已安装 Go 的临时 module 运行一次，
  未验证其他 Go 版本/OS；仅 statement/block 摘要，不支持函数级/HTML/diff coverage/
  阈值 gate/报告合并；未执行/验证其他语言 coverage runner；C4 受控输入仍等待确认。

### 4.112 LH-86 coverage_summary 支持 Python coverage.py JSON（2026-12-21）
- 范围/实现：新增 `coverage_python_json.dart`，`coverage_summary` 首非空字符
  `{`/`[` 时按 JSON 解析（不做扩展名猜测）；JSON decode 错误包装
  `not valid JSON: ...`；顶层须 Map、`files` 须非空 Map（≤5000）、文件值须 Map
  且有 `summary` Map；`num_statements`/`covered_lines` 必填 int≥0 且
  covered≤num_statements，`num_branches`/`covered_branches` 可选（默认0，校验
  covered≤num），`missing_lines` 可选 List<int≥1> 去重排序；其余字段忽略。
  文件 key 仅展示，workspace 内绝对路径归一相对、外部/`..` 脱敏
  `basename [outside workspace]`，不打开/不读取/不哈希 Python 源文件。
- 输出：`Python coverage.py JSON summary (read-only; no tests or coverage
  command was run):`、report/报告 SHA-256、`format: coverage.py JSON`、files、
  `statement coverage: hit/found (%)`、`branch coverage: hit/found (%)`、按最差
  statement 覆盖率排序文件行 `statements hit/found (pct), branches hit/found (pct)`
  与最多 12 个 `uncovered_lines`（超出 `(+N more)`）；max_files1..100默认20/
  截断/summary/总输出≤12000/报告≤2MiB/UTF-8/workspace containment 不变。
  不运行 Python/coverage.py、不写文件/不改 `_observedHashes`；statement/branch
  不与 LCOV line/branch 或 Go statement 混称。R1：`coverage_summary`
  description 698→852 ASCII字符（+154，约39 token本地粗估、非 provider
  tokenizer）；无新工具/schema/依赖/prompt。
- 自动化证据（**298 测试**通过：domain43/contracts2/adapters201/UI29/app23；
  格式134、架构70、`flutter analyze` 无问题、Windows Release 构建通过）：
  `coverage_summary_test.dart` 非法输入测试追加 10 个 JSON 用例（not-json、
  顶层数组、files空/值非对象/缺summary、num_statements非int、covered_lines超
  num_statements、covered_branches超num_branches、missing_lines元素非int/负/
  非list）；新增真实 Python 测试（python/coverage.py 不可用则跳过；本机
  coverage.py 7.16.1 可用）：临时 calc.py（add/classify/unused 分支）与
  test_calc.py unittest；`python -m coverage run --branch --source=. -m unittest
  test_calc.py` 与 `python -m coverage json -o coverage.json` exit0；断言输出
  Python header、report/hash、format、files、statement/branch coverage、calc.py、
  statements、uncovered_lines、非100%、≤12000；源文件与报告字节不变。原有
  4 个测试（LCOV 2/Go 真实1/Python 真实1）均通过。
- 未验证/限制：Python 端到端只在本机 Windows + coverage.py 7.16.1 的临时
  module 运行一次；不验证其他 Python/coverage.py 版本/OS；仅 coverage.py JSON
  的 statement/branch 摘要与 missing_lines 样本，未支持 Istanbul/JS JSON、
  Cobertura/XML/HTML、函数级/HTML 报告、diff coverage、阈值或报告合并。
  C4 受控输入仍等待用户确认。

### 4.113 LH-87 coverage_summary 支持 Istanbul coverage-final.json（2026-12-21）
- 范围/实现：新增 `coverage_istanbul_json.dart`；JSON decode 后若顶层不是
  coverage.py `files` map、且文件值含 `statementMap`/`branchMap`/`s`/`b` 之一，
  按 Istanbul `coverage-final.json` 解析。顶层非空且≤5000文件、key 非空字符串、
  文件值对象、`statementMap`/`s` 对象；每条语句 id 字符串、range start/end
  对象、start.line≥1、end.line≥start.line、`s[id]` int≥0；`branchMap`/`b` 必须
  成对为 Map，每个 branchMap id 的 b[id] List<int≥0>；缺失/畸形 fail-closed。
  忽略 path/fnMap/f/all 等本摘要不需要字段。
- 行/分支算法：语句整数行区间分别与 hit>0 语句区间取并集（相邻也合并），
  并集长度分别为 linesFound/linesHit；`_uncoveredLineSample` 用区间差集取前 12
  行，避免按恶意超大行号展开。分支 found=各 b 数组 arm 总数、hit=count>0 arms。
  路径仅作展示，workspace 内绝对相对化、外部/`..` 脱敏
  `basename [outside workspace]`，不打开/不读取/不哈希 JS/TS 源文件。
- 输出/安全：`Istanbul coverage JSON summary (read-only; no tests or coverage
  command was run):`、report/报告 SHA-256、`format: istanbul JSON`、files、总
  `line coverage` 与 `branch coverage`、最差 line 覆盖率优先文件行（lines/branches
  hit/found %）+≤12 `uncovered_lines`；沿用 max_files1..100默认20/截断/≤12000/
  报告≤2MiB/UTF-8/workspace containment；不运行 Jest/nyc/Vitest 或 Node coverage、
  不写文件/不改 `_observedHashes`。非法 JSON 语法统一
  `Invalid JSON coverage report: not valid JSON...`；Istanbul 结构错误
  `Invalid Istanbul coverage JSON report: ...`。R1：description 852→1045 ASCII
  字符（+193，约48 token本地粗估、非 provider tokenizer）；无新工具/schema/依赖。
- 自动化证据（**299 测试**通过：domain43/contracts2/adapters202/UI29/app23；
  格式135、架构71、`flutter analyze` 无问题、Windows Release 构建通过）：
  `coverage_summary_test.dart` 新增 1 个 Istanbul 测试：jsonEncode 多文件 fixture
  （lib/good.js、lib/partial.js、/outside/generated.js）含 statementMap/s 与
  branchMap/b；断言 header、report/hash、format、files 3、line 6/10 (60.0%)、
  branch 1/4 (25.0%)、good `lines 2/5 (40.0%), branches 1/2 (50.0%);
  uncovered_lines=2,3,4`、partial `lines 3/4 (75.0%), branches 0/2 (0.0%);
  uncovered_lines=14`、generated.js outside 100.0%、≤12000、报告字节不变；9 个
  非法 Istanbul 结构（statementMap/s 非对象、start 非对象、start 缺 line、
  end.line<start.line、负 hit、b 非对象、branch counts 缺失、负 branch count）
  全部明确失败；原有 LCOV/Go 真实/Python 真实共4个测试保持通过。
- 未验证/限制：未用真实 Jest/nyc/Vitest 或其他工具生成 coverage-final.json，
  仅使用与真实格式一致的 JSON fixture；未验证其他版本/字段差异；不实现函数覆盖
  (`f`/`fnMap`)、V8 raw coverage、Istanbul HTML/summary JSON、Cobertura/XML、
  diff coverage/阈值 gate/报告合并；不证明覆盖率即测试正确性；C4 仍等待确认。
- 复现说明：LH-87 验证中一次 `dart test -r compact` 全套出现一次瞬时失败（tail
  仅保留 chain-stack-traces 提示，未捕获具体用例）；随后 `dart test -r expanded`
  202 个适配器测试通过、再次 `dart test -r compact` 202 通过，UI/app 测试与
  Windows Release 构建也通过。根因未定位；这是一次失败后重跑通过的记录，不把它
  写成“零 flake”保证。

### 4.114 LH-88 coverage_summary UTF-8 BOM 修复（2026-12-21）
- 问题/根因：带 UTF-8 BOM（U+FEFF）的 coverage 报告中，`coverageSummary` 的
  `firstNonEmpty` 以 BOM 开头导致 Go `mode:`/JSON `{`/`[` 分派失败；JSON
  `jsonDecode(text)` 也不接受前导 BOM。LCOV parser 自己剥 BOM 但其它格式不完整。
- 修复：`utf8.decode(bytes)` 结果先存入 `decodedText`；仅当
  `decodedText.startsWith('\ufeff')` 时取 `substring(1)` 为共享 `text`；后续
  `firstNonEmpty` 分派、Go parser、Python/Istanbul JSON parser、LCOV parser 全部
  使用已剥一个前导 BOM 的文本。其余校验（≤2MiB、UTF-8 严格解码、路径/输出/
  区间/字段校验）不变；报告 SHA-256 仍用原始 `bytes`。description/schema/依赖
  不变（R1 +0）；不新增工具/文件/权限。
- 自动化证据（**300 测试**通过：domain43/contracts2/adapters203/UI29/app23；
  格式135、架构71、`flutter analyze` 无问题、Windows Release 构建通过）：
  `coverage_summary_test.dart` 新增 1 个测试
  `coverage_summary accepts UTF-8 BOM on every supported report format`：
  对 LCOV、Go coverprofile、coverage.py JSON、Istanbul JSON 四份临时报告各前置
  单个 `\ufeff`，断言 `isError=false` 且对应 header 出现，报告原始 bytes 不变；
  原 6 个 coverage 测试保持通过。
- 未验证/限制：只支持单个 UTF-8 BOM；UTF-16/UTF-32 BOM、多个 BOM、正文中间
  BOM 仍按非法格式拒绝；未改变真实 Go/coverage.py 生成行为（BOM 是手工前置到
  格式文本的 fixture）；未验证其他平台；C4 受控输入仍等待确认。

### 4.115 LH-89 code_workspace_symbols opt-in all_languages（2026-12-21）
- 范围/实现：`code_workspace_symbols` schema 新增 bool `all_languages`（默认
  false）；`true` 时与 `path` 互斥，非 bool 明确 error。新增
  `_codeWorkspaceSymbolsAllLanguages`：`_throwIfLanguageServerConfigInvalid`；
  `_walk('.')` 扫描现有源文件，对每个有匹配文件的可信 server（通过
  `_languageServers.serverForFile`）取首个 seed（按 server.id 去重），按
  displayName 再 id 排序；对每组顺序调用既有 `code_workspace_symbols`
  （`path=seed`、`max_items=剩余预算`、`timeout_ms=剩余预算`、内部
  `_max_output_chars`），保留原 LSP barrier/workspace/symbol/能力门/路径哈希。
  未改单-server 路由、manifest 自动选择、默认 false 行为或其它 schema 字段。
- 预算/输出：共享总 max_items 1..100、timeout_ms 1000..60000、输出≤12000；
  剩余 timeout <1000ms 明确超时失败；item/output 预算耗尽输出 Truncated 并停止
  后续组；多语言 header/query/groups(displayName+seed) + 每组 `--- ... ---` +
  既有单组结果 + Summary（总 shown/已运行组数/总组数）。单-server 仅新增内部
  可选 `_max_output_chars` 用于分组预算（非 schema；默认12000，400..12000）。
  不写文件、不执行项目代码、不并发启动 server、不跨调用保持进程。
- R1/成本：description 824→1019 ASCII字符（+195，约49 token本地粗估、非
  provider tokenizer）与 1 个 bool schema 属性；无新工具/依赖/prompt。
- 自动化证据（**301 测试**通过：domain43/contracts2/adapters204/UI29/app23；
  格式135、架构71、`flutter analyze` 无问题、Windows Release 构建通过）：
  `multi_language_lsp_test.dart` 新增 1 个测试：两个可信 fake server（FakeA
  `.fake` + a.fake、FakeB `.other` + b.other，同一 fake LSP 脚本）；
  `all_languages:true` 返回多语言 header、`all_languages: 2 server group(s), one
  session per group`、groups/seed headers、FakeA/FakeB workspace searches、
  path=a.fake/b.other、`Summary: 2 shown across 2 of 2 server group(s)
  (max_items 20).`；`max_items:1` 只运行 FakeA、含 Truncated 与 Summary 1/1of2；
  path 与 all_languages 同用/非 bool 参数均 error。旧单-server 测试保持。
- 未验证/限制：仅双 fake server 验证分组/预算/参数面，未在真实 Dart+Go/Rust
  多语言仓库验证符号完整性；每 server 仅取一个 seed，不保证覆盖所有 package；
  server 缺 workspaceSymbolProvider/不可用仍按单组 fail-closed；不做并发/跨组
  去重/分页/函数级查询；C4 受控输入仍等待确认。

### 4.116 LH-90 run_check flaky retry evidence（2026-12-21）
- 范围/实现：`run_check` 正常最终路径（非 background handoff）新增派生
  `final flaky = passed && attempts.length > 1;`；正常完成 evidence JSON 新增
  布尔 `flaky`（单次 PASS/FAIL=false，重试后 PASS=true）；background 分支保持
  原样，不写虚假的 false/true。仅 `flaky` 为 true 时 human 输出在 attempts 行后
  追加 `flaky: true (passed on attempt N after N-1 failing attempt(s);
  per-attempt evidence retained)`。不改 attempts 1..2 循环/退出码/test_summary/
  日志文件/失败提示/超时/background。
- R1：`run_check` description 926→1028 ASCII字符（+102，约26 token本地粗估、
  非 provider tokenizer）说明 evidence 标记与输出；无新工具/schema/依赖/prompt。
  收益：直接识别“先失败、重试后通过”的 flaky 结果，不把它当一次直接通过，同时
  保留 per-attempt 日志/摘要；不把一次重试成功当跨运行稳定性统计。
- 自动化证据（**301 测试**通过：domain43/contracts2/adapters204/UI29/app23；
  格式135、架构71、`flutter analyze` 无问题、Windows Release 构建通过）：
  既有真实 flaky pytest retry 测试（第一次 marker/assert 失败、第二次通过）新增
  断言 human 输出包含 flaky 行、evidence `flaky == true`；既有真实 pass/fail
  evidence 测试分别断言 `flaky == false`；未新增/删除测试数量，全部旧断言保持。
- 未验证/限制：flaky 仅表示本次 attempts 重试后成功，不是 cross-run 概率/
  历史统计；background 未完成状态不标记；未验证其他语言 runner（标记只依赖
  exit code/attempts，与 runner 无关）；不实现自动隔离/CI/coverage；C4 仍等待确认。

### 4.117 LH-91 all_languages 真实 Dart+Go 回归（2026-12-21）
- 范围：仅新增真实 LSP 测试，不改生产实现、工具 schema/description、R1（+0）/
  依赖/权限；补强 LH-89 `all_languages` 的 fake-only 证据。
- 测试：`multi_language_lsp_test.dart` 新增
  `code_workspace_symbols all_languages uses real Dart and Go servers`：
  gopls/dart 不可用则跳过（本机可用）；临时目录创建 `go.mod`、`main.go`
  （type Widget / Widget.Greet / main）与 `lib/app.dart`（class WidgetDart）；
  调用 `code_workspace_symbols {'query':'Widget','all_languages':true}` 默认预算；
  断言 isError=false、多语言 header、`all_languages: 2 server group(s), one
  session per group`、`groups: Dart (lib/app.dart), Go (main.go)`、
  `--- Dart (seed lib/app.dart) ---`、`--- Go (seed main.go) ---`、
  `Dart workspace symbol search`、`Go workspace symbol search`、`WidgetDart`、
  `Widget`、`Summary:` 且输出≤12000。真实两组测试本次约2s通过；旧 fake
  分组/预算/参数测试保持。
- 全量门禁：**302 测试**通过（domain43/contracts2/adapters205/UI29/app23；
  格式135、架构71、`flutter analyze` 无问题、Windows Release 构建通过）；
  无新依赖。
- 未验证/限制：仅本机 Windows 的 gopls 与 Dart SDK、一个小 fixture；未验证
  Rust/Python/TS/自定义 server 组合、全 package/seed 覆盖、并发/超时/大仓库
  性能；假测试负责 budgets/错误参数，真实测试负责正常路径；C4 受控输入仍等待确认。

### 4.118 LH-92 coverage_summary 报告上限 8 MiB（2026-12-21）
- 范围：将 `coverage_summary` 共享单文件硬上限由 2 MiB 提高到 8 MiB；旧上限对
  真实 Istanbul coverage-final.json/大仓库报告偏小。共享常量为
  `coverage_lcov.dart` 的 `maxCoverageReportBytes=8*1024*1024`（原
  `maxLcovReportBytes=2MiB`），`coverageSummary` 的声明长度和实际读取长度两处
  校验使用它，description `>2 MiB`→`>8 MiB`（同长度，R1 +0）。其它校验不变：
  workspace canonical/containment、UTF-8 严格解码、单个前导 BOM、各 parser
  字段/区间/≤5000文件、max_files 1..100默认20、输出≤12000、报告 SHA-256 原
  bytes、只读/不打开引用源文件/不运行测试或 coverage 工具。
- 自动化证据（**302 测试**通过：domain43/contracts2/adapters205/UI29/app23；
  格式135、架构71、`flutter analyze` 无问题、Windows Release 构建通过）：
  `coverage_summary_test.dart` 首个测试追加 `coverage/large.info`：
  `VER:` + 2 MiB+100 个 `x` 的忽略行 + `SF:lib/big.dart` + DA1 hits1 + DA2 hits0
  + end；文件 >2MiB 且 <8MiB，断言 `isError=false`、`files: 1`、
  `line coverage: 1/2 (50.0%)`；既有超限用例改为 `'x' * (8MiB+1)` 仍报
  too large；全部 6 个 coverage 测试通过（真实 Go/Python/BOM/Istanbul 等保持）。
- 未验证/限制：未用真实 >2MiB 的 Istanbul/coverage.py/Go 报告验证（大 LCOV 为
  手工构造的有效 fixture，覆盖共享读取/大小路径）；不做流式/更大报告；未测
  内存峰值/其他平台；C4 受控输入仍等待确认。

### 4.119 LH-93 coverage_summary 支持 Cobertura XML（2026-12-21）
- 范围/实现：新增 `coverage_cobertura_xml.dart`，`coverageSummary` 对首个非空
  字符 `<` 的文本按 Cobertura XML 解析，错误前缀
  `Invalid Cobertura XML report:`。手写受限 XML 扫描（无 xml 依赖）：
  允许 XML declaration/注释/CDATA；拒绝其他 `<!`（含 DOCTYPE/ENTITY）、
  未知/畸形实体、重复属性、标签错配/未闭合、嵌套>64、未加引号属性及属性内 `<`；
  正规实体 `&amp; &lt; &gt; &quot; &apos;` 与数字引用解码。仅提取
  `<class filename>` 下 `<line number hits [condition-coverage="P% (hit/found)"]>`：
  filename 非空、number int≥1、hits int≥0、condition hit/found int 且 0≤hit≤found；
  行 hits 取最大合并、branch 按 (file,line) 取最大 tuple；未覆盖行排序；
  `<line>` 必须在 class 内；需 `<coverage>` 根与至少一个 class；其他元素忽略
  但需平衡。路径仅展示标签（workspace 内绝对相对化、外部/`..` 脱敏），不打开
  引用源文件。
- 输出：`Cobertura XML coverage summary (read-only; no tests or coverage
  command was run):`、report/报告 SHA-256、`format: cobertura XML`、files、
  `line coverage`（hits>0行/行总数）、`branch coverage`（condition hit/found 累加）、
  最差 line 优先文件行（lines/branches hit/found%)+≤12 `uncovered_lines`；
  沿用 ≤8MiB/UTF-8/单 BOM/workspace containment/max_files1..100默认20/
  Truncated/Summary/≤12000。不执行覆盖率工具、不写文件/不改 `_observedHashes`；
  不解析根级 line-rate/branch-rate 或方法/类级覆盖。R1：description 1045→1214
  ASCII字符（+169，约42 token本地粗估、非 provider tokenizer）；无新工具/
  schema 属性/依赖/prompt。
- 自动化证据（**302 测试**通过：domain43/contracts2/adapters205/UI29/app23；
  格式136、架构72、`flutter analyze` 无问题、Windows Release 构建通过）：
  既有真实 Python coverage.py 测试扩展/改名 `... real coverage.py JSON and
  Cobertura XML reports`：运行 `python -m coverage xml -o coverage.xml`（7.16.1）
  后断言 Cobertura header/report/hash/format/files/line & branch coverage/
  calc.py/lines/uncovered_lines/非100%/≤12000，源文件与 XML bytes 不变；
  非法输入测试追加 11 个 XML 用例（空class、缺filename、number0、负hits、畸形
  condition、hit>found、line class外、DOCTYPE、非coverage root、错配标签、未知
  实体）均明确 fail-closed，并验证 `filename="lib/a&amp;b.py"` 成功且显示
  `lib/a&b.py`、line1/1 (100.0%)。既有 LCOV/Go/Python JSON/Istanbul/BOM 测试保持。
- 未验证/限制：仅真实 Python coverage.py XML，未验证 Java/.NET/Ruby Cobertura
  输出、版本/命名空间/无 condition-coverage 变体；无通用 XML schema 校验/外部
  实体；不解析根级比率或源码；未测内存峰值/其他平台；C4 仍等待确认。

### 4.120 LH-94 Cobertura XML 边界/BOM 回归（2026-12-21）
- 范围：只新增测试断言，不改生产代码/描述/R1/schema/依赖。补齐 LH-93 的声明
  覆盖缺口：README 称五种格式兼容 BOM，而 BOM 测试此前只含 LCOV/Go/Python/
  Istanbul 四种。
- 测试扩展：`coverage_summary accepts UTF-8 BOM on every supported report format`
  的 cases 追加第5种 `coverage.xml`（前置 `\ufeff` 的有效 XML：coverage/class
  filename=a.py/line1 hits1），断言 isError=false、Cobertura header、报告 bytes
  不变；原4种 cases 保持。既有非法输入测试追加合法 XML 边界：无 DOCTYPE、单引号
  XML declaration、注释内伪 coverage/class、PI 伪 data、`<line hits='1'
  number='1'/>`（逆序属性/单引号）与 `<line number='2' hits='0'
  condition-coverage='50% (0/2)'/>`；断言成功、files1、`- lib/a.py: lines 1/2
  (50.0%), branches 0/2 (0.0%); uncovered_lines=2`。未新增/删除测试数量。
- 自动化证据（**302 测试**通过：domain43/contracts2/adapters205/UI29/app23；
  格式136、架构72、`flutter analyze` 无问题、Windows Release 构建通过）：
  `dart test test/code/coverage_summary_test.dart -r expanded` 6个测试全过
  （含真实 Go/coverage.py JSON+Cobertura XML/BOM/畸形输入）；全量套件通过。
- 未验证/限制：仅合成合法边界/真实 Python coverage XML；未验证其他 Cobertura
  实现或通用 XML 合法性；CDATA 内容仍跳过不解析标签；C4 仍等待确认。

### 4.121 LH-95 逐调用审批 seam 与 browser_interact 切片 A（2026-12-21）
- 授权：用户明确回复 `选C，AB都做。全部授权。继续自动执行实现目标`；ADR 0010
  改为已接受，Q2 UI+CLI 逐调用审批与 Q3 浏览器限额沿用；A 由本轮 LH-95 交付，
  B（Windows UIA，`desktop_interact`）在 LH-96 继续。本轮不宣称 C4 全部完成。
- 逐调用审批 seam：新 domain `packages/slh_domain/lib/src/input/input_approval.dart`
  (`SlhInputApprovalRequest`/`SlhInputApprovalDecision`/`SlhInputApprovalHandler`/
  `SlhInputApprovalBroker`). Broker 只允许一个活动 handler 与一个活动 request；
  `no_approval_surface`/`cancelled`/`approval_in_progress`/`approval_failed`/
  `broker_disposed` 均结构化拒绝；handler 抛错/空拒绝原因被归一拒绝；一次
  request 只对应一次决定，不缓存/不重用于后续调用。handler 由 UI/CLI 在流
  期间安装；模型、页面、工具输出不能安装。
- `createControlledInputTools` 与 `browser_interact`：
  - 显式 gate `SLH_CODE_MODE=edit` + `SLH_OBSERVE=1` +
    `SLH_BROWSER_INTERACT=1`；gate 关闭不创建 broker/不注入 schema/不加 v11
    指引（旧 v6/v10 字节不变）。gate 开启 app bootstrap 创建 broker、注入工具
    并 pin `code_workspace.v11`（v10 + 841 chars 指引，stable 3566→4407）。
  - 输入仅 http(s) URL + 1..8 actions；click 通过固定 DOM 几何查询后左键中心
    (`Input.dispatchMouseEvent`)，fill 通过 DOM.focus + 内部固定 Ctrl+A +
    `Input.insertText`（text 非空≤2000/no NUL；仅可编辑且非 disabled/readOnly；
    password type/敏感命名/placeholder/autocomplete 拒绝），press 仅 Enter/
    Tab/Escape；未知字段/类型/键/长度/零动作/超过8个在审批前拒绝。
  - 先 `await broker.request` 并生成 target URL + 脱敏动作摘要；拒绝/取消/无
    surface 不启动浏览器、不发 HTTP 请求。批准后临时独立 headless profile/
    进程，Page.navigate 显式 URL，load≤12s，尝试 setDownloadBehavior deny
    （仅额外硬化）；每个动作后检查同 origin，跨域立即返回错误并停止剩余
    动作；总 timeout 1000..30000 默认20000 覆盖启动；完成/拒绝后/超时/异常
    finally 关闭 CDP/socket、kill 浏览器、清 profile。输出 final URL/title、
    actions 计数与 ≤120 AX outline（≤12000、untrusted），无截图/不写 workspace/
    不打开源文件；不执行模型提供 JavaScript；不承诺页面自身脚本无网络副作用。
  - schema description 831 ASCII chars（约208 token 本地粗估、非 provider
    tokenizer），readOnly=false、maxOutputChars 12000；gateway tool detail 对
    browser_interact actions[].text 与 desktop_interact value 统一脱敏
    `<redacted: N chars>`（desktop 为 LH-96 预留），其他工具 detail 不变。
- UI 审批面：`ChatConnection.inputApprovalBroker`；`ChatState.pendingInputApproval`；
  `ChatController.send` 仅在流期间安装 handler，发 request 后设置状态等待；
  `respondInputApproval(true/false)` 只结算当前请求；取消/异常/流结束
  `cancelled`/`stream_ended` 清 panel+handler。`ConversationPane` inline panel
  （key `input-approval-panel`）显示工具/目标/已脱敏动作；按钮
  `input-approval-approve`/`input-approval-deny`。它不是系统级模态/沙箱。
- CLI 审批面：`buildCliCodeSession(..., browserInteract, hasInteractiveApproval)`
  仅在 edit+observe+gate+交互终端 (prompt==null && stdin.hasTerminal) 创建
  broker/工具/v11；非交互/单条 prompt 无工具。`_ChatSession.ask` 安装 handler，
  `promptCliInputApproval` 将摘要写 stderr，只接受 trim 后 `y/Y/yes/批准/同意`；
  其他行/EOF/取消拒绝；`_interactive` 共用 stdin.readLineSync 先读消息后读批准
  行；help 增 `SLH_BROWSER_INTERACT=1` 说明。
- 自动化证据（全量 **315 测试**通过：domain45/contracts2/adapters210/UI33/
  app25；format141、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  - domain +2：broker 单次/无 surface/取消/重叠/异常/dispose。
  - adapters +5：`controlled_input_tools_test.dart` 4 个：真实 Chrome/Edge
    本地页 click #inc + fill #name=Ada Lovelace + Tab + click #save，title
    “Ada Lovelace”、AX 含 saved Ada Lovelace、4/4 actions、handler 只一次、
    approval actions 为脱敏 `<redacted: 12 chars>`且无原文、零 workspace 写入；
    拒绝/no surface 时 HTTP 请求数保持0；8 类非法/敏感计划 approvals=0；
    跨域链接点击后停止剩余动作并报错；gateway +1 detail 脱敏测试。
  - UI +4：controller 批准等待/拒绝/取消清 panel/handler；widget panel 显示
    摘要并实际点批准/拒绝，gateway 收到对应决定。
  - app +2 新 +2 扩展：CLI prompt y/Y/yes/批准/同意批准、其他/EOF/取消拒绝；
    CLI gate：无审批面/无明显 observe 不暴露，gate+交互终端暴露并 v11；
    app bootstrap 同样 gate/v11/broker，gate 关闭 v6/v10。
  - R1：gate 开启时 browser_interact description 831 chars（约208 token 本地
    粗估）+ v11 stable 前缀 +841 chars（约211 token 本地粗估），合计约419 token
    本地粗估、非 provider tokenizer；默认 gate 关闭时零新增工具/描述/指引。
    无新依赖/存储/权限/插件；旧工具与只读测试保持。
- 未验证/限制：本轮验证真实本机 Windows headless Chrome/Edge、本地 HTTP 页面、
  UI/CLI 审批控制流，不是完整真实模型质量 A/B；未验证 macOS/Linux 浏览器；
  密码/敏感字段仅按 selector/属性与 DOM 提示拒绝，不是系统级防护；页面脚本
  自身网络副作用、下载策略/内容与无截图未覆盖；没有 HTTP 拦截，跨域动作可能
 先触发导航后发现并停剩余动作；Windows UIA 输入 B 未实现，LH-96 继续。

### 4.122 LH-96 Windows UIA desktop_interact 切片 B（2026-12-21）
- 授权/复用：ADR 0010 已接受 C（AB 都做）；本轮在 LH-95 的
  `SlhInputApprovalBroker`、UI panel、CLI prompt 与 v11 prompt 上新增
  `desktop_interact`，无新审批面/依赖/存储/插件。仅
  `SLH_CODE_MODE=edit` + `SLH_OBSERVE=1` + `SLH_DESKTOP_INTERACT=1` + 有效
  `SLH_DESKTOP_ALLOWLIST` 时由 bootstrap/CLI 注入；否则 broker 不会因 desktop
  创建，工具/schema/v11 不暴露。allowlist 解析：逗号分隔进程名，trim/小写/
  去重，每项 `^[A-Za-z0-9][A-Za-z0-9._-]{0,119}$`、≤64项；任何空/坏项/路径/
  超长使整个集合为空。
- 工具：`createControlledInputTools(desktopInteract,desktopProcessAllowlist)`；
  schema `hwnd`、`action: invoke|set_value`、可选至少一个精确 selector
  `automation_id`/`name`/`class_name`/`control_type`（≤200 单行 no NUL/CR/LF）、
  `value`（set_value 字符串 0..2000 no NUL；invoke 不接受 value）；未知/错误
  输入在审批前拒绝。显式 hwnd 必须当前可见 top-level；`listWin32Windows`
  processName 必须小写命中 allowlist；否则错误且零审批。preflight 使用
  临时 isolate `findWin32UiaTargets`：Control View depth≤10/nodes≤500、最多2
  匹配；全部 selector AND（control_type 大小写不敏感），必须恰好一个且
  `truncated=false`；目标 enabled 且非 offscreen；set_value 另要求
  `CurrentIsPassword=false`。歧义/缺失/截断/disabled/offscreen/password 均
  审批前拒绝。
- 平台 FFI（`win32_desktop.dart`，ADR 0007 窄层）：新增 Win32UiaTarget/
  Win32UiaLookup/findWin32UiaTargets/performWin32UiaAction + `_Win32UiaSession`
  COM 生命周期。仅调用 `IUIAutomationElement.GetCurrentPattern` slot16，
  `UIA_InvokePatternId=10000`（IID fb377fbe-8ea6-46d5-9c73-6499642d3059）
  的 `InvokePattern.Invoke` 或 `UIA_ValuePatternId=10002`（IID
  a94cd8b1-0844-4cd6-9d2d-640537ab39e9）的 `ValuePattern.SetValue(BSTR)`；
  set_value 先读 `CurrentIsReadOnly`（slot5）拒绝只读，使用
  `SysAllocString`/`finally SysFreeString`。不做原始键鼠/坐标/焦点/激活/脚本/
  重试；COM pattern/子元素/walker/root/automation 均在 finally Release/
  CoUninitialize；动作在临时 isolate 中 20s timeout 后 kill，超时输出诚实标注
  “可能已改变、需只读验证”。平台层只暴露纯 Dart 数据，无 COM 指针泄漏。
- 审批/脱敏/输出：builder 产生新的单次 `SlhInputApprovalRequest`，
  target=`hwnd · processName · title`，actions 含 action、selector、
  matched target type/name/id/class、`value=<redacted: N chars>` 与语义边界说明；
  denied/no surface/cancel 零动作。批准后再次检查 hwnd 可见且 process/title
  一致，再执行平台动作；返回只含 action/target/UIA success 提示与
  “用只读观察确认真实状态”，永不回显 value 原文；gateway detail 的 value 已
  在 LH-95 统一脱敏。description 951 ASCII字符（约238 token 本地粗估、非
  provider tokenizer），只在有效 desktop gate 注入；readOnly=false、
  maxOutputChars12000。
- 自动化证据（**319 测试**通过：domain45/contracts2/adapters214/UI33/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  - 新 `desktop_input_tools_test.dart` 4 tests + `win32_input_probe_window.dart`
    临时 Win32 探针窗口（WndProc subclass记录真实控件事件）；allowlist 合法/
    畸形 fail-closed；参数/非窗口审批前零批准；真实 UIA `Invoke` 标准 BUTTON
    后 STATIC 状态 UIA 名称=`Invoked 1`；真实 `ValuePattern.SetValue` EDIT
    后 EN_CHANGE 状态=`Edit=UIA hello`；request/结果 value 为
    `<redacted: 9 chars>`且无原文；拒绝后无 `Invoked 1`（零状态）；错误
    allowlist 不触发审批；control_type=Button 有2按钮时 found2、无匹配 found0，
    均未审批；app bootstrap/CLI gate 扩展断言（desktop 无 allowlist 不暴露；
    有效 allowlist→v11/broker/desktop_interact；仅 desktop 不暴露 browser）。
  - 真实 UIA 标准 Win32 BUTTON/EDIT 验证通过；测试进程/窗口均临时创建并清理。
- 观察/限制：首次紧凑全量 adapters 运行出现一次 transient failure（未捕获完整
  失败上下文），随后 `-r expanded` 与 compact 全量 adapters 均 214 通过；不宣称
  零 flake。未用 Notepad/第三方真实应用验证；密码/只读/disabled/offscreen/
  自定义 provider 的真实控件路径未做成 fixture（代码 fail-closed，部分由
  参数/查询覆盖）；未测 UIA 阻塞超时真实场景/COM 释放压力；未做其他平台或
  真实 cloud/Qwen 自动调用质量 A/B，不把本轮当完整 C4 退出/OSWorld。

### 4.123 LH-97 browser_interact 验收边界加固（2026-12-21）
- 范围：仅测试/文档，不改生产代码/描述/schema/prompt/R1/依赖。沿用 ADR 0010
  的 C/AB 全部授权；补充浏览器切片“fill 替换、非法 selector、timeout 有界与
  清理”的真实验收证据。
- `controlled_input_tools_test.dart`：
  - `_controlledPage` 的 `#name` 初始 `value="old"`，并新增 `#hang` 按钮
    (`onclick="while(true){}"`)；既有真实 headless 测试 `click #inc + fill
    #name=Ada Lovelace + press Tab + click #save` 仍 title=`Ada Lovelace`、
    AX 文本 `saved Ada Lovelace`，证明 fill 的固定 Ctrl+A 真正替换旧值。
  - 新 `browser_interact rejects bad selectors and bounds a hung page`：
    非法 CSS `#bad[`（随后 press Tab）→ isError, `browser_interact failed` /
    `page evaluation raised an exception`、不含 completed；`#missing`→
    `selector matched no element`；`#hang` 页面在 `timeout_ms:1000` 点击后
    约1s返回 isError、`browser_interact timed out after 1000ms` / `temporary
    browser was closed`，stopwatch<8s（实际测试全文件约5s）；finally 清理
    CDP/进程/profile。
  - 跨域测试页改用最小专用 `Leave test`（单一 #leave 链接）避免新增控件布局
    影响点击坐标；仍断言 stopped after action 1/2、left approved origin、
    剩余未执行/不输出 final URL。拒绝/无审批/敏感计划既有测试保持。
- 自动化证据（**320 测试**通过：domain45/contracts2/adapters215/UI33/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  `dart test test/code/controlled_input_tools_test.dart -r expanded` 5 tests
  全过（原4 + 新1）；无新依赖/新文件计数（仅既有测试文件修改）。
- 未验证/限制：仅本机 Windows Chrome/Edge 的 `while(true)` 页面主线程阻塞
  超时；不覆盖所有 CDP/浏览器挂死、进程 kill 失败/磁盘锁 profile；仍无
  macOS/Linux/真实模型质量 A/B；desktop_interact 真实密码/只读/disabled 控件
  fixture 仍未补；完整 CUA/跨平台与后续工程深化待继续。

### 4.124 LH-98 desktop_interact 敏感/只读/禁用控件真实测试（2026-12-21）
- 范围：仅测试/文档，不改生产代码/描述/schema/prompt/R1/依赖。补强 LH-96
  留下的真实控件 fail-closed 缺口。
- 探针 `win32_input_probe_window.dart`：窗口高 320→390；`_child` 可选
  `extraStyle`；新增标准 Win32 password EDIT（text `pw-secret`，id105，
  `ES_PASSWORD=0x20`）、read-only EDIT（text `locked`，id106，
  `ES_READONLY=0x0800`）、disabled BUTTON `Disabled action`（id107，
  `WS_DISABLED=0x08000000`）；原正常 EDIT id102 不变。先前临时 UIA 树检查
  确认 Win32 标准控件 AutomationId 等于 control id，故现有 `set_value` 测试
  改用 `automation_id:'102'`。
- 新真实测试 `desktop_interact fails closed for password, read-only and
  disabled targets`：
  - password（automation_id105）set_value → `Password fields are refused`，
    approvals=0（preflight `isPassword` 在审批前拒绝）；
  - read-only（automation_id106）set_value → 审批1次，平台
    `performWin32UiaAction` 读 `CurrentIsReadOnly` 后返回
    `read-only; no action was performed`，SetValue未调用；
  - disabled BUTTON（name `Disabled action` + control_type Button）invoke →
    审批前 `disabled; no action was performed`，approvals仍1。
- 尝试 offscreen：窗口外子控件（y380、x-500）未被 Win32 UIA 稳定标为
  Offscreen，测试会实际成功而非拒绝，因此**移除该实验控件/断言，不计入真实
  offscreen 证据**；保留生产 `target.offscreen` fail-closed 与既有只读树
  offscreen 标志测试，不修改生产来迁就 fixture。
- 自动化证据（**321 测试**通过：domain45/contracts2/adapters216/UI33/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  `dart test test/code/desktop_input_tools_test.dart -r expanded` 5 tests
  全过（原4 + 新1）；原真实 Invoke/ValuePattern SetValue、拒绝/错 allowlist/
  found2/found0/app/CLI gate 测试保持；临时 debug print 已删除；无新文件计数
  变化/无新依赖。
- 未验证/限制：仅真实标准 Win32 EDIT/BUTTON password/readOnly/disabled；无稳定
  offscreen 真控件 fixture、无自定义 provider/第三方应用/UIA 阻塞超时/macOS/
  Linux/真实模型质量 A/B；完整 CUA/工程深化待续。

### 4.125 LH-99 UIA desktop_interact 节点预算真实有界修复（2026-12-21）
- 问题：`win32_desktop.dart` `_Win32UiaSession.lookup` 原实现只在
  `item.depth < maxDepth` 分支扣减 `maxNodes`；depth==maxDepth 的节点不扣减，
  可访问远超预算的叶节点并继续匹配，与 depth≤10/nodes≤500 的边界声明不符。
- 修复（生产代码，R1+0/无新 schema/prompt/依赖）：
  - 新增 `visited`，每弹出一个 UIA 元素（不区分深度）`visited++`；循环顶部
    `visited >= maxNodes` 则 `truncated=true; break`。
  - 收集子节点时 `childBudget = maxNodes - visited`，只保留预算内 child
    descriptors；超预算 child 仍先 `_treeWalkerChild(6, child, nextOut)` 取得
    next sibling，再 `_releaseObject(child)` 并设 truncated；预算内 children
    逆序压栈、不提前释放；栈残留仍 finally 释放（root 不重复）。
  - 开发观察：第一版修复在取 next sibling 前释放超预算 child，导致定向测试
    Windows isolate 崩溃（ExceptionCode=-1073741819，CRASH stack 指
    `_treeWalkerChild`/lookup）；改为先取 next 再释放后，5 个定向测试全过。
    如实记录该开发期崩溃，不宣称过程零崩溃。
- 测试：既有真实探针测试中新增平台断言：
  `findWin32UiaTargets(hwnd,name:'Disabled action',controlType:'Button',
  maxDepth:1,maxNodes:3)` → `truncated == true` 且 `matches.isEmpty`；原实现
  会遍历全部 depth1 子节点并错误匹配后部 Disabled action。其他真实
  Invoke/ValuePattern、敏感/只读/禁用、拒绝/allowlist/歧义/缺失断言保持。
- 自动化证据（**321 测试**通过：domain45/contracts2/adapters216/UI33/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  `dart test test/code/desktop_input_tools_test.dart -r expanded` 5 tests全过；
  不新增测试函数数量/无新依赖。
- 未验证/限制：仅探针 maxDepth1/maxNodes3；未统计实际 visited（用 matches
  为空间接证明预算生效），未做500+宽树压力测试/第三方 provider/offscreen/
  超时/其他平台/真实模型质量 A/B；完整 CUA/工程深化待续。

### 4.126 LH-100 browser_interact 最终输出填值脱敏（2026-12-21）
- 问题：LH-95/97 已保证 fill 原文不出现在审批/工具事件/错误文本，但成功结果
  的 final URL/title/AX outline 来自页面，页面可显示刚填入的文本（LH-97 测试
  曾断言 `title: Ada Lovelace`、`saved Ada Lovelace`），可能把输入原文返回
  模型/会话上下文，违反“不显示或记录输入文本到日志/证据”的边界。
- 修复（生产代码，R1+0/无新 schema/动作/审批/预算/prompt/依赖）：
  `_runApprovedBrowserInteract` 成功路径从本次 fill 动作构建敏感集合：原文、
  `Uri.encodeQueryComponent`、`Uri.encodeComponent`、query component 的 `%20`→`+`
  变体（去空/去重/长度降序）；组成单个 RegExp alternation（escape），对
  finalUrl、finalTitle、每个 AX outline name 单次 `replaceAll(...,'<redacted>')`
  （单 pass 防止短文本/标记被二次替换），再进行原有裁剪/输出≤12000。
- 测试：真实成功用例页面 title=`Ada Lovelace`、AX 文本=`saved Ada Lovelace`；
  新断言输出 `title: <redacted>`、`saved <redacted>`、不含原文 `Ada Lovelace`；
  actions4/4、单次审批摘要 `<redacted: 12 chars>`、无 workspace 写入保持；
  原有非法/缺失 selector、1s timeout、拒绝/无 surface/敏感计划/跨域测试保持。
- 自动化证据（**321 测试**通过：domain45/contracts2/adapters216/UI33/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  `dart test test/code/controlled_input_tools_test.dart -r expanded` 5 tests全过；
  无新测试函数/依赖。
- 未验证/限制：仅直接覆盖原文与常见 URL 编码形式，页面衍生/变形文本（hash、
  压缩、其他编码等）可能仍非匹配；短常见填值可能被过度脱敏，使 outline 信息
  减少（隐私优先）；未构造 URL query 编码变体真实 E2E（代码覆盖但测试只碰
  title/AX 原文）；无截图/其他平台/真实模型质量 A/B；完整 CUA/工程深化待续。

### 4.127 LH-101 同源 query 编码脱敏真实 E2E（2026-12-21）
- 范围：仅测试/文档，不改生产 redaction/动作/审批/描述/schema/prompt/依赖
  （R1+0）；补上 LH-100 明确未验证的 URL 查询编码变体真实浏览器路径。
- 测试：`controlled_input_tools_test.dart` 新 `_searchPage`（真实同源 GET 表单
  `#q` + `#go`，action `/search` method=get）及新真实 headless 测试
  `browser_interact redacts filled text from same-origin results URL and page`：
  - 本地 HttpServer 根返回表单；`/search` 记录
    `request.uri.queryParameters['q']`，返回 title `Results for <q>` 与
    `<p id="result">results for <q></p>`；
  - broker 批准；browser_interact：`fill #q=Ada Lovelace` + `click #go`；
  - 断言 isError=false、服务端收到解码后 `Ada Lovelace`（真实填写并提交，脱敏
    不阻断动作）、final URL `/search?q=<redacted>`、title
    `Results for <redacted>`、AX `results for <redacted>`、输出不含原文
    `Ada Lovelace`/`Ada+Lovelace`/`Ada%20Lovelace`、2/2 actions；
  - 原 fill 替换/bad selector/1s timeout/拒绝/无surface/敏感计划/跨域 5 tests保持。
- 自动化证据（**322 测试**通过：domain45/contracts2/adapters217/UI33/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  `dart test test/code/controlled_input_tools_test.dart -r expanded` 6 tests全过。
- 未验证/限制：仅 `Ada Lovelace` 的 `+`/`%20` 编码/同源 query 与页面反射；hash/
  压缩/其他编码/跨源 query/其他平台/真实模型质量 A/B 未覆盖；完整 CUA/工程
  深化待续。

### 4.128 LH-102 desktop_interact 最小化窗口显式拒绝（2026-12-21）
- 探索证据：为补 offscreen 真控件，尝试把探针窗口最小化（ShowWindow
  SW_MINIMIZE=6）并期待 UIA 子节点 CurrentIsOffscreen=true；真实测试却
  Invoke 成功（isError=false），说明最小化窗口的 UIA 元素在本机仍可报告
  offscreen=false 且可后台执行。仅靠 UIA offscreen 不能阻止对最小化窗口的
  盲操作；撤销“最小化=offscreen”错误假设，新增显式 guard。
- 修复（生产，R1+0/无新依赖/工具描述/schema/prompt）：
  - `win32_desktop.dart` 窄 FFI `_Win32DesktopApi` 增加 user32 `IsIconic`
    绑定；公开 `isWin32WindowMinimized(hwnd)`：无效/不存在 hwnd 返回 false
    （交既有顶层/可见性校验），否则返回 IsIconic != 0。
  - `observation_tools.dart` `_desktopInteract` 审批前在 isCurrentTopLevelWindow
    后拒绝最小化：`Window <hwnd> is minimized; restore it before requesting
    desktop_interact; no action was performed.`；批准后再验也拒绝
    `Approved window was minimized after approval; no action was performed.`
    （不恢复/激活/焦点/审批/UIA 查询/动作）。
- 测试：fixture `win32_input_probe_window.dart` 可选第二参数 `minimized`
  → ShowWindow 6；`_startInputProbe({bool minimized=false})` 传参。新真实测试
  `desktop_interact refuses minimized windows before approval`：allowlist
  包含探针进程、broker 记录 approvals；对最小化探针 invoke Probe invoke/Button
  → isError、含 `is minimized`/`no action was performed`、approvals=0；
  原真实 Invoke/ValuePattern、password/readOnly/disabled、拒绝/allowlist/budget
  保持。
- 自动化证据（**323 测试**通过：domain45/contracts2/adapters218/UI33/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  `dart test test/code/desktop_input_tools_test.dart -r expanded` 6 tests全过；
  无新依赖。
- 未验证/限制：真实测试只覆盖审批前最小化，批准后最小化的第二 guard 仅代码
  路径未做竞态真实测试；仍无稳定 offscreen 真控件/自定义 provider/第三方应用/
  UIA 阻塞超时/其他平台/真实模型质量 A/B；完整 CUA/工程深化待续。

### 4.129 LH-103 共享 bash 临时脚本并发碰撞修复（2026-12-21）
- 捕获失败原文（LH-102 compact 全量 adapters，约9s）：
  `test_failure_parser_test.dart: run_check records structured summaries from
  real pytest, Go, Cargo and Node failures [E]`；Expected contains
  `test_summary: node-test failed=1 passed=1 skipped=0`；Actual:
  `check node-test [test] — FAIL`, `command: npm run test (source:
  package.json#scripts.test)`, `attempts: 1: exit=127`, stderr:
  `C:\Users\River\AppData\Local\Temp\slh_bash_cmd_24080_1797807998764817.sh:
  line 1: gradle: command not found`。同一全量 `-r expanded` 重跑 218 通过，
  compact 再失败；不再只记“transient”，追到真实并发串扰。
- 根因/修复（生产，R1+0）：`workspace_read_only_tools.dart` `_runBash` Windows
  临时 scriptFile 名仅 `slh_bash_cmd_${pid}_${DateTime.now().microsecondsSinceEpoch}.sh`；
  Dart test suites 可共享 pid，Windows 时间戳分辨率/并行调用碰撞后后写命令覆盖
  前者。增加 `import 'dart:math';`，顶层 `Random.secure()`；脚本名追加
  `_${_bashScriptRandom.nextInt(0x100000000)}`（32位密码学随机）。保留 pid/
  时间戳定位；不改命令构造/executable/wrapper/超时/后台/清理/权限或加锁。
- 回归：`workspace_read_only_tools_test.dart` 新
  `parallel bash commands use distinct temp scripts and keep their output`：
  `Future.wait` 同时发16个 bash，命令 `printf "parallel-command-$i\n"`，
  逐一断言输出含自身唯一值。旧命名真实复现：i=3 实际输出只含
  `parallel-command-4`；修复后1 test通过。原真实 bash/超时/后台/run_check摘要
  回归保持。
- 自动化证据（最终 **324 测试**通过：domain45/contracts2/adapters219/UI33/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  `workspace_read_only_tools_test.dart -n ...` 1 passed；
  `desktop_input_tools_test.dart` 6 passed；无新依赖。
- 未验证/限制：仅 Windows 并行脚本碰撞（2^-32随机 nonce概率极低，不宣称数学
  绝对不撞）；不覆盖磁盘满/临时目录攻击/杀进程所有竞态；历史 quality §4.122
  第一次未捕获日志的 transient 仍保留原观察，本次首次提供可复现根因/回归；
  完整 CUA/工程深化待续。

### 4.130 LH-104 desktop_interact 批准后最小化竞态真实测试（2026-12-21）
- 范围：仅测试/文档，不改生产实现/schema/prompt/R1/依赖；补上 LH-102 明确列为
  未验证的批准后窗口最小化第二 guard 真实竞态路径。
- `desktop_input_tools_test.dart`：导入 `dart:ffi`，仅在测试增加
  `_showWindow(hwnd, command)` helper（`DynamicLibrary.open('user32.dll')`，
  `ShowWindow` 绑定），用于操作临时探针窗口；不向生产边界添加 FFI。
- 新真实 Windows 测试
  `desktop_interact refuses a window minimized after approval`：
  - 正常启动可见探针，allowlist 包含探针进程；
  - broker handler 先 `approvals++`，再调用 `_showWindow(hwnd, 6)`（SW_MINIMIZE），
    然后返回 approved；模拟用户批准时窗口被最小化；
  - 调用 `desktop_interact` invoke `Probe invoke`/Button；
  - 断言 isError=true、输出含 `minimized after approval` 与
    `no action was performed`、approvals==1；
  - 读回 `readWin32UiaTree(hwnd)` 并断言没有节点 name 含 `Invoked`（状态未变）。
- 自动化证据（**325 测试**通过：domain45/contracts2/adapters220/UI33/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  `dart test test/code/desktop_input_tools_test.dart -r expanded` 7 tests全过；
  原真实 Invoke/ValuePattern、password/readOnly/disabled、审批前最小化、拒绝/
  allowlist/budget 保持；无新依赖。
- 未验证/限制：仅批准后最小化这一竞态；其他窗口关闭/换标题/进程变化仍由既有
  revalidation 代码承担，未新增真实竞态；仍无稳定 offscreen 真控件/自定义
  provider/第三方应用/UIA 阻塞超时/其他平台/真实模型质量 A/B；完整 CUA/工程
  深化待续。

### 4.131 LH-105 并行大输出 bash spill 文件碰撞修复（2026-12-21）
- 审计：延续 LH-103，发现大输出（`full.length > 24000`）的 spill 文件同样以
  `slh_code_runs/bash_${DateTime.now().microsecondsSinceEpoch}.log` 时间戳命名，
  并发大输出可能互相覆盖。
- 修复（生产，R1+0/无新依赖/阈值/命令语义）：共享 `Random.secure()` 实例由
  `_bashScriptRandom` 改名 `_bashTempRandom`；spill 文件名追加
  `_${_bashTempRandom.nextInt(0x100000000)}` nonce（保留时间戳）；不改 24000
  阈值/截断展示/spill 目录/内容/清理/返回路径/命令语义。
- 真实回归 `workspace_read_only_tools_test.dart` 新
  `parallel large bash outputs use distinct spill files`：
  `Future.wait` 同时12个 bash，各生成约24010字符 `parallel-large-$i-…`；
  逐一断言 isError=false、含 `output truncated`、可解析 `spill: <path>`（regex
  停止于状态行 `]`）、读文件内容含自身 `parallel-large-$i-`、12路径互异；
  finally 尽力删除本次临时 spill。旧时间戳命名真实运行失败：
  读取 i=0 的 spill 实际为 `parallel-large-6-…`（File.readAsStringSync 断言失败），
  修复后定向1 test通过；LH-103 并发临时脚本回归保持。
- 自动化证据（**326 测试**通过：domain45/contracts2/adapters221/UI33/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：无新依赖。
- 未验证/限制：仅本机 Windows 并行大输出；不覆盖临时目录攻击/磁盘满/随机碰撞
  数学绝对不可能/跨机器；完整 CUA/工程深化待续。

### 4.132 LH-106 run_check evidence 文件名防碰撞加固（2026-12-21）
- 审计：run_check evidence 目录固定 systemTemp/slh_code_evidence，base=
  `check_<sanitized-id>_<ISO timestamp alnum>`；stdout/stderr/attempt logs/
  evidence JSON 共用该前缀。并列同 check id、同时间戳时可能互相覆盖证据。
- 修复（生产，R1+0）：run_check evidence base 追加
  `_${_bashTempRandom.nextInt(0x100000000)}`（复用共享 Random.secure），保留
  check id sanitize、时间戳、所有后缀/内容/目录/权限/返回顺序；不改
  run_check 执行/attempts/JSON 字段/安全筛选/依赖。
- 回归：`workspace_read_only_tools_test.dart` 新
  `parallel run_check calls keep distinct evidence artifacts`：workspace 写
  package.json scripts.test=`node -e "console.log('ok')"`；`Future.wait` 同时
  2 个独立 coding tool map 的 `run_check(node-test,timeout_ms:30000)`；两结果
  isError=false，正则解析 `evidence:` 路径，断言路径互异且 File 存在。
- 观察：临时把 base 改回旧时间戳命名后，本机该并行测试单次仍通过（两次完成
  时间未碰撞）；因此本风险来自代码审计/属性测试守卫，不宣称已稳定复现旧覆盖。
- 自动化证据（**327 测试**通过：domain45/contracts2/adapters222/UI33/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  定向新测试1 passed；LH-103/105 并发脚本/spill 回归保持；无新依赖。
- 未验证/限制：旧命名本机未复现碰撞/临时目录攻击/磁盘满/跨机器；完整 CUA/
  工程深化待续。

### 4.133 LH-107 checkpoint id 并发碰撞加固（2026-12-21）
- 审计：`checkpointCreate` id 原 `cp_<UTC 微秒>`，exists fallback
  `id='${id}_${suffix++}'`（累积追加）。跨进程/隔离可同时通过 exists 检查并写
  同一 checkpoint 目录覆盖 manifest/blob；fallback 还存在 `_0_1` 累积小 bug。
- 修复（生产，R1+0/无 schema/格式/目录/权限）：`baseId=
  'cp_<UTC微秒>_${_bashTempRandom.nextInt(0x100000000)}'`（共享 Random.secure）；
  `id=baseId`；fallback `id='${baseId}_${suffix++}'` 不再累积。manifest id 校验、
  checkpoint 读写/删除/大小/路径限制/依赖不变。
- 回归：`workspace_read_only_tools_test.dart` 新
  `parallel checkpoint_create calls return distinct ids`：同一 coding tools map
  上 `Future.wait` 8 个 checkpoint_create（docs.md，label parallel-checkpoint-$i）；
  解析 `Created checkpoint cp_[A-Za-z0-9_]+`，断言8 ids 互异；逐一
  checkpoint_delete 清理本次创建的快照。旧同 isolate fallback 仍会使属性测试
  通过；未做跨 isolate/进程稳定复现，记录为代码审计触发加固。
- 自动化证据（**328 测试**通过：domain45/contracts2/adapters223/UI33/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  定向新测试1 passed；无新依赖。
- 未验证/限制：未真实复现跨进程 checkpoint 覆盖/磁盘满/目录抢占/随机数学不碰撞；
  完整 CUA/工程深化待续。

### 4.134 LH-108 performWin32UiaAction 平台边界最小化保护（2026-12-21）
- 范围：生产 defense-in-depth（R1+0/无新依赖/描述/schema/prompt）；在 LH-102
  工具层 pre/post IsIconic guard 外，把最小化拒绝下沉到 UIA 写动作平台入口，
  缩小 lookup 期间最小化的 TOCTOU 窗口。
- 修复：`win32_desktop.dart` `performWin32UiaAction` 在参数校验后、创建 session
  前检查 `isWin32WindowMinimized(hwnd)`，抛
  `Win32ObservationException('Window is minimized; no desktop action was performed.')`；
  lookup 得到唯一 target 后、读取 enabled/pattern/调用 Invoke/SetValue 前再次
  检查，抛 `Window was minimized during lookup; no desktop action was performed.`。
  只读 `findWin32UiaTargets` 不变（最小化窗口仍可只读观察）；不恢复/激活/焦点。
- 真实测试：`desktop_input_tools_test.dart` 新
  `performWin32UiaAction refuses a minimized window at the platform boundary`：
  minimized 探针直接调用 `win32.performWin32UiaAction(hwnd,name:'Probe invoke',
  controlType:'Button',action:'invoke')` → 断言抛
  `Win32ObservationException` 且 message 含 minimized；读回 UIA tree 无节点
  name 含 Invoked（状态未变）。
- 自动化证据（**329 测试**通过：domain45/contracts2/adapters224/UI33/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  `desktop_input_tools_test.dart -r expanded` 8 tests全过；无新依赖。
- 未验证/限制：平台 pre-session/post-lookup 双 guard 后到 pattern 调用间仍存在
  极小竞态窗口未做真实纳秒级测试；无 offscreen 真控件/自定义 provider/第三方
  应用/UIA 阻塞超时/其他平台/真实模型质量 A/B；完整 CUA/工程深化待续。

### 4.135 LH-109 desktop_interact 批准后窗口标题变化真实测试（2026-12-21）
- 范围：仅测试/文档，不改生产/schema/prompt/R1/依赖；补齐批准后重验的窗口
  title/identity guard 真实证据（与 LH-104 最小化竞态并列）。
- `desktop_input_tools_test.dart`：新增测试 helper `_setWindowText(hwnd,text)`
  （package:ffi `toNativeUtf16` + user32 `SetWindowTextW`，finally calloc.free）；
  仅操作临时探针窗口。
- 新测试 `desktop_interact refuses a window whose title changes after approval`：
  正常启动可见探针、allowlist 包含探针进程；broker handler 在返回 approved 前
  `approvals++` 并 `_setWindowText(hwnd,'Changed title after approval')`；调用
  desktop_interact invoke Probe invoke/Button → isError=true、输出含
  `changed identity after approval` 与 `no action was performed`、approvals=1；
  读回 UIA tree 无节点 name 含 Invoked（状态未变）。
- 自动化证据（**330 测试**通过：domain45/contracts2/adapters225/UI33/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  `desktop_input_tools_test.dart -r expanded` 9 tests全过；无新依赖。
- 未验证/限制：仅标题变化真实竞态；进程替换/关闭 hwnd 未新增真实竞态；仍无
  offscreen 真控件/自定义 provider/第三方应用/UIA 阻塞超时/其他平台/真实模型
  质量 A/B；完整 CUA/工程深化待续。

### 4.136 LH-110 审批等待中 dispose/cancel 后迟到批准拒绝（2026-12-21）
- 漏洞（domain，R1+0）：`SlhInputApprovalBroker.request` `await handler(...)` 后
  直接接受其返回 decision；若等待期间 `broker.dispose()` 或 `CancelToken.cancel()`
  已发生，handler 迟到返回 approved 仍被返回，工具可能继续执行受控输入，违反
  “取消/dispose 后不执行”的 fail-closed 边界。
- 修复：`packages/slh_domain/lib/src/input/input_approval.dart` 在 await handler
  后先检查：`_disposed` → denied `broker_disposed`；`cancel?.isCancelled` →
  denied `cancelled`；之后才做 approved/原 deny reason 标准化；finally 仍
  `_active=false`。无新 API/依赖；单活动 handler/不缓存审批保持。
- 新 domain 单测 `broker fails closed when disposed or cancelled while approval
  is pending`：
  - pending handler + broker.dispose() + pending.complete(approved()) → denied
    broker_disposed、isActive=false、再 request 仍 broker_disposed；
  - pending handler + cancel token.cancel() + complete(approved()) → denied
    cancelled、isActive=false；
  - 原 no surface/single-use/overlap/throw/pre-cancel/dispose 测试保持。
- 自动化证据（**331 测试**通过：domain46/contracts2/adapters225/UI33/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  `dart test test/input/input_approval_test.dart -r expanded` 3 tests全过；
  无新依赖。
- 未验证/限制：仅 domain broker 单测；未做真实 UI/CLI 取消与迟到 handler 的端到端
  集成、进程退出/电源中断；完整 CUA/工程深化待续。

### 4.137 LH-111 UI 新会话清理 pending approval（2026-12-21）
- 漏洞（UI 状态生命周期，R1+0）：`ChatController.startNewSession` 原直接
  `_activeCancel?.cancel()` 并重置状态，未 `_settlePendingApproval`。当受控输入
  审批 pending 时开新会话：若 gateway/工具把 cancel token 传给 broker，可能经
  domain 取消；当前真实工具 broker.request 不传 cancel token，pending completer
  可永不完成、旧 stream 挂起、handler 占 broker、面板/旧状态残留。
- 修复：`packages/slh_ui/lib/src/chat/chat_controller.dart` startNewSession 首行
  `_settlePendingApproval(denied('new_session'))`，再 activeCancel.cancel/清
  active/重置 state；若同时传 cancel token，domain LH-110 await 后规范 reason
  为 cancelled（仍 approved=false）。其余 respond/cancel/stream finally 不变。
- 新 UI 测试 `chat_controller_test.dart`：
  `starting a new session while approval is pending denies input`：
  ApprovalGateway+broker；send→等待 pendingInputApproval→startNewSession→await
  turn 完成（修复前挂起）；断言 decision approved=false、reason cancelled（因
  cancel token 规范化；new_session 已先 settle）、pendingInputApproval null、
  entries empty、isStreaming false、broker.hasHandler false。原批准/拒绝/取消
  三个 UI 审批测试保持。
- 自动化证据（**332 测试**通过：domain46/contracts2/adapters225/UI34/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  `packages/slh_ui/test/chat_controller_test.dart` 14 tests全过；无新依赖。
- 未验证/限制：仅 test fake gateway UI 状态；未做真实 CLI/Windows UI 点新会话+
  真实 browser/desktop tool 端到端；完整 CUA/工程深化待续。

### 4.138 LH-112 审批 handler 清除/替换后迟到批准拒绝（2026-12-21）
- 漏洞（domain，R1+0）：broker.request 捕获 handler 后 await；clearHandler
  将 `_handler` 置空、setHandler 替换 handler，但 pending request await 后未检查
  表面是否仍是同一 handler。若表面清除/更换后旧 handler 迟到返回 approved，
  仍会批准并可能执行输入。
- 修复：`input_approval.dart` 新 `_surfaceGeneration`：setHandler 成功时++；
  clearHandler 仅在 identity 等于当前 handler 时置空并++；request 在 active 前
  捕获 generation，await 后在 disposed/cancelled 检查之后验证 generation 与
  handler identity，异则 denied `approval_surface_closed`；finally active=false。
- 新域单测 `broker rejects a late approval after its surface handler is cleared`：
  pending handler → clearHandler(handler) → pending.complete(approved()) →
  approved=false、reason approval_surface_closed、isActive=false、hasHandler=false。
  原 dispose/cancel/throw/overlap/single-use/no surface tests保持；UI 审批 14 tests
  保持通过。
- 自动化证据（**333 测试**通过：domain47/contracts2/adapters225/UI34/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  定向 input_approval_test 4 tests全过；无新依赖。
- 未验证/限制：仅 domain 单测；未做真实 UI pending 时程序性 clearHandler/替换
  handler 的端到端；完整 CUA/工程深化待续。

### 4.139 LH-113 新会话 pending approval 无 cancel-token 回归（2026-12-21）
- 发现：LH-111 UI 测试使用 ApprovalGateway 默认把 gateway cancel token 传给
  broker.request；ChatController approvalHandler 注册 requestCancel listener，
  startNewSession 的 activeCancel.cancel() 可能经 onCancel settle，旧代码可能
  也通过；真实工具 broker.request 不传 cancel token 才是 pending 挂起路径。
- 仅测试/文档改动：
  - `packages/slh_ui/test/support/chat_fakes.dart` ApprovalGateway 构造增加
    `{bool forwardCancel = true}`，stream 中 cancel=`forwardCancel ? cancel : null`；
    原测试默认行为保持。
  - `chat_controller_test.dart` 新测试
    `starting a new session denies a pending approval that has no cancel token`：
    ApprovalGateway(broker, forwardCancel:false)、send→等待 pending→
    startNewSession→await turn 完成；decision approved=false、reason=`new_session`、
    pendingInputApproval null、entries empty、isStreaming false、hasHandler false。
- 真实证据：临时移除 LH-111 生产 startNewSession settle 后，新测试在外部15s
  timeout 下输出 `did not complete [E]`/exit124；恢复生产修复后
  `chat_controller_test.dart` 15 tests全过。原 cancel-forwarding 测试仍保留。
- 自动化证据（**334 测试**通过：domain47/contracts2/adapters225/UI35/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：无新依赖。
- 未验证/限制：仅 UI fake gateway 两种 cancel 转发路径；未真实 Native UI/CLI
  端到端；完整 CUA/工程深化待续。

### 4.140 LH-114 审批结算清理/旧 stream 所有权（2026-12-21）
- 防御性 UI 生命周期加固（R1+0/无外部 API）：`_settlePendingApproval` 完成
  pending 后立即 `_pendingApprovalDecision=null`，避免已结算但尚未 finalize 的
  旧 completer 占位；旧 approvalHandler finally 仍按 identical 守护不会清新
  completer。
- `ChatController.send` finally 改为仅当 `_activeAssistantId == assistantId` 时
  才 `_settlePendingApproval(denied stream_ended)`；已取消/已被新会话替换的旧
  stream finalize 不再误结算新会话的 pending approval。clearHandler 仍按
  identity 仅清匹配 handler。
- 新 UI 测试 `a new session can request approval immediately after settling one`：
  ApprovalGateway(forwardCancel:false)，旧 send pending → startNewSession →
  `Future.delayed(Duration.zero)`（等待 broker request 结束、active 释放）→
  新 send → 新 pending → respondInputApproval(true) → await 旧/新 turn；
  gateway decisions 2个：old approved=false reason new_session、new approved=true；
  state pending null/isStreaming false/entries.last complete/broker.hasHandler false。
- 观察：无 `Duration.zero` 的同步新 send 在 domain broker `_active` 尚未释放会
  返回 approval_in_progress，这是预期重叠审批拒绝；新增测试不宣称稳定复现旧
  stream 误结算，两处生产改动按生命周期审计/属性测试记录。
- 自动化证据（**335 测试**通过：domain47/contracts2/adapters225/UI36/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  `packages/slh_ui/test/chat_controller_test.dart` 16 tests全过；无新依赖。
- 未验证/限制：未真实 UI 高速跨会话点击/CLI 端到端；完整 CUA/工程深化待续。

### 4.141 LH-115 真实 offscreen UIA 目标审批前拒绝（2026-12-21）
- 仅测试 fixture/测试/文档，不改生产（已有 target.offscreen preflight guard）。
  补上 LH-96/98/102 长期列为未验证的真实 UIA `CurrentIsOffscreen=true` 目标。
- `win32_input_probe_window.dart`：EDIT baseStyle 移除 WS_VSCROLL
  `0x00200000`，避免多个 EDIT 产生重复 UIA scrollbar children；新增独立标准
  Win32 SCROLLBAR（x450,y70,w20,h120,id109，extraStyle SBS_VERT=1）。临时读取
  UIA tree 确认真实节点：`Button name="向上翻页" id="UpPageButton" off=true`
  （诊断打印已删除）。
- 新真实测试 `desktop_interact refuses an offscreen UIA target before approval`：
  正常探针、allowlist 包含进程、broker approvals 计数；desktop_interact
  `{hwnd,automation_id:'UpPageButton',action:'invoke'}` → isError、含
  `offscreen; no action was performed`、approvals==0（审批前拒绝，不请求审批/
  不执行 UIA 动作）。其余9个 desktop tests 保持。
- 自动化证据（**336 测试**通过：domain47/contracts2/adapters226/UI36/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  `desktop_input_tools_test.dart -r expanded` 10 tests全过；无新依赖。
- 未验证/限制：仅标准 Win32 SCROLLBAR 的 offscreen UpPageButton；不覆盖自定义
  provider offscreen 语义/第三方应用/其他平台/真实模型质量 A/B；完整 CUA/
  工程深化待续。

### 4.142 LH-116 browser_interact URL 长度/控制字符审批边界（2026-12-21）
- 问题：browser_interact 原只检查非空 http(s)；无长度/控制字符约束，超长或
  嵌入换行的 URL 可作为无界/多行 `SlhInputApprovalRequest.target` 进入 CLI/UI
  审批显示，schema 也无 maxLength。
- 修复（`observation_tools.dart`，R1 仅 schema maxLength 约17字节/≈4 token本地
  粗估；description 不变）：schema url 加 `maxLength:2048`；_browserInteract
  对 trim 后 URL 拒绝 length>2048 或 `[\u0000-\u001F\u007F]` ASCII控制字符，
  返回 `browser_interact url must be at most 2048 characters without ASCII
  control characters.`；approval target 用 `_singleLine(uri.toString())`。
  保留 scheme/host/动作/审批/超时/输出/依赖。
- 测试：`browser_interact validates plan and refuses sensitive actions before
  approval` cases 增超长 URL（`http://127.0.0.1/`+2048 个 a）与
  `http://127.0.0.1/\nspoofed` 换行 URL，均 isError、含 `url must be at most
  2048 characters`、approvals=0；原 cases 保持。
- 自动化证据（**336 测试**通过：domain47/contracts2/adapters226/UI36/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  定向 validation test 1 passed；无新依赖/测试函数数量。
- 未验证/限制：仅 browser_interact（未改 browser_snapshot/diagnostics 等 URL
  界限）；未做真实 UI 超长 target 布局/其他平台/真实模型质量 A/B；完整 CUA/
  工程深化待续。

### 4.143 LH-117 只读浏览器观察工具 URL 边界一致化（2026-12-21）
- 范围：生产校验/schema + 新测试（R1：4个只读工具 schema 各增 maxLength 约17
  字节，gate开启才注入；description/依赖不变）。延续 LH-116 将 URL ≤2048字符/
  无 ASCII 控制字符应用到 browser_snapshot/diagnostics/screenshot/
  accessibility_tree。
- 修复：`observation_tools.dart` 新增共享 `bool _hasAsciiControl(String value)`
  = `RegExp(r'[\u0000-\u001F\u007F]').hasMatch(value)`；4工具对 trim URL 先检查
  >2048 或 `_hasAsciiControl` → `url must be at most 2048 characters without
  ASCII control characters.`；通过后才执行原 http/https/host 校验；上述4工具
  schema url 增 `maxLength:2048`。browser_interact 保留原具体错误文案/边界。
- 新测试 `observation_tools_test.dart`：
  `browser observation tools reject oversized or control-character URLs`：
  遍历4工具；分别调用 `http://127.0.0.1/${'a'*2048}` 与
  `http://127.0.0.1/\nspoofed` → isError、含 `url must be at most 2048
  characters`；断言各 spec schema url.maxLength=2048。校验在启动浏览器前完成，
  无 HTTP/进程启动。
- 自动化证据（**337 测试**通过：domain47/contracts2/adapters227/UI36/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  定向新测试1 passed；无新依赖。
- 未验证/限制：仅 URL 输入界限一致化；未改其它观察参数/真实 UI 超长 URL 布局/
  其他平台/真实模型质量 A/B；完整 CUA/工程深化待续。

### 4.144 LH-118 desktop_interact 审批显示字段有界化（2026-12-21）
- 问题：desktop_interact 审批 request target 原含完整窗口标题/进程名，actions
  matched 含完整 UIA name/automationId/className；长标题或自定义 provider 可
  造成无界审批显示。
- 修复（`observation_tools.dart`，R1+0/无 schema/prompt/依赖变化）：
  新 `_boundedApprovalField(value,maxChars)=_clipObservationText(_singleLine(value),maxChars)`；
  审批 target 进程名≤120、窗口标题≤200；actions matched 的 name/automationId/
  className 各≤120（type 保持）；denied reason 与 allowlist 错误进程名≤120；
  原 selector/动作/UIA lookup/revalidation/redaction 语义不变。顺带把 LH-117
  `_hasAsciiControl` 正则源码从原始控制字节修正为等价 ASCII 转义
  `[\u0000-\u001F\u007F]`（避免源文件被判为二进制）。
- 新真实测试 `desktop_interact bounds long window titles in approval requests`：
  探针 `_setWindowText(hwnd,'T'*5000)` → broker handler 捕获 request 返回
  denied → call 得 Input approval denied；request.target.length<400、包含
  'T'*200 且不包含 'T'*201；UIA tree 无 Invoked（零动作）。
- 自动化证据（**338 测试**通过：domain47/contracts2/adapters228/UI36/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  定向 `desktop_input_tools_test.dart -r expanded` 11 tests全过；无新依赖。
- 未验证/限制：仅真实长 window title 探针；UIA 字段超长由同一 helper 审计覆盖，
  未单独真控件测试；未改其他平台/真实模型质量 A/B；完整 CUA/工程深化待续。

### 4.145 LH-119 browser_interact 可选审批后截图（2026-12-21）
- 新 opt-in `screenshot:true`（默认 false 保持旧输出/零 image）：
  - schema bool + description；description 831→1056 chars（+225，约56 token
    本地粗估），bool schema 约+130 chars（约33 token 本地粗估）；仅 gate 开注入。
  - 预审批校验：非 bool → `screenshot must be a boolean.`；true 且含 fill →
    `screenshot cannot be combined with fill actions; the screenshot could reveal
    entered text. Use click/press only or omit screenshot.`（零审批/零浏览器）。
  - 审批 plan 仅 true 时增 `capture one PNG screenshot after all actions
    (click/press plan only)`；一次批准授权这些动作+抓图。
  - 批准后动作/最终 location/AX 后调用 `_captureInteractScreenshot`：
    Page.captureScreenshot {format:png,fromSurface:true} → base64 解码 → PNG
    signature/header验证 → ≤16MiB → 宽高>0且每轴≤16384 → 写系统临时
    `slh_browser_screenshots/interact_<utc>_<pid>_<Random.secure 32bit>.png`
    flush；失败清自身文件并返回不谎报成功；成功输出 screenshot:path、
    screenshot bytes/width/height/sha256，并附 MessageImage(name=basename)。
  - 截图 content 视为 untrusted；仅批准动作+抓图；workspace 不写、无持久化。
  - 生产新添 dart:math import（标准库，无新包）；无新工具/权限/存储。
- 新真实测试 `browser_interact captures an approved screenshot without fill
  actions`：本机浏览器；本地 HTTP 页；click #inc + screenshot:true；broker
  approved 并捕获 request；result.isError=false、1/1 actions、bytes/sha256 行、
  request.actions 含抓图指令；输出路径文件存在、字节==result.images.single.bytes、
  PNG signature、mediaType image/png、name interact_*.png；finally 删除测试
  artifact。validation cases 增非 bool 与 screenshot+fill 两例，approvals0。
- 自动化证据（**339 测试**通过：domain47/contracts2/adapters229/UI36/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  定向新真实 test 1 passed；定向 validation test 1 passed。
- 未验证/限制：未做真实模型视觉闭环/UI 截图展示/敏感页面截图语义审核/跨平台；
  截图不 OCR、不自动附后续轮次；完整 CUA/工程深化待续。
- 后续文档/回归：ADR 0010 §7 记录 LH-119 范围/审批透明/禁止 fill/输出边界/R1；
  首次默认成功测试增断言默认审批 actions 不含 `screenshot` 字样（默认 false
  不暗示抓图）；定向通过，测试函数数量不变。
- 路线图同步（2026-12-21）：C5 历史段旧“未做”列表仍写 LSP/C4 输入/截图，与
  已交付事实冲突；唯一路线真源改为“后续未做 checkpoint 自动 GC/UI、完整跨平台
  CUA/更多桌面动作、子代理深化、默认 xhigh 统计 code gate；LSP、C4 输入与截图
  已有交付（各有限制）”。首次默认成功测试另断言 `result.images` 为空；定向通过。

### 4.146 LH-119 后重复稳定性验证（2026-12-21）
- 目的：LH-103/105/106/107 已对 Windows 并发命名碰撞加固；在 LH-119 功能与
  ADR 增补后对完整 adapters 套件连续重复3次，检查没有偶发失败。
- 命令/结果（当前 HEAD `31af9c2`，每次独立进程）：
  - run 1: `00:48 +229: All tests passed!`
  - run 2: `00:48 +229: All tests passed!`
  - run 3: `00:48 +229: All tests passed!`
  - 原始 compact 日志：`/tmp/slh_adapters_lh119_stability_1.log` .. `_3.log`
    （临时日志未入库）。
- 同 HEAD 再跑完整门：
  - `dart format --output=none --set-exit-if-changed ...`：Formatted 143 files
    (0 changed)；
  - architecture：scanned 74 Dart files, 0 violations；`flutter analyze` No issues；
  - domain 47、contracts 2、adapters 229、UI 36、app 25 → **339 tests passed**；
  - `flutter build windows`：Built build\windows\x64\runner\Release\slh_app.exe
    （Windows Release）。
- 限制：本机 Windows 10 的重复验证；3次通过不等同无偶发问题/其他平台保证；
  未做真实模型质量 A/B；完整 CUA/工程深化待续。

### 4.147 LH-120 浏览器观察截断 UTF-16 代理对安全（2026-12-21）
- 问题：`_clipObservationText` 直接 `text.substring(0,maxChars)`；
  `_clipObservationWithNotice` head 也直接 substring；`browser_snapshot` 更有
  独立的 `cleaned.substring(0,maxChars)`。边界落在 emoji high surrogate 时会
  拆开代理对，工具输出保留孤立 UTF-16 surrogate。
- 修复（`observation_tools.dart`，R1+0/无 schema/prompt/依赖变化）：
  - `_clipObservationText`：长度≤maxChars 原样；maxChars≤0 返回空；否则检查
    `codeUnitAt(maxChars-1)` 是否在 D800..DBFF（high surrogate），是则 end--，
    再 substring；不拆代理对（至多少保留1 UTF-16 code unit）；
  - `_clipObservationWithNotice` head 改用 `_clipObservationText(text,keep)`；
  - `browser_snapshot` DOM max_chars 分支改用 `_clipObservationText(cleaned,maxChars)`。
- 新真实测试 `browser observation clipping does not split UTF-16 surrogate pairs`：
  本地 HTTP 页含2000个 😀（每字符2 code units）；真实 browser_snapshot
  max_chars=1000..1003；断言非错误、含 truncated at、通过 `_hasUnpairedSurrogate`
  （检查 high/low surrogate 配对）无孤立 surrogate。首次只修公共 helper 时
  max_chars=1001 仍失败（证实 snapshot 直接 substring 是独立路径）；修复该处
  后4个边界全过。
- 自动化证据（**340 测试**通过：domain47/contracts2/adapters230/UI36/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  定向新测试1 passed；无新依赖/存储。
- 首轮全量 compact adapters 曾捕获既有 desktop 真实 set_value 断言偶发不稳定：
  固定等待200ms 后读到 `Edit=eUIA hello`（期望 `Edit=UIA hello`）；单测连续6次
  重跑通过。将该测试改为最多100次×50ms 轮询 `readWin32UiaTree` 直到期望值
  （最终仍断言 contains `Edit=UIA hello`），生产 SetValue 未改；重跑全量确认。
- 未验证/限制：仅 observation_tools 的截断 helper/browser_snapshot；其他模块
  可能存在的直接 substring 截断未全仓审计；未做真实 provider UTF-8 编码端到端/
  其他平台/真实模型 A/B；完整 CUA/工程深化待续。

### 4.148 LH-121 工作区只读工具截断 UTF-16 代理对安全（2026-12-21）
- 审计发现 `workspace_read_only_tools.dart` 多处直接 `substring(0,…)`：
  `_bashCommandSummary` 240 chars、`_clipBashOutput` head/tail（tail 可能从 low
  surrogate 开始）、`_singleLineClip`（LSP 描述）、`workingSetDynamicContext`
  head 与 keep<=0 fallback。边界落 emoji 代理对会留下孤立 surrogate。
- 修复（R1+0/无 schema/prompt/依赖变化）：
  - 新 `_clipUtf16Head(text,maxChars)`：maxChars<=0→''；maxChars-1 为 high
    surrogate(D800..DBFF) 时 end-- 后 substring；不会拆代理对；
  - 新 `_clipUtf16Tail(text,maxChars)`：maxChars<=0→''；start 处若为 low
    surrogate(DC00..DFFF) start++（跳过被截断字符的低半）；
  - `_bashCommandSummary`/`_singleLineClip` 改用 `_clipUtf16Head`；
  - `_clipBashOutput` head/tail 用安全 helper，omitted 按实际 head+tail 长度计算，
    loop/fallback 仍守 maxChars，最终 fallback `_clipUtf16Head(text,maxChars)`；
  - `workingSetDynamicContext` keep<=0 与 head 改用 `_clipUtf16Head`；
    notice/输出格式不变。
- 新真实测试 `workingSetDynamicContext bounds emoji state without unpaired
  surrogates`：真实 `working_set set` goal=`'😀'*1000`（2000 UTF-16 units，合法
  上限）；`workingSetDynamicContext(maxChars:500..510)`；每结果 length<=limit、
  含 `working_set context truncated at $limit chars`、通过 `_hasUnpairedSurrogate`
  无孤立 surrogate；定向测试 passed。
- 自动化证据（**341 测试**通过：domain47/contracts2/adapters231/UI36/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  无新依赖/存储。
- 未验证/限制：只有 workingSetDynamicContext 有 emoji 行为测试；bash summary/
  bash output clip/singleLineClip 由相同 helper 代码审计覆盖；仓库其他直接
  substring 未全仓审计；未做真实 provider UTF-8 编码端到端/其他平台/真实模型
  A/B；完整 CUA/工程深化待续。

### 4.149 LH-122 剩余截断路径 UTF-16 代理对安全（2026-12-21）
- 继续审计直接 substring 截断，修复（R1+0/无 schema/prompt/依赖变化）：
  1. `tool_output_truncator.dart`：新增文件内 `_clipUtf16Head/_clipUtf16Tail`；
     head/tail 以安全 helper 取；marker omitted 按实际 headText/tailText 长度，
     total 按实际长度，返回 `$headText$marker$tailText`；fallback 用安全 tail。
     禁用/清洗/预算/标记文字不变；
  2. `language_server_client.dart`：stderr 流 2000 缓冲 `chunk.substring(0,room)`
     改本地安全 head（room=0→空）；`_stderrText` 500 chars 摘要改安全 head；
  3. `test_failure_parser.dart`：`_cleanTestName` 240 chars 摘要改本地安全 head；
     解析/计数/去重不变；
  4. `workspace_read_only_tools.dart`：复用 LH-121 helper；搜索匹配 preview300、
     bash 大输出 shown 头12000尾8000、run_check failure hints300、evidence
     clip 头5000尾4000、workspace symbols query300 改用 head/tail；hash hex/
     tab substring 等 ASCII 固定边界未动。
- 新真实 truncator 测试 `emoji output truncation keeps head and tail surrogate
  pairs intact`：`ToolOutputTruncator().truncate('😀'*300, enabled:true,
  maxCharacters:300)`；输出 length≤300、含已截断、无孤立 surrogate、
  startsWith/endsWith 😀；原4个 truncator tests 全过；working_set emoji test 重跑过。
- 自动化证据（**342 测试**通过：domain47/contracts2/adapters232/UI36/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  无新依赖/存储。
- 未验证/限制：LSP stderr buffer/test parser/workspace 其他5处由同一安全 helper
  代码审计覆盖，未各自做真实工具行为测试；未全仓审计所有 substring；未做真实
  provider UTF-8 编码端到端/其他平台/真实模型 A/B；完整 CUA/工程深化待续。

### 4.150 LH-123 截断审计收尾（Windows 标题/质量报告 answer，2026-12-21）
- 复查直接 `substring(0,…)` 后剩余面向内容截断仅两处，修复（R1+0）：
  - `win32_desktop.dart` `_windowTitle` 300 chars 上限：
    >300 时 end=300；若 codeUnitAt(end-1) 为 high surrogate(D800..DBFF) end--；
    substring 不拆 emoji。GetWindowText 容量1024/单行化/300上限/其他字段不变。
  - `apps/slh_app/bin/slh_quality.dart`：新增文件内 `_clipUtf16Head`；
    `record['answer'] = _clipUtf16Head(text,4000)`；评分/请求/输出/key处理不变。
  - 其余剩余 grep 命中确认：安全 helper 内/newline 前/ UTF-16 edit offset 应用/
    ASCII hash hex/tab 定位/剥 ASCII 后缀；不改语义。
- 新真实测试 `desktop window title truncation keeps UTF-16 surrogate pairs
  intact`：真实 Win32 探针 SetWindowTextW `'A' + '😀'*250`（UTF-16 length501）；
  `listWin32Windows()` 该 hwnd.title 断言 length≤300、无孤立 surrogate、
  startsWith('A😀')、endsWith('😀')、runes.length=150（A+149 emoji）；旧
  substring(0,300) 会包含 index299 high surrogate。定向 passed。
- slh_quality answer helper 仅代码审计，无独立单测/未运行真实质量评估。
- 自动化证据（**343 测试**通过：domain47/contracts2/adapters233/UI36/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  无新依赖/存储。
- 未验证/限制：quality helper 未行为测试；未做真实 provider UTF-8 编码端到端/
  其他平台/真实模型 A/B；完整 CUA/工程深化待续。

### 4.151 LH-124 只读浏览器截图 artifact 文件名并发唯一化（2026-12-21）
- 问题：只读 `browser_screenshot` 三条保存路径原文件名为
  `screenshot[_element|_full]_<utc stamp>_<pid>.png`，仅时间+pid；与先前
  LH-103/105/106/107 同类，并发同微秒可能互相覆盖。
- 修复（`observation_tools.dart`，R1+0/无 schema/prompt/依赖变化）：
  normal → `screenshot_<stamp>_<pid>_<Random.secure 32bit>.png`；
  element → `screenshot_element_<...>_<nonce>.png`；
  full_page → `screenshot_full_<...>_<nonce>.png`；其他目录/校验/大小/清理/
  输出与保留 artifact 逻辑不变；复用已 import dart:math。
- 新真实测试 `concurrent browser screenshots retain distinct artifacts`：
  本地 HTTP 页、真实 browser_screenshot，`Future.wait` 4 个并发 normal 截图
  (360x240，url ?i=0..3)；每个非错误、screenshot 输出路径存在、basename 匹配
  `^screenshot_.+_\d+_\d+\.png$`、四路径集合长度4；addTearDown 清理4个临时文件。
  定向 passed；原 normal/full_page/element/PNG预算等测试保持。
- 自动化证据（**344 测试**通过：domain47/contracts2/adapters234/UI36/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  无新依赖/存储；旧命名稳定复现受时钟分辨率影响，未声称真实复现旧竞态，
  按命名审计+并发唯一性属性测试加固。
- 未验证/限制：仅 browser_screenshot 三路径（interact screenshot LH-119 已有
  nonce）；未做其他运行产物全面命名审计/跨进程压力/其他平台/真实模型 A/B；
  完整 CUA/工程深化待续。

### 4.152 LH-125 browser_interact 截图失败/超时临时 artifact 清理（2026-12-21）
- 问题：LH-119 `screenshot:true` 在抓图已写临时 PNG 后，若外层超时/异常导致
  browser_interact 返回失败，原实现可能留下未引用的 orphan artifact。
- 修复（`observation_tools.dart`，R1+0/无 schema/prompt/依赖）：
  - `_runApprovedBrowserInteract` 新增可选 `onScreenshotSaved(String path)`；
    `_captureInteractScreenshot` 成功写文件并验证后立即调用回调登记 path；
  - `_browserInteract` 批准后 try 前：approvalFailed=false、pendingScreenshot；
    recordScreenshot：已标记失败（晚到抓图）立即删自身 path，否则登记；
    markFailed：failed=true，清 pending 并删已登记 artifact（容错忽略删除错误）；
    TimeoutException/_ControlledInputException/_CdpError/Object 每个返回错误前
    markFailed；成功返回不清理，artifact 与 result.images 保留；
    外层 Future.timeout 已返回后内层若完成则回调见 failed=true 直接删自身 path。
  - 只删本次登记 unique path；不扫描/不删其他 artifacts。
- 原真实 `browser_interact captures an approved screenshot without fill actions`
  重跑 passed（成功 artifact 文件=images 字节仍存在）；测试函数数量不变344。
- 未构造确定性失败/超时竞态注入用例，状态路径由代码审计覆盖；未宣称实际
  复现 orphan。
- 自动化证据（**344 测试**通过：domain47/contracts2/adapters234/UI36/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）：
  无新依赖/存储；定向真实成功截图测试 passed。
- 未验证/限制：无真实故障注入/超时后晚到确定测试；未改其他 artifact/平台/
  真实模型 A/B；完整 CUA/工程深化待续。

### 4.153 LH-126 截图失败清理 tracker 可测化/确定性覆盖（2026-12-21）
- LH-125 失败/超时清理原为 `_browserInteract` 内嵌状态/闭包，只能代码审计；
  提取为单独内部类 `ScreenshotArtifactTracker`（新文件
  `lib/src/code/screenshot_artifact_tracker.dart`，仅 dart:io）：
  record(path) 成功登记单一 pending；markFailed() 终止态、清 pending并删除；
  失败后晚到 record 即删自身 path；删除错误忽略；isFailed getter。
- `observation_tools.dart` 改 `final screenshotCleanup =
  ScreenshotArtifactTracker();`，onScreenshotSaved 用其 record，四类 catch
  返回错误前调用 markFailed；行为/输出/依赖不变；新 Dart 文件使架构扫描
  74→**75** 库文件，0违规。
- 新 `screenshot_artifact_tracker_test.dart`（真实临时普通文件）2 tests：
  - `successful cleanup tracking keeps its artifact`：record 后文件存在/
    isFailed=false（成功不删）；
  - `failed cleanup tracking removes pending and late artifacts`：record→
    markFailed 删除 pending/isFailed true；失败后新建 late 文件再 record 立即删；
    不存在 path 的 record 与重复 markFailed 不抛异常、目录为空。
- 原真实 browser_interact screenshot 成功测试重跑 passed；新增2 tests：
  adapters234→236，总测试344→**346**。
- 自动化证据（**346 测试**通过：domain47/contracts2/adapters236/UI36/app25；
  format145、架构75文件0违规、`flutter analyze` 无问题、Windows Release 成功）：
  无新依赖/存储/公共导出（新文件未被 root barrel export，仅内部 import）。
- 未验证/限制：tracker tests 用普通临时文件验证路径/状态逻辑，不测试真实 PNG
  内容或真实超时晚到网络竞态；未做其他 artifact/平台/真实模型 A/B；完整 CUA/
  工程深化待续。

### 4.154 LH-127 browser_interact 审批前浏览器可用性预检（2026-12-21）
- 问题：无 Chrome/Edge 时 browser_interact 原仍先展示审批，批准后才在
  `_launchHeadlessBrowser` 报缺浏览器，浪费审批且提示不前置。
- 修复（`observation_tools.dart`，R1+0/无 schema/prompt/依赖变化）：在 URL/
  actions/screenshot/timeout 参数校验之后、构造/请求审批之前调用
  `resolveBrowserExecutable(override: browserPath)==null` → error
  `No Chrome/Edge executable was found for controlled browser input. Install one
  or set SLH_BROWSER_PATH; no approval or input was requested.`。复用只读工具
  同一可信 resolver；不接受工作区路径/命令；有浏览器时审批/执行不变；拒绝/
  取消/无审批面仍零启动；无新权限。
- 新测试 `browser_interact checks browser availability before approval`：
  `createControlledInputTools(browserPath: workspace/missing-browser.exe)`；
  broker 计数 handler；call URL+press Tab → isError、含缺浏览器与 no approval
  or input was requested、approvals=0；不依赖本机浏览器。原真实首次审批
  click/fill/press/save 测试重跑 passed。
- 自动化证据（**347 测试**通过：domain47/contracts2/adapters237/UI36/app25；
  format145、架构75文件0违规、`flutter analyze` 无问题、Windows Release 成功）：
  新增1 test；无新依赖/存储。
- 未验证/限制：仅以不存在 browserPath 模拟无浏览器；未测真实 OS 缺浏览器/
  权限拒绝/其他平台/真实模型 A/B；完整 CUA/工程深化待续。

### 4.155 LH-127 后重复稳定性验证（2026-12-21）
- 目的：LH-119~127 新增真实并发 screenshot、截图失败 tracker、审批前 availability
  preflight 等改动后，对完整 adapters 套件连续重复3次检查偶发失败（当前
  HEAD `e37091a`，生产等同于 `a4845f2`）。
- 结果（每次独立进程，compact）：
  - run 1: `00:48 +237: All tests passed!`
  - run 2: `00:48 +237: All tests passed!`
  - run 3: `00:48 +237: All tests passed!`
  - 原始日志：`/tmp/slh_adapters_lh127_stability_1.log`..`_3.log`（未入库）。
- 同 HEAD 完整门：
  - format 145 files（0 changed）；
  - architecture 75 Dart files, 0 violations；
  - `flutter analyze` No issues；
  - domain47/contracts2/adapters237/UI36/app25 → **347 tests passed**；
  - `flutter build windows` → Built `build\windows\x64\runner\Release\slh_app.exe`。
- 限制：本机 Windows 的3次重复通过；不构成其他平台/真实模型质量/无偶发保证；
  完整 CUA/工程深化待续。

### 4.156 C4 受控输入验收状态索引（2026-12-21，文档）
- 新增 `docs/tasks/c4-controlled-input-acceptance-status.md`：汇总 LH-95～127
  已交付 A/B 受控输入切片与 ADR 0010 验收门对照、未证实/不宣称范围（跨平台、
  完整 CUA、真实第三方应用/模型视觉闭环、系统级沙箱等），并登记需用户明确
  确认的下一步边界（跨平台桌面/更多 UIA actions/桌面截图/原始坐标键鼠/
  用户日常浏览器 profile/登录态/剪贴板/完整 C6 等）。纯文档状态索引，不新增
  授权/代码/依赖；当前门禁基线仍为 347 tests（见 §4.154/4.155）。

### 4.157 AGENTS 指令预算整理（2026-12-21，文档）
- 问题：AGENTS.md 74114 bytes，超过 workspace instruction budget
  65536，加载时被截断，靠后的命令/工作流可能不完整。
- 处理：将 §1 中 LH-2…LH-127 逐项长列表与 §5 历史数值细节**原样归档**到
  `docs/references/agent-details-lh95-127.md`（60272 bytes，不在自动加载预算内）；
  AGENTS.md §1 改为阶段进展摘要并链接归档；§5 改写为精炼但保留全部硬约束的
  Code 系统边界（工具契约、edit/bash、可信 LSP、诊断/检查/coverage、git/worktree/
  checkpoint、working_set、观察/截图/URL/代理对、C4 浏览器/UIA 审批与生命周期、
  数据/信任/平台限制）。不新增或放宽权限；精确实现/证据仍以源码/README/roadmap/
  quality/tasks 为准。AGENTS.md 最终 **21965 bytes**，可完整自动加载，无截断。
- 本轮为文档结构整理，无 Dart 源码/测试/schema/prompt 资产变化；未重跑
  测试/构建（最近完整门见 §4.155，347 tests）。

### 4.158 LH-128 真实审批截图到下一模型轮 ImageBlock 的 gateway 集成测试（2026-12-21）
- 仅新增测试（生产/R1/schema/prompt/依赖不变）：补齐 LH-119 `screenshot:true`
  → `HarnessModelGateway` 的端到端接缝，验证真实浏览器批准的 PNG 进入下一次
  model request 的 `harness.ToolResultBlock` 图像块，而不只停留在工具层
  `SlhToolResult.images`。
- `harness_model_gateway_test.dart` 新 import `dart:io` + 测试
  `forwards a real approved browser screenshot image to the next model turn`：
  本机无浏览器则 return；临时 workspace/本地 HTTP 页（#inc click 改 #out）；
  broker 计数 handler 返回 approved；`createControlledInputTools` 注入
  `HarnessModelGateway(codeTools: tools)`；FakeModelClient 两轮（tool
  browser_interact URL click#inc screenshot:true → text）；断言最终
  ModelCompleted/approvals==1/requests2；第二请求 ToolResultBlock 1个、text含
  `screenshot sha256:`；`harness.ImageBlock` 1个、mediaType image/png、PNG
  signature；解析临时 artifact path 文件 bytes==ImageBlock.bytes；tearDown
  删除 artifact/临时目录/关闭 server；ModelToolCallFinished.failed=false。
- 定向 passed（约1秒）；新增1 test：adapters237→238，总测试347→**348**；
  format145、架构75文件不变。
- 自动化证据（**348 测试**通过：domain47/contracts2/adapters238/UI36/app25；
  format145、架构75文件0违规、`flutter analyze` 无问题、Windows Release 成功）：
  无新依赖/存储/生产改动。
- 未验证/限制：FakeModelClient 仅证明 gateway 将 ImageBlock 放进下一请求，不
  验证真实云端/本地视觉模型理解图像，也不验证 UI 图像展示；未做跨平台/真实
  模型质量 A/B；完整 CUA/工程深化待续。

### 4.159 LH-128 后重复 adapters 稳定性验证（2026-12-21）
- 目的：新增真实 browser screenshot→gateway→fake model ImageBlock 集成测试后，
  复查完整 adapters 套件是否有偶发失败。
- 结果（完整 compact，每次独立进程）：
  - LH-128 全量门 run：`00:48 +238: All tests passed!`（提交 `aa5e2db` 前门禁）；
  - extra run 1（HEAD `15fec8d`，仅文档 closure 差异）：`00:48 +238: All tests passed!`；
  - extra run 2：`00:48 +238: All tests passed!`；
  - 原始日志 `/tmp/slh_adapters_lh128_full.log`（首轮）与
    `/tmp/slh_adapters_lh128_stability_1.log` / `_2.log`（未入库）。
- 当前 HEAD 的完整门证据沿用 LH-128：348 tests（domain47/contracts2/adapters238/
  UI36/app25）、format145、架构75文件0违规、`flutter analyze` 无问题、
  Windows Release 成功；本轮仅额外重跑 adapters，无生产/测试变化。
- 限制：本机 Windows 三次通过不等于其他平台或无偶发保证；完整 CUA/工程深化待续。

### 4.160 LH-129 domain 审批请求显示字段统一有界/单行校验（2026-12-21）
- 修复（`slh_domain/lib/src/input/input_approval.dart`，R1+0/无新依赖/存储）：
  `SlhInputApprovalRequest` 构造器原仅 `List.unmodifiable(actions)`；现统一强制：
  - toolName 匹配 `^[A-Za-z_][A-Za-z0-9_]{0,63}$`；
  - target trim 非空、≤4096 chars、无 ASCII 控制字符(unit<0x20 或=0x7F)；
  - actions 1..32；每项 trim 非空、≤4096、无 ASCII 控制字符；总≤16384；
  - 非法同步抛 `ArgumentError`；actions 仍 unmodifiable；新增私有
    `_hasControlCharacter` 用 codeUnits 判断（无原始控制字节）。
  - 只校验显示边界/单行，不 machine 验证语义脱敏；工具层 URL/clamp/脱敏保留。
  - handler/broker 状态机/generation/UI/CLI/存储不变。
- 新域测试 `approval requests reject empty, control or unbounded display fields`：
  非法 toolName(空/空格)、target(空/空白/换行/4097)、actions(空/33项/空项/
  控制字符/4097/总>16384) 均 throwsArgumentError；合法边界 32×'press Tab'
  接受且 actions add 抛 UnsupportedError。定向 domain input_approval_test 5 tests
  全过；实际 UI chat_controller_test 16 tests全过（Fake ApprovalGateway request
  通过新构造器）。新增1 test：domain47→48，总测试348→**349**。
- 自动化证据（**349 测试**通过：domain48/contracts2/adapters238/UI36/app25；
  format145、架构75文件0违规、`flutter analyze` 无问题、Windows Release 成功）：
  无新依赖/存储/接口字段。
- 未验证/限制：不证明目标/动作语义脱敏；真实敏感值仍由工具层 redaction 及其
  既有测试负责；未做其他平台/真实模型 A/B；完整 CUA/工程深化待续。

### 4.161 LH-130 desktop_interact selector 拒绝全部 ASCII 控制字符（2026-12-21）
- 修复（`observation_tools.dart`，R1+0/无 schema/依赖/权限变化）：
  `_desktopInteract.readSelector` 原只拒 NUL/CR/LF，tab 等其它 ASCII 控制字符
  可进入 selector；改为 `_hasAsciiControl(raw)`（U+0000..001F/007F）。错误文案
  保留 `$field must be a non-empty single-line string of at most 200 characters`，
  括号由 `(no NUL).` 改为 `(no ASCII control characters).`；长度1..200/空拒绝/
  四选一 selector/审批前零动作不变。value set_value 仅拒 NUL 且≤2000 的语义不改
  （value 在审批中 redacted，多行文本可能合法）。
- 既有 `desktop_interact validates input before approval` cases 增
  `name:'a\tb'` 负例 → isError/single-line 错误/approvals0；原 newline case保持。
  定向 validation test passed；无新增测试函数（测试数保持 **349**）。
- 自动化证据（**349 测试**通过：domain48/contracts2/adapters238/UI36/app25；
  format145、架构75文件0违规、`flutter analyze` 无问题、Windows Release 成功）：
  无新依赖/存储。
- 未验证/限制：未改 value 文本语义/其他平台/真实模型 A/B；完整 CUA/工程深化待续。

### 4.162 LH-131 browser_interact selector 拒绝全部 ASCII 控制字符（2026-12-21）
- 修复（`observation_tools.dart`，R1+0/无 schema/依赖/权限变化）：
  `_parseBrowserActions` click/fill selector 原仅拒 NUL/CR/LF，tab 等仍可进入；
  改为 `_hasAsciiControl(rawSelector)`（U+0000..001F/007F）。错误文案保留前缀
  `selector must be a non-empty single-line string of at most 200 characters`，
  括号改为 `(no ASCII control characters).`；空/≤200/敏感 selector 拒绝等不变。
  `_browserInteract` URL 边界也由内联正则改用同一 `_hasAsciiControl`（行为/2048
  上限不变）。fill text 与 desktop set_value 值语义不改（仅拒 NUL；多行/制表
  内容可能合法且审批中 redacted）。
- 既有 validation cases 增 tab click selector `'#inc\t'` 与 newline fill selector
  `'#inc\n'` 两负例 → isError/single-line、approvals0；原超长/换行 URL、file URL、
  敏感 selector、screenshot bool/fill 组合 cases保持。定向 validation test passed；
  无新增测试函数，总测试保持 **349**。
- 自动化证据（**349 测试**通过：domain48/contracts2/adapters238/UI36/app25；
  format145、架构75文件0违规、`flutter analyze` 无问题、Windows Release 成功）：
  无新依赖/存储。
- 未验证/限制：未改 fill text/value 内容语义/其他平台/真实模型 A/B；完整 CUA/
  工程深化待续。

### 4.163 LH-132 工具返回截图在 UI 展开工具结果中展示（2026-12-21）
- 数据流：`ToolOutput.structured` host-only → `ModelToolCallFinished.images` →
  `ChatToolCall.images` → 展开 tool-content 的「工具截图」预览；不新增模型/提示/
  权限/网络/存储，R1+0。
- domain `ModelToolCallFinished` 新 `List<MessageImage> images = const []`；
  equality/hash 含图像 mediaType/name/bytes 内容（`_sameImages`）；toString 带
  images 数量；旧 const 构造/事件兼容。新 domain test `tool-call finished events
  compare host-only images by content`（equal/hash相同、不同bytes不等、默认空）
  passed → domain 48→49。
- gateway adapter：`SlhToolResult.images` 非空时 `ToolOutput.structured` =
  `{'images':[{'media_type','bytes','name'}]}`；无图像 null。vendor structured
  host-facing 不送模型不截断；model-facing ImageBlock 原样保留。
  `_toolResultImages` 防御解析：Map/images List≤4、media_type String/bytes List、
  MessageImage.fromBytes校验/规范化、mediaType 一致，畸形项忽略不影响模型流；
  ToolResultEvent 映射 images 到 ModelToolCallFinished。
  现有 `_ImageReturningTool` gateway test 与 LH-128 真实 browser screenshot
  gateway test 增断言 finished.images 数量/bytes（后者 bytes==artifact）passed。
- UI：ChatToolCall 新 `images`（copyWith保持/可覆盖）；controller 从
  ModelToolCallFinished(:images) 映射；展开 tool-content 在结果段后显示
  「工具截图」「工具实际返回 N 张图像」+ Wrap 复用 `_EntryImage`（key
  `entry-image-tool-<entryId>-<callId>-<index>`，tooltip=image.name）；
  折叠时隐藏；不改 Image.memory/errorBuilder/主题尺寸。
- 新 UI widget test `renders validated tool-returned images in the expanded tool
  result`：发送→开始→展开→finished(images PNG)→preview/key/文本/tooltip 存在→
  折叠后不存在→close；passed。UI 36→37；新增2 tests，总测试349→**351**。
- 自动化证据（**351 测试**通过：domain49/contracts2/adapters238/UI37/app25；
  format145、架构75文件0违规、`flutter analyze` 无问题、Windows Release 成功）。
- 未验证/限制：无真实 Windows GUI 手工点验/DPI/长列表视觉回归/放大下载；widget
  test用真实PNG bytes+真实Image.memory；不覆盖第三方其他图像工具；未做真实模型
  视觉闭环/A/B；完整 CUA/工程深化待续。

### 4.164 LH-132 后重复 adapters/UI 稳定性验证（2026-12-21）
- 目的：新增 host-only tool images→UI Image.memory 功能后复查完整套件稳定性。
- 结果（compact，独立进程；HEAD `f425342` 生产等同 `09bb8ca`）：
  - adapters extra run 1：`01:03 +238: All tests passed!`
  - adapters extra run 2：`00:52 +238: All tests passed!`
  - UI repeat：`00:04 +37: All tests passed!`
  - 加上 LH-132 全量门首轮（adapters238/UI37）已连续3次通过；日志
    `/tmp/slh_adapters_lh132_full.log`、`/tmp/slh_adapters_lh132_stability_1.log`、
    `_2.log`、`/tmp/slh_ui_lh132_stability_ui.log`（临时未入库）。
- 最近完整门基线：351 tests（domain49/contracts2/adapters238/UI37/app25）、
  format145、架构75文件0违规、`flutter analyze` 无问题、Windows Release 成功；
  本轮无生产/测试变化。
- 限制：本机 Windows 重复通过不构成其他平台/无偶发保证；完整 CUA/工程深化待续。

### 4.165 C4 验收索引同步到 LH-132（2026-12-21，文档）
- `docs/tasks/c4-controlled-input-acceptance-status.md` 刷新到 LH-132：
  browser_interact 行加入 LH-128 fake model ImageBlock 接缝、LH-131 selector
  边界、LH-132 host-only structured→事件→UI 展开真实 Image.memory widget 预览；
  desktop_interact 行加入 LH-127 availability（browser）/LH-130 selector controls；
  验收门模型/UI 条注明“已证明 fake model 请求快照/UI widget 预览，不宣称真实
  视觉模型理解或真实 GUI 手工验收”。ADR 0010 §7 增后续接缝验证记录。
- 纯文档刷新，不新增授权/代码/依赖；当前完整门基线仍为 351 tests
  （domain49/contracts2/adapters238/UI37/app25，见 §4.163）。

### 4.166 LH-133 host-only 工具截图不进入后续出站提示历史的回归测试（2026-12-21）
- 仅新增 UI controller 测试（生产/R1/schema/prompt/依赖不变）：
  `chat_controller_test.dart` 新
  `keeps host-only tool images out of later outgoing prompt history`。
- 设置：PNG MessageImage tool-shot.png；ScriptedGateway 两轮，首轮
  ModelToolCallStarted(browser_interact) + ModelToolCallFinished(output,
  images:[image]) + delta + ModelCompleted，第二轮 delta 'Second answer.' +
  ModelCompleted；testConnection(..., assembler: FakePromptAssembler(),
  visionEnabled:true)。
- 断言：
  - 首轮后 assistant entry.toolCalls.single.images==[image]；第一出站 prompt
    所有 messages.images empty（图像未被当 user 图像重发）；
  - 第二次 send 后 gateway.prompts==2；最后 prompt messages==3
    (user/assistant/user)，每 message.images empty、isTool false；
    assembler.histories.last 所有 images empty；
  - 历史 assistant entry 的 toolCalls.single.images 仍 [image]（UI host-only保留）。
- 定向 passed；新增1 UI test：UI37→38，总测试351→**352**；format145、架构75不变。
- 自动化证据（**352 测试**通过：domain49/contracts2/adapters238/UI38/app25；
  format145、架构75文件0违规、`flutter analyze` 无问题、Windows Release 成功）。
- 未验证/限制：仅 UI controller fake gateway 历史断言；未验证 vendor gateway 实际
  HTTP 网络包/真实模型视觉闭环/其他平台；完整 CUA/工程深化待续。

### 4.167 LH-134 gateway 解析 host-only 工具图像避免重复整图复制（2026-12-21）
- 优化（`harness_model_gateway.dart`，R1+0/无 schema/接口/依赖/行为变化）：
  LH-132 `_toolResultImages` 先 `List<int>.from(bytes)` 再
  `MessageImage.fromBytes`（内部又 `Uint8List.fromList(bytes).asUnmodifiableView()`），
  每张 tool image/每次事件转换多一次高至16MiB缓冲区复制。改为明确分支：
  `bytes is Uint8List` 或 `bytes is List<int>` 直接作为 typed `imageBytes`
  传 `MessageImage.fromBytes`；其它 List 类型 continue 忽略（等效 best-effort）；
  MessageImage 内部规范化/PNG-JPEG-WebP-GIF/≤16MiB/name≤255 校验不变。
  每图解析从2次全量复制降为1次；未改 UI/host-only/不重发模型/不写盘/vendor。
- 测试：既有 `harness_model_gateway_test.dart` 19 tests（含 generic image 与
  LH-128 真实 browser screenshot）定向 compact `00:01 +19: All tests passed!`；
  无新增测试函数，总测试保持 **352**。
- 自动化证据（**352 测试**通过：domain49/contracts2/adapters238/UI38/app25；
  format145、架构75文件0违规、`flutter analyze` 无问题、Windows Release 成功）。
- 未验证/限制：未做 microbenchmark/内存峰值测量，不声称具体 MiB/延迟收益；
  未改真实模型视觉闭环/其他平台；完整 CUA/工程深化待续。

### 4.168 LH-135 浏览器只读/受控截图统一正尺寸与≤16384px 边界（2026-12-21）
- 修复（新内部 `screenshot_png_bounds.dart` + `observation_tools.dart`，R1+0/
  无 schema/prompt/权限/依赖）：
  - `maxScreenshotDimension=16384`；`hasBoundedPngDimensions(List<int> bytes)`：
    len<24 false；大端 IHDR width(16..19)/height(20..23)；>0且≤16384；不检查
    signature/IHDR type（caller 原 `_hasPngSignatureAndHeader` 先做）；未公共导出。
  - browser_screenshot normal/element/full_page 三只读路径在 signature/16MiB
    校验后、sha/输出/keepArtifact前新增维度检查；失败 error
    `Headless browser screenshot dimensions must be positive and at most 16384px
    per axis; no artifact was retained.`；keepArtifact仍false，finally删除临时。
  - `_captureInteractScreenshot` 由内联 width/height检查改为 helper，错误文案
    `screenshot dimensions must be positive and at most 16384px per axis; no
    artifact was retained`；width/height tuple/文件清理/审批行为不变。
- 新 `screenshot_png_bounds_test.dart` 1 test：
  1x1 & 16384x16384 accepted；0x1/1x0/16385x1/1x16385/0x7FFFFFFFx1 rejected；
  <24 bytes rejected；定向 passed。真实浏览器 screenshot/interact 在完整套件
  回归。新增1 test：adapters238→**239**，总测试352→**353**；新源码文件
  arch75→76、新测试文件 format145→147。
- 自动化证据（**353 测试**通过：domain49/contracts2/adapters239/UI38/app25；
  format147、架构76文件0违规、`flutter analyze` 无问题、Windows Release 成功）。
- 未验证/限制：helper 边界测试不注入假浏览器；真实正常截图仅覆盖常规尺寸；
  未做异常 CDP/其他平台/真实模型 A/B；完整 CUA/工程深化待续。

### 4.169 LH-136 截图校验完整 PNG signature/IHDR chunk header（2026-12-21）
- 修复（`screenshot_png_bounds.dart`+`observation_tools.dart`，R1+0/无新文件/
  schema/prompt/依赖/权限）：
  - 新 `hasValidPngIhdrHeader(List<int>)`：length≥33；精确 PNG 8-byte signature；
    bytes8..11 big-endian chunk length==13；bytes12..15=='IHDR'；不校验 CRC/
    pixel payload/完整解码（下游 Image decoder/MessageImage 负责）；注释明确。
  - observation_tools 删除旧 `_hasPngSignatureAndHeader`（只检≥24 bytes、
    signature/IHDR type），normal/element/full_page 与 interact 共4调用改用
    helper；失败原错误文案/不保留 artifact；LH-135 正尺寸/≤16384 helper 保持。
- `screenshot_png_bounds_test.dart` 新 test
  `PNG header requires a complete signature and IHDR chunk`：33-byte完整
  signature+IHDR length13+dims 接受；24-byte截断/ chunk length12 / IHDR type
  首字节改X / signature首字节改0 拒绝；原维度 cases保持。
- 定向 `screenshot_png_bounds_test.dart`+`observation_tools_test.dart`+
  `controlled_input_tools_test.dart` 共 **25 tests passed**（含真实 Chrome/Edge
  截图/并发/UIA）；新增1 test：adapters239→**240**，总测试353→**354**；
  format147、架构76不变。
- 自动化证据（**354 测试**通过：domain49/contracts2/adapters240/UI38/app25；
  format147、架构76文件0违规、`flutter analyze` 无问题、Windows Release 成功）。
- 未验证/限制：不验证 CRC/像素解码/恶意浏览器/CDP 进程；真实正常浏览器输出回归，
  未做其他平台/真实模型 A/B；完整 CUA/工程深化待续。

### 4.170 C4 验收索引同步到 LH-136（2026-12-21，文档）
- 状态索引标题/浏览器行刷新到 LH-136：补充 LH-135 正尺寸/≤16384 与 LH-136
  完整 PNG signature/IHDR chunk header 边界统一、helper确定性测试+真实正常
  截图回归；ADR 0010 §7 追加截图边界补充，明确不验证 CRC/完整像素解码/异常CDP。
- 纯文档更新，不新增授权/代码/依赖；当前完整门基线 **354 tests**
  （domain49/contracts2/adapters240/UI38/app25，见 §4.169）。

### 4.171 LH-136 后重复 adapters/UI 稳定性验证（2026-12-21）
- 目的：LH-135/136 统一正尺寸与完整 PNG IHDR header 校验后，复查真实截图像素
  路径周边全套件稳定性。
- 结果（compact，独立进程；HEAD `b4d9258`，文档差异，生产同 `14d684f`）：
  - adapters extra run 1：`00:50 +240: All tests passed!`
  - adapters extra run 2：`00:50 +240: All tests passed!`
  - UI repeat：`00:04 +38: All tests passed!`
  - 加上 LH-136 全量门首轮（adapters240/UI38）已连续3次通过；日志
    `/tmp/slh_adapters_lh136_full.log`、`_stability_1.log`、`_stability_2.log`、
    `/tmp/slh_ui_lh136_stability_ui.log`（临时未入库）。
- 当前完整门基线：**354 tests**（domain49/contracts2/adapters240/UI38/app25）、
  format147、架构76文件0违规、`flutter analyze` 无问题、Windows Release 成功；
  本轮无生产/测试变化。
- 限制：本机 Windows 重复通过不构成其他平台/无偶发保证；完整 CUA/工程深化待续。

### 4.172 LH-137 浏览器截图校验 IHDR chunk CRC32（2026-12-21）
- 修复（`screenshot_png_bounds.dart`，R1+0/无新文件/schema/依赖/权限）：
  `hasValidPngIhdrHeader` 在 signature/length13/type IHDR 后校验 IHDR CRC：
  私有 `_pngCrcTable`（256项，多项式0xEDB88320）+ `_pngCrc32(bytes,12,29)`
  覆盖 type4 bytes+IHDR data13 bytes，比较 big-endian bytes29..32；仍不验证
  像素数据 CRC/完整 image decode（下游 Image decoder/MessageImage）；四调用
  路径/错误文案/artifact清理/尺寸边界不变；无新导出/依赖。
- 既有 header test fixture 33-byte append IHDR data `[8,6,0,0,0]` + CRC
  `1f 15 c4 89`（Python zlib.crc32=0x1F15C489）；原 truncation/length12/typeX/
  signature0 negative保持；新 wrongCrc 末字节 XOR1 → false。
- 定向 `screenshot_png_bounds_test.dart`+`observation_tools_test.dart`+
  `controlled_input_tools_test.dart` **25 tests passed**（真实浏览器 PNG CRC
  通过）；无新增测试函数，总测试保持 **354**（adapters240/domain49/contracts2/
  UI38/app25）；format147、架构76不变。
- 自动化证据（**354 测试**通过：domain49/contracts2/adapters240/UI38/app25；
  format147、架构76文件0违规、`flutter analyze` 无问题、Windows Release 成功）。
- 未验证/限制：不验证像素数据 CRC/完整解码/恶意浏览器/异常CDP；helper test
  不注入假浏览器；未做其他平台/真实模型 A/B；完整 CUA/工程深化待续。

### 4.173 LH-138 只读 browser_screenshot selector 统一拒绝全部 ASCII 控制字符（2026-12-21）
- 修复（`observation_tools.dart`，R1+0/无 schema/prompt/权限/依赖）：
  `_browserScreenshot` 可选 selector 原仅 `contains('\u0000')`；改为
  `_hasAsciiControl(rawSelector)`（U+0000..001F/007F）；仍要求 String、trim非空、
  ≤200；错误文案 `selector must be a non-empty CSS selector of at most 200
  characters without ASCII control characters.`；普通 selector/非法CSS交由CDP
  诊断/full_page互斥/URL/输出/截图格式/清理不变；与LH-130 desktop、LH-131
  browser_interact单行合同统一；fill text/set_value内容语义不改。
- `observation_tools_test.dart` 新 test
  `browser_screenshot rejects ASCII control characters in selector before launch`：
  `createObservationTools(workspace.path)`，browser_screenshot.call URL
  http://127.0.0.1:9/ + selector `#box\t`/`#box\n`/`#box\r`（不启动浏览器）；均
  isError、含 non-empty CSS selector 与 without ASCII control characters；定向
  passed。
- 新增1 test：adapters240→**241**，总测试354→**355**（domain49/contracts2/
  UI38/app25）；format147、架构76不变。
- 自动化证据（**355 测试**通过：domain49/contracts2/adapters241/UI38/app25；
  format147、架构76文件0违规、`flutter analyze` 无问题、Windows Release 成功）。
- 未验证/限制：未改普通 selector/异常CSS/其他观察工具输入；未做其他平台/真实
  模型 A/B；完整 CUA/工程深化待续。

### 4.174 已确认 C4 AB 范围边界与待用户确认（2026-12-21，round 73）
- 在 LH-138 后检查当前目标/路线图：已确认 C4 切片及邻接边界加固已完成并全绿
  （355 tests；见 §4.173）。继续下一实质 roadmap 项需要用户明确确认（跨平台 CUA、
  更多 UIA actions/桌面截图、原始坐标/用户 profile/登录态/剪贴板等新权限、C5
  更高级长任务/压缩/回放、C6 插件或发布）；这些已在
  `docs/tasks/c4-controlled-input-acceptance-status.md` §3/§4 登记，不能越权开工。
- 本轮只更新验收状态文档/质量记录，无生产/测试改动；保留全绿基线与干净工作树。
  用户确认具体范围后恢复新实现轮次；未冒充完整目标完成。

### 4.175 LH-139 Windows desktop_interact 新增审批后 UIA TogglePattern.Toggle（2026-12-21）
- **用户恢复/范围确认（round 76）**：macOS/Linux 验收先放一放、Windows 版先做好，
  其他全部确认推进、恢复目标自动执行。已在 C4 状态索引 §3/§4 与 AGENTS 记录：
  Windows-first 的更多 UIA actions/桌面截图、原始键鼠/profile/登录态/剪贴板、
  C5 更深长任务/压缩/回放、C6 插件/发布等已授权方向；各仍先 ADR/最小切片/
  权限边界/测试，不把确认当已实现；跨平台实测仍暂缓。
- 生产（无新工具/依赖/存储/网络/公共导出）：
  - `win32_desktop.dart` `performWin32UiaAction` 允许 toggle：patternId10015
    `TogglePattern`，`_comSlot(pattern,3)` 调用无参 Toggle，`_checkHr(hr,
    'IUIAutomationTogglePattern.Toggle')`，finally Release；toggle带value拒绝；
    其它最小化/disabled/offscreen/唯一匹配/预算/20s isolate/审批语义保持；
    set_value password/readOnly、invoke原分支保持。
  - `observation_tools.dart` desktop schema enum增加 toggle；description当前
    **979 chars（约245 token本地粗估；仅gate+有效allowlist时注入，默认关闭）**；
    toggle/invoke带value集合返回 `$action does not accept a value.`；set_value
    仍要求字符串≤2000无NUL；审批 request actions含toggle/selectors/matched；
    toggle输出无value，批准后重验窗口/最小化，无重试。
- 测试：fixture新增真实 Win32 `BUTTON` `Probe toggle` id110 style BS_AUTOCHECKBOX
  (0x03) 位置(210,310,170,32)，WM_COMMAND id110计数并写 `Toggled N` 状态。
  新真实 Windows test `desktop_interact performs real approved UIA toggle without
  value`：toggle+value pre-approval isError/requests0；两次真实批准toggle成功
  （action: toggle/UIA returned success/输出无value=），轮询UIA树看到
  Toggled1/Toggled2；requests2，最后审批 actions含toggle/automation_id="110"/
  无value=。原validation cases更新action错误文案并加toggle带value负例。
  定向passed；新增1 test：adapters241→**242**，总测试355→**356**；
  format147、架构76不变。
- 自动化证据（**356 测试**通过：domain49/contracts2/adapters242/UI38/app25；
  format147、架构76文件0违规、`flutter analyze` 无问题、Windows Release 成功）。
- 未验证/限制：只在标准 Win32 checkbox探针验证 TogglePattern 两次切换，不保证
  所有第三方控件暴露该pattern（缺失即fail-closed）；未做桌面截图/Selection/Scroll/
  Expand/原始坐标/其他平台/真实模型A/B；Windows-first CUA/工程深化待续。

### 4.176 LH-140 Windows desktop_interact 新增审批后 SelectionItemPattern.Select（2026-12-21）
- 生产（无新工具/依赖/存储/网络/公共导出）：
  - `win32_desktop.dart` `performWin32UiaAction` 允许 `select`；select带value拒绝
    `Desktop select does not accept a value.`；patternId `10010`
    `SelectionItemPattern`，`_comSlot(pattern,3)` 调用
    `IUIAutomationSelectionItemPattern.Select`，`_checkHr(hr,
    'IUIAutomationSelectionItemPattern.Select')`，finally Release；原 disabled/
    offscreen/最小化/唯一匹配/预算/20s isolate/审批语义保持；invoke/toggle/
    set_value分支不变。
  - `observation_tools.dart` desktop schema enum增加select；description当前
    **1027 chars（约257 token本地粗估；仅gate+有效allowlist注入，默认关闭）**；
    写明select (SelectionItemPattern.Select,no value)；select带value pre-approval
    返回 `select does not accept a value.`；审批 actions含action select/selectors/
    matched；输出 action: select/无value；窗口重验/异常不重试保持。
- 测试：fixture新增真实 Win32 radio BUTTON `Probe select` id111 style
  BS_AUTORADIOBUTTON(0x09)|WS_GROUP(0x00020000)，位置(20,350,160,32)；WM_COMMAND
  id111 用 SendMessageW BM_GETCHECK(0x00F0) 读取真实checked状态并写
  `Selected yes|no N`；新增 `_sendMessage` lookup。
  新真实 Windows test `desktop_interact performs real approved UIA selection item
  select`：select+value pre-approval error/requests空；批准一次真实select →
  isError false/含action: select/UIA returned success/输出无value=；轮询UIA tree看到
  状态以 `Selected yes` 开头（BM_GETCHECK）；requests==1，审批actions含select/
  automation_id="111"/无value=。定向passed。原validation cases文案更新+select带
  value负例。新增1 test：adapters242→**243**，总测试356→**357**；
  format147、架构76不变。
- 自动化证据（**357 测试**通过：domain49/contracts2/adapters243/UI38/app25；
  format147、架构76文件0违规、`flutter analyze` 无问题、Windows Release 成功）。
- 全量执行观察（如实记录）：首次 `dart test` 并行套件在机器同时运行其它 probe/
  负载时出现3个时序敏感失败（project_checks timeout background缺`hang-start`、
  read-only browser screenshot 20s timeout、real gopls document links 20s timeout）；
  各失败用例单独重跑均 passed；清理本次失败遗留的 UIA probe孤儿进程后，默认
  并行完整 adapters 重跑 `01:30 +243: All tests passed!`；其余 domain/contracts/
  UI/app/build 随后均通过。未修改这些失败区域，不把它们假称无偶发；开放可靠性
  事项：并行重负载下这些真实进程/时限测试仍可能波动，后续需单独调查/稳定化。
- 未验证/限制：只在标准 Win32 radio探针验证 SelectionItem.Select；不保证所有
  第三方控件/列表项支持（缺失即fail-closed）；未做桌面截图/ExpandCollapse/Scroll/
  原始坐标/其他平台/真实模型A/B；Windows-first CUA/工程深化待续。

### 4.177 LH-141 并行负载下时序敏感测试稳定化（2026-12-21）
- 仅测试/文档（生产/R1/schema/prompt/依赖不变），针对 §4.176 如实记录的三项
  并行重负载时序失败：
  - `project_checks_test.dart`：移除 run_check 返回后对初始后台快照即刻
    `contains('hang-start')` 的假设（子进程尚未flush时初始快照可为空）；改为
    `bash_job status` 最多100×50ms 等待真实后台输出出现 hang-start 且状态
    running，再执行原 kill/job tree killed 断言；产品后台/超时逻辑未改。
  - `multi_language_lsp_test.dart`：real gopls document links/code lenses 测试的
    4个调用显式传 `timeout_ms:60000`（工具允许上限），避免并行冷启动20s默认
    超时；其它调用/产品默认不变。
  - `observation_tools_test.dart`：real bounded screenshot 测试提成 `capture()`；
    仅当 isError 且含 `timed out after 20s` 时重试一次，仍要求真实成功 PNG/
    尺寸/证据等全部断言；持续超时仍失败。产品20s默认不变。
- 定向三个 tests passed；完成后的完整门：**357 tests passed**
  （domain49/contracts2/adapters243/UI38/app25；adapters运行 `01:25 +243:
  All tests passed!`）、format147、架构76文件0违规、`flutter analyze` 无问题、
  Windows Release 成功。无新增测试函数/文件/依赖。
- 未验证/限制：仅本机 Windows 该次完整门通过；不保证极端并行负载下无其它偶发；
  未做CI并发矩阵/其它平台/真实模型A/B；Windows-first CUA/工程深化待续。

### 4.178 LH-142 Windows desktop_interact 新增 ExpandCollapsePattern Expand/Collapse（2026-12-21）
- 生产（无新工具/依赖/存储/网络/公共导出）：
  - `win32_desktop.dart`：performWin32UiaAction 允许 `expand`/`collapse`；
    带value拒绝 `Desktop expand|collapse does not accept a value.`；patternId
    `10005` `ExpandCollapsePattern`，expand `_comSlot(3)` →
    `IUIAutomationExpandCollapsePattern.Expand`；collapse `_comSlot(4)` →
    `IUIAutomationExpandCollapsePattern.Collapse`；_checkHr/finally Release；
    最小化/disabled/offscreen/唯一匹配/预算/审批等保持；旧动作分支不变。
  - `observation_tools.dart`：desktop schema enum增加 `expand`,`collapse`；
    description当前 **1095 chars（约274 token本地粗估；gate+有效allowlist才注入）**；
    expand/collapse带value审批前拒绝 `$action does not accept a value.`；
    审批 actions与输出action正确、无value；窗口重验/异常不重试保持。
- 测试：fixture窗口高390→460，新真实 Win32 COMBOBOX `_combo` automation_id112、
  CBS_DROPDOWNLIST(0x03)、位置(210,350,170,100)，SendMessageW CB_ADDSTRING正确
  lParam字符串指针添加Probe one/Probe two + CB_SETCURSEL0；新增 `_postMessage`
  PostMessageW lookup；WndProc id112 CBN_DROPDOWN7/CLOSEUP8 时post WM_APP0x8001，
  延迟用 CB_GETDROPPEDSTATE0x0157 读取真实状态写 `Dropdown open|closed`（避免通知
  回调中读取尚早状态）。期间修正了 CB_ADDSTRING wParam/lParam 传错导致的探针崩溃，
  修正后真实控件正常创建/动作。
  新真实 Windows test `desktop_interact performs real approved UIA expand and
  collapse without value`：expand/collapse带value pre-approval error/requests空；
  fresh collapsed combo批准collapse→success/action: collapse/UIA returned success/
  无value=；再批准expand→success，轮询UIA树出现 `Dropdown open`（真实展开转换）；
  requests2，first actions=collapse、second=expand、均含 automation_id="112"/
  无value=。原validation cases文案更新至6动作+expand/collapse带value负例。
  新增1 test：adapters243→**244**，总测试357→**358**；format147、架构76不变。
- **如实限制**：Win32 combo 展开后真实 UIA tree 暴露两个字段完全相同的代理元素
  （ComboBox||112|ComboBox）；按精确唯一selector合同不能再选它调用collapse完成
  打开→关闭转换。不改唯一合同/不任意挑选匹配；本轮真实证据为 expand 打开状态 +
  collapse 在 collapsed 控件调用成功，**未证明对展开中的真实 combo 执行collapse
  转换**；其它第三方控件未实测。
- 自动化证据（**358 测试**通过：domain49/contracts2/adapters244/UI38/app25；
  format147、架构76文件0违规、`flutter analyze` 无问题、Windows Release 成功）。
- 未验证/后续：桌面截图/Scroll/原始坐标/其它平台/真实模型A/B；Windows-first CUA/
  工程深化待续。

### 4.179 LH-143 Windows desktop_interact 新增多选 AddToSelection／RemoveFromSelection（2026-12-21）
- 生产（无新工具/依赖/存储/网络/公共导出）：
  - `win32_desktop.dart`：允许 `add_to_selection`/`remove_from_selection`；
    带value拒绝 `Desktop $action does not accept a value.`；select/add/remove 共用
    patternId10010 `SelectionItemPattern`，slot switch select3/add4/remove5，
    label分别 Select/AddToSelection/RemoveFromSelection；_checkHr/finally Release；
    其余唯一匹配/disabled/offscreen/最小化/预算/审批/20s isolate保持；旧动作不变。
  - `observation_tools.dart`：desktop schema enum增2动作；description当前
    **1135 chars（约284 token本地粗估；1095→1135 +40≈10 token；仅gate+allowlist
    注入，默认关闭）**；参数校验带value审批前拒绝；审批actions/输出实际action、
    无value；窗口重验/异常不重试保持。
- 测试：fixture新增真实 Win32 multiselect LISTBOX `_list`（automation_id113，
  LBS_MULTIPLESEL(0x0008)|WS_VSCROLL(0x00200000)|WS_TABSTOP，位置(350,310,95,140)）；
  SendMessageW LB_ADDSTRING(0x0180)正确lParam字符串指针插入Probe Alpha/Beta/Gamma；
  WndProc id113 LBN_SELCHANGE 用LB_GETSELCOUNT写状态（核对并修正曾误用0x0192
  LB_SETTABSTOPS→正确0x0190 LB_GETSELCOUNT）。
  新 test helper `_listSelectedCount(hwnd)` 用user32 FindWindowExW 查LISTBOX子hwnd+
  SendMessageW LB_GETSELCOUNT 读取真实选择数（避免依赖异步父通知）。
  新真实 Windows test `desktop_interact performs real approved UIA multiselect
  add and remove`：两动作带value pre-approval error/requests空；审批 add Beta→
  实测count1；add Gamma→count2；remove Beta→count1；每次result success/action正确/
  UIA returned success/无value=；requests3；first/last actions含add/remove及名称、
  全部无value=。定向passed。原validation cases文案更新至8动作并加两动作带value
  负例。新增1 test：adapters244→**245**，总测试358→**359**；format147、架构76不变。
- 自动化证据（**359 测试**通过：domain49/contracts2/adapters245/UI38/app25；
  format147、架构76文件0违规、`flutter analyze` 无问题、Windows Release 成功）。
- 未验证/限制：只在标准Win32 multiselect ListBox探针验证；不保证所有第三方控件
  暴露多选/支持AddToSelection；缺失/不支持即fail-closed；未做桌面截图/Scroll/
  原始坐标/其它平台/真实模型A/B；Windows-first CUA/工程深化待续。

### 4.180 LH-144 Windows 只读 desktop_screenshot 窗口截图（2026-12-21）
- 新内部 platform/win32_desktop_screenshot.dart（架构76→77；R1新工具；无新依赖/
  网络/存储后端）：
  - 常量 maxDesktopScreenshotDimension4096/maxDesktopScreenshotPixels16M。
    captureWin32WindowPng：user32 GetWindowRect/GetWindowDC/PrintWindow
    (PW_RENDERFULLCONTENT2)/ReleaseDC + gdi32 CreateCompatibleDC/Bitmap/
    SelectObject/BitBlt(SRCCOPY fallback)/GetDIBits32bpp BI_RGB top-down/
    DeleteObject/DeleteDC；positive/≤4096/≤16M像素校验；BGRA→opaque RGBA
    alpha255；ZLibEncoder(level6)+PNG IHDR RGBA8/每行filter0/IDAT/IEND/CRC32；
    ≤16MiB artifact边界；对象finally释放；Windows-only；不写盘/无输入/激活。
- observation_tools 新只读 `desktop_screenshot`（createObservationTools同列；
  Windows以外返回错误）：description374 chars≈94 token本地粗估；schema仅hwnd
  integer min1；maxOutputChars4000。_desktopScreenshotTool校验Windows/hwnd/
  isCurrentTopLevelWindow/非最小化；capture异常error无artifact；校验PNG header/
  dimensions；写system temp `slh_desktop_screenshots/window_<stamp>_<pid>_
  <Random.secure32bit>.png`；失败删自身；成功保留temp artifact+MessageImage；
  输出read-only说明/path/bytes/width/height/sha256/pixels untrusted；≤4000；
  不写workspace/不输入/不激活/不OCR/不上传。用户已明确确认Windows-first其他方向
  推进；仅只读截图新增能力无逐调用批准，但只显式窗口/observe工具暴露。
- 新真实 Windows test `desktop_screenshot captures a real bounded Windows window
  PNG artifact`：启动真实probe480x460；hwnd0 positive integer错误；真实call→
  isError false/Observed Windows window screenshot/read-only/width480/height460/
  images1 image/png/PNG signature；解析artifact path存在/不在workspace/
  bytes==MessageImage.bytes/bytes与sha256输出一致/text≤4000；tearDown删artifact。
  定向passed。新增1 test：adapters245→**246**，总测试359→**360**；format148、
  架构77。
- 自动化证据（**360 测试**通过：domain49/contracts2/adapters246/UI38/app25；
  format148、架构77文件0违规、`flutter analyze` 无问题、Windows Release 成功）。
- 未验证/限制：只在自建Win32 probe窗口验证；未验证真实第三方/硬件加速/DirectX/
  受保护窗口/多显示器/DPI缩放/高DPI/透明分层/UAC提升/BitBlt遮挡差异；窗口像素
  可能敏感（显式请求/只读非激活/只system temp）；未做其他平台/真实模型视觉闭环/
  A/B；Windows-first CUA/工程深化待续。

### 4.181 LH-145 desktop_screenshot 真实窗口像素内容解码回归（2026-12-21）
- 仅测试/文档（生产/R1/schema/依赖不变）：`desktop_input_tools_test.dart` 新真实
  Windows test `desktop_screenshot PNG carries varied opaque pixels from the real
  window`：启动真实probe480x460；断言spec.readOnly true/inputSchema properties keys
  仅['hwnd']；实际截图success；手工解析PNG chunks（offset8 length大端/type/数据、
  收集IDAT）+ZLibDecoder解压，raw长度==(480*4+1)*460；每4行filter0、每4列alpha255；
  RGB颜色set大小>5（真实窗口白底/灰按钮/黑字等多色，非空白图）；tearDown删除
  artifact/停止probe。定向passed。新增1 test：adapters246→**247**，总测试360→
  **361**；format148、架构77不变。
- 自动化证据（**361 测试**通过：domain49/contracts2/adapters247/UI38/app25；
  format148、架构77文件0违规、`flutter analyze` 无问题、Windows Release 成功）。
- 未验证/限制：仅自建Win32 probe；不验证真实第三方/硬件加速/受保护窗口/高DPI/
  多屏视觉质量；不声称OCR/语义；其它平台/真实模型A/B未做；Windows-first CUA/
  工程深化待续。

### 4.182 LH-146 desktop_screenshot 最小化/失效 hwnd 拒绝与无 artifact 残留测试（2026-12-21）
- 仅测试/文档（生产/R1/schema/依赖不变）：`desktop_input_tools_test.dart` 新真实
  Windows test `desktop_screenshot refuses minimized or stale hwnd without
  retaining artifacts`：
  - `_startInputProbe(minimized:true)` 启动真实最小化Win32 probe；
  - createObservationTools找desktop_screenshot；记录system temp
    `slh_desktop_screenshots` 目录现有路径集合before；
  - call hwnd → isError true、文本含 `minimized` 与 `no capture was performed`；
  - call stale hwnd2147483000 → isError true、含 `not a current visible top-level
    window`；
  - artifact目录现有路径集合减before为空；tearDown停止probe；定向passed。
  - 新增1 test：adapters247→**248**，总测试361→**362**；format148、架构77不变。
- 自动化证据（**362 测试**通过：domain49/contracts2/adapters248/UI38/app25；
  format148、架构77文件0违规、`flutter analyze` 无问题、Windows Release 成功）。
- 未验证/限制：仅自建Win32 probe失败路径；未验证capture API异常/真实第三方/
  硬件加速/受保护窗口/高DPI/其它平台/真实模型A/B；Windows-first CUA/工程深化待续。

### 4.183 LH-147 desktop_screenshot 有符号 RECT 支持负位置窗口（2026-12-21）
- 修复（`win32_desktop_screenshot.dart`，R1+0/无新接口/依赖/权限变化）：
  `_Rect` 的 left/top/right/bottom FFI 字段由 `@Uint32()` 改为 `@Int32()`，匹配
  Win32 RECT LONG/32-bit signed；right-left/bottom-top 可在多屏/主屏左侧负坐标
  正确得到正宽高；其它捕获/PNG/边界/释放/错误语义不变；无字段/公开类型新增。
- 测试：desktop_input_tools_test 新 helper `_moveWindow` 用 user32
  SetWindowPos(SWP_NOSIZE|SWP_NOZORDER=0x0005) 移动真实probe到(-120,120)；
  新真实 Windows test `desktop_screenshot handles a window positioned at negative
  coordinates`：desktop_screenshot call→isError false/width480/height460/artifact
  存在且length>100；tearDown删artifact/停止probe；定向passed；原positive probe
  像素/拒绝测试保持。新增1 test：adapters248→**249**，总测试362→**363**；
  format148、架构77不变。
- 自动化证据（**363 测试**通过：domain49/contracts2/adapters249/UI38/app25；
  format148、架构77文件0违规、`flutter analyze` 无问题、Windows Release 成功）。
- 未验证/限制：仅单机Windows窗口移至负x，不验证物理多显示器/跨屏/DPI/高DPI/
  负top/受保护/硬件加速窗口；其它平台/真实模型A/B未做；Windows-first CUA/
  工程深化待续。

### 4.184 LH-148 ScrollPattern 探针调查（未实现，代码已回滚；2026-12-21）
- Windows-first 尝试给 desktop_interact 加 scroll_down/scroll_up
  （UIA_ScrollPatternId10003，ScrollPattern.Scroll slot3，LargeIncrement3/
  LargeDecrement0/NoAmount2），fixture ListBox增加额外30项、尝试真实滚动验证。
- 结果：真实 Win32 multiselect LISTBOX 的 UIA 代理不暴露 ScrollPattern：
  desktop_interact error `Matched UIA element does not expose ScrollPattern
  (HRESULT 0x00000000); no action was performed.` 未弱化fail-closed/未提交
  未验证动作。
- 全部实验改动使用git restore恢复到已全绿HEAD e9ae31e（LH-147）；新增仅此
  investigation task card与本节记录。没有生产/测试/依赖变化，363 tests/format148/
  架构77基线不变；本轮未重跑全量。后续需另找支持控件/设计后再实现，不宣称已支持scroll。
- 完整记录：docs/tasks/lh148-scroll-pattern-probe-investigation.md。

### 4.185 LH-149 desktop_screenshot 四并发 artifact 唯一性回归（2026-12-21）
- 仅测试/文档（生产/R1/schema/依赖不变）：`desktop_input_tools_test.dart` 新真实
  Windows test `concurrent desktop screenshots retain four distinct temp artifacts`：
  真实Win32 probe上 `Future.wait` 4次 desktop_screenshot(hwnd)；每次success，
  解析artifact path并tearDown删；各文件存在/前8字节PNG signature；路径集合
  length==4且均含window_/.png；定向passed。新增1 test：adapters249→**250**，
  总测试363→**364**；format148、架构77不变。
- 自动化证据（**364 测试**通过：domain49/contracts2/adapters250/UI38/app25；
  format148、架构77文件0违规、`flutter analyze` 无问题、Windows Release 成功）。
- 同时保留LH-148 ScrollPattern调查：未实现、已回滚；最终树无scroll动作。
- 未验证/限制：仅单机并发4次自建probe；未跨进程/长时间压力/真实第三方/高DPI/
  多屏/其它平台/真实模型A/B；Windows-first CUA/工程深化待续。

### 4.186 LH-150 Windows desktop_send_key 审批后 Enter/Tab/Escape 单键输入（2026-12-21）
- 生产（用户确认Windows-first raw keys方向；R1有界，仅desktopInteract gate+有效
  allowlist时app暴露）：
  - 新 platform/win32_desktop_key.dart（arch77→78；format148→149）：
    postWin32VirtualKey(hwnd,key)仅Enter13/Tab9/Escape27；PostMessageW WM_KEYDOWN
    0x0100(lParam1) + WM_KEYUP0x0101(lParam0xC0000001)到显式hwnd；失败false；
    Windows-only；无文本/修饰/坐标/全局hook/焦点/激活。
  - observation_tools createControlledInputTools新desktopRawKeys=false参数；true
    才追加 desktop_send_key；description **489 chars≈123 token本地粗估**；
    schema hwnd integer min1 + key enum Enter/Tab/Escape required、
    additionalProperties false、maxOutputChars4000、readOnly=false；
    `_desktopSendKey`校验Windows/hwnd/key/currentTopLevel/nonminimized/allowlist；
    逐调用SlhInputApprovalRequest(toolName desktop_send_key,target bounded hwnd+
    process/title,actions press key+PostMessage only/one approval)；denied/no
    surface零消息；批准后重验current/minimized/window title/process；调用失败
    error delivery未确认；成功文案明确投递post不代表应用行为、需read-only观察。
  - chat_bootstrap/cli_code_session只在既有desktopInteract gate开时传
    desktopRawKeys:true；默认关闭不暴露；未改prompt资产/其它工具schema。
- 测试：fixture WndProc处理WM_KEYDOWN0x0100：_keyPresses++并写
  Key Enter/Tab/Escape N状态。新真实Windows test
  `desktop_send_key sends approved Enter and Tab to the allowlisted window only`：
  broker approved计数；desktopRawKeys:true factory含desktop_interact+
  desktop_send_key；F5无效key pre-approval error/requests空；真实Enter→UIA tree
  Key Enter1；真实Tab→Key Tab2（累计）；requests2 toolName desktop_send_key/
  actions含press key Enter/Tab/target含hwnd+process；定向passed。新增1 test：
  adapters250→**251**，总测试364→**365**；format149、架构78。
- 自动化证据（**365 测试**通过：domain49/contracts2/adapters251/UI38/app25；
  format149、架构78文件0违规、`flutter analyze` 无问题、Windows Release 成功）。
- 全量执行观察：首次并行完整adapters因机器负载出现 project_checks real
  pass/fail evidence test 30s TimeoutException；该test单独重跑3s passed，随后
  默认并行完整adapters `01:28 +251: All tests passed!`；UI38/app25/build随后
  通过。未修改该区域，如实保留偶发限制；继续避免假称永不稳定。
- 未验证/限制：仅在自建WndProc验证；未验证真实第三方/焦点子控件/键盘布局/
  Enter默认按钮/Tab导航/IME/模态窗口；不支持文本/组合键/鼠标坐标/全局输入；
  不保证目标应用行为，仅post消息证据；未做跨平台/真实模型A/B；Windows-first CUA/
  工程深化待续。

### 4.187 LH-151 Windows desktop_click 审批后客户端左键单次点击（2026-12-21）
- 生产（用户确认Windows-first raw mouse方向；R1有界，仅desktopInteract gate开时app暴露）：
  - 新platform/win32_desktop_mouse.dart（arch78→79/format149→150）：
    win32ClientSize GetClientRect正宽高；postWin32ClientLeftClick PostMessageW
    WM_MOUSEMOVE0x0200/WM_LBUTTONDOWN0x0201 wParam1/WM_LBUTTONUP0x0202，
    client点(y<<16)|x，0..0xFFFF；Windows-only；无光标移动/全局hook/焦点/激活。
  - observation_tools createControlledInputTools新desktopRawMouse=false参数；
    true才追加desktop_click；schema hwnd min1 + x/y int0..4095 required/
    additionalProperties false/readOnly=false/maxOutputChars4000；handler Windows/
    hwnd/x/y/current visible nonminimized/allowlist/GetClientRect bounds；逐调用
    SlhInputApprovalRequest toolName desktop_click,bounded target hwnd/process/title,
    actions left click at client(x,y) inside WxH+PostMessage only；denied零消息；
    批准后重验current/minimized/identity/client area；post失败error；成功不确认
    应用行为、提示read-only观察；无右键中键/双击/拖动/文本/键盘组合。
  - chat_bootstrap/cli_code_session只在desktopInteract gate开时传
    desktopRawMouse:true；无新依赖/网络/存储/默认可写权限。
- 测试：fixture WndProc WM_LBUTTONDOWN0x0201解析x/y lParam低/高16并写
  `Clicked x,y N`。新真实Windows test `desktop_click posts approved client clicks
  only inside the window bounds`：broker approved计数；desktopRawMouse:true找
  desktop_click；x=-1/y=5000/client外(400,459) pre-approval error/requests空；
  真实批准(100,100)→UIA tree Clicked100,1001；(120,130)→Clicked120,1302；
  requests2 toolName desktop_click/actions含客户端坐标/target含hwnd；定向passed。
  新增1 test：adapters251→**252**，总测试365→**366**；format150、架构79。
- 自动化证据（**366 测试**通过：domain49/contracts2/adapters252/UI38/app25；
  format150、架构79文件0违规、`flutter analyze` 无问题、Windows Release 成功）。
- 未验证/限制：只在自建WndProc窗口验证；未验证真实第三方/现代应用/焦点子控件/
  右键中键/双击拖动/真实光标/高DPI/其它平台/真实模型A/B；不保证应用行为，仅post
  消息证据；Windows-first CUA/工程深化待续。

### 4.188 LH-152 Windows desktop_type_text 审批后 WM_CHAR 有界脱敏文本输入（2026-12-21）
- 生产（用户确认Windows-first raw keyboard/text方向；默认隐藏）：
  - 新platform/win32_desktop_text.dart（arch79→80/format150→151）：
    postWin32TextChars(hwnd,text)校验1..200 UTF-16 code units、拒绝ASCII控制
    (<0x20/0x7F)；每unit PostMessageW WM_CHAR0x0102 wParam=unit lParam1到显式hwnd；
    失败false；Windows-only；无剪贴板/IME/修饰键/坐标/全局hook/焦点/激活。
  - observation_tools createControlledInputTools新desktopRawText=false；true才加
    desktop_type_text；schema hwnd min1 + text string min1 max200 required/
    additionalProperties false/readOnly=false/maxOutputChars4000；description说明
    限制/脱敏/delivery不确认app行为；handler Windows/hwnd/字符串边界/current
    visible nonminimized/allowlist；逐调用审批 toolName desktop_type_text/bounded
    target/actions text `<redacted: N chars>` + WM_CHAR only；denied零消息；批准
    后重验current/minimized/identity；postWin32TextChars；失败error；成功输出
    text脱敏+长度、不含原文，提示read-only验证；无其他动作。
  - chat_bootstrap/cli_code_session只在desktopInteract gate开时传desktopRawText:
    true；默认不暴露；无新依赖/网络/存储/剪贴板/IME。
- 测试：fixture WndProc WM_CHAR0x0102累计_typed写 `Typed <text> N` 真实状态；
  新真实Windows test `desktop_type_text sends approved printable chars and
  redacts the payload`：空/换行/NUL pre-approval error/requests空；批准'Az9'→
  success/输出与审批actions含`<redacted: 3 chars>`且不含Az9；requests1 toolName
  desktop_type_text；真实UIA tree `Typed Az9 3`；定向passed。新增1 test：
  adapters252→**253**，总测试366→**367**；format151、架构80。
- 自动化证据（**367 测试**通过：domain49/contracts2/adapters253/UI38/app25；
  format151、架构80文件0违规、`flutter analyze` 无问题、Windows Release 成功）。
- 测试互作如实记录：首次并行全量发现新增fixture WM_CHAR处理器把先前
  desktop_send_key Enter消息经TranslateMessage生成的`\r`WM_CHAR也累计为Typed
  状态，覆盖Key Enter证据；修正fixture WM_CHAR仅处理可打印>=0x20且!=0x7F，
  不改变生产代码；两定向均passed，完整adapters重跑 `01:19 +253: All tests
  passed!`，UI/app/build随后通过。
- 未验证/限制：仅自建WndProc窗口；未验证真实第三方/焦点子控件/键盘布局/IME/
  Unicode代理对组合/剪贴板/密码控件/模态窗口/高DPI/其它平台/真实模型A/B；
  不保证目标应用行为；文本在内存消息队列/审批与输出脱敏但目标窗口自身可能保留；
  Windows-first CUA/工程深化待续。

### 4.189 C4 验收索引同步到 LH-152（2026-12-21，文档）
- 刷新 c4-controlled-input-acceptance-status 标题到 LH-152，新增 §1.1 LH-139～152
  Windows-first 增量：UIA多动作真实探针/限制、desktop_screenshot像素与并发边界、
  desktop_send_key/click/type_text有界消息+审批/脱敏/探针、LH-148 scroll未实现回滚；
  结论更新当前367 tests/format151/arch80。纯文档，无生产/测试/依赖变化。

### 4.190 LH-153 desktop_click 支持 left/right/middle 单次点击（2026-12-21）
- 生产：win32_desktop_mouse.dart新postWin32ClientButtonClick左/右/中消息映射
  (WM_LBUTTONDOWN0x0201 wParam1/UP0x0202; RBUTTON0x0204 wParam2/0x0205;
  MBUTTON0x0207 wParam0x10/0x0208; WM_MOUSEMOVE0x0200先发)，旧left helper委托；
  observation_tools desktop_click schema新增optional button enum left/right/middle
  默认left；invalid button pre-approval error；审批actions/输出标button；平台调用
  新helper；无新工具/factory参数/app gate变化/依赖/文件；format151/arch80不变。
- 测试扩展既有desktop_click真实test：invalid 'back' error且requests仍2；批准right
  (150,140)→RightClicked150,1403；middle(160,150)→MiddleClicked160,1504；requests4
  actions含对应right/middle click/坐标；原left状态保持。fixture处理WM_RBUTTONDOWN/
  WM_MBUTTONDOWN状态。定向passed；无新增测试函数，367 tests/domain49/contracts2/
  adapters253/UI38/app25；format151/架构80/analyze/Release通过。
- 未验证/限制：仅自建WndProc；不支持double-click/drag/修饰键/全局输入/真实光标；
  不保证目标app行为；其它平台/真实模型A/B未做；Windows-first CUA/工程深化待续。

### 4.191 LH-153 后重复 adapters/UI 稳定性验证（2026-12-21）
- 目的：LH-150～153连续新增桌面raw key/click/type_text与按钮变体后复查套件稳定性。
- 结果（HEAD `9f5fbed`，生产等同`8a7c803`；compact独立进程）：
  - adapters run1：`00:49 +253: All tests passed!`
  - adapters run2：`00:49 +253: All tests passed!`
  - UI：`00:04 +38: All tests passed!`
  - 加上LH-153全量首轮（adapters253/UI38）各连续3次通过；临时日志
    `/tmp/slh_adapters_lh153_stability_1.log`、`_2.log`、
    `/tmp/slh_ui_lh153_stability_ui.log`未入库。
- 当前完整基线：**367 tests**（domain49/contracts2/adapters253/UI38/app25）、
  format151、架构80文件0违规、`flutter analyze`无问题、Windows Release成功；
  本轮无生产/测试变化。
- 限制：本机Windows重复通过不构成其他平台/无偶发保证；历史偶发timeout限制
  仍见§4.186/§4.188，不假称CI并发矩阵已验证；完整CUA/工程深化待续。

### 4.192 LH-154 Windows desktop_drag 审批后客户端左键拖动（2026-12-21）
- 生产：win32_desktop_mouse.dart postWin32ClientLeftDrag校验四坐标0..65535，
  PostMessageW WM_MOUSEMOVE0x0200(no button,start)/WM_LBUTTONDOWN0x0201(wParam1)/
  WM_MOUSEMOVE0x0200(wParam MK_LBUTTON1,end)/WM_LBUTTONUP0x0202到显式hwnd；仅Windows。
  observation_tools desktopRawMouse=true时同时追加desktop_drag（click不变）；
  schema hwnd min1+from_x/from_y/to_x/to_y integer0..4095 required/
  additionalProperties false/readOnly=false/maxOutputChars4000；handler逐调用审批
  toolName desktop_drag/target bounded/actions drag路径+PostMessage only；denied零消息；
  批准后重验current/minimized/identity/client area；失败error；成功提示read-only验证；
  无新依赖/文件/存储/网络/全局输入/app gate变化；format151/arch80不变。
- 测试：fixture WM_LBUTTONDOWN记录buttonDown/start，WM_MOUSEMOVE且wParam&MK_LBUTTON且
  down记录dragging/move，WM_LBUTTONUP在dragging时写Dragged start->move N；普通click
  保持Clicked。新真实Windows test `desktop_drag sends approved held-button movement
  between client points`：from_x=-1 preapproval error/requests空；批准(100,100)->
  (160,140) success含left drag completed/client坐标，requests1 toolName desktop_drag/
  actions拖拽路径；真实UIA tree `Dragged 100,100->160,140 1`；定向passed。新增1 test：
  adapters253→**254**，总测试367→**368**。
- 自动化证据（**368 测试**通过：domain49/contracts2/adapters254/UI38/app25；
  format151、架构80文件0违规、`flutter analyze`无问题、Windows Release成功）。
- 未验证/限制：仅自建WndProc窗口；不验证真实第三方/多采样轨迹/速度/延迟/OLE拖放/
  修饰键/滚轮/其它按钮/真实光标/高DPI/其它平台/真实模型A/B；不保证app行为；仅post
  消息证据；Windows-first CUA/工程深化待续。

### 4.193 LH-155 Windows desktop_scroll 审批后单格 up/down 滚轮消息（2026-12-21）
- 生产：win32_desktop_mouse.dart新 `_ClientPoint`/postWin32ClientWheel(hwnd,x,y,
  up:bool)；ClientToScreen屏幕点，wheelParam=(delta&0xFFFF)<<16 up120/down-120，
  PostMessageW WM_MOUSEWHEEL0x020A到显式hwnd；范围0..0xFFFF/WinOnly；失败false。
  observation_tools desktopRawMouse=true同时追加desktop_scroll(hwnd,x,y,direction
  up/down schema)；handler逐调用审批toolName desktop_scroll/bounded target/actions
  wheel direction±120/client coords/one WM_MOUSEWHEEL；denied零消息；批准后current/
  minimized/identity/client area重验；failure error未确认；成功提示read-only观察；
  无新文件/依赖/存储/网络/app gate变化；format151/arch80不变。
- 测试：fixture WndProc WM_MOUSEWHEEL0x020A解析signed高word，状态Wheel up|down N
  与_wheels累计；新真实Windows test `desktop_scroll posts approved single up and
  down wheel notches`：direction sideways preapproval error/requests空；up(100,100)
  →真实UIA状态Wheel up1；down→Wheel down2；requests2 toolName desktop_scroll/
  actions含120及down(-120)；定向passed。新增1 test：adapters254→**255**，
  总测试368→**369**。
- 自动化证据（**369 测试**通过：domain49/contracts2/adapters255/UI38/app25；
  format151、架构80文件0违规、`flutter analyze`无问题、Windows Release成功）。
- 未验证/限制：仅自建WndProc；未验证真实第三方/滚轮方向映射/滚动条/横向/多次/
  速度/高DPI/多显示器/其它平台/真实模型A/B；不恢复未实现ScrollPattern；
  Windows-first CUA/工程深化待续。

### 4.194 C4 验收索引同步到 LH-155（2026-12-21，文档）
- c4-controlled-input-acceptance-status 更新标题/结论到LH-155，§1.1追加LH-153～155
  desktop_click三按钮/desktop_drag/desktop_scroll有界消息与真实WndProc证据、限制
  （不恢复未支持ScrollPattern/不保证真实第三方app/速度多采样等）；最新基线369 tests/
  format151/arch80/Release。纯文档无生产/测试/依赖变化；当前工作树干净。

### 4.195 LH-156 desktop_send_key 扩展有界编辑/导航键（2026-12-21）
- 生产：win32_desktop_key.dart virtualKey增Backspace0x08/Delete0x2E/Left0x25/Up0x26/
  Right0x27/Down0x28/Home0x24/End0x23；原Enter/Tab/Escape保持。observation_tools
  desktop_send_key description/enum/校验允许；invalid error `key is not an allowed
  single key.`；仅单键PostMessage WM_KEYDOWN/UP/审批/窗口重验，无modifiers/text/
  全局hook；无新文件/依赖/存储/网络/app变化；format151/arch80不变。
- 测试：fixture WM_KEYDOWN增加名称映射；旧invalid F5期望更新，Enter/Tab真实test
  保持passed；新真实Windows test `desktop_send_key supports approved editing and
  navigation keys`：依次批准Backspace/Delete/Down/Home→success/key输出正确/真实UIA
  tree状态Key Backspace1/Delete2/Down3/Home4；requests4 last actions含press key
  Home；定向passed。新增1 test：adapters255→**256**，总测试369→**370**。
- 全量：**370 测试**通过（domain49/contracts2/adapters256/UI38/app25）、format151、
  架构80文件0违规、`flutter analyze`无问题、Windows Release成功。
- 全量执行观察：首次并行adapters在机器负载下出现3个real LSP测试超时
  （gopls type hierarchy20s/rust-analyzer diagnostics30s/gopls code actions20s）；
  未修改这些区域，默认并行完整adapters重跑 `01:29 +256: All tests passed!`，
  UI38/app25/build随后通过；如实保留偶发timeout风险（另见§4.186/§4.188）。
- 未验证/限制：仅自建WndProc；未验证真实第三方/焦点控件/布局/IME/修饰组合/
  system keys/全局输入/高DPI/其它平台/真实模型A/B；PostMessage可被忽略，仅回调
  证据不保证app行为；Windows-first CUA/工程深化待续。

### 4.196 LH-156 后重复 adapters 稳定性验证（2026-12-21）
- 目的：扩展desktop_send_key键集合后，在机器仍有其它进程负载情况下复查默认
  并行完整adapters稳定性（当前HEAD `879d438`，生产等同`9476ee6`）。
- 结果：
  - 本轮额外run1：`01:57 +256: All tests passed!`
  - 本轮额外run2：`01:18 +256: All tests passed!`
  - 连同LH-156全量重跑`01:29 +256`，该轮三次完整adapters均通过；临时日志
    `/tmp/slh_adapters_lh156_stability_1.log`、`_2.log`未入库。
- 当前完整基线：**370 tests**（domain49/contracts2/adapters256/UI38/app25）、
  format151、架构80文件0违规、`flutter analyze`无问题、Windows Release成功；
  本轮无生产/测试变化。
- 限制：运行时间仍因机器负载明显长于早期~50s；§4.186/4.188/4.195已记录的并行
  负载timeout风险未被消除，不假称永久稳定或其他平台通过；完整CUA/工程深化待续。

### 4.197 C4 验收索引同步到 LH-156（2026-12-21，文档）
- 状态索引更新LH-156：LH-156扩展键集合真实WndProc状态证据，当前370 tests/
  format151/arch80/Release（§4.195）；保留并行负载timeout限制/未验证第三方等。
  纯文档，无生产/测试/依赖变化。

### 4.198 Round96 最终复验的真实不稳定记录（2026-12-21）
- HEAD `7ad786c`（无生产变化）。格式151/架构80/analyze通过，无未替换LH146-156占位符。
- 首次完整adapters在并行负载下失败：
  - `project_checks_test` real pass/fail evidence测试30s超时，teardown临时目录删除被占用；
  - `project_checks_test` run_check hanging Node测试超时后输出暂为`(no output
    captured yet)`未含hang-start，teardown目录被占用。
- 随后单跑完整`project_checks_test.dart` `00:05 +4: All tests passed!`。
- 再跑完整adapters仍失败且失败分布变化（无代码变化）：
  - desktop_interact真实UIA selection item select找0个唯一元素；desktop_interact
    title-change-after-approval的`_startInputProbe`报No element；
  - gopls call/type hierarchy报`no views`/`no package metadata`；
  - `worktree_checks` Dart analyze exit -1073741502；
  - `run_check_filter` Node原生断言Fatal/exit3；另多个real LSP超时。
  - 因此**不把round96复验宣称为全绿**；本轮不修改production/timeout或弱化断言。
- 一次进程快照中另有外部/长期后台进程（DSH/browsermcp、较早的probe_tool/inspect
  probe等）；未以未经确认的进程清理掩盖问题，不杀借用进程。
- 最近可复核成功：round93 LH-156全量首次LSP超时后重试完整adapters`01:29 +256`
  与UI38/app25/Windows Release成功；round94额外两次完整adapters`01:57 +256`、
  `01:18 +256`成功。当前基线声明370 tests/format151/arch80，但最新复验暴露
  Windows高负载/并发资源不稳定，后续优先调查隔离/超时/清理，不假称稳定全绿。

### 4.199 Round97 清理本会话遗留probe并复查资源耗尽（2026-12-21）
- 按照完整命令行/创建时间核对，终止本会话早期遗留的明确SLH探针进程树：
  - cmd PID16768（`.local/probe_tool.dart`）及其dart/dartvm PID792/20744；
  - cmd PID16524（`tool/_tmp_inspect_probe.dart`）及子PID23900/18168/23976/24140
    （含fixture标题`SLH inspect`）。只杀已核对的这些树，未杀DSH/browsermcp或
    用户其它进程；随后这些PID均不存在。
- 清理后运行完整门：format151/架构80/analyze通过，domain49/contracts2通过；
  adapters并行时Dart/analyzer子进程报OS线程创建错误
  `Could not start thread DartWorker: 22 (设备不识别此命令)` / ReadFile线程失败，
  导致code_actions/code_rename_apply/code_format等真实Dart LSP测试失败；未修改
  这些生产区域，不假称修好。失败发生在约00:03且不是Assertion mismatch而是VM
  无法创建线程，符合机器资源耗尽表现。
- 随后只读进程快照：系统共283进程，存在外部高内存任务（如djxl.exe WorkingSet
  ~8GB及用户的DSH/浏览器等）；这些不是本会话可清理对象，未触碰。本会话此前
  遗留probe清理是必要卫生，但未使当前机器立刻恢复绿色；round97没有全绿声明。
- 最近可复核绿色仍是round93重试/round94额外runs（见§4.198）。下一步应在
  资源允许时重跑全量；若再发生thread/exit-1073741502/no views等变化，保留原始
  证据并调查测试资源并发/隔离，不降门槛、不杀用户进程。

### 4.200 Round98 stale probe清理后完整门恢复通过（2026-12-21）
- HEAD `009c857`（无生产变化；清理由round97完成，不触碰用户外部进程）。
- 重新运行完整门：
  - format151文件0变更；架构80文件0违规；`flutter analyze`无问题；
  - domain`00:00 +49`、contracts`00:00 +2`、adapters`00:49 +256`全部通过；
  - UI`00:04 +38`、app`00:02 +25`全部通过；
  - Windows Release `√ Built build\windows\x64\runner\Release\slh_app.exe`（4.2s）。
- 日志：`/tmp/slh_adapters_round98_full.log`未入库。
- 结论：清理经核对的遗留SLH probe后，在资源允许时默认完整门恢复全绿；
  round96/97失败仍保留为真实不稳定/资源耗尽证据，不抹掉历史或宣称永久稳定。
  当前基线370 tests/format151/arch80/Release；未验证第三方app/高DPI/多显示器/
  跨平台/真实模型A/B，完整CUA/工程深化待续。

### 4.201 Round99 完整门后遗留SLH probe检查（2026-12-21）
- HEAD `309bf06`，round98完整门跑完后只读核查系统进程：命令行匹配
  `win32_input_probe_window|probe_tool.dart|_tmp_inspect_probe|SLH inspect|slh_.*probe`
  的dart/node/gopls/rust-analyzer/cmd进程为空：`No leftover SLH probe processes found`。
- 该检查只证明本次快照无匹配遗留probe，不代替对所有平台/外部程序的资源审计；
  工作树干净，目标保持active，不标记整体完成。

### 4.202 LH-157 desktop_click 可选 left double_click（2026-12-21）
- 生产：win32_desktop_mouse.dart新postWin32ClientDoubleClick PostMessageW move/
  left-down/up/left-dblclk0x0203/up到显式hwnd；0..65535/WinOnly。observation_tools
  desktop_click schema optional boolean double_click默认false；runtime boolean校验/
  double仅left，right/middle+true preapproval error；double actions left double-click
  at client，成功输出double_click:true；single保持；无新工具/文件/factory/app gate/
  依赖/存储/网络；format151/arch80不变。
- 测试扩展既有desktop_click真实test：right double preapproval error/requests仍4；
  approved left double(170,160)→success double_click true；fixture WM_LBUTTONDBLCLK
  0x0203写DoubleClicked170,1601；requests5 actions含left double-click路径；原
  left/right/middle证据保持；定向passed。无新增test函数，总测试仍370
  （domain49/contracts2/adapters256/UI38/app25）、format151/arch80/analyze/Release通过。
- 未验证/限制：仅自建WndProc；未验证真实第三方app/Windows双击时序/系统按键/
  三击/拖动/自定义class/高DPI/其它平台/真实模型A/B；不保证app行为；Windows-first
  CUA/工程深化待续。

### 4.203 LH-158 CLI raw desktop工具gate零暴露回归（2026-12-21，测试）
- 仅测试/文档：apps/slh_app/test/cli_code_session_test.dart既有edit/observe gating测试扩展：
  desktopNoAllowlist(desktopInteract:true无allowlist,hasInteractiveApproval:true)
  codeTools不含desktop_send_key/click/type_text/drag/scroll；desktopGated(desktopInteract:true+
  allowlist notepad.exe,code.exe) codeTools containsAll desktop_interact及五raw工具；
  browser_interact不暴露断言保持。定向`flutter test test/cli_code_session_test.dart`
  `+5 All tests passed!`。无新增测试函数，总测试仍370，format151/arch80不变。
- 全量：370 tests通过（domain49/contracts2/adapters256/UI38/app25）、format151、
  架构80文件0违规、`flutter analyze`无问题、Windows Release成功。限制：仅composition
  回归，不验证真实GUI/app/跨平台/真实模型A/B；目标保持active。

### 4.204 LH-159 desktop_scroll 扩展横向 left/right 滚轮（2026-12-21）
- 生产：win32_desktop_mouse.dart postWin32ClientWheel改direction String，up/down/
  right/left分别WM_MOUSEWHEEL0x020A/WM_MOUSEHWHEEL0x020E±120；ClientToScreen显式hwnd/
  WinOnly/范围保持。observation_tools desktop_scroll direction enum加left/right、
  delta±120/horizontal标记审批与输出消息名；error更新；无新工具/文件/gate/依赖/存储；
  format151/arch80不变。
- 测试：fixture WM_MOUSEHWHEEL0x020E写Hwheel right|left N；既有真实test扩展up/down/
  left/right四状态Wheel up1/down2/Hwheel left1/right2，requests4 last actions含
  mouse wheel right(120)+WM_MOUSEHWHEEL；原up/down保持；定向passed。无新测试函数，
  仍370 tests/domain49/contracts2/adapters256/UI38/app25；format151/arch80/analyze/
  Release通过。
- 限制：仅自建WndProc；未验证真实app/横向滚动/Shift滚轮/速度/高DPI/多显示器/
  其它平台/真实模型A/B；不保证app行为；Windows-first CUA/工程深化待续。

### 4.205 LH-160 Windows 真实probe teardown进程树清理加固（2026-12-21，测试）
- 测试/文档：desktop_input_tools_test `_stopProbe` Windows改Process.run taskkill.exe
  `/PID pid /T /F` timeout5s（异常/已退出忽略）+exitCode.timeout(5s)/delay100ms；
  非Windows process.kill fallback；只清本次start PID树，防round96/97失败路径遗留
  dartvm probe。
- 新真实Windows test `probe teardown terminates the real fixture process and window`：
  start→hwnd currentTopLevel true→_stopProbe→exitCode非空→300ms后currentTopLevel
  false；teardown防重复；定向passed；相邻真实toggle UIA重跑passed。
  新增1 test：adapters256→**257**，总测试370→**371**；format151/arch80不变。
- 全量：371 tests通过（domain49/contracts2/adapters257/UI38/app25）、format151、
  架构80文件0违规、`flutter analyze`无问题、Windows Release成功。
- 限制：仅自建Windows fixture；其它平台fallback未实测；不能保证OS拒绝taskkill或
  极端资源耗尽；不声称timeout根因彻底消除；Windows-first CUA/工程深化待续。

### 4.206 C4 验收索引同步到 LH-160与teardown后probe检查（2026-12-21，文档/只读审计）
- 状态索引更新LH-160：LH-157双击、LH-158 CLI gating回归、LH-159横向滚轮、
  LH-160 probe teardown整树清理和窗口消失回归；最新371 tests/format151/arch80/
  Release（§4.205）。当前worktree干净。
- LH-160完整门后只读进程检查：无命令行匹配win32_input_probe_window/probe_tool/
  _tmp_inspect_probe/SLH inspect的dart或cmd遗留进程：No leftover SLH probe processes found。
  纯文档/只读审计，无生产/测试/依赖变化；不假称永久稳定或完整CUA完成。

### 4.207 LH-161 project_checks 测试临时目录清理重试与后台job teardown（2026-12-21，测试）
- 测试/文档：project_checks_test 5处temp目录addTearDown→_deleteTempTree
  （最多60×100ms retry FileSystemException，最终仍失败rethrow）；hanging Node真实
  test解析jobId后addTearDown通过tools bash_job kill同一jobId（失败/超时也尝试，
  LIFO先于目录删除）；无生产/schema/依赖/format/arch变化。
- 定向`dart test test/code/project_checks_test.dart -r expanded` +4 All tests passed
  （real evidence + hanging Node background/kill）；flutter analyze无问题；
  无新增测试函数，总测试仍371（domain49/contracts2/adapters257/UI38/app25）。
- 全量：371 tests通过（domain49/contracts2/adapters257/UI38/app25）、format151、
  架构80文件0违规、flutter analyze无问题、Windows Release成功。
- 限制：只能减少fixture清理失败噪声；不能保证OS永不释放/所有失败注入/其它平台/
  极端高负载；不降门槛、不掩盖timeout；Windows-first CUA/工程深化待续。

### 4.208 Round107 teardown加固后的真实高负载复验（2026-12-21）
- HEAD `925b68b`（无生产变化；LH-161测试teardown已提交）。额外重复完整adapters：
  首次在并行负载下失败，第二轮未执行（循环首轮失败退出）：
  - `project_checks_test` hanging Node测试再次在2s超时后~9s仍输出
    `(no output captured yet)`不含hang-start；但本轮**未出现round96的teardown
    PathAccessException/目录锁错误**（job kill teardown尝试生效的可观察改善）。
  - `observation_tools_test` browser emoji surrogate clipping/read browser_snapshot
    多个真实浏览器截图观察timed out/exit-1；
  - `multi_language_lsp_test` Go built-in 2min整体超时+code actions20000ms；
    temp目录删除被占用（该测试teardown尚未加固，不掩盖）。
  - `workspace_read_only_tools_test` bash timeout background job wait仍running
    （elapsed~7s，no output captured yet），预期completed失败。
- 失败后只读进程检查：无匹配win32_input_probe_window/SLH inspect的遗留dart/cmd：
  `No leftover SLH input probe processes found`；证明本轮新增probe teardown树清理
  没留下该内部探针。
- 本轮不修改production/timeout断言，不将复验宣称为全绿；LH-161定向project_checks
  +4与LH-161全量371通过仍是真实证据，但当前机器高负载下整体并发稳定性风险仍在。
  后续优先做真实后台job测试teardown/资源隔离证据，不弱化断言、不把一次绿色当永久。

### 4.209 LH-162 后台job有界等待与真实LSP临时目录teardown稳定性加固（2026-12-21，测试）
- 测试/文档：workspace_read_only_tools_test tearDown retry10→60次；两条background
  job测试jobId后addTearDown bash_job kill；first wait改最多40×500ms有界轮询直到真实
  completed再原断言，测试timeout30→60s；explicit kill/status/late-marker断言保持。
  multi_language_lsp_test新_deleteTempTree60×100ms重试；9处direct root teardown和
  12处async闭包root/serverDir cleanup用helper；不改变LSP请求/断言。
- 定向：workspace两background真实test `00:02 +1 passed`、`00:04 +1 passed`；
  Go built-in `00:15 +1 passed`；analyze无问题；总测试仍371/format151/arch80。
- 全量：371 tests通过（domain49/contracts2/adapters257/UI38/app25）、format151、
  架构80文件0违规、flutter analyze无问题、Windows Release成功。
- 全量执行观察：首次并行完整adapters在机器高负载下仍出现两个真实LSP超时
  （Go workspace symbols20s、Go call hierarchy20s）；未修改生产timeout/断言，
  默认并行完整adapters重跑 `01:39 +257: All tests passed!`，UI38/app25/Release
  随后通过；保留偶发高负载timeout风险，不假称永久稳定。
- 限制：测试稳定性加固，不改变生产超时、不降硬断言；不能保证极端高负载/所有OS
  句柄释放/其它平台；历史§4.198/4.199/4.208仍保留；Windows-first CUA待续。

### 4.210 LH-163 browser_interact 新增审批后 double_click(selector)（2026-12-21）
- 生产：observation_tools description1056→1080 chars（+24≈6 token本地粗估）；
  schema action.type enum加double_click；parser允许type+selector（≤200/noASCII控制/
  sensitive pattern拒绝保持）；descriptor加double_click selector；新CDP helper
  _browserDoubleClickSelector visible/inViewport/finite coords检查后两次
  Input.dispatchMouseEvent pressed/released clickCount1再2；原动作后180ms同源检查/
  1..8/timeout/审批/隔离headless保持；无新文件/依赖/存储/网络/JS注入。
- 测试：真实loopback/headless页面新增#dbl ondblclick写double1计数；既有approval
  and sends approved actions真实test加double_click#dbl为首动作，共5动作；断言真实
  页面结果`double 1`、5/5 approval、actions含double_click selector、原click/fill/
  press/Tab/save/redaction证据保持；定向passed；总测试仍371/format151/arch80。
- 全量：371 tests通过（domain49/contracts2/adapters257/UI38/app25）、format151、
  架构80文件0违规、flutter analyze无问题、Windows Release成功。
- 限制：仅本机headless Chrome/Edge loopback；未验证其它平台/浏览器/真实第三方/复杂
  pointer events/触屏/三击/拖动/真实模型A/B；Windows-first CUA/工程深化待续。

### 4.211 LH-164 browser_interact press 扩展有界编辑/导航键（2026-12-21）
- 生产：browser_interact description1080→1125 chars（+45≈11 token本地粗估）；
  press.key enum/parser whitelist加Backspace/Delete/Left/Right/Up/Down/Home/End；
  _browserPressKey CDP keyDown/up key/code/vk映射（Backspace8/Delete46/Left ArrowLeft37/
  Right ArrowRight39/Up ArrowUp38/Down ArrowDown40/Home36/End35；仅Enter text
）；
  其它double_click/click/fill/1..8/approval/同源/sensitive保持；无新文件/依赖/存储/
  网络/接口/format151/arch80变化。
- 测试：真实loopback/headless页面新增#keyfocus onkeydown累积keyout；既有真实print
  测试8/8动作加click#keyfocus→Right→Backspace；断言真实页面ArrowRight,Backspace、
  审批actions含press key Right/Backspace，原double1/Tab/fill/redaction证据保持；
  定向passed；无新增test函数，总测试仍371/format151/arch80。
- 全量：371 tests通过（domain49/contracts2/adapters257/UI38/app25）、format151、
  架构80文件0违规、flutter analyze无问题、Windows Release成功。
- 限制：仅headless Chrome/Edge loopback自建页；未验证其它浏览器/平台/第三方/IME/
  组合键/系统键/完整键盘语义/真实模型A/B；Windows-first CUA/工程深化待续。

### 4.212 LH-164 后重复 adapters 稳定性验证（2026-12-21）
- HEAD `cf2234c`（生产等同`9b45dbe`；无生产变化）。LH-163/164真实浏览器双击+
  扩展键、LH-161/162 teardown加固后的额外默认并行完整adapters：
  `00:52 +257: All tests passed!`；日志`/tmp/slh_adapters_lh164_stability.log`未入库。
- 连同LH-164全量首轮`01:10 +257`、UI38/app25/Windows Release成功，当前代码在
  该两次运行中均全绿；当前基线371 tests/format151/arch80。
- 限制：历史高负载偶发timeout（§4.198/4.199/4.208/4.209）仍未消失；一次重复
  成功不表示永久稳定或其他平台/真实第三方/真实模型已验收；目标保持active。

### 4.213 LH-165 browser_interact 新增 scroll_down/up(selector)（2026-12-21）
- 生产：description1125→1214 chars（+89≈22 token本地粗估）；action.type enum加
  scroll_down/scroll_up；parser允许type+selector（≤200/noASCII控制/sensitive保持）；
  descriptor加selector；新_browserScrollSelector visible/inViewport/finite coords后
  CDP Input.dispatchMouseEvent type mouseWheel deltaX0/deltaY±120；其它动作/审批/
  同源/screenshot仅禁fill保持；无新文件/依赖/存储/网络/接口；format151/arch80不变。
- 测试：真实loopback/headless页新增可滚动div#scrollbox与onscroll写scrollTop；既有
  真实审批8动作将click#inc换scroll_down#scrollbox，断言真实页面文本正scrollTop
  regex、actions含scroll_down selector、原double1/ArrowRight,Backspace/saved redaction
  保持；定向passed；无新增test函数，仍371 tests/format151/arch80。
- 全量：371 tests通过（domain49/contracts2/adapters257/UI38/app25）、format151、
  架构80文件0违规、flutter analyze无问题、Windows Release成功。
- 限制：仅本机headless Chrome/Edge loopback自建页scrollDown一次；未验证其它浏览器/
  平台/第三方/嵌套平滑滚动/横向/连续性/真实模型A/B；Windows-first CUA待续。

### 4.214 C4 验收索引同步到 LH-165（2026-12-21，文档）
- 状态索引更新LH-165：LH-161/162 teardown稳定化、LH-163/164/165真实headless浏览器
  double_click、press扩展键、scroll_down/up及真实页面证据；当前371 tests/format151/
  arch80/Release（§4.213）。纯文档，无生产/测试/依赖变化；已知高负载timeout风险
  保留§4.198/4.199/4.208/4.209，不宣称整体CUA完成。

### 4.215 LH-166 browser_interact fill 空字符串清除可编辑字段（2026-12-21）
- 生产：description1214→1224 chars（+10≈3 token本地粗估）；fill.text schema允许
  0..2000/去non-empty限制；parser仍String≤2000/no NUL但允许空；_browserFillSelector
  选中existing后text空发内部固定CDP Backspace keyDown/up vk8，非空Input.insertText
  原逻辑；password/sensitive/editable/disabled/readOnly校验/截图禁fill保持；无新
  文件/依赖/存储/网络/接口；format151/arch80不变。
- 测试：真实loopback页面#name加oninput写clearout；新真实headless test fill#name
  text=''→页面value:（无value:old）、1/1 actions、审批fill selector+<redacted:0 chars>；
  原真实审批/输入double/Right/Backspace/scroll/fill Ada test重跑passed；新增1 test：
  adapters257→**258**，总测试371→**372**；format151/arch80不变。
- 全量：372 tests通过（domain49/contracts2/adapters258/UI38/app25）、format151、
  架构80文件0违规、flutter analyze无问题、Windows Release成功。
- 全量执行观察：首次并行adapters因旧断言仍期待empty填充错误而失败（已更新测试
  error expectation，未弱化语义）；随后两次完整重试在机器高负载下出现
  code_navigation签名帮助teardown目录占用、project_checks evidence30s超时、
  browser emoji观察timeout等变动的LSP/清理/计时失败（未改这些区域）；第三次
  默认并行完整adapters `02:01 +258: All tests passed!`，UI/app/Release随后passed。
  不假称永久稳定；历史风险§4.198等保留。
- 限制：仅本机headless Chrome/Edge loopback自建input；未验证其它浏览器/平台/第三方/
  React受控/contenteditable/IME/change/真实模型A/B；Windows-first CUA待续。

### 4.216 LH-167 code_navigation真实LSP fixture清理重试（2026-12-21，测试）
- 测试/文档：code_navigation_test 12处direct root teardown改_deleteTempTree最多60×
  100ms retry FileSystemException；normal first success无延迟；原nested retry20保持；
  不改真实LSP请求/断言/生产；format151/arch80不变。
- 定向Dart LSP signatureHelp真实test `00:03 +1 passed`；flutter analyze无问题；
  无新增test函数，总测试仍372（domain49/contracts2/adapters258/UI38/app25）。
- 全量：372 tests通过（domain49/contracts2/adapters258/UI38/app25）、format151、
  架构80文件0违规、flutter analyze无问题、Windows Release成功。
- 全量执行观察：首次并行完整adapters在机器负载下出现Go type hierarchy20s、
  rust-analyzer diagnostics30s、browser screenshots20s超时；未修改相关生产timeout/
  断言，默认并行完整adapters重试 `01:38 +258: All tests passed!`，UI38/app25/
  Windows Release随后通过。保留高负载偶发timeout限制，不假称永久稳定。
- 限制：仅Windows本机targeted/full；仅减少失败路径清理噪声，不能保证极端资源耗尽
  或所有平台不再timeout；Windows-first CUA/工程深化待续。

### 4.217 C4 验收索引同步到 LH-167（2026-12-21，文档）
- 状态索引更新LH-167：LH-166 fill空清除、LH-167 code_navigation teardown重试；
  当前372 tests/format151/arch80/Release（§4.216）。纯文档无生产/测试/依赖变化；
  历史高负载timeout风险保留，不把稳定性加固当整体CUA完成或永久稳定保证。

### 4.218 LH-168 observation/preset真实测试清理窗口加固（2026-12-21，测试）
- 测试/文档：observation_tools_test tearDown retry10→60×100ms，direct async closure
  重试60；multi_language_preset_servers_test _deleteWithRetry30→60×100ms；不改生产
  timeout/断言/依赖；format151/arch80不变。
- 全量：372 tests通过（domain49/contracts2/adapters258/UI38/app25）、format151、
  架构80文件0违规、flutter analyze无问题、Windows Release成功。
- 限制：仅失败路径多等几秒，不降断言；不能保证OS永不拒绝/极端高负载/其它平台；
  历史§4.198等真实高负载timeout保留；Windows-first CUA/工程深化待续。

### 4.219 C4 验收索引同步到 LH-168（2026-12-21，文档）
- 状态索引更新LH-168：LH-168 observation/preset cleanup retry加固只属测试，不新增
  产品能力；当前372 tests/format151/arch80/Release（§4.218）。纯文档无生产/测试/
  依赖变化；历史高负载timeout风险仍保留，不宣称整体CUA完成或永久稳定。

### 4.220 LH-169 desktop_send_key 增加 Space（2026-12-21）
- 生产：win32_desktop_key mapping新增Space0x20；observation_tools desktop_send_key
  description/enum/校验新增Space；原审批/allowlist/重验/无modifiers保持；无新文件/
  依赖/存储/网络/接口；format151/arch80不变。
- 测试：fixture WM_KEYDOWN映射0x20→Space；旧editing/navigation真实test加Space为
  第5键，真实WM_KEYDOWN Key Space后TranslateMessage产生printable WM_CHAR，所以
  状态Typed空格1；requests5 last actions含press key Space；原四键保持；定向passed；
  无新test函数总测试仍372/format151/arch80。
- 全量：372 tests通过（domain49/contracts2/adapters258/UI38/app25）、format151、
  架构80文件0违规、flutter analyze无问题、Windows Release成功。
- 限制：仅自建Win32 fixture；未验证真实app/焦点控件/Space滚动或按钮激活/IME/
  组合键/全局/其它平台/真实模型A/B；Windows-first CUA待续。

### 4.221 LH-170 browser_interact press 增加 Space（2026-12-21）
- 生产：description1224→1230 chars（+6≈2 token本地粗估）；press.key enum/parser
  新增Space；_browserPressKey映射CDP key' '/codeSpace/vk32/text' '；其它保持；
  无新文件/依赖/存储/网络/接口；format151/arch80不变。
- 测试：真实loopback页面onkeydown将空格日志规范为Space；既有真实fill-empty/
  clear真实test增click#keyfocus→Space→fill空三动作，断言真实StaticText"Space"、
  3/3 actions、审批actions含Space与fill redacted0，原value空证据保持；相邻真实
  double/Right/Backspace/scroll/fill Ada重跑passed；无新增test函数总测试仍372。
- 全量：372 tests通过（domain49/contracts2/adapters258/UI38/app25）、format151、
  架构80文件0违规、flutter analyze无问题、Windows Release成功。
- 限制：仅本机headless Chrome/Edge loopback自建页；未验证其它浏览器/平台/第三方/
  IME/组合键/系统键/真实模型A/B；Windows-first CUA待续。

### 4.222 C4 验收索引同步到 LH-170（2026-12-21，文档）
- 状态索引更新LH-169/170 desktop/browser Space键真实消息/事件证据，当前372 tests/
  format151/arch80/Release（§4.221）。纯文档无生产/测试/依赖变化；高负载风险保留，
  不宣称整体CUA完成。

### 4.223 LH-171 browser_interact press 增加 PageUp/PageDown（2026-12-21）
- 生产：description1230→1239 chars（+9≈2 token本地粗估）；press.key enum/parser新增
  PageUp/PageDown；_browserPressKey映射key/code同名 vk33/34 text null；无新文件/
  依赖/存储/网络/接口；format151/arch80不变。
- 测试：既有真实fill-empty/clear test加PageDown在Space后，真实onkeydown输出
  StaticText Space,PageDown、4/4 actions、审批actions含press key=PageDown，原清除/
  脱敏证据保持；定向passed；无新增test函数总测试仍372/format151/arch80。
- 全量：372 tests通过（domain49/contracts2/adapters258/UI38/app25）、format151、
  架构80文件0违规、flutter analyze无问题、Windows Release成功。
- 限制：仅本机headless Chrome/Edge loopback自建页；未验证其它浏览器/平台/第三方/
  IME/组合键/系统键/真实模型A/B；Windows-first CUA待续。

### 4.224 C4 验收索引同步到 LH-171（2026-12-21，文档）
- 状态索引更新LH-171 PageUp/PageDown真实键证据，当前372 tests/format151/arch80/
  Release（§4.223）。纯文档，无生产/测试/依赖变化；不宣称整体CUA完成。

### 4.225 LH-172 browser_interact 新增横向 scroll_left/right(selector)（2026-12-21）
- 生产：description1239→1250 chars（+11≈3 token本地粗估）；type enum/parser/
  descriptor scroll_left/right；_browserScrollSelector deltaX0/deltaY0参数发送
  CDP mouseWheel，left/right deltaX∓120，垂直原deltaY±120；其它保持；无新文件/
  依赖/存储/网络/接口/format151/arch80变化。
- 测试：真实loopback页面#scrollbox width60/innerwidth240，onscroll同时写
  scrollTop/scrollLeft；fill-empty/clear test加scroll_right为5动作，断言正scrollLeft
  regex/审批action/keys证据保持；原vertical test regex更新接受scrollTop+scrollLeft
  仍验正scrollTop；两定向passed；无新增test函数总测试仍372/format151/arch80。
- 全量：372 tests通过（domain49/contracts2/adapters258/UI38/app25）、format151、
  架构80文件0违规、flutter analyze无问题、Windows Release成功。
- 限制：仅headless本机自建页；未验证其它平台/浏览器/第三方/嵌套smooth/连续/横向滚轮/
  触屏/真实模型A/B；Windows-first CUA待续。

### 4.226 C4 验收索引同步到 LH-172（2026-12-21，文档）
- 状态索引更新LH-172横向scroll_left/right真实scrollLeft证据，当前372 tests/
  format151/arch80/Release（§4.225）。纯文档，无生产/测试/依赖变化；不宣称
  整体CUA完成或永久稳定。

### 4.227 LH-172 后重复 adapters 稳定性验证（2026-12-21）
- HEAD `e84f838`（生产等同`9eea25d`；无生产变化），LH-172横向滚动扩展后的额外
  默认并行完整adapters：`00:50 +258: All tests passed!`；日志
  `/tmp/slh_adapters_lh172_stability.log`未入库。
- 连同LH-172全量首轮`01:03 +258`、UI38/app25/Windows Release，当前代码连续两次
  完整通过；基线372 tests/format151/arch80。
- 限制：历史机器高负载偶发timeout仍见§4.198等；不假称永久稳定/跨平台/真实第三方
  或真实模型已验收；Windows-first CUA/工程深化待续，目标active。

### 4.228 LH-173 desktop_send_key 增加 PageUp/PageDown/Insert（2026-12-21）
- 生产：win32_desktop_key mapping新增PageUp0x21/PageDown0x22/Insert0x2D；
  observation_tools description/enum/校验同步；沿用审批/allowlist/重验/无modifiers；
  无新文件/依赖/存储/网络/接口；format151/arch80不变。
- 测试：fixture WM_KEYDOWN名称映射新增三键；既有真实editing/navigation keys test
  扩为8键（原5保持），真实状态PageUp6/PageDown7/Insert8，requests8 last actions
  含press key Insert；定向passed；无新增test函数总测试仍372/format151/arch80。
- 全量：372 tests通过（domain49/contracts2/adapters258/UI38/app25）、format151、
  架构80文件0违规、flutter analyze无问题、Windows Release成功。
- 限制：仅自建Win32 fixture；未验证真实app/焦点控件/分页/插入模式/IME/组合键/
  全局/其它平台/真实模型A/B；Windows-first CUA待续。

### 4.229 C4 验收索引同步到 LH-173（2026-12-21，文档）
- 状态索引更新LH-173 desktop PageUp/PageDown/Insert真实状态证据；当前372 tests/
  format151/arch80/Release（§4.228）。纯文档，无生产/测试/依赖变化；不宣称
  整体CUA完成或永久稳定。

### 4.230 LH-173 后完整质量门重复验证（2026-12-21）
- HEAD `1565c3c`（生产等同`e4aa339`；无生产变化）。先运行静态门后重复完整套件：
  format151/架构80/analyze通过；domain49、contracts2、adapters`01:11 +258`、
  UI`00:04 +38`、app`00:02 +25`、Windows Release成功；日志
  `/tmp/slh_adapters_lh173_repeat.log`未入库。
- 连同LH-173首轮全绿，当前代码再次完整通过；基线372 tests/format151/arch80。
- 限制：历史资源高负载偶发timeout风险仍见§4.198等；不假称永久稳定/完整CUA完成；
  Windows-first CUA/工程深化待续，目标active。

### 4.231 LH-174 browser_interact 新增 right_click(selector)（2026-12-21）
- 生产：description1250→1273 chars（+23≈6 token本地粗估）；schema type enum/
  parser/descriptor新right_click；parser错误类型更新；_browserRightClickSelector
  visible/inViewport/finite coords后CDP pressed/released button right/buttons2→0/
  clickCount1；其它审批/同源保持；无新文件/依赖/存储/网络/接口；format151/arch80不变。
- 测试：真实loopback/headless page新增button#ctx oncontextmenu preventDefault写
  context N；既有真实clear/Space/PageDown/scroll_right测试追加right_click#ctx共6
  动作，断言StaticText context1、6/6 actions、审批actions含right_click selector，
  原clear/scroll/keys证据保持；定向passed；无新增test函数总测试仍372。
- 全量：372 tests通过（domain49/contracts2/adapters258/UI38/app25）、format151、
  架构80文件0违规、flutter analyze无问题、Windows Release成功。
- 限制：仅本机headless Chrome/Edge loopback自建按钮；未验证其它浏览器/平台/
  第三方/原生context menu/自定义menu/触屏/修饰点击/真实模型A/B；Windows-first CUA待续。

### 4.232 C4 验收索引同步到 LH-174（2026-12-21，文档）
- 状态索引更新LH-174 right_click真实contextmenu 1证据，当前372 tests/format151/
  arch80/Release（§4.231）。纯文档，无生产/测试/依赖变化；不宣称整体CUA完成或
  永久稳定。

### 4.233 LH-174 后重复 adapters 稳定性验证（2026-12-21）
- HEAD `601377e`（生产等同`0354f2a`；无生产变化），right_click新增后的额外默认
  并行完整adapters：`01:11 +258: All tests passed!`；日志
  `/tmp/slh_adapters_lh174_stability.log`未入库。
- 连同LH-174首轮`00:55 +258`及UI/app/Windows Release，当前运行时配置连续两次
  完整通过；基线372 tests/format151/arch80。
- 限制：机器高负载偶发timeout风险仍见历史§4.198等；不假称永久稳定/跨平台/真实
  模型已验收；目标active。

### 4.234 架构现状页同步到 LH-174（2026-12-21，文档）
- 修正architecture.md顶部仍称LH-152/完整截图未落地，更新LH-2…LH-174及§8标题；
  追加LH-153～174真实desktop/browser受控输入扩展、测试稳定性与empty fill clear
  结构摘要（无新文件/依赖，仍由app gates组合）。纯文档，无生产/测试/依赖变化；
  不把切片称完整CUA；当前基线372 tests/format151/arch80/Release（§4.233）。

### 4.235 ADR 0011 Windows剪贴板边界（2026-12-21，设计文档，未实现）
- 新增 docs/decisions/0011-windows-clipboard-boundary.md（Proposed）：记录用户已授权
  剪贴板但会话级共享状态的隐私/写副作用；提议Windows-only只读desktop_clipboard_read、
  默认关显式gate/复既有edit+observe+desktopInteract/逐调用审批、仅CF_UNICODETEXT≤4000、
  不落盘/untrusted、无write/clear/history/monitor；R1默认0/rollback。
- 明确未决：真实成功测试不得读写用户真实共享剪贴板，需先设计专用隔离会话/夹具
  所有权；OpenClipboard竞争/GlobalLock/GlobalSize/truncation/timeouts真实Win32证据
  未做前不实现生产代码。本轮纯设计文档，无生产/测试/依赖/schema；不宣称剪贴板已交付。
  当前基线仍372 tests/format151/arch80/Release。目标active。

### 4.236 LH-175 browser_interact 新增 hover(selector)（2026-12-21）
- 生产：description1273→1290 chars（+17≈4 token本地粗估）；schema type enum/parser/
  descriptor新增hover；parser错误类型同步；_browserHoverSelector visible/inViewport/
  finite coords后CDP mouseMoved button none/buttons0/pointerType mouse；无新文件/
  依赖/存储/网络/接口；format151/arch80不变。
- 测试：真实loopback页面新增#hov onmouseover写hovered1；既有真实clear/keys/scroll/
  right_click测试追加hover#hov共7动作，断言真实StaticText hovered1、7/7 actions、
  审批actions含hover selector，原context1/scroll/keys/clear证据保持；定向passed；
  无新增test函数总测试仍372/format151/arch80。
- 全量：372 tests通过（domain49/contracts2/adapters258/UI38/app25）、format151、
  架构80文件0违规、flutter analyze无问题、Windows Release成功。
- 限制：仅本机headless Chrome/Edge loopback自建按钮；未验证其它浏览器/平台/第三方/
  CSS悬停菜单/延迟tooltip/触屏/真实模型A/B；Windows-first CUA待续。

### 4.237 架构与C4状态索引同步到 LH-175（2026-12-21，文档）
- architecture/C4 status更新LH-175及browser hover；当前372 tests/format151/arch80/
  Release（§4.236）。纯文档，无生产/测试/依赖变化；不宣称整体CUA完成。

### 4.238 LH-176 browser_interact 新增 drag(selector,to_selector)（2026-12-21）
- 生产：description1290→1318 chars（+28≈7 token本地粗估）；type enum/parser/allowed
  map新drag(type+selector+to_selector)；to_selector规则同selector；descriptor含两
  selector；_ControlledBrowserAction toSelector；_browserInspectSelector optional
  scrollIntoView；_browserDragSelector分别scrollIntoView两端再无滚动读取真实bounds
  后CDP mouseMoved/pressed left/buttons1/midpoint move/end move/released left/
  buttons0；无新文件/依赖/存储/网络/接口；format151/arch80不变。
- 测试：真实loopback页面#dragme onmousedown左键set dragDown、body onmouseup
  prevent后写dragged N；既有真实clear/keys/scroll/right_click/hover test加drag
  #dragme→#drop共8动作，断言真实StaticText dragged1、8/8审批actions含drag两
  selectors，原context/hover/scroll/keys/clear保持；初版陈旧坐标未触发，修正后passed。
  无新增test函数总测试仍372/format151/arch80。
- 全量：372 tests通过（domain49/contracts2/adapters258/UI38/app25）、format151、
  架构80文件0违规、flutter analyze无问题、Windows Release成功。
- 限制：仅本机headless Chrome/Edge loopback自建div mouse事件；未验证其它浏览器/平台/
  真实第三方/HTML5 DnD/iframe/触屏/连续轨迹/右键拖拽/真实模型A/B；Windows-first CUA待续。

### 4.239 架构与C4状态索引同步到LH-176（2026-12-21，文档）
- C4 status/architecture更新LH-176 browser drag两selectors/无滚动坐标读取/真实
  dragged1证据，当前372 tests/format151/arch80/Release（§4.238）。纯文档，无生产/
  测试/依赖变化；不宣称整体CUA完成。

### 4.240 LH-176 后重复 adapters 稳定性验证（2026-12-21）
- HEAD `6a8e131`（生产等同`7b5a7bd`；无生产变化），browser drag新增后的额外默认
  并行完整adapters：`01:29 +258: All tests passed!`；日志
  `/tmp/slh_adapters_lh176_stability.log`未入库。
- 连同LH-176首轮`01:45 +258`及UI/app/Windows Release，当前代码连续两次完整通过；
  基线372 tests/format151/arch80。
- 限制：机器高负载偶发timeout风险仍见历史§4.198等；不假称永久稳定/跨平台/真实
  模型已验收；目标active。

### 4.241 Round180 LH-176 最终复验（2026-12-21）
- HEAD `3f98621`（生产等同`7b5a7bd`；无生产变化），完整门再次运行：
  format151/架构80/analyze通过；domain49、contracts2、adapters`01:29 +258`、
  UI`00:04 +38`、app`00:02 +25`、Windows Release成功；日志
  `/tmp/slh_adapters_round180_full.log`未入库。
- 连同首轮/重复稳定性，当前代码再次完整通过；基线372 tests/format151/arch80。
- 限制：历史高负载偶发timeout风险仍在；不假称整体CUA完成或永久稳定；目标active。

### 4.242 LH-177 JSON/CSS/HTML 真实语言服务器预设（2026-12-21）
- 生产：language_server_registry _builtinPresets新增JSON(vscode-json-language-server,
  .json/.jsonc, SLH_JSON_LANGUAGE_SERVER_PATH)、CSS/SCSS/LESS(vscode-css-language-server,
  .css/.scss/.less, SLH_CSS_LANGUAGE_SERVER_PATH)、HTML(vscode-html-language-server,
  .html/.htm, SLH_HTML_LANGUAGE_SERVER_PATH)，args --stdio；沿用可信executable/env
  override，不从workspace读command；无仓库依赖/锁文件/网络运行时；format151/arch80不变。
- 真实测试：新增1 adapter test对三语言code_symbols断言相应outline/声明/file sha256，
  code_diagnostics断言对应server头/No diagnostics matched/paths/server，fixture未改。
  外部vscode-langservers-extracted@4.10.0仅安装到系统temp `slh-ls-tools`（不在repo），
  本轮进程3个SLH_* env指向temp .cmd；目标真实执行并passed（非skip）。
- 全量（同样env）：**373测试**通过（domain49/contracts2/adapters259/UI38/app25）、
  format151/架构80文件0违规/flutter analyze无问题/Windows Release成功。
- 未验证/限制：仅Windows本机temp 4.10.0，symbols+零诊断session；未验证hover/
  completion/format/rename/codeActions/错误诊断/schema联网/其它版本或平台/真实项目/
 模型A/B；缺外部server时工具不注入，不宣称所有语言完备；Windows-first CUA/工程
  深化待续，目标active。

### 4.243 LH-177 默认环境复验与 README 预设说明（2026-12-21）
- README补充JSON/CSS/HTML presets及三个SLH_*_LANGUAGE_SERVER_PATH覆盖，注明
  vscode-langservers-extracted只是外部工具/非项目依赖。
- unset三个可选server env后完整默认门：format151/架构80/analyze通过；domain49、
  contracts2、adapters`01:29 +259`、UI`00:05 +38`、app`00:02 +25`、Windows Release
  成功；日志`/tmp/slh_adapters_lh177_default.log`未入库。新真实test按缺失server
  skip路径，其余373计数仍全通过；不假称缺server时提供JSON/CSS/HTML服务。
- 限制：本机外部temp工具仍存在但未在默认进程中挂载，未测试无工具干净机器CI矩阵/
  其它语言/平台；目标active。

### 4.244 LH-178 C# csharp-ls 真实语言服务器预设（2026-12-21）
- 生产：language_server_registry新增csharp preset(.cs:csharp, command csharp-ls,
  args[], env SLH_CSHARP_LS_PATH, displayName C#)；通用LSP工具契约/预算/清理复用；
  无新仓库依赖/锁文件/网络调用；format151/arch80不变。
- 测试：新真实test `C# built-in uses real csharp-ls for symbols, diagnostics and hover`
  fixture probe.csproj net11.0+Counter.cs；symbols断言C# outline/Class Counter/
  Method Add(..)/file sha，hover at5:30断言C# hover/32-bit integer doc，diagnostics
  断言C# server/no diagnostics，fixture未改；外部csharp-ls0.30.0仅dotnet tool
  --tool-path系统temp slh-ls-tools-dotnet（非repo），目标env指向temp exe，真实passed
  00:07；缺server时skip/不注入。
- 全量（四类新外部server env挂载）：**374测试**通过（domain49/contracts2/
  adapters260/UI38/app25）、format151/架构80文件0违规/flutter analyze/Windows
  Release成功。
- 限制：仅Windows本机temp csharp-ls0.30.0/.NET11；未验证其它平台/版本/真实大型
  solution/NuGet还原/错误诊断/重命名/格式化/真实模型；不宣称所有语言完备；目标active。

### 4.245 LH-178 默认环境（无外部server env）完整复验（2026-12-21）
- unset JSON/CSS/HTML/C# 四个可选SLH_* server path后完整门：format151/架构80/
  analyze通过；domain49、contracts2、adapters`00:52 +260`、UI`00:04 +38`、app
  `00:02 +25`、Windows Release成功；日志`/tmp/slh_adapters_lh178_default.log`未入库。
- 外部JSON/CSS/HTML/C#真实server test在缺可选command时skip/不注入，其余套件全通过；
  不把temp外部工具挂载后的真实证据声称为默认随包能力。当前基线374 tests/
  format151/arch80；目标active，历史高负载timeout风险保留。

### 4.246 F# FsAutoComplete preset调查：未启用、已回滚（2026-12-21）
- temp安装fsautocomplete0.88.3到系统temp（非repo）尝试接入F#内置与系统temp
  --state-directory；未restore时真实symbols报Library.fs不在LoadedProjects、
  diagnostics30s timeout，但源仍在。探针先dotnet restore(exit0)后仍symbols error/
  diagnostics timeout，随后目录列表不见原Library.fs（只剩obj/probe.fsproj）。
  根因未明，不能排除server删改源文件，违反只读工具边界风险，故不启用。
- 全部registry/client试验改动已git restore；无F# preset/launcher helper/死代码
  留存。无新增仓库依赖/测试；当前HEAD176564d绿色基线374 tests/format151/arch80/
  Release（§4.244/4.245）。记录docs/tasks/lh179-fsharp-preset-investigation.md；
  temp外部工具不影响仓库，可人工清。目标active。

### 4.247 YAML yaml-language-server preset试验：因可用性契约回归而暂缓（2026-12-21）
- 尝试新增yaml preset；temp真实server symbols/YAML outline/Array items与零诊断通过。
  但挂载env下完整adapters出现多个旧test期望pubspec.yaml“未配置server”却现可用
  （code_hover/code_symbols/format/completion_code_navigation等，另有并发随机UIA
  Get_ControlViewWalker失败）。不掩盖/弱化断言。
- 用户要求本轮后暂停；所有YAML registry/test/docs实验改动已git restore，删除临时
  taskcard。工作树回到已绿色HEAD2baed9b（生产测试等同bdd05f9），无新YAML内置。
- 外部yaml-language-server2.0.0仅temp，不是repo依赖；最近绿色仍LH-178 374 tests/
  format151/arch80/Release。调查记录docs/tasks/lh180-yaml-preset-deferred.md。
  后续恢复先系统审计旧availability夹具再接入，不把试验称已交付。目标暂停。

### 4.248 LH-180 YAML preset收口（2026-12-21，Round209恢复）
- 恢复YAML preset试验并修复老测试契约：code_hover/code_symbols/code_format/
  code_completion_rename/code_navigation五处的unknown反例增加notes.unknown文件并
  改为断言`No language server is configured for ".unknown" files`；未删/skip/放宽
  断言。真实JSON/CSS/HTML/YAML preset test断言YAML outline/Array items/file sha/
  YAML诊断空session。
- 全量（temp外部web+C#+YAML servers env）：**374 tests**通过（domain49/contracts2/
  adapters`01:45 +260`/UI`00:12 +38`/app`00:02 +25`）、format151、架构80文件0违规、
  flutter analyze/Windows Release成功；日志未入库。初次挂载YAML导致旧availability
  反例失败已查明并改用.unknown，未弱化断言；不把临时外部工具随包或宣称所有语言完备。

### 4.249 LH-180 默认环境（无外部server env）完整复验（2026-12-21）
- unset JSON/CSS/HTML/C#/YAML 五个可选SLH_* server path后完整门：format151/架构80/
  analyze通过；domain49、contracts2、adapters`01:48 +260`、UI`00:10 +38`、app
  `00:09 +25`、Windows Release成功；日志`/tmp/slh_adapters_lh180_default.log`未入库。
- `.unknown`夹具不再依赖YAML是否安装，默认缺可选server时真实YAML test skip且工具
  不注入；计数374/fmt151/arch80，与挂载真实servers的全量证据互补。不宣称所有语言完备；
  历史高负载timeout风险保留；目标active。

### 4.250 LH-181 Bash/Shell 真实语言服务器预设（2026-12-21）
- 生产：registry新增bash preset(.sh/.bash:shellscript, bash-language-server start,
  SLH_BASH_LANGUAGE_SERVER_PATH)；无新工具/依赖/锁文件/网络运行时；format151/arch80不变。
- 真实test `Bash built-in uses real bash-language-server for symbols and diagnostics`：
  temp greet.sh，断言Bash/Shell symbol outline/Function greet/Variable name/file sha、
  Bash/Shell diagnostics server/No diagnostics matched；fixture未改；外部
  bash-language-server@5.8.1仅temp安装slh-ls-tools-bash；目标env指向temp .cmd，
  真实1s passed非skip；新增1 test总375/adapters261。
- 全量（temp真实web+YAML+C#+Bash servers env）：**375测试**通过（domain49/
  contracts2/adapters`00:57 +261`/UI`00:05 +38`/app`00:02 +25`）、format151、
  架构80文件0违规、flutter analyze/Windows Release成功；日志未入库。不宣称所有语言
  完备；未验证ShellCheck错误诊断/其它版本平台/模型。
### 4.251 LH-181 默认环境复验与偶发UIA失败重试（2026-12-21）
- unset六个可选server env后format151/架构80/analyze通过；domain49/contracts2。
- adapters首次`00:19 +126 -1`：desktop_interact refuses a window minimized after approval
  实际 `IUIAutomation.get_ControlViewWalker failed (HRESULT 0x80004005)` 而非预期
  minimized-after-approval；属历史已知UIA瞬时资源/访问异常，非YAML/Bash改动或
  assertion弱化。日志`/tmp/slh_adapters_lh181_default.log`。
- 立即重跑完整adapters：`01:07 +261: All tests passed!`（retry log），随后UI
  `00:06 +38`、app`00:02 +25`、Windows Release成功。保留首败不称永久稳定。
- 当前默认环境374→375计数通过/format151/arch80；外部Bash测试无env时skip/不注入；
  目标active。

### 4.252 Markdown preset调查：server不满足统一契约，未启用回滚（2026-12-21）
- temp vscode-markdown-language-server --stdio通过临时preset/env探针：code_symbols
  error `Cannot read properties of null (reading 'filter')`；code_diagnostics 30000ms
  timeout。不把错误/超时伪装成功，不弱化断言；已git restore registry，无生产/测试变化。
- 记录docs/tasks/lh182-markdown-preset-investigation.md；当前基线LH-181 375 tests/
  format151/arch80/Release；目标active。
### 4.253 LH-183 PHP Intelephense 真实语言服务器预设（2026-12-21）
- 生产：registry新增php preset(.php:php, intelephense --stdio,
  SLH_PHP_LANGUAGE_SERVER_PATH)；无新工具/依赖/锁文件/运行时联网；format151/arch80不变。
- 真实test fixture Counter.php(PHP class Counter/add(int $a,int $b))：symbols断言PHP
  outline/Class Counter/Method add container=Counter/Variable $a container=add/file sha；
  diagnostics PHP server/No diagnostics matched/server PHP(intelephense)；fixture未改。
  外部intelephense@1.18.5仅temp npm install slh-ls-tools-php（非repo，install-scripts
  warning未approve脚本）；env指向temp .cmd，真实passed非skip；新增1 test总376/
  adapters262。
- 全量（temp真实web+YAML+C#+Bash+PHP servers env）：**376测试**通过（domain49/
  contracts2/adapters`00:54 +262`/UI`00:04 +38`/app`00:02 +25`）、format151、
  架构80文件0违规、flutter analyze/Windows Release成功；日志未入库。限制仅symbols/
  零诊断正常session；未验证真实PHP项目/composer/hover错误/编辑/命名/平台/模型；
  外部许可/工具不随包/vendor，不宣称所有语言完备；目标active。

### 4.254 LH-183 默认环境（无外部server env）完整复验（2026-12-21）
- unset web/YAML/C#/Bash/PHP七个可选SLH_* server path后完整门：format151/架构80/
  analyze通过；domain49、contracts2、adapters`00:54 +262`、UI`00:04 +38`、app
  `00:02 +25`、Windows Release成功；日志`/tmp/slh_adapters_lh183_default.log`未入库。
- 外部server缺失时真实PHP等测试skip/不注入；与挂载temp真实servers全量通过互补；
  计数376/fmt151/arch80。不宣称所有语言完备，目标active。
### 4.255 ADR 0012 只读可审计能力清单宿主（Proposed，尚未实现）
- 新增 docs/decisions/0012-read-only-capability-manifest-host.md：C6首切片仅提议纯
  domain受限manifest解码+显式workspace只读审计，gate默认关闭；严格字段/上限/
  untrusted输出，不安装/执行/注入prompt或tool/不写setting；R1默认0/无新依赖/
  rollback。未决：JSON规范/重复键tokenizer/来源签名/uninstall/真实证据；当前没有
  新parser/tool/gate或插件安装，不把Proposed设计当交付。基线LH-183 376 tests/
  format151/arch80/Release；目标active。

### 4.256 LH-183 PHP 真实语法错误诊断补强（2026-12-21）
- 真实PHP preset test新增Broken.php(`function broken( {`)；在同一真实server
  session调用code_diagnostics断言ERROR Broken.php:2:18 [P1001] Unexpected '{'.
  Expected ')'、分析时sha256、fixture未改；定向passed(1s)。此前的undefined variable
  探针未产生匹配诊断，未以它作证；使用真实parse error证据。
- 测试增强，无生产变化；总计数376/adapters262/format151/arch80；不弱化原valid
  symbols/No diagnostics matched断言。补强后挂载temp真实servers完整门再次通过：
  domain49/contracts2/adapters`00:53 +262`/UI`00:05 +38`/app`00:02 +25`、format151/
  arch80/analyze/Windows Release成功；日志未入库；目标active。

### 4.257 Java npm JDT LS preset调查：有界会话启动超时，未启用回滚（2026-12-21）
- temp安装 @vscjava/java-language-server0.1.2 + java-ls-config-win32 0.1.1（postinstall
  script warning未approve）；临时java preset jdtls --stdio探针Counter.java：
  code_symbols timeout45s/上界60s、diagnostics timeout45s→120s均未返回；但根Counter.java
  完好。无有效真实成功证据，已git restore registry、检查无残留java进程。
- 不启用Java内置、不弱化超时。记录docs/tasks/lh184-java-preset-investigation.md；
  无生产/测试变化，绿色LH-183 376 tests/format151/arch80/Release；目标active。
### 4.258 LH-185 C6纯domain capability manifest Map decoder（2026-12-21）
- 生产：新capability_manifest_decoder.dart并domain导出decodeCapabilityManifestMap；
  top/fragment未知字段拒绝；string/int/kinds/scopes/permissions/limits/重复/
  prompt预算聚合校验，返回现有CapabilityManifest defaultEnabled=false；纯map-only
  无JSON/IO/网络/插件执行/新依赖/tool/gate/UI/settings；format153/架构81。
- 测试：新7 domain tests(valid/min defaults/unknown/types/enums/budgets/fragments/
  bounds)全部通过；domain49→56 total376→383；production无原始输入值入error。
- 全量（temp真实servers env）：domain`+56`/contracts`+2`/adapters`01:21 +262`/
  UI`00:06 +38`/app`00:03 +25`、format153/架构81文件0违规/analyze/Windows Release
  成功；日志未入库。限制：仅map校验≠文件/JSON解析/安全来源/安装/卸载/真实插件。
  目标active。
### 4.259 LH-185 默认环境（无外部server env）完整复验（2026-12-21）
- unset七个可选server env后format153/架构81/analyze通过；domain`+56`、contracts
  `+2`、adapters`03:27 +262`、UI`00:08 +38`、app`00:03 +25`、Windows Release成功；
  日志`/tmp/slh_adapters_lh185_default.log`未入库。
- 挂载真实servers的383计数完整门§4.258与默认环境互补；counts383/
  format153/arch81；高负载偶发慢/timeout风险保留不称永久稳定；目标active。
### 4.260 LH-186 受限 capability manifest JSON decoder（2026-12-21）
- 生产：同decoder文件新增decodeCapabilityManifestJson；64KiB code-unit/UTF8界、
  JSON形状scanner深度16/节点2000、对象重复键(含Unicode转义别名)/嵌套fragment重复
  拒绝；通过jsonDecode后复用严格Map decoder；Map字符串新增unpaired surrogate
  拒绝；无IO/新tool/gate/依赖；新test文件format153→154/架构81。
- 测试：新6 domain tests(JSON valid/重复key alias/depth nodes/畸形root/surrogate/
  numeric bool)全部通过，核心两decoder tests13；domain56→62 total389。
- 全量首次挂载真实servers：domain+62/contracts+2通过；adapters在project_checks
  真实run_check发生30s timeout及temp cleanup OS Error32（历史资源/时序类）；立即
  重试完整adapters`01:12 +262`、UI`00:05 +38`、app`00:03 +25`、Windows Release
  成功；format154/arch81/analyze通过。保留首败；限制仍无workspace读取/签名/
  安装卸载/真实插件/模型；目标active。
### 4.261 LH-186 默认环境（无外部server env）完整复验（2026-12-21）
- unset七个可选server env后format154/架构81/analyze通过；domain`+62`、contracts
  `+2`、adapters`01:35 +262`、UI`00:06 +38`、app`00:03 +25`、Windows Release成功；
  日志`/tmp/slh_adapters_lh186_default.log`未入库。
- 与挂载temp真实servers的完整门§4.260互补；counts389/format154/arch81；高负载
  偶发timeout/清理锁风险保留不称永久稳定；目标active。
### 4.262 LH-187 受控只读 capability manifest 审计工具（2026-12-21）
- 生产：workspace_read_only_tools新增auditCapabilityManifest与条件
  capability_manifest_audit(path) readOnly工具；canonical existing/symlink边界/
  regular? file existence/≤64KiB/strictUTF8/LH-186 decoder；输出id/version/kind/
  chars/scopes/permissions/budget/fragments id@v/declaredTokens/sha等摘要，raw
  prompt content/evidence/limitations不返回；不写文件/不hash-observation/不注入。
- 默认/只读集合无tool；createCodingWorkspaceTools optional false。app/CLI仅edit+
  observe+SLH_CAPABILITY_MANIFEST_READ opt-in传true（CLI parser/bin接入）；无新依赖/
  存储/网络/后台/审批/UI；仍非完整插件宿主/无真实安装。
- 测试新4 adapters test：默认无tool/readOnly/enabled摘要+sha+sentinels不泄漏/不写；
  duplicate/unknown拒绝不回显；escape/missing/dir/invalidUTF8/oversize拒绝。
  adapters262→266，total389→393，format155/arch81。
- 全量（temp真实servers，manifest gate未设）：domain`+62`/contracts`+2`/
  adapters`01:08 +266`/UI`00:04 +38`/app`00:02 +25`、format155/架构81文件0违规/
  analyze/Windows Release成功；日志未入库。限制：无真实安装/卸载/来源签名/UI/
  模型A/B；工具只是本地声明审计，不是可信插件执行，目标active。
### 4.263 LH-187 CLI capability manifest audit门控回归（2026-12-21）
- 新app test `CLI capability manifest audit requires explicit opt-in and edit+observe`：
  readonlyDefault/editDefault/observedDefault/editOptIn/readonlyOptIn均无audit；
  只有edit+observe+capabilityManifestRead才有readOnly工具，不注入systemPrompt提示/
  不创建inputApprovalBroker。定向cli file +6 passed；全app25→26 passed；
  format155/arch81/analyze/Windows Release成功。
- 无生产变化；总计数393→394；仍无app bootstrap独立工具面断言/UI/真实安装。
### 4.264 LH-187 默认环境完整复验（2026-12-21）
- unset七个server env与SLH_CAPABILITY_MANIFEST_READ后：format155/架构81/analyze
  通过；domain`+62`、contracts`+2`、adapters`00:53 +266`、UI`00:04 +38`、app
  `00:02 +26`、Windows Release成功；日志未入库。
- 默认无audit工具注入、无外部servers时真实preset tests skip；挂载temp servers门
  §4.262与CLI gate §4.263互补；counts394/format155/arch81；目标active。
### 4.265 README明确 C6只读manifest审计 opt-in用法（2026-12-21，文档）
- README补edit+observe+SLH_CAPABILITY_MANIFEST_READ=1与path workspace/≤64KiB
  边界、仅摘要/sha不回显raw内容、不安装启用执行/不注入guidance、默认零工具；
  ADR0012仍Proposed只读切片，不把audit称宿主。无生产/测试变化；基线LH-187
  394 tests/format155/arch81；目标active。
### 4.266 ADR 0013 本地脱敏诊断轨迹与只读回放（Proposed，尚未实现）
- 新ADR0013：C5未来最小trace仅版本化元数据(kind/timing/tool allowlist/token
  local或provider来源/压缩计数），不含raw prompt/reasoning/tool args/results/
  screenshots/secrets；默认关闭SLH_TRACE_CAPTURE opt-in仅用户选路径，无网络/上传/
  prompt/workspace默认写；只读回放不调用模型/HTTP/执行工具/不重演副作用，untrusted
  escape/坏记录不臆补。R1默认0；存储权限/清理/写入失败隔离/真实端到端证据未决。
- 纯设计文档，无生产/测试/依赖变化；基线LH-187 394 tests/format155/arch81；
  不把Proposed当trace/replay交付，目标active。
### 4.267 LH-188 ADR0013 纯domain元数据 TraceRecord 模型（2026-12-21）
- 生产：trace_record.dart+domain export，traceSchemaVersion slh.trace.v1、6 kinds、
  2 token sources、不可变TraceRecord factories；元数据仅identifier/time/duration/
  counts/tool name/success，kind-specific排除无关字段；token/source/压缩local
  estimate/长度/上下界/UTC校验；无raw prompt/reasoning/tool args/results/error字段；
  无IO/capture/sink/replay/UI/prompt/tool/依赖；format155→157,架构81→82。
- 测试：新5 domain tests valid kinds/usage sources/tools/compression/local source/
  invalid bounds拒绝全部passed；domain62→67,total394→399。
- 全量（temp真实servers env，manifest/trace gates未设）：domain+67/contracts+2/
  adapters`01:07 +266`/UI`00:04 +38`/app`00:02 +26`、format157/架构82文件0违规/
  analyze/Windows Release成功；日志未入库。限制：无JSONL/sink/捕获/replay/清理；
  ADR0013仍Proposed、不把模型当trace/replay交付；目标active。
### 4.268 LH-188 默认环境完整复验（2026-12-21）
- unset七个server env与manifest/trace gates后：format157/架构82/analyze通过；
  domain`+67`、contracts`+2`、adapters`00:59 +266`、UI`00:05 +38`、app`00:02 +26`、
  Windows Release成功；日志未入库。
- trace仅纯domain模型，无capture/sink/replay；与挂载temp servers全量§4.267互补；
  total399/format157/arch82；高负载瞬时失败风险保留；目标active。
### 4.269 LH-189 TraceRecord JSON-compatible Map codec（2026-12-21）
- 生产：trace_record_codec.dart并domain export：traceRecordToJsonMap/ decodeTrace
  RecordMap；snake_case kind/source、只非null元数据字段、canonical UTC Z时间；
  unknown/version/kind/cross-kind字段拒绝、必需source/success/压缩计数拒绝、类型/
  bounded invariants错误不回显输入。无IO/JSON文本/capture/sink/replay/依赖/prompt/
  tool；format157→159,架构82→83。
- 测试：新5 domain tests六kind roundtrip/只允许字段/未知跨kind/缺source success
  compression/bad source/bad types/id/nonUTC offset全部passed；domain67→72,total
  399→404。修正success nullable promotion；+08:00等instant但非规范Z收紧拒绝。
- 全量（temp真实servers env）：domain+72/contracts+2/adapters`00:53 +266`/
  UI`00:04 +38`/app`00:02 +26`、format159/架构83文件0违规/analyze/Windows Release
  成功；日志未入库。限制无JSONL/duplicate keys/byteslimit/sink/replay UI/真实事件；
  ADR仍Proposed；目标active。
### 4.270 LH-189 默认环境完整复验（2026-12-21）
- unset七个server env与manifest/trace gates后：format159/架构83/analyze通过；
  domain`+72`、contracts`+2`、adapters`00:54 +266`、UI`00:04 +38`、app`00:02 +26`、
  Windows Release成功；日志未入库。
- 纯domain map codec无capture/sink/replay/默认工具；与挂载temp servers门§4.269
  互补；total404/format159/arch83；目标active。
### 4.271 LH-190 TraceRecord有界单行JSON codec（2026-12-21）
- 生产：trace_record_codec新增maxTraceRecordJsonBytes4096/encodeTraceRecordJsonLine/
  decodeTraceRecordJsonLine；encode超界拒绝；decode code units/UTF8界、CRLF/多值/
  malformed/root/unknown/raw字段拒绝；顶层重复key含转义别名在jsonDecode前拒绝，
  通过后复用严格Map decoder；错误不含原文。无IO/capture/sink/replay/依赖/prompt/
  tool；format159→160，架构83不变。
- 测试：新5 domain tests all six kinds roundtrip/duplicate + escaped alias/oversize
  embedded newline multi-value/raw/malformed/padding boundary通过；domain72→77，
  total404→409。修正Never闭包/类型提升分析。
- 全量（temp真实servers env）：domain+77/contracts+2/adapters`01:34 +266`/
  UI`00:08 +38`/app`00:04 +26`、format160/架构83文件0违规/analyze/Windows Release
  成功；日志未入库。限制仍无文件sink/capture gate/原子写/清理/replay UI/真实事件，
  ADR仍Proposed；目标active。
### 4.272 LH-190 默认环境完整复验（2026-12-21）
- unset七个server env与manifest/trace gates后：format160/架构83/analyze通过；
  domain`+77`、contracts`+2`、adapters`01:02 +266`、UI`00:07 +38`、app`00:03 +26`、
  Windows Release成功；日志未入库。
- 纯domain JSON line codec无capture/sink/replay/默认工具；与挂载temp servers
  门§4.271互补；total409/format160/arch83；目标active。
### 4.273 LH-191 Trace JSON行批次decoder（2026-12-21）
- 生产：同trace codec新增maxTraceRecordCount2000/maxTraceRecordTotalBytes1MiB/
  decodeTraceRecordJsonLines；空batch合法、计数与UTF8累计界、复用单行严格decoder、
  index严格递增、回滚不可变List；错误行号但不含原文；无IO/capture/sink/replay/
  依赖/prompt/tool；format160→161，架构83。
- 测试：新5 domain tests empty+monotonic roundtrip；重复/倒退index；2001拒绝/2000
  接受；260条padding总>1MiB拒绝；empty/raw/畸形记录带行号且不泄漏sentinel；全部
  passed；domain77→82,total409→414。
- 全量（temp真实servers env）：domain+82/contracts+2/adapters`01:35 +266`/
  UI`00:06 +38`/app`00:07 +26`、format161/架构83文件0违规/analyze/Windows Release
  成功；日志未入库。限制仍无流式文件读取/写盘/权限/清理/capture gate/replay UI/
  真实模型事件/签名；ADR0013仍Proposed；目标active。
### 4.274 LH-191 默认环境复验与瞬时失败重试（2026-12-21）
- unset七个server env与manifest/trace gates后format161/架构83/analyze通过；
  domain`+82`/contracts`+2`通过。
- adapters首次在project_checks_test run_check hanging Node检查未捕获`hang-start`
  （高负载下超时转后台早于子进程输出），随后rust-analyzer preset definition 30s
  timeout；`+110 -2`附近失败。均已记录已知资源/时序类瞬时风险，无相关生产变化。
- 重试完整adapters：`02:33 +266: All tests passed!`（retry log）；随后UI`00:09 +38`、
  app`00:02 +26`、Windows Release成功。total414/format161/arch83；不称永久稳定，
  目标active。
### 4.275 LH-192 只读 trace 元数据文件 reader primitive（2026-12-21）
- 生产：adapters新trace_metadata_reader.dart/library导出readTraceMetadataFile；
  typeSync区分missing与其他nonregular；≤1MiB length+read bytes两次界；strict UTF8、
  LineSplitter CRLF、复用decodeTraceRecordJsonLines；空文件合法、不改文件。非model
  tool/capture/sink/replay/新依赖/prompt；format161→163，架构83→84。
- 测试：新4 adapters tests真实temp CRLF/trailing newline3记录+sha/目录未改；
  empty；missing/directory/invalidUTF8/>1MiB；missing index/duplicate/index/overlong
  line拒绝；初版directory missing分类修正后passed。adapters266→270,total414→418。
- 全量（temp真实servers env）：domain+82/contracts+2/adapters`00:58 +270`/
  UI`00:08 +38`/app`00:04 +26`、format163/架构84文件0违规/analyze/Windows Release
  成功；日志未入库。限制：无writer/capture/清理/权限/replay UI/app CLI真实接线/
  签名/真实模型；不称产品trace交付；目标active。
### 4.276 LH-192 默认环境完整复验（2026-12-21）
- unset七个server env与manifest/trace gates后：format163/架构84/analyze通过；
  domain`+82`、contracts`+2`、adapters`01:36 +270`、UI`00:05 +38`、app`00:03 +26`、
  Windows Release成功；日志未入库。
- trace reader仅library primitive，默认无writer/capture/replay/tool注入；与挂载真实
  servers门§4.275互补；total418/format163/arch84；目标active。
### 4.277 LH-193 Windows-first 原子新建 trace 元数据 writer（2026-12-21）
- 生产：adapters trace_metadata_writer.dart+library导出writeNewTraceMetadataFile；
  非Windows Unsupported；records≤2000/UTF8总≤1MiB；destination必须absent，parent
  必须existing directory不创建；sibling唯一temp exclusive create→writeOnly+flush→
  rename前再次absent，Windows rename不覆盖；失败best-effort删temp并rethrow；空记录
  写0bytes；无自动捕获/model tool/UI/依赖/prompt；format163→165，架构84→85。
- 测试：新4 adapters tests新文件reader roundtrip/无temp残留/无raw字段；空export；
  existing拒绝且原内容不变；missing parent/directory/2001 records拒绝无目标或残留；
  全部passed。adapters270→274,total418→422。
- 全量（temp真实servers env）：domain+82/contracts+2/adapters`01:00 +274`/
  UI`00:04 +38`/app`00:02 +26`、format165/架构85文件0违规/analyze/Windows Release
  成功；日志未入库。限制仅Windows验证，非跨平台/非崩溃恢复/非ACL/非模型事件
  capture/非replay UI；目标active。
### 4.278 LH-193 默认环境完整复验（2026-12-21）
- unset七个server env与manifest/trace gates后：format165/架构85/analyze通过；
  domain`+82`、contracts`+2`、adapters`01:02 +274`、UI`00:04 +38`、app`00:02 +26`、
  Windows Release成功；日志未入库。
- writer仅显式library primitive非模型tool，默认无采集/自动写/replay；与挂载temp
  servers门§4.277互补；total422/format165/arch85；目标active。
### 4.279 LH-194 元数据 trace ModelGateway decorator（2026-12-21）
- 生产：strategies/trace_metadata_recorder.dart/adapters export，TraceMetadataRecorder
  explicit构造，recordingGateway(inner)实现ModelGateway并转发countTokens；
  async*转发events，记录modelRequest/toolStarted/toolFinished/modelUsage(usage present
  且来源明确)/sessionClosed；不存raw text/detail/output/images/error reason；
  finally停表/异常原样传播；observer _safe忽略无效metadata记录。无app接线/自动
  capture/文件写/replay/依赖/prompt/tool；format165→167,架构85→86。
- 测试：新4 adapters tests provider usage/tool normal/no raw sentinels/limit delegation；
  failed tool+localUsage+ModelFailed转发；cancelled session close；upstream StateError
  传播且sessionClosed。初版TokenCount int断言修正后passed。adapters274→278,total
  422→426。
- 全量（temp真实servers env）：domain+82/contracts+2/adapters`01:06 +278`/
  UI`00:04 +38`/app`00:02 +26`、format167/架构86文件0违规/analyze/Windows Release
  成功；日志未入库。限制：无app wiring/自动capture/drop计数/modelFailed或压缩
  映射/replay UI/真实模型性能；不称完整采集；目标active。
### 4.280 LH-194 默认环境完整复验（2026-12-21）
- unset七个server env与manifest/trace gates后：format167/架构86/analyze通过；
  domain`+82`、contracts`+2`、adapters`00:54 +278`、UI`00:05 +38`、app`00:02 +26`、
  Windows Release成功；日志未入库。
- recorder仅显式library decorator未接app/自动捕获/文件写/replay UI；与挂载真实
  servers门§4.279互补；total426/format167/arch86；目标active。
### 4.281 Round401 trace observer droppedRecords 计数与安全回归（2026-12-21）
- TraceMetadataRecorder新增只读droppedRecords计数，_safe捕获无效/超界metadata时增加
  计数而不影响已转发ModelGateway事件/错误；不记录或回显被丢弃原值。
- 新测试oversized providerReported usage(1000000001)经_safe丢弃，ModelCompleted原样
  转发、records仍modelRequest+sessionClosed、droppedRecords=1、编码记录不泄露
  该数值；5个recorder tests passed。adapters278→279,total426→427。
- 全量（temp真实servers env）：domain+82/contracts+2/adapters`01:29 +279`/
  UI`00:06 +38`/app`00:03 +26`、format167/架构86 0违规/analyze/Windows Release
  成功；日志未入库。限制同前：无app wiring/自动捕获/replay UI，目标active。
### 4.282 Bash真实预设错误诊断边界探针（2026-12-21，无生产变化）
- 本机真实bash-language-server5.8.1对broken.sh(if then语法错误)仍报No diagnostics
  matched；未安装/未验证ShellCheck。故不将Bash预设描述为可检出语法错误；临时
  负向测试改动因不成立已git restore，工作树干净。仅valid symbols/空诊断正常session
  是已有真实证据；LH181任务卡/限制已补。当前Round401基线427 tests/format167/
  arch86；目标active。
### 4.283 LH-195 app composition opt-in trace capture与导出（2026-12-21）
- 生产：app trace_capture.dart OptInTraceCapture maybeCreate默认false→null，
  enabled但blank path ArgumentError，非Windows UnsupportedError，否则显式
  TraceMetadataRecorder；wrap/droppedRecords/exportOnClose→Windows writer。
  chat_bootstrap读SLH_TRACE_CAPTURE/EXPORT_PATH：enabled仅显式时wrap，context
  manager仍用inner gateway，dispose关inner后export（失败传播）；缺失profile/
  prompt用legacy slug；默认无wrap/无listener/无文件/无prompt/依赖/设置变更。
  format167→169，架构86→87。
- 测试：新app3 tests fake gateway default/null+blank path error；enabled events/
  countTokens转发/export前无文件/reader roundtrip包含provider usage/dropped0/
  raw label/arg/output不泄文件；existing target拒绝且USER DATA不变无temp。app26→29，
  total427→430。
- 全量（temp真实servers env，trace/manifest gates未设）：domain+82/contracts+2/
  adapters`00:53 +279`/UI`00:04 +38`/app`00:06 +29`、format169/架构87文件0违规/
  analyze/Windows Release成功；日志未入库。限制：无CLI/轮转/长会话预算/自动后台/
  UI回放/错误呈现验证/跨平台；超1MiB或2000records导出失败、未截断不称成功；
  不能称完整trace/replay。目标active。
### 4.284 Round502 trace配置无效时关闭已创建gateway（2026-12-21）
- 审计发现chat_bootstrap在gateway已创建后若trace配置invalid返回null未关闭inner；
  新增_closeGateway(ModelGateway)按OpenAiResponsesGateway/AnthropicGateway类型
  await close，catch ArgumentError/UnsupportedError时unawaited(_closeGateway)
  防HTTP client泄漏。无新依赖/接口/schema；app29 tests/analyze/format169/arch87
  /Windows Release再次通过。未单独注入mock验证close次数，属代码审计修复；
  UI错误呈现/自动导出仍待验证；不把catch清理称完整trace/replay；目标active。
### 4.285 LH-196 trace recorder 内存保留上界（2026-12-21）
- 生产：TraceMetadataRecorder._safe对候选record做严格验证/编码后检查records数量
  ≤maxTraceRecordCount2000与累计encoded bytes≤maxTraceRecordTotalBytes1MiB；
  超限不给nextIndex/加record，只_drop++；接受才累计；无效metadata catch同样drop。
  防止长会话无限内存/不可导出；无rotation/继续写盘/dropped总数持久化。
- 测试：recorder新增2000 completed usage events→events 2000原样转发、records2000、
  last index1999、无sessionClosed、droppedRecords2、行字节加换行≤1MiB；recorder
  tests5→6；adapters279→280,total430→431，format169/arch87。
- 全量（temp真实servers env）：domain+82/contracts+2/adapters`00:54 +280`/
  UI`00:04 +38`/app`00:02 +29`、format169/arch87 0违规/analyze/Windows Release
  成功；日志未入库。限制：超限后只前缀metadata、无rotation/完整恢复证据；目标active。
### 4.286 LH-196 默认环境完整复验（2026-12-21）
- unset七个server env与trace/manifest gates后：format169/架构87/analyze通过；
  domain`+82`、contracts`+2`、adapters`00:56 +280`、UI`00:04 +38`、app`00:02 +29`、
  Windows Release成功；日志未入库。
- 与§4.285挂载temp真实servers全门互补；默认trace不启用不写文件；total431/
  format169/arch87。仍无rotation/UI回放/CLI/跨平台性能证据；目标active。
### 4.287 Round516 chat_bootstrap真实接线回归（2026-12-21）
- app `trace_capture_test.dart`新增2真实bootstrap tests（非仅helper）：
  同一openai env默认连接gateway runtimeType与显式SLH_TRACE_CAPTURE=1+新path连接
  runtimeType不同；显式开启export前无文件、ChatConnection.close后新文件存在且
  空记录被writer合法导出为空文件；capture=1缺path时chatConnectionFromEnvironment
  返回null且不创建wrapped连接（覆盖修复的关闭/无效配置路径，不直接校验close次数）。
- app29→31，total431→433；format169/arch87；目标app tests和Windows Release
  再次通过；未改变生产代码/依赖/schema，未新增实际trace请求端到端或UI回放。
### 4.288 LH-197 真实本地 Responses 流→trace 文件端到端测试（2026-12-21）
- app `trace_capture_test.dart`新增真实loopback HttpServer返回OpenAI Responses SSE
  (response.created/output item/text delta/item.done/response.completed usage11+4)。
  经真实chatConnectionFromEnvironment显式trace配置构造实际gateway；
  connection.gateway.stream(AssembledPrompt含user message)收到ModelCompleted，
  usage promptTokens11/completionTokens4；请求路径/v1/responses；connection.close后
  reader确认records kinds=modelRequest,modelUsage,sessionClosed、usage providerReported、
  数值11/4；导出文本不含delta/completed原始文本Hello trace e2e。
- 初次失败为fixture prompt仅stablePrefix无user message，实际ModelFailed
  `The harness gateway needs at least one user message.`；补上user Message后通过，
  没有放宽断言/伪造完成事件。app tests31→32，total433→434，format169/arch87。
- 该证据覆盖本机loopback真实gateway解析+metadata导出；不等于真实云provider/模型质量/
  大规模压力/UI回放/rotation证据，目标active。
### 4.289 LH-198 只读 trace 元数据回放摘要与 CLI（2026-12-21）
- 生产：domain 新 `trace_replay.dart`（导出于 `slh_domain.dart`）：
  `TraceReplaySummary`/`summarizeTraceMetadata` 只汇总实际记录——kind 计数、工具成功/
  失败、按 providerReported/localEstimate 分开的 recorded token sums、compression
  before/after/retained/dropped；`renderTraceMetadataReplay` 输出受控 ASCII 明文摘要
  与逐条时间线，缺失 timestamp/duration 显示 unknown、空输入标 `timeline_empty`，
  常驻提示 partial trace 不是完整会话；输入仍守 ≤2000 条/严格递增 index，输出
  ≤200000 字符，超限只在记录边界截断并显式标 `timeline_truncated: true shown=…
  total=… omitted=…`，摘要覆盖全部已加载记录。
- 生产：app 新 `lib/src/trace_replay_cli.dart` + `bin/slh_trace.dart`：单显式路径
  `dart run apps/slh_app/bin/slh_trace.dart <local-trace-file>`；只调用现有
  `readTraceMetadataFile` 与 domain renderer；不初始化 gateway/tool/workspace/网络，
  不写文件；退出 0/64/65/66；错误只输出固定前缀+解码消息，不回显 trace 原文；
  `--help` 不触碰文件。不新增依赖、prompt、tool schema、默认采集或存储。
- 新 domain `test/trace/trace_replay_test.dart` 5 tests：跨 kind 摘要/来源分桶；
  明文时间线与 unknown；空 trace；超限/非递增拒绝；2000 条大输出显式截断而摘要
  仍为完整加载集。domain 82→87。
- 新 app `test/trace_replay_cli_test.dart` 4 tests：真实 writer→CLI 读取且文件字节/
  mtime/目录条目不变；坏 trace 退出 65 且不回显 sentinel/`<script>` 并无写入；
  help/非法参数退出码且无文件 I/O；缺失/目录分别 66/65 且无残留。app 32→36。
- 手动真实 CLI：临时 5 条 metadata trace 经 `dart run apps/slh_app/bin/slh_trace.dart`
  退出 0，打印 counts/provider_reported 11+4/5 条 timeline；运行前后文件 sha256
  相同。另写含 `RAW_SECRET_SENTINEL<script>` 的坏文件，退出 65，输出无 sentinel/
  `<script>`，文件未改。
- 全量：format174 文件 0 改、architecture 89 文件 0 违规、`flutter analyze` 无问题、
  domain87、contracts2、adapters280（单独完整复跑 02:35 +280 通过）、UI38、app36，
  总计 **443**；Windows Release 构建成功（`build\windows\x64\runner\Release\slh_app.exe`）。
- 首次整批 adapter 运行出现 2 个已知真实工具测试的时序失败：`project_checks_test.dart`
  的 `run_check records real pass/fail evidence, hints, exit code and bounded retry`
  被 30s test timeout 中断并遗留 Windows 临时目录占用（errno32），以及
  `multi_language_lsp_test.dart` 的 `Go built-in formats and applies a cross-file
  rename with gopls` 报 `Go formatter failed: Go language server timed out after
  20000ms`。逐项复跑分别约 3s、8s 通过；随后单独完整复跑 adapters 02:35 全部 280
  通过。未改/放宽这些测试或产品代码，失败未复现；保留为并行时序敏感的偶发证据，
  不宣称从此稳定。
- 限制：仍无 trace UI、会话恢复、工具重演、rotation、加密/签名、跨平台性能或
  大流量真实模型证据；不把本切片称为完整回放。ADR0013 仍为 Proposed。
- 回滚：删除 `trace_replay.dart`、CLI 两文件与两组测试/文档 export 即可回到
  LH-197；无数据/权限/依赖迁移。本地提交（未 push/tag）：`fd69475` —
  `feat: add read-only trace metadata replay CLI`；详见
  [lh198 任务卡](tasks/lh198-trace-readonly-replay-cli.md#4-验证与提交)。
### 4.290 LH-199 聊天 CLI 显式 trace capture 接线（2026-12-21）
- 生产：新 app `lib/src/cli_trace_capture.dart`：`CliTraceCapture.fromEnvironment`
  识别真值 `1/true/on/yes`，仅显式开启+trim 非空 `SLH_TRACE_EXPORT_PATH` 时委托
  `OptInTraceCapture.maybeCreate`；profile 标识诚实为 `cli-legacy-profile`，prompt
  标识由 CLI 实际选择传入；`wrap` 复用 metadata recorder；`closeAndExport` 先关闭
  具体 gateway（OpenAI Responses/Anthropic）再 finally 调既有 writer，
  `closeCliGateway` 供无 trace 路径共享。默认/关闭返回 null 且零文件。
- `bin/slh_chat.dart`：在 code session 后、gateway 创建前构建 trace；ArgumentError/
  UnsupportedError 输出 trace 配置错误并退出 64，不创建 gateway；session 用 wrapped
  gateway，finally 取消 signal 后关 raw gateway，再导出。有 trace 时关闭/导出错误
  输出固定 `[trace 关闭/导出失败] 未确认元数据 trace 已写出：<受控原因>` 并把结果
  置1，不吞；无 trace 继续用共享 close。`--help` 环境变量说明增加 trace opt-in；
  不新增 flag/依赖/prompt/tool schema。
- 新 app `test/cli_trace_capture_test.dart` 4 tests：默认关闭且指定路径不生效；
  开启缺 path 在 gateway 前拒绝；fake gateway 透传 events/countTokens、关闭导出
  kinds=modelRequest/toolStarted/toolFinished/modelUsage/sessionClosed、profile=
  cli-legacy-profile/prompt=code_workspace.v11、provider usage 21/8、含失败工具且
  trace 无三个 raw sentinel；已有目标抛 FormatException 不被吞、原文件与目录条目
  不变。app 36→40，total443→**447**。
- 真实手动 CLI E2E：临时 Python 本机 loopback HttpServer 返回 OpenAI Responses SSE
  （含正文 `Hello CLI trace e2e`、provider usage 11+4、cached3）；以
  `SLH_TRACE_CAPTURE=1 SLH_TRACE_EXPORT_PATH=<temp新文件>` 运行真实
  `dart run apps/slh_app/bin/slh_chat.dart --provider openai --model test-model
  --base-url http://127.0.0.1:<port>/v1 'Reply with hello'`，退出0，stdout 为真实
  回答，stderr usage 11/4 providerReported；导出文件464 bytes、reader 确认
  modelRequest/modelUsage/sessionClosed（3 records）、usage11/4 providerReported，
  无回答正文；随后 `dart run apps/slh_app/bin/slh_trace.dart <file>` 退出0并正常
  显示摘要与3条时间线。临时 server/trace 位于系统 temp，结束后清理/非仓库内容。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次整批）：architecture 90 文件
  0 违规、`flutter analyze` 无问题、format176 文件0改；domain87、contracts2、
  adapters280（01:56）、UI38、app40，总计 **447**；Windows Release 成功。
- 限制：仍只 Windows；CLI 不解析 model profiles，traces 明确写 `cli-legacy-profile`；
  无 rotation/分片，仍受 2000 记录/1 MiB 整次 close writer 上限；无 UI 回放/会话
  恢复/工具重演；交互模式非流式时 Ctrl+C 的既有 `exit(130)` 路径不会走 finally
  导出（未改信号语义）；不把本切片称完整采集/完整回放。ADR0013 仍 Proposed。
- 回滚：删除新 helper/test/调用/文档即可恢复 LH-198；无 schema/存储/权限迁移。
  本地提交（未 push/tag）：`3b315f9` — `feat: wire explicit trace capture into chat CLI`；
  详见 [lh199 任务卡](tasks/lh199-cli-trace-capture.md#4-验证与提交)。
### 4.291 LH-200 trace 捕获创建前预检导出目标（2026-12-21）
- 生产：`apps/slh_app/lib/src/trace_capture.dart` 的
  `OptInTraceCapture.maybeCreate` 在既有 enabled/path/Windows 检查后增加预检：
  `FileSystemEntity.typeSync(path, followLinks:false)` 必须为 notFound，否则抛受控
  `ArgumentError('Export destination must not already exist.')`；`File(path).parent`
  以 followLinks:true 必须是 directory，否则抛受控
  `ArgumentError('Export parent directory must already exist.')`；探测自身
  FileSystemException 转为受控 ArgumentError，不回显内容/不写盘/不建目录/不删文件。
  既有调用方自动受益：CLI 在创建 gateway 前退出64；UI bootstrap 返回 null 且不包装。
  close writer 的第二次 notFound/exclusive temp/rename 防线不变，无新依赖/prompt/tool。
- 测试：`trace_capture_test.dart` 6→8 tests：新增 preflight 测试覆盖已存在文件
  （USER DATA 不变）、缺失父目录（不自动创建）、目录目标；新增 bootstrap 已有目标
  返回 null 且原文件/目录不变；原 existing-destination 测试改为先创建 capture、再让
  目标在 close 前出现，仍抛 FormatException、原数据不变/无 temp。cli_trace_capture_test
  4→5：已有目标在 `fromEnvironment` 创建期即拒绝且原内容/目录不变；late target 在
  `closeAndExport` 仍拒绝不吞。app 40→43，总计 447→**450**。
- 手动真实 CLI：已有 `existing.slh-trace`（含 USER DATA）+ 不可达 loopback base-url
  执行 `SLH_TRACE_CAPTURE=1 SLH_TRACE_EXPORT_PATH=<existing> dart run slh_chat.dart ...`；
  退出64、stdout空、stderr `trace 配置错误: Export destination must not already exist.`，
  stdout/stderr 无网络错误，原文件 sha256 未变。证明拒绝发生在 gateway/模型请求前。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture90
  文件0违规、`flutter analyze` 无问题、format176 文件0改；domain87、contracts2、
  adapters280、UI38、app43，总计 **450**；Windows Release 构建成功。
- 限制：仅 Windows；预检只验证目标不存在+父目录现存，不验证 ACL/磁盘空间/实际可写；
  预检后外部仍可能创建目标（TOCTOU），由 close writer 二次拒绝且测试覆盖；非目标
  仍不自动创建目录/空文件/rotation。仍无 UI 回放/会话恢复/工具重演。
- 回滚：移除 maybeCreate 预检块并恢复/删除对应测试/文档即可回到 LH-199；无 schema/
  存储/权限/依赖迁移。本地提交（未 push/tag）：`0fb29db` —
  `fix: preflight trace export targets before gateway work`；详见
  [lh200 任务卡](tasks/lh200-trace-export-preflight.md#4-验证与提交)。
### 4.292 LH-201 代码模式 CLI 显式 opt-in 滚动摘要压缩（2026-12-21）
- 背景：`slh_chat.dart` 的 `_history` 之前没有 `ContextManager`，长交互会话只能
  一直累积到预算失败；本次是 C5 长任务真实缺口，不改变默认 CLI。
- 生产：`CliCodeSession` 增加 `summaryInstructions` 字段，携带已选 prompt 版本的
  摘要指令（不改 prompt 资产/字面量）。新 app
  `cli_context_compactor.dart`：`cliSummaryStrategyFromEnvironment` 仅在 truthy
  `SLH_SUMMARY` 时启用，要求有 code session/prompt 资产，校验
  `SLH_SUMMARY_THRESHOLD`（有限数 (0,1]，默认1.0）与 `SLH_SUMMARY_KEEP`
  （整数1..1000，默认6）；`CliContextCompactor.prepare` 每轮把上轮 usage 传入后
  清零，只在实际 wasCompressed 时采用不可变压缩消息，`recordCompletedUsage`
  保存完成轮 usage（缺失归零）；异常传播。
- `slh_chat.dart`：在创建 gateway 前解析 summary 配置（错误退出64）；开启时把
  `codeSession.summaryInstructions` 传给真实 gateway，经 OpenAiResponsesGateway/
  AnthropicGateway `createContextManager` + 所选 config/budget/systemPrompt 构造
  真实 manager 注入 `_ChatSession`；每轮先 prepare 再 assemble，实际压缩在 stderr
  输出 `[上下文摘要] 消息 A → B；本地估算 X → Y tokens`；异常输出
  `[上下文压缩错误]` 并返回 false 不调用模型；完成时用压缩后的 promptHistory +
  assistant 替换 `_history` 并记录 completed.usage；失败/取消不提交新历史。
  关闭时无 manager、无 summary prompt 参数、无新增输出/调用；`--help` 与文档同步。
- 新 app `test/cli_context_compactor_test.dart` 4 tests：策略默认/合法覆盖/非法
  threshold与keep 拒绝；未压缩保留原历史且首调用 zero usage；压缩采用不可变结果+
  provider usage 只消费一次+下轮清零；压缩异常传播且下一轮不复用陈旧 usage。
  `cli_code_session_test.dart` 6→7：readonly/edit 均携带版本化
  `You compress conversations.` 摘要指令。app43→48，总450→**455**，format176→178，
  architecture90→91。
- 真实手动 loopback E2E：Python server 记录每次 POST 并按 prompt 中是否含
  `You compress conversations.` 分类 summary/normal；真实 `slh_chat.dart`
  `SLH_SUMMARY=1 SLH_SUMMARY_THRESHOLD=0.5 SLH_SUMMARY_KEEP=1 --workspace <temp>
  --prompt-assets <repo assets> --context-window 1000 --max-output-tokens 200`，
  stdin 两轮（首条1000字符、第二条 follow-up）。首次用600字符未跨阈值，请求序列
  normal/normal、无摘要（fixture 不足未被误报为成功）；调大输入到实际跨阈值后：
  stdout 两次 ANSWER_SENTINEL+真实 usage，stderr
  `[上下文摘要] 消息 3 → 2；本地估算 498 → 255 tokens`；请求序列
  `normal, summary, normal`，最后 normal 请求体包含
  `[Summary of the earlier conversation]` 与 `SUMMARY_SENTINEL`。未改断言掩盖失败。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture91
  文件0违规、`flutter analyze` 无问题、format178 文件0改；domain87、contracts2、
  adapters280、UI38、app48，总计 **455**；Windows Release 成功。
- 成本/限制：默认零 manager/零摘要调用/零 token；显式开启后阈值触发才追加一次
  模型摘要调用；复用既有版本化摘要资产和 fidelity 保护，不新增提示文字/依赖/存储/
  工具/权限。仅代码模式（有 workspace 与 prompt 资产）；CLI 专属质量 A/B、跨平台、
  长压测未做，因此保持 opt-in 不默认开；摘要请求由 manager 内部 provider client
  发出，不经过 trace recorder；压缩失败 fail-closed 不静默丢历史；非流式 Ctrl+C
  既有 exit(130) 路径仍可能跳过 finally。
- 回滚：移除新 helper/调用/字段与测试并恢复原 `_history` 路径即可回 LH-200；无
  schema/存储/权限迁移。本地提交（未 push/tag）：`ea024d5` —
  `feat: add opt-in summary compaction to CLI code mode`；详见
  [lh201 任务卡](tasks/lh201-cli-opt-in-summary-compaction.md#4-验证与提交)。
### 4.293 LH-202 代码工具统一应用实时 R4 输出截断 + CLI 显式 opt-in（2026-12-21）
- 审计缺口：`toolOutputTruncationPolicyProvider` 之前只传给
  `_TruncatingSubagentTool`，普通 `_SlhHarnessToolAdapter` 完全未读取该策略；
  这意味着 UI 已默认开启的“工具输出截断”并不作用于代码工具，CLI 也无该开关。
- 生产：`HarnessModelGateway` 构造 `_codeTools` 时把同一 provider 传给每个
  `_SlhHarnessToolAdapter`；adapter 在真实 `SlhAgentTool.call` 后读取 call-time
  policy，enabled 时用既有 `ToolOutputTruncator` 清洗/头尾截断 `result.text`，
  disabled/null 逐字不变；截断文本同时进入下一轮 `ToolResultBlock` 与
  `ModelToolCallFinished.output`；`ImageBlock`、现有 structured 图片元数据与
  `isError` 保持；不修改 vendor/不新增依赖/prompt/tool schema。
- CLI：`cliToolTruncationPolicyFromEnvironment` 只在 truthy `SLH_TOOL_TRUNC` 时
  返回 enabled policy，`SLH_TOOL_MAX_CHARS` 必须为 256..24000 整数（默认8000），
  否则 FormatException；`slh_chat` 创建 gateway 前解析，错误输出
  `工具截断配置错误` 并退出64；provider closure 传给 OpenAI Responses/Anthropic
  gateway；默认不传 provider，保持旧行为。`--help` 与 README 说明同步。
- 测试：`harness_model_gateway_test.dart` 增 2 tests：普通 fake `long_tool` 返回
  长文本，在 live enabled(256) 时 finished.output/下一轮 ToolResultBlock 均
  ≤256、保留 HEAD/TAIL 与 `已截断`，随后切换 disabled 后两处逐字恢复原文；
  真实 `createReadOnlyWorkspaceTools` 的 `read_file` 读临时长文件，经真实
  Runner/FakeModelClient+enabled(256) 保留 `HEAD_LOCAL`/`E_TAIL=42`/标记且下一轮
  文本一致。adapters 280→282。
- 测试：`cli_context_compactor_test.dart` 4→5：工具截断默认/`0` 返回 null、
  `1` 默认8000、自定义512、非法 `0/255/24001/-1/1.5/abc` 拒绝。app48→49；总
  455→**458**；format178/arch91 不变。手动真实 CLI `SLH_TOOL_TRUNC=1
  SLH_TOOL_MAX_CHARS=100` + 不可达 base-url 运行，退出64、stdout空、stderr
  `工具截断配置错误: SLH_TOOL_MAX_CHARS must be an integer in 256..24000.`，
  证明在 gateway 创建前拒绝。
- 全量（默认 env，未设 SLH_* gates/server 路径）：architecture 91 文件0违规、
  `flutter analyze` 无问题、format178 文件0改；domain87、contracts2、UI38、app49
  各单次通过；Windows Release 构建成功。adapters 最终 **dart test -j 2** 完整
  04:22 +282 通过。
- 时序证据（未掩盖）：首次全量 adapters（默认并发）`project_checks_test.dart`
  的 `run_check records real pass/fail evidence, hints, exit code and bounded retry`
  30s test timeout、`multi_language_lsp_test.dart` 的 `code_workspace_symbols
  all_languages uses real Dart and Go servers` gopls 14.7s timeout；两项逐项复跑
  5s/2s 通过。再次单独完整 adapters 默认并发又出现
  `observation_tools_test.dart` 的 `concurrent browser screenshots retain distinct
  artifacts` 20s timeout，逐项复跑 10s 通过；随后 `dart test -j 2` 全量 282 通过。
  这些失败均与本次改动无直接代码交集（未修改对应测试/超时/断言），保留为已知
  并行负载偶发失败，不宣称默认并发从此稳定。
- 限制：仅 Windows 实测；R4 仅对文本应用，图片不截断；工具执行本身仍可能产生
  完整输入/内存输出，本切片不改变每工具 `maxOutputChars`、spill 或外部产物；
  无新 A/B（应用既有策略用户已批准，本次是让实现覆盖到代码工具；CLI opt-in 无
  CLI 专属 A/B/跨平台证据）；未验证所有工具形态/截图显示语义变化。
- 回滚：移除 adapter 传入/截断分支、CLI helper/参数/帮助与测试/文档即可回 LH-201；
  无 schema/存储/权限迁移。本地提交（未 push/tag）：`5703a35` —
  `fix: apply live tool-output truncation to code tools`；详见
  [lh202 任务卡](tasks/lh202-live-code-tool-output-truncation.md#4-验证与提交)。
### 4.294 LH-203 adapters 真实工具测试并发稳定配置（2026-12-21）
- 证据回顾（见 §4.289/§4.293）：LH-198 首次默认高并发整批 adapters 出现
  project_checks 30s timeout + gopls rename 20s timeout；LH-202 首次整批出现
  project_checks 30s timeout + gopls workspace symbols 14.7s timeout，第二次默认
  并发又出现 browser 并发截图20s timeout。每项隔离复跑均通过（3s/8s、5s/2s、
  10s），随后 `dart test -j 2` 完整 282 通过。未改任何测试代码/断言/跳过。
- 变更：仅新增 `packages/slh_adapters/dart_test.yaml`：
  `concurrency: 2`、top-level `timeout: 60s`。前者限制并发真实外部工具的 suite
  数，后者只给未显式指定 timeout 的测试更多基础余量；已有显式 Timeout 的测试和
  工具内部请求/子进程超时不变。生产 Dart/依赖/prompt/tool 均无变更。
- 验证：新配置下直接运行默认文档命令 `cd packages/slh_adapters && dart test`
  （无 `-j`/无环境变量覆盖）**03:32 +282 All tests passed**。同时复跑
  architecture 91 文件0违规、`flutter analyze` 无问题、format178 文件0改、
  domain87、contracts2、UI38、app49 各通过、Windows Release 构建成功；全量计数
  保持 **458**（domain87/contracts2/adapters282/UI38/app49），format178/arch91。
- 限制：这是对已观察资源争用失败的包级并发缓解，不证明根因已彻底修复或在任意
  慢主机/更高负载下永不超时；目前默认配置单次完整通过。若再失败仍需保留日志、
  隔离复跑并调查；不能通过删测试/弱化断言掩盖。回滚：删除
  `packages/slh_adapters/dart_test.yaml` 即回到默认并发；无数据/schema 迁移。
  本地提交（未 push/tag）：`5a397ab` — `test: stabilize adapter suite concurrency`；
  详见 [lh203 任务卡](tasks/lh203-stabilize-adapter-test-concurrency.md#4-验证与提交)。
### 4.295 LH-204 CLI 预算校验提前与受控退出（2026-12-21）
- 复现（修复前）：真实 `slh_chat.dart --provider openai --model test-model
  --base-url http://127.0.0.1:1/v1 --context-window 100 --max-output-tokens 100`
  输出 `Unhandled exception: Invalid argument(s): Output reservation and safety
  margin leave no prompt budget.` 与堆栈，退出255；当时 `Budget` 在 gateway 创建后
  构造，未捕获且可能遗留未结算资源。
- 生产：`cli_context_compactor.dart` 新 `cliBudget` 构造 `Budget` 并把其
  ArgumentError 转为携带边界消息的 FormatException；`slh_chat.dart` 在 `--help`
  后立即校验预算，失败输出 `预算配置错误: …` 并退出64，成功后才做图片读取、
  code session、trace/summary/tool配置与 gateway；删除 gateway 后未捕获的
  `Budget(...)`，summary manager/会话共用同一 budget。合法预算语义/默认值不变，
  无新依赖/prompt/tool/存储。
- 测试：`cli_context_compactor_test.dart` 5→6：新增 `(100,100)`/`(100,101)`
  均抛 FormatException 且消息含 `leave no prompt budget`；contextWindow0 拒绝；
  合法 `(1000,200)` prompt 余量800，`(1000,0)` prompt 余量1000。app49→50，
  总458→**459**；format178/arch91 不变。
- 真实 CLI 探针（修复后）：同时设置 `SLH_TRACE_CAPTURE=1` 与新
  `SLH_TRACE_EXPORT_PATH`，同样非法预算+不可达端口运行；退出64，stderr 仅
  `预算配置错误: Output reservation and safety margin leave no prompt budget.`，
  stdout 空、无 `Unhandled exception`、无 trace 文件生成；证明在 gateway/trace
  创建前失败，配置错误不回显 secret。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture
  91 文件0违规、`flutter analyze` 无问题、format178 文件0改；domain87、
  contracts2、adapters282（包级配置下 `dart test` 默认命令 02:26 通过，无超时
  失败）、UI38、app50，总计 **459**；Windows Release 成功。
- 限制：只覆盖 CLI `Budget` 不变量这一确证路径，其他未来配置错误仍需真实探针；
  仅 Windows 实测；不声称所有 CLI 组合都有同样 UX。回滚：移除 `cliBudget`/提前
  校验并恢复原 `Budget` 构造与测试/文档即回 LH-203；无 schema/存储/权限迁移。
  本地提交（未 push/tag）：`d6e6bc6` — `fix: validate CLI token budget before setup`；
  详见 [lh204 任务卡](tasks/lh204-cli-budget-validation.md#4-限制回滚与提交)。
### 4.296 LH-205 trace 旁路记录真实压缩决策（2026-12-21）
- 生产：`TraceMetadataRecorder.recordingContextManager(inner)` 新增
  `_RecordingContextManager`：调用真实 `maybeCompress(history, usage)` 后原样返回
  同一 `CompressionResult`；`wasCompressed=false` 不写记录；异常原样透传且不写；
  `wasCompressed=true` 经同一 `_safe`/共享 index 追加
  `TraceRecord.compressionDecision(beforeTokens=before.value,
  afterTokens=after.value, retainedMessages=result.messages.length,
  droppedMessages=max(0, history.length-result.messages.length), timestamp=UTC)`；
  domain factory 固定 `tokenSource=localEstimate`；不写摘要正文/历史原文/usage。
- app `OptInTraceCapture.wrapContextManager` 与 `CliTraceCapture.wrapContextManager`
  委托同一 recorder；`chat_bootstrap` 的 `contextManagerFactory` 与 `slh_chat` 的
  summary manager 只在显式 trace capture 非 null 时包装；默认关闭零 wrapper。
- 测试：adapter `trace_metadata_recorder_test.dart` 6→8：实际压缩返回实例相同、
  compressionDecision 字段(321/87/2/1/localEstimate/UTC)、与随后 gateway 的
  modelRequest/sessionClosed 共享序号 [0,1,2]、编码无 prompt/answer/summary/delta
  sentinel；无压缩不记、ContextManager StateError 原样传播且无记录。
- 测试：app `trace_capture_test.dart` 8→9 与 `cli_trace_capture_test.dart` 5→6：
  两个 capture wrapper 与真实 metadata recorder 导出 compressionDecision 并保留
  before/after/retained/dropped 字段，raw sentinel 均不入文件。adapters282→284，
  app50→52，总459→**463**；format178/arch91 不变。
- 真实 loopback CLI E2E（LH-201 两轮摘要参数再加 `SLH_TRACE_CAPTURE=1`+新路径）：
  退出0，stderr仍 `[上下文摘要] 消息 3 → 2；本地估算 498 → 255 tokens`；
  `slh_trace.dart` 回放 `records: 7`，
  `counts: model_request=2 model_usage=2 ... compression_decision=1 ... session_closed=2`，
  timeline 有 `compression_decision before_tokens=498 after_tokens=255
  retained_messages=2 dropped_messages=1 source=local_estimate`，与两条模型流
  共享单调序号；导出文件无大段原始 `A...` prompt。请求序列 normal/summary/normal，
  末次 normal 含摘要历史。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture91
  文件0违规、`flutter analyze` 无问题、format178 文件0改；domain87、contracts2、
  adapters284（默认 `dart test` 包级配置通过）、UI38、app52，总计 **463**；
  Windows Release 构建成功。
- 限制：摘要模型调用本身的 token/usage 仍不被现有 ContextManager 契约上抛，
  所以 trace 的 `tokens` 只覆盖正常 ModelCompleted usage，不代表全部 provider
  计费；compressionDecision 的 droppedMessages 是原始/结果消息数净差
  （max(0,原始-结果)，合成 summary 消息会使该值小于被移除的原始消息数），不称
  精确删除条数；无 UI 回放、rotation、签名/加密或跨平台实测。
- 回滚：移除 recorder 方法/类、两个 wrapper、两处接线及对应测试/文档即可回
  LH-204；无 schema/存储/权限迁移。本地提交（未 push/tag）：`25b2ca5` —
  `feat: record trace compression decisions from context managers`；详见
  [lh205 任务卡](tasks/lh205-trace-compression-decisions.md#4-验证与提交)。
### 4.297 LH-206 CLI 显式 SLH_PROFILE 配置解析（2026-12-21）
- 生产：新 app `cli_profile_assets.dart` 的 `resolveCliModelProfilesFile`
  按显式路径/`SLH_MODEL_PROFILES` 优先，否则在 prompt 资产旁查找
  `model_profiles.json`；缺失/不可读抛受控 FormatException。`cli_code_session.dart`
  公开 `resolveCliPromptRegistryFile` 复用既有 prompt 默认候选。
- `slh_chat.dart` 仅显式 `SLH_PROFILE` 时加载 ModelProfileRegistry/PromptAssetRegistry：
  未知 profile 或 profile.promptProfile 缺失输出 `profile 配置错误` 退出64；不静默
  公网/legacy prompt。有效 provider=flag > profile.gateway；model=flag > SLH_MODEL >
  profile.model；baseUrl=flag > SLH_BASE_URL > profile.baseUrlEnv（profile 缺 endpoint
  时退出64）；key 解析 `--api-key-env` > SLH_API_KEY > profile.credentialEnv >
  provider 专用环境变量；loopback keyless 仍按有效 provider/baseUrl；不在错误中
  回显 secret 值。
- 预算、thinking、reasoning、private-http、subagents、prompt：contextWindow/
  maxOutputTokens 的显式 flag 优先否则 profile 值再否则旧默认，仍 early cliBudget；
  thinking/reasoning/allowPrivateHttp/subagents 合并显式 flag 与 profile 默认；
  subagent 仍受 loopback/private-http 关闭规则；普通模式使用 profile.promptProfile
  的 stableInstructions（--system 可覆盖）与 summaryInstructions，代码模式仍优先
  CliCodeSession 的 code prompt/tools；gateway 收到对应 summaryInstructions。
- 策略：`cliSummaryStrategyFromEnvironment`/`cliToolTruncationPolicyFromEnvironment`
  接受可选 profile defaults；未显式设置 `SLH_SUMMARY`/`SLH_TOOL_TRUNC` 时继承
  profile 的 enabled/threshold/keep/maxCharacters，显式 env `0` 可关闭、truthy 可
  覆盖阈值/上限；无 profile 时原 CLI opt-in 默认关闭不变。trace 的 profileId 记
  实际 profile.id，promptProfileId 记 codeSession/profile prompt（无 profile 仍
  cli-legacy-profile/legacy-prompt）。`--help` 与 `docs/config/README.md` 同步。
- 测试：`cli_context_compactor_test.dart` 6→7：profile defaults 继承 summary
  0.8/keep4/tool1200；env 0 关闭、env threshold/keep/max 覆盖。新
  `cli_profile_assets_test.dart` 2 tests：显式文件路径优先/缺失拒绝；prompt 目录旁
  父级的 model_profiles.json 解析与缺失拒绝。app52→55，总463→**466**；
  format178→180；architecture91→92。
- 真实 loopback CLI（清理 legacy provider/model/base/key/summary/tool env，仅
  `SLH_PROFILE=cloud-deepseek-v4.1-flash` + `SLH_CLOUD_BASE_URL=127.0.0.1:<port>/v1`）：
  exit0，stdout PROFILE_ANSWER + usage9/3；server 观察到 `/v1/responses`、
  model=`deepseek-v4.1-flash`、`reasoning.summary=auto`、instructions_len=28；
  **更正（LH-209）**：cloud_strong.v1 与 legacy 默认同文，长度28本身不具判别性，
  不能据此证明 profile prompt 加载；LH-209 用自定义 prompt 资产
  `PROFILE_PROMPT_SENTINEL` 的真实请求 instructions 精确匹配后才确认该路径（§4.300）。
  model/endpoint/thinking 的 profile 证据仍成立。同 server：未知 profile 退出64，stderr
  `profile 配置错误: SLH_PROFILE is not registered.`、stdout空、请求数不增；local
  profile 缺 `SLH_STRATA_BASE_URL` 退出64并指明缺失 env name、请求数不增。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture92
  文件0违规、`flutter analyze` 无问题、format180 文件0改；domain87、contracts2、
  adapters284（默认包级配置 `dart test` 通过）、UI38、app55，总计 **466**；
  Windows Release 构建成功。
- 限制：只支持现有两个 profile 资产 schema/两个模型，不新增 provider/model；
  CLI 不读取 UI settings.json/DPAPI（仍只用环境变量/资产配置）；不提供 `--profile`
  flag，需用 `SLH_PROFILE`；`--thinking`/`--subagents`/`--allow-private-http`
  仅显式开启无 `--no-*`（关闭 profile 默认需走无 profile legacy；summary/tool
  truncation 可 env=0）；未用真实云/本地模型做 profile 端到端，只做真实 loopback
  HTTP 字段验证；仅 Windows 实测。
- 回滚：移除新资产 helper、CLI profile block/参数化 gateway+key helper/策略默认
  fallback/测试/文档即可回 LH-205；无 schema/存储/权限迁移。本地提交（未 push/tag）：
  `3efadad` — `feat: support explicit model profiles in CLI`；详见
  [lh206 任务卡](tasks/lh206-cli-slh-profile.md#4-验证与提交)。
### 4.298 LH-207 CLI profile 开关显式 env/flag 覆盖（2026-12-21）
- 生产：`cli_context_compactor.dart` 新增 `cliEffectiveSwitch`（显式 flag >
  env truthy/0-false > profile default）与 `cliEffectiveReasoningEffort`
  （flag > 非空 `SLH_REASONING_EFFORT` > profile；trim+lower，off/none→none、
  max/xhigh→xhigh，与 app 一致）。`slh_chat.dart` 用它们解析
  `SLH_THINKING`→enableThinking、`SLH_SUBAGENTS`→enableSubagents、
  `SLH_ALLOW_PRIVATE_HTTP`→allowPrivateHttp、`SLH_REASONING_EFFORT`→reasoning；
  原有 `--thinking`/`--subagents`/`--allow-private-http`/`--reasoning-effort`
  flag 优先；`--help` 与 docs/config 同步。无 profile 时 legacy 默认不变；无
  negative flags；无新依赖/schema/prompt/存储。
- 测试：`cli_context_compactor_test.dart` 7→8：switch 的 profile真→env0关、
  profile假→env yes开、显式 flag 覆盖 env0；reasoning 默认 xhigh、env MAX→xhigh、
  env off→none、显式 flag Low 获胜、空白环境值不覆盖。app55→56，总466→**467**；
  format180/arch92 不变。
- 真实 loopback CLI（清理 legacy env，同一 server 四次，`SLH_PROFILE=
  cloud-deepseek-v4.1-flash`+`SLH_CLOUD_BASE_URL=127.0.0.1:<port>/v1`）：
  1) profile 默认请求体 reasoning `{'summary':'auto'}`；
  2) `SLH_THINKING=0` 时请求体 reasoning 缺失；
  3) `SLH_THINKING=0 --thinking` 时 reasoning 恢复 `{'summary':'auto'}`；
  4) `SLH_REASONING_EFFORT=max` 时 reasoning `{'effort':'xhigh','summary':'auto'}`；
  四次 model 均为 deepseek-v4.1-flash、stdout ANSWER/usage9+3。首次小脚本把
  `--thinking` 当作 env 前缀误用导致 `env: '--thinking'` 退出127；修正命令结构后
  通过，未改生产代码/断言。
- 全量（默认 env，未设 SLH_* gates/server 路径）：architecture92 文件0违规、
  `flutter analyze` 无问题、format180 文件0改；domain87、contracts2、UI38、
  app56（各单次通过）、Windows Release 成功。adapters 首次默认命令（包级
  concurrency2）出现 `Go built-in uses real gopls for navigation, symbols,
  completion, diagnostics and actions` 定义请求 20s timeout；隔离复跑通过（49s），
  随后默认完整复跑 **03:17 +284 passed**。总计 **467** 测试。该超时与原代码改动
  无直接交集，如实保留而不改断言/工具超时。
- 限制：`SLH_SUBAGENTS`/`SLH_ALLOW_PRIVATE_HTTP` 仅纯函数覆盖矩阵验证，未做真实
  公网/私网路由组合（loopback 下 subagents 仍按既有安全规则强制关闭）；
  `SLH_THINKING`/`SLH_REASONING_EFFORT` 由真实请求体验证。仍无 `--no-*` flag，
  CLI 未接入 `SLH_CONTEXT_WINDOW` 等其余 app env；无负向/跨平台实测。
- 回滚：移除两个 helper/调用/测试/帮助文档即可回 LH-206；无 schema/存储/依赖迁移。
  本地提交（未 push/tag）：`6c8f4c0` —
  `feat: honor CLI env overrides for profile switches`；详见
  [lh207 任务卡](tasks/lh207-cli-profile-switch-overrides.md#4-验证与提交)。
### 4.299 LH-208 真实 gopls 测试调用合理超时预算（2026-12-21）
- 证据：近期 gopls 偶发超时均位于 `multi_language_lsp_test.dart`（LH-198 Go
  format/rename 20s、LH-202 workspace symbols 14.7s、LH-207 Go built-in definition
  20s）；这些真实调用未传 `timeout_ms`，采用生产默认20s，而 language tools schema
  允许到60s。隔离复跑通过、默认完整套件有时通过，属于冷启动/负载超时。
- 测试侧变更（无生产代码）：该文件 `_tools` 返回值统一经 `_TestTimeoutTool` 包装；
  spec/name 原样转发，仅当 input 未含 `timeout_ms` 且 inputSchema.properties 声明
  该字段时，复制 input 补 `timeout_ms: 60000` 后调用 inner；其他工具/显式传入
  `timeout_ms` 的调用原样。没有自动重试、skip、断言修改或生产默认20s/上界60s 变更。
- 定向：`dart format`（测试文件0改）/`dart analyze` 无问题；真实 `Go built-in uses
  real gopls for navigation, symbols, completion, diagnostics and actions` 15s 通过；
  `waiting for LSP diagnostics is bounded by timeout` 1s 通过（显式低 timeout
  拒绝用例不受包装影响）。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过，LH-207 的偶发
  gopls timeout 未复现）：architecture92 文件0违规、`flutter analyze` 无问题、
  format180 文件0改；domain87、contracts2、adapters284（默认 `dart test` 包级配置
  01:52 +284）、UI38、app56，总计 **467**；Windows Release 构建成功。
- 限制：test-only 预算只缓解冷启动负载；真实 gopls 持续超过60s 仍会按真实失败
  暴露，不保证任意主机不超时；未改变 production LSP timeout/默认值，也未对
  timeout 拒绝行为做生产层改动；仅 Windows 实测。回滚：恢复 `_tools` 直接返回
  原始工具并删除 `_TestTimeoutTool` 即回 LH-207；无依赖/schema/存储迁移。本地
  提交（未 push/tag）：`e65d27c` —
  `test: give slow real LSP calls a bounded test budget`；详见
  [lh208 任务卡](tasks/lh208-real-lsp-test-timeout-budget.md#2-验证)。
### 4.300 LH-209 CLI legacy 预算/系统提示环境变量补齐（2026-12-21）
- 缺口：README 声明的 `SLH_CONTEXT_WINDOW`/`SLH_MAX_OUTPUT_TOKENS`/
  `SLH_SYSTEM_PROMPT` 先前只在 app bootstrap 生效，CLI 忽略。
- 生产：`cli_context_compactor.dart` 新 `cliEffectiveIntOption`（flag > 非空 env >
  fallback；非整数/低于 minimum 的 env 抛 FormatException 并含 env 名）。CLI 按
  `--context-window` > SLH_CONTEXT_WINDOW > profile.contextWindow > 1000000、
  `--max-output-tokens` > SLH_MAX_OUTPUT_TOKENS > profile.maxOutputTokens > 1024
  解析；非法 env 在图片/workspace/gateway 前输出 `预算配置错误` 退64，再走
  cliBudget。`systemPromptOverride = --system > SLH_SYSTEM_PROMPT`，传入
  buildCliCodeSession（code prompt base 可覆盖且保留 workspace instructions）；
  普通模式优先级 override > profile prompt stableInstructions > 默认。`--help`/
  docs/config 同步。无新依赖/资产/prompt 字面量/存储。
- 测试：`cli_context_compactor_test.dart` 8→9：flag321胜env999；env333胜
  fallback1024；空白env用fallback；abc/1.5/-1/0（min1）抛 FormatException 且
  消息含 SLH_CONTEXT_WINDOW。app56→57，总467→**468**；format180/arch92 不变。
- 真实 loopback CLI（cloud profile+loopback baseUrl）：`SLH_MAX_OUTPUT_TOKENS=333`
  请求体 max_output_tokens=333；显式 `--max-output-tokens 222` 胜 env 得222；
  `SLH_SYSTEM_PROMPT=ENV_SYSTEM_SENTINEL` 请求 instructions 精确匹配；再
  `--system FLAG_SYSTEM_SENTINEL` 得 FLAG sentinel。`SLH_CONTEXT_WINDOW=abc`
  退64并输出受控错误；`SLH_CONTEXT_WINDOW=100 SLH_MAX_OUTPUT_TOKENS=100` 退64
  leave no prompt budget；两次非法 env 的 stdout空、server 请求数未增加。
- 证据更正：LH-206 探针曾以 `instructions_len=28` 声称证明 cloud_strong profile
  prompt，但该文本与 legacy 默认同文，不具判别性。本轮改用临时 prompt 资产
  `cloud_strong.v1.stableInstructions=PROFILE_PROMPT_SENTINEL` + 同结构
  model_profiles，让真实 CLI 带 SLH_PROFILE/--prompt-assets 请求；server 观察到
  instructions 精确为 sentinel，确认 profile prompt 路径真实加载。已修正 §4.297/
  LH-206 任务卡对应措辞，未改变生产结论（model/baseUrl/thinking 证据仍成立）。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture92
  文件0违规、`flutter analyze` 无问题、format180 文件0改；domain87、contracts2、
  adapters284（默认 `dart test` 通过）、UI38、app57，总计 **468**；Windows
  Release 构建成功。
- 限制：仅补这三个 CLI env；其他 app env/CLI flag 不在本轮；非法 env 在 CLI
  fail-closed，与 app 的静默 fallback 更严格（文档明确）；`SLH_SYSTEM_PROMPT`
  code mode 替换 code prompt base 但保留 workspace instructions；仅 Windows 实测。
- 回滚：移除 helper/三个 env 接入/systemPromptOverride 与测试/文档即可回 LH-208；
  无 schema/存储/依赖迁移。本地提交（未 push/tag）：`93a1316` —
  `feat: honor CLI budget and system prompt env overrides`；详见
  [lh209 任务卡](tasks/lh209-cli-env-budget-system-prompt.md#4-验证与提交)。
### 4.301 LH-210 Dockerfile/Containerfile 可信 LSP 预设与 basename 路由（2026-12-21）
- 生产：`language_server_registry.dart` 的 `LanguageServerSpec` 新增内置预设专用
  `fileNames`（小写精确 basename→languageId）与 `languageIdForPath`/`supportsPath`；
  `serverForFile` 用 supportsPath（空扩展名不再直接 null）；`language_server_client`
  didOpen languageId 改 languageIdForPath；`workspace_read_only_tools` 的显式/目录
  diagnostics 过滤与 manifest 候选过滤改 supportsPath。新增 built-in `dockerfile`：
  `docker-langserver --stdio`、extension `.dockerfile`、fileNames
  `{dockerfile: dockerfile, containerfile: dockerfile}`、
  `SLH_DOCKERFILE_LANGUAGE_SERVER_PATH`、npm 安装提示。未新增依赖/工具/schema/
  prompt/权限/存储；custom JSON 当时仍无 file_names（LH-211 已支持）；不自动安装/执行 Docker。
- 测试：`multi_language_preset_servers_test.dart` 增 2 tests（adapters284→286）：
  纯 registry 路由 Dockerfile/Containerfile/路径大小写与 `.dockerfile`、不误配
  `Dockerfile.dev`；条件真实 server（有 env 路径或 PATH 才运行）验证 symbols/
  diagnostics/Containerfile/hash 不变与坏 `FRM` 真实2条错误。总测试 **470**；
  format180/arch92 不变。
- 真实工具证据：在 temp 用 npm `--ignore-scripts` 安装
  `dockerfile-language-server-nodejs@0.15.0`（仅验证，不入 pubspec/lockfile/仓库）；
  带 `SLH_DOCKERFILE_LANGUAGE_SERVER_PATH=<temp>/node_modules/.bin/docker-langserver.cmd`
  运行真实 Dockerfile 测试：Dockerfile code_symbols 输出含
  `Function FROM/RUN/CMD` 与 file sha256，源 hash 未变；Containerfile symbols 通过；
  合法 Dockerfile diagnostics `No diagnostics matched.`；写成
  `FRM alpine:3.20\nRUN echo hi\n` 后诊断含 `Unknown instruction: FRM`、
  `No source image provided with \`FROM\`` 与 `server: Dockerfile (docker-langserver)`。
  初次探针用临时 Dart 脚本时使用错误 package config 路径和未转义 `$APP_VERSION`
  导致编译错误，修正后得到上述真实输出；临时探针进程未退出已仅按自身命令行过滤
  关闭，未改生产/测试断言。带 env 定向测试 1s 通过。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture92
  文件0违规、`flutter analyze` 无问题、format180 文件0改；domain87、contracts2、
  adapters286（默认 `dart test`）、UI38、app57，总计 **470** 测试；Windows
  Release 构建成功（44.2s）。
- 限制：外部 docker-langserver 只在临时 Windows 的 0.15.0 简单 fixture 验证；
  Dockerfile symbol kind 由 server 报 Function，不重写其语义；未验证真实 Docker
  build/pull、所有语法/大文件/压力/其他平台；extensionless 仅内置
  Dockerfile/Containerfile，custom registry 仍只支持扩展名；未做 manifest 自动
  选择；server 缺失时明确 unavailable，不自动下载/启动。
- 回滚：移除 Dockerfile 预设、fileNames/languageIdForPath/supportsPath 与对应
  测试/文档即可回 LH-209；无依赖/schema/存储迁移。本地提交（未 push/tag）：
  `7dd4c9c` — `feat: add Dockerfile LSP preset with filename routing`；详见
  [lh210 任务卡](tasks/lh210-dockerfile-lsp-preset.md#4-验证与提交)。
### 4.302 LH-211 可信自定义 SLH_LSP_SERVERS file_names（2026-12-21）
- 生产：custom JSON 新增可选 `file_names`：非空数组最多32、每项 trim+lower 后
  长度≤120 且仅 `[a-z0-9_+.-]`（拒绝 `/`、`\`、`..` 等路径语义），跨 custom
  servers 全局小写去重。`extensions` 改为可选，与 file_names 至少一个非空；原扩展
  校验/上限/去重保留。`language_id` 同时映射扩展名与 basename；`language_ids`
  key 必须列于 extensions 或 file_names 且两类都全覆盖，否则 missing mapping(s)；
  单/多目标仍要求显式 language_id 或 language_ids。Custom spec 传不可变
  fileNames，沿用 supportsPath/languageIdForPath/registry/diagnostics/didOpen 的
  同一选择路径。无新工具/schema 输出/依赖/prompt/权限/存储；cmd/args/env 仍只
  来自可信进程配置。
- 测试：`multi_language_lsp_test.dart` 增 `trusted SLH_LSP_SERVERS file_names
  routes extensionless basenames`：fakewire 配置仅 file_names:['Taskfile']+
  language_id:'taskfile-lang'（无 extensions）；真实 code_symbols 返回
  TaskfileFake outline/Class FakeThing/file sha256；code_diagnostics 返回
  TaskfileFake 诊断；wire 每次 didOpen languageId 均为 taskfile-lang。既有
  `SLH_LSP_SERVERS rejects malformed...` 增反例：跨 server 大小写重复
  Taskfile/taskfile、file_names 非数组、`../Taskfile` 路径、缺 language_id/
  language_ids 均受控拒绝且不启动 server。既有 extensions custom server 回归
  `trusted SLH_LSP_SERVERS adds a language...` 通过。adapters286→287，总470→
  **471**；format180/arch92 不变。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture92
  文件0违规、`flutter analyze` 无问题、format180 文件0改；domain87、contracts2、
  adapters287（默认 `dart test`）、UI38、app57，总计 **471** 测试；Windows
  Release 构建成功（50.8s）。
- 限制：file_names 是精确 basename（大小写不敏感）非 glob/目录/正则；仅 fakewire
  验证自定义 extensionless 路由，不把它当真实第三方 server 兼容性证据（真实
  docker-langserver 证据仍为 LH-210 内置路径）；未验证非 Windows；不做自动安装。
- 回滚：删除 custom file_names 解析/映射/测试/文档即可回 LH-210；不迁移存储/
  依赖/schema。本地提交（未 push/tag）：`71cb858` —
  `feat: support file_names in trusted custom language servers`；详见
  [lh211 任务卡](tasks/lh211-custom-lsp-file-names.md#4-验证与提交)。
### 4.303 LH-212 CLI legacy SLH_PROVIDER 环境变量（2026-12-21）
- 缺口：README 声明的 legacy `SLH_PROVIDER` 只在 app bootstrap 生效，CLI 仅认
  `--provider`。生产：`cli_context_compactor.dart` 新 `cliEffectiveProvider`
  （显式 flag 非 null 优先 > 非空 env > profile.gateway > 'openai'；trim+lower；
  接受 app 同款 openai/openai-responses/openai_responses→openai、
  anthropic/anthropic-messages→anthropic；其他值抛 FormatException 含
  未知 provider "<normalized>"）。
- `slh_chat.dart` 在 profile 加载后、预算/图片/workspace/gateway 前解析 provider：
  非法 `SLH_PROVIDER` 输出 `provider 配置错误: ...` 退64、不回显 secret/不启动
  网络；`--provider` 解析复用 helper 接受别名；有效 provider 继续决定
  gateway/baseUrlEnv/keyOptional；`--help`/docs/config 同步。无新 provider/协议/
  模型路由/依赖/prompt/权限/存储。
- 测试：`cli_context_compactor_test.dart` 9→10：fallback openai；profile
  anthropic；env openai-responses 覆盖 profile anthropic；env anthropic-messages
  覆盖 profile openai；flag `' OpenAI_Responses '` 胜 env anthropic；env gemini
  抛 FormatException 含未知 provider。app57→58，总471→**472**；format180/arch92
  不变。
- 真实 loopback（cloud profile + `SLH_BASE_URL=127.0.0.1:<port>/v1` + fake-key；
  mock server同时支持 OpenAI Responses 与 Anthropic Messages SSE）：
  `SLH_PROVIDER=anthropic` → `/v1/messages`、anthropic header true、stdout
  ANTHROPIC_ANSWER；同 env 再加 `--provider openai` → `/v1/responses`、
  anthropic header false、stdout OPENAI_ANSWER（flag 胜 env）；
  `SLH_PROVIDER=gemini` → exit64、stdout空、stderr `provider 配置错误: 未知
  provider "gemini"；只能是 openai 或 anthropic。`、请求数不增。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture92
  文件0违规、`flutter analyze` 无问题、format180 文件0改；domain87、contracts2、
  adapters287、UI38、app58，总计 **472** 测试；Windows Release 构建成功（4.5s）。
- 限制：仅接入 SLH_PROVIDER，不声称全部 legacy app env 已覆盖；别名与 app 一致
  不含 anthropic_messages 下划线变体；非法 env 在 CLI fail-closed（app 为未配置）；
  真实 probe 用 loopback mock SSE 验证协议路由，不等于真实模型质量；仅 Windows。
- 回滚：移除 helper/两处接入/测试/help 文档即回 LH-211；无 schema/存储/依赖迁移。
  本地提交（未 push/tag）：`a0d512c` —
  `feat: honor CLI SLH_PROVIDER with app-compatible aliases`；详见
  [lh212 任务卡](tasks/lh212-cli-provider-env.md#4-验证与提交)。
### 4.304 LH-213 Prisma 内置 LSP 预设（2026-12-21）
- 生产：`language_server_registry.dart` built-in presets 增 `prisma`（id
  prisma/display Prisma/command prisma-language-server/args ['--stdio']、
  languageIds {'.prisma':'prisma'}、path env SLH_PRISMA_LANGUAGE_SERVER_PATH、
  npm 安装提示）。复用既有只读 LSP/capability/timeout/输出边界；无新依赖/
  pubspec/工具/协议/prompt/权限/存储；server 未安装时明确 unavailable，不自动
  安装、不执行数据库/迁移命令。
- 真实证据：temp npm `--ignore-scripts` 安装 `@prisma/language-server@31.13.0`
  （Apache-2.0，不入依赖）。初 probe 未传 `--stdio` 时 server 的 getConnection
  选择 IPC 而立即关闭输出（adapter closed its output），加 `--stdio` 后真实
  code_symbols success 含 `Prisma symbol outline (LSP documentSymbol via
  prisma-language-server`、`Struct db`、`Function client`、`Class User` 与
  file sha256（源 hash 未变）；Prisma7 fixture 省 datasource url 时合法诊断
  `No diagnostics matched.`；写成坏 schema `model Broken...missingType Missing`
  后真实返回3条ERROR 含 `Error validating`/`This line is invalid.` 与
  `server: Prisma (prisma-language-server)`。带 env 定向测试1s passed。
- 候选调查：`sql-language-server@1.7.1`（MIT）temp 安装后在 Node v24.21.0
  启动报 `ERR_PACKAGE_PATH_NOT_EXPORTED`（依赖内部
  vscode-languageserver-protocol/lib/common/protocol 不可导出），无真实
  symbols/diagnostics 证据，故未加入内置、不弱化/伪造测试；未安装系统工具。
- 测试：`multi_language_preset_servers_test.dart` 增1条件真实 Prisma 测试
  （仅 server PATH/env 可用时执行）：symbols、合法零诊断、坏 schema3错误与
  源 hash；adapters287→288，总472→**473**；format180/arch92 不变。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture92
  文件0违规、`flutter analyze` 无问题、format180 文件0改；domain87、contracts2、
  adapters288、UI38、app58，总计 **473** 测试；Windows Release 构建成功（30.2s）。
- 限制：真实验证仅 Windows Node v24.21.0 + Prisma LS31.13.0 简单 schema
  （3 symbols）；schema 版本演进可能改变警告（Prisma7 不接受 datasource url，
  fixture 据此省 url），未验证全部语法/completion/rename/format/数据库连接/大
  schema/其他平台；只读工具不超出既有 LSP 契约。
- 回滚：删除 prisma preset/对应测试/文档即回 LH-212；无依赖/schema/存储迁移。
  本地提交（未 push/tag）：`f642f62` — `feat: add Prisma language server preset`；
  详见 [lh213 任务卡](tasks/lh213-prisma-lsp-preset.md#4-验证与提交)。
### 4.305 LH-214 Svelte 内置 LSP 预设（2026-12-21）
- 生产：built-in presets 增 `svelte`（id svelte/display Svelte/command
  svelteserver/args ['--stdio']、languageIds {'.svelte':'svelte'}、path env
  SLH_SVELTE_LANGUAGE_SERVER_PATH、npm 安装提示）。复用标准只读 LSP/capability/
  timeout/输出边界；无新依赖/pubspec/工具/协议/prompt/权限/存储；server 缺失
  明确 unavailable，不自动安装/构建。
- 真实证据：temp npm `--ignore-scripts` 安装 `svelte-language-server@0.19.2`
  （MIT，不入依赖）；`svelteserver --stdio` probe：`code_symbols` success 含
  `Svelte symbol outline (LSP documentSymbol via svelteserver`、
  `Variable count`/`Function increment`/`Field button` 与 file sha256（源 hash
  未变）；合法 legacy 组件真实 diagnostics isError=false 含2条警告
  `event_directive_deprecated`、`legacy_mode_deprecated` 和
  `server: Svelte (svelteserver)`；坏组件真实 isError=false 含
  `js_parse_error`、`Expression expected.` 两条 ERROR。带 env 定向测试4s passed。
- 测试：`multi_language_preset_servers_test.dart` 增1条件真实 Svelte 测试
  （server PATH/env 可用才运行）；adapters288→289，总473→**474**；format180/
  arch92 不变。
- 全量（默认 env，未设 SLH_* gates/server 路径）：architecture92 文件0违规、
  `flutter analyze` 无问题、format180 文件0改；domain87、contracts2、UI38、
  app58、Windows Release 成功（28.9s）。adapters 首次默认运行出现无关真实 UIA
  用例 `desktop_interact performs real approved UIA expand and collapse without
  value` 的 Expand 后5s轮询未读到 `Dropdown open`；隔离复跑通过（1s），随后
  默认完整复跑 **02:57 +289 passed**。未改该测试/生产或掩盖失败，总计 **474**。
- 限制：真实验证仅 Windows Node v24.21.0 + Svelte LS0.19.2 简单组件；legacy
  写法在该版本产生两条真实 deprecation 警告，不宣称零诊断；未验证 Svelte5
  runes/TypeScript/preprocess/完整构建/svelte.config/跨平台；不自动安装。
- 回滚：删除 svelte preset/测试/文档即回 LH-213；无依赖/schema/存储迁移。本地
  提交（未 push/tag）：`7fab35f` — `feat: add Svelte language server preset`；
  详见 [lh214 任务卡](tasks/lh214-svelte-lsp-preset.md#4-验证与提交)。
### 4.306 LH-215 Vue/GraphQL LSP 候选调查（2026-12-21，未接入）
- Vue：temp `@vue/language-server@3.4.4`（MIT，`--ignore-scripts`）自动带
  typescript6.0.3；README `--stdio`；临时可信 `.vue`→vue custom 配置，简单 SFC
  `code_symbols` error=true 报 `Vue symbol outline failed: Vue language server
  timed out after 30000ms; the server was stopped.`；同 SFC 的 diagnostics 与
  坏 `<script>const broken=;` diagnostics 均30s timeout。无真实成功证据，未接入。
- GraphQL：temp `graphql-language-service-cli@5.0.0`（MIT），`graphql-lsp server
  --method stream` 可启动；custom `.graphql`→graphql；SDL `type Query...` symbol
  isError=false 但 `No document symbols returned.`、diagnostics
  `No diagnostics matched.`；合法 query 与非法 `query Broken { user( {` 均
  0 symbols、0诊断（最后 server约1.2s）。没有有用符号/诊断信号，未接入。
- 未写 built-in preset/测试/依赖/pubspec；临时安装和探针进程已清理无残留。
  本轮无代码/测试改动，不重跑全量代码门；最近完整基线仍 LH-214 的474测试
  （domain87/contracts2/adapters289/UI38/app58）、format180/arch92、Windows
  Release成功。详见 [lh215 调查记录](tasks/lh215-vue-graphql-lsp-investigation.md)。
### 4.307 LH-216 CLI 显式 --profile flag（2026-12-21）
- 生产：`cliEffectiveProfileId(explicitFlag,environmentValue)`：flag 非 null trim
  后非空优先于 env；空 flag 抛 FormatException(`--profile 不能为空。`)；env 空/
  无返回 null 保持 legacy。`slh_chat.dart` `_Options` 增加 `--profile`（和
  `--profile=`）解析与 `profile` 字段；`_run` 使用 helper 选择 profileId，余下
  加载/策略/trace 原路径；未知 id 报
  `profile 配置错误: Model profile "<id>" is not registered.` 退64；`--help`/
  docs/config 增说明。无新 profile/provider/依赖/prompt/权限/存储。
- 测试：`cli_context_compactor_test.dart` 10→11：flag `' cloud-... '` 胜 env
  local；env trim 回退；null/空白 env→null；空白 flag 抛 FormatException 含
  `--profile 不能为空`。app58→59，总474→**475**；format180/arch92 不变。
- 真实 loopback CLI（清 profile/legacy key，`SLH_BASE_URL=127.0.0.1:<port>/v1`，
  mock OpenAI Responses SSE）请求 model 序列：
  1) env local + `--profile cloud-deepseek-v4.1-flash` → deepseek-v4.1-flash；
  2) env cloud + `--profile local-qwen4-35b-a3b-strata` → qwen4-35b-a3b-ud-iq4_xs；
  3) 无 flag + env cloud → deepseek-v4.1-flash。另 `--profile does-not-exist` 退64/
  stdout空/错误给定 unknown id；`--profile=` 退64且 stderr 含 `--profile 不能为空`；
  两种非法均未增加 server 请求数。定向测试 11/11 通过。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture92
  文件0违规、`flutter analyze` 无问题、format180 文件0改；domain87、contracts2、
  adapters289、UI38、app59，总计 **475** 测试；Windows Release 构建成功（6.1s）。
- 限制：profile id 会出现在受控错误（非 secret），未知/空不启动 gateway；仅 CLI
  flag/help/docs，不改 UI/密钥库/其他 env；真实 probe 是 loopback mock，不是模型
  质量/跨平台证据；仅 Windows 实测。
- 回滚：移除 helper/`_Options.profile` 与解析/接线/help/测试即回 LH-215；无
  schema/存储/依赖迁移。本地提交（未 push/tag）：`6c8c827` —
  `feat: add explicit CLI --profile selector`；详见
  [lh216 任务卡](tasks/lh216-cli-profile-flag.md#4-验证与提交)。
### 4.308 LH-217 Vimscript 内置 LSP 预设（2026-12-21）
- 生产：built-in presets 增 `vim`（id vim/display Vimscript/command
  vim-language-server/args ['--stdio']、languageIds {'.vim':'vim'}、path env
  SLH_VIM_LANGUAGE_SERVER_PATH、npm 安装提示）。复用标准只读 LSP/超时/输出
  边界；server 缺失明确 unavailable，不自动安装；无新依赖/工具/schema/prompt/
  权限/存储。已知限制：该 server 的 documentSymbol 返回0，不把它当符号能力。
- 真实证据：temp npm `--ignore-scripts` 安装 vim-language-server@2.3.1
  （MIT，不入依赖）；无 --stdio 启动报 Connection input stream not set，按
  LSP 标准加 --stdio 后 probe/带 env测试通过：合法 plugin.vim 的 code_symbols
  isError=false 含 `Vimscript symbol outline (LSP documentSymbol via
  vim-language-server` 与 file sha256（实际 `No document symbols returned.`），
  源 hash 不变；合法 code_diagnostics 含 `No diagnostics matched.` 与
  `server: Vimscript (vim-language-server)`；坏 `function! Broken(` 后 diagnostics
  含 `[vimlsp] unexpected token` 与同一 server 标记。条件真实测试1/1通过。
- 候选调查未接入：@xml-tools/language-server@1.1.2（Apache-2.0）无 bin/仅提供
  SERVER_PATH 库入口；solidity-language-server@0.0.3（MIT）加 --stdio 后
  code_symbols error `does not advertise documentSymbolProvider`，合法与坏合约
  diagnostics 均 No diagnostics matched；均无足够能力证据，不写预设/不改依赖。
- 测试：multi_language_preset_servers_test.dart 增1条件真实 Vim 测试（symbols
  outline头/sha/hash不变、合法零诊断、坏语法真实诊断）；adapters289→290，
  总475→**476**；format180/arch92 不变。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture92
  文件0违规、`flutter analyze` 无问题、format180 文件0改；domain87、contracts2、
  adapters290、UI38、app59，总计 **476** 测试；Windows Release 构建成功。
- 限制：仅 Windows Node v24.21.0 + vim-language-server2.3.1 简单 fixture；
  documentSymbol无内容，不声称 Vimscript 符号/补全/跨平台完整支持；不自动安装。
- 回滚：删除 vim preset/测试/文档即回 LH-216；无依赖/schema/存储迁移。本地提交
  （未 push/tag）：`5f2683e` — `feat: add Vimscript language server preset`；
  详见 [lh217 任务卡](tasks/lh217-vim-lsp-preset.md#4-验证与提交)。
### 4.309 LH-218 run_check 显式 JUnit XML 报告摘要（2026-12-21）
- 生产：`test_failure_parser.dart` 新 `parseJUnitXmlSummary`（无外部依赖，≤1MiB
  常数 maxJUnitXmlReportBytes）：拒绝 DOCTYPE/ENTITY、去注释/CDATA 干扰，按实际
  `<testcase>` 统计 `<failure>`/`<error>` failed、`<skipped>` skipped、其余
  passed；失败名 classname::name（_uniqueClipped≤20+基本 entity 解码）；
  0 testcase/null 不清报，testcase 数失衡抛 FormatException。framework junit-xml。
- `workspace_read_only_tools.dart` `run_check` 可选 schema/input `junit_xml_path`
  （workspace-relative trim 非空≤240/禁 ASCII 控制字符）：只在最终 attempt 后
  `_canonicalExisting` containment+非 symlink 文件+声明/实际字节≤1MiB+UTF-8+
  parser 读取；成功顶层 `test_summary` 采用报告结果（attempts stdout 摘要保留），
  evidence 带 junit_xml_path/test_summary_source=junit_xml，输出
  `junit_xml: <path> (source: explicit JUnit report)`；缺失/畸形/过大/越界
  不伪造摘要，evidence 带 junit_xml_error、输出 `junit_xml: unavailable — ...`，
  若 stdout 摘要存在保留，无 source 标记。命令执行/退出判断/尝试/筛选未改；
  无新工具/依赖/prompt/存储。
- 测试：`test_failure_parser_test.dart` +2（adapters290→292，总476→**478**）：
  纯 parser 4 testcases→failed2/passed1/skipped1、失败名/entity/DOCTYPE/null/
  0-test null；真实 bash run_check 的自定义 check 写 junit.xml 后 exit1 + 参数
  → error=true、`test_summary: junit-xml failed=1 passed=1 skipped=1`、failed_tests
  math::adds wrong、evidence framework/source/path；passing check + 缺报告 →
  isError=false、`junit_xml: unavailable`、junit_xml_error、无 source（不伪造）。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture92
  文件0违规、`flutter analyze` 无问题、format180 文件0改；domain87、contracts2、
  adapters292、UI38、app59，总计 **478** 测试；Windows Release 构建成功。
- 限制：只读最终 attempt 的显式单文件报告；只按 testcase 推导计数，不信 suite
  aggregate、不处理多报告/glob/每 attempt 报告；拒绝 DTD/ENTITY 且不完整校验 XML/
  命名空间；不自动让 runner 产出报告、不执行/改写报告；仅通用 XML fixture+真实
  bash 写文件验证，未跑真实 pytest 落盘兼容；仅 Windows 实测。
- 回滚：移除 parser/可选 arg/读取接线/测试/文档即回 LH-217；无依赖/schema/存储
  迁移。本地提交（未 push/tag）：`ff110e9` —
  `feat: summarize explicit JUnit XML reports in run_check`；详见
  [lh218 任务卡](tasks/lh218-run-check-junit-xml.md#4-验证与提交)。
### 4.310 LH-219 coverage_summary 只读 JaCoCo XML（2026-12-21）
- 生产：新 `coverage_jacoco_xml.dart`（无外部依赖）`parseJacocoXml` 安全扫描
  XML prolog/注释/CDATA，允许且只跳过标准 JaCoCo `report PUBLIC
  "-//JACOCO//DTD Report x.y//EN" "report.dtd"` DOCTYPE（不解析/不读 DTD），
  其他 `<!...`/未知实体/重复属性/错配标签/嵌套>64 均 fail-closed。按
  package+sourcefile 得展示路径，读 `<line>` 的 `nr/ci/mi/cb/mb`（非负）：
  ci>0 为行 hit，ci≤0 未覆盖行；branch found=cb+mb、hit=cb；重复 nr/无
  sourcefile 拒绝；不打开被引用源文件。
- `workspace_read_only_tools.dart` `coverage_summary` 在 XML 含 `<report\b` 时
  路由 JaCoCo，沿用既有路径 containment/非 symlink/8MiB/BOM/UTF-8/只读 bytes
  校验与 12000 输出/hash；输出标题/format jacoco XML/files/line+branch coverage、
  按最差行覆盖排序、max_files、uncovered_lines 样例/截断；Cobertura 路由与输出
  不变。Tool schema 描述/文档同步。无新依赖/pubspec/工具/协议/权限/存储/prompt。
- 测试：`coverage_summary_test.dart` +2（adapters292→294，总478→**480**）：
  标准 XML declaration+JaCoCo DOCTYPE、2 packages/sourcefiles、class/aggregate
  counter 故意存在但不用 → files2、line2/4(50.0%)、branch1/2(50.0%)、Root.java
  最差 lines0/1 uncovered_lines=1、com/example/Foo.java lines2/3 branches1/2
  uncovered_lines=5、report/hash/format/read-only bytes unchanged；6 个恶意/
  畸形 XML（非标准 DOCTYPE、line 在 sourcefile 外、负 mi、负 mb、未闭合
  sourcefile、未知 entity）受控 `Invalid JaCoCo XML report` 拒绝。
- 全量（默认 env，未设 SLH_* gates/server 路径）：architecture93 文件0违规、
  `flutter analyze` 无问题、format181 文件0改；domain87、contracts2、UI38、app59、
  Windows Release 构建成功（49.0s）。adapters 首次默认运行出现无关真实 UIA
  `desktop_send_key supports approved editing and navigation keys` 的
  `Key PageDown 7` 未出现在当时树中；隔离复跑1s通过，随后默认完整复跑
  **02:36 +294 passed**。未改该测试/生产或掩盖，总计 **480** 测试。
- 限制：只按 sourcefile line 推导，忽略 class/method/aggregate counter（显式
  line-derived 口径）；支持标准 JaCoCo DOCTYPE，其他合法非标准 DOCTYPE 拒绝；
  未用真实 jacocoagent/jacococli 报告验证（结构化 XML fixture+真实只读工具路径）；
  不运行覆盖率/测试工具、不读源或 DTD；仅 Windows 实测。
- 回滚：移除 JaCoCo parser/路由/schema 描述/测试/文档即回 LH-218；无依赖/存储/
  schema 迁移。本地提交（未 push/tag）：`22ff37e` —
  `feat: summarize JaCoCo XML coverage reports read-only`；详见
  [lh219 任务卡](tasks/lh219-jacoco-xml-coverage.md#4-验证与提交)。
### 4.311 LH-220 真实 UIA 测试异步树等待预算（2026-12-21）
- 证据：LH-214 全量门首次 adapters 运行真实
  `desktop_interact performs real approved UIA expand and collapse without value`
  Expand success 后5s轮询未见 `Dropdown open`，隔离1s过、随后全量过；LH-219
  首次全量门真实 `desktop_send_key supports approved editing and navigation
  keys` PageDown success 后5s未见 `Key PageDown 7`，隔离1s过、随后02:36 +294
  全量过。均为跨进程 UIA 最终状态传播的偶发等待超时。
- test-only：desktop_input_tools_test.dart 新增 `_uiaTreeConvergenceAttempts=200`
  与注释，13个 `attempt<100` 的真实 UIA 树/选中状态最终轮询统一改为200次
  ×50ms（最多10s）；未改10次 probe 初始化循环、生产代码、批准/重验/动作/
  expectations、skip 或重试业务调用。超时仍严格失败。
- 定向：dart format/dart analyze test 文件无问题；此前两个偶发真实用例
  （expand/collapse 与 desktop_send_key）分别1s通过。全量（默认 env，未设
  SLH_* gates/server 路径；单次完整通过，未复现 UIA 偶发）：architecture93
  文件0违规、`flutter analyze` 无问题、format181 文件0改；domain87、contracts2、
  adapters294、UI38、app59，总计 **480** 测试；Windows Release 构建成功（33.4s）。
- 限制：只减轻高负载主机下 UIA 树发布延迟，若状态持续不更新仍10s真实失败；
  不保证永不偶发；仅 Windows 实测。回滚：恢复13处 `attempt<100`/移除常量注释
  即回 LH-219；无生产/依赖/schema/存储迁移。本地提交（未 push/tag）：`a52a8d2`
  — `test: extend bounded UIA state polling on loaded hosts`；详见
  [lh220 任务卡](tasks/lh220-uia-real-test-wait-budget.md)。
### 4.312 LH-221 coverage_summary XML 按真实根元素路由（2026-12-21）
- 缺陷：LH-219 路由用原始文本 `<report\b` 判定 JaCoCo；若 Cobertura 的 XML
  注释/元数据含该子串，会误进 JaCoCo parser。
- 生产：workspace_read_only_tools.dart 新 `_coverageXmlRootName`：跳过空白/
  prolog/XML 注释/DOCTYPE（处理引号和内部子集）后读取第一个真实根元素名；
  coverage_summary XML 分支仅根 `report` 调 parseJacocoXml，否则仍走
  parseCoberturaXml。不改两 parser/大小/路径/只读/输出；无依赖/schema/存储。
- 测试：coverage_summary_test.dart +1（adapters294→295、总480→**481**）：
  Cobertura 带 XML declaration + 含 `<report name="not-the-root">` 的注释 +
  coverage 根 → Cobertura success/lib/a.py/非 Invalid JaCoCo；JaCoCo 带 UTF-8
  BOM + XML declaration + 标准 DOCTYPE + 含 `<coverage>` 的注释 + report 根
  (p/A.java 1行覆盖) → JaCoCo success/files1/`- p/A.java: lines 1/1 (100.0%)`/
  非 Invalid Cobertura；读后两文件 decoy 文本仍在（只读）。旧 JaCoCo 6个畸形
  反例通过。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture93
  文件0违规、`flutter analyze` 无问题、format181 文件0改；domain87、contracts2、
  adapters295、UI38、app59，总计 **481** 测试；Windows Release 构建成功（52.8s）。
- 限制：根路由仅用于选 parser（不是完整 XML 验证，随后 parser 仍严格）；不
  改变任何 parser 对畸形/DTD/实体的拒绝；仅 Windows 实测。
- 回滚：移除 helper/恢复原正则/测试/文档即回 LH-220；无依赖/schema/存储迁移。
  本地提交（未 push/tag）：`67b00bc` —
  `fix: route XML coverage reports by their real root element`；详见
  [lh221 任务卡](tasks/lh221-coverage-xml-root-routing.md#4-验证与提交)。
### 4.313 LH-222 coverage_summary 只读 Clover XML（2026-12-21）
- 生产：新 coverage_clover_xml.dart（无外部依赖）`parseCloverXml` 安全扫描 XML
  （拒绝 DTD/DOCTYPE/未知实体/重复属性/错配标签/嵌套>64），要求 coverage 根与
  project 内 file（name/path），file 内 `type=stmt` 的 num/count 计语句行与
  uncovered_lines；method/cond 行不充作语句；file 级 metrics 的
  conditionals/coveredconditionals 校验非负/hit≤found 后计 branch，缺失默认
  0/0；重复 num/负值/未知 type/畸形 metrics 拒绝；不打开引用源文件。
- coverage_summary 路由：根 report 仍 JaCoCo；根 coverage 先 Cobertura parser，
  失败后尝试 Clover，成功输出 `Clover XML coverage summary (read-only...)`/
  format clover XML/files/line+branch/按最差行覆盖排序/max_files/样例/12000
  输出/hash；Clover 也失败时含 project 标记返回 Invalid Clover XML report，否则
  返回原 Invalid Cobertura XML report（既有错误回归保真）。Tool schema 描述
  同步。无新依赖/pubspec/工具/权限/存储/prompt；Cobertura/JaCoCo 成功路径不变。
- 外部设计参考（仅离线阅读，不复制代码/不新增依赖）：2026-12-21 读取
  <https://raw.githubusercontent.com/sebastianbergmann/php-code-coverage/main/src/Report/Clover.php>
  的当前生成逻辑（file name、stmt/method line count、file metrics 分支）。
- 测试：coverage_summary_test.dart +2（adapters295→297，总481→**483**）：
  1) Clover fixture 两 file（含 package、method 行、stmt 两覆盖/一未覆盖、
     file-level branch2/1 与第二个 branch0 未覆盖）：files2、line2/4(50.0%)、
     branch1/2(50.0%)、最差 src/Sub/Bar.php lines0/1 uncovered_lines=3、
     src/Foo.php lines2/3 branches1/2 uncovered_lines=14、report/hash/format
     clover XML、bytes unchanged、decoy comment `<report>` 不误路由；
  2) 3 个畸形（stmt count=-1、line type=unknown、file metrics
     coveredconditionals>conditionals）均 Invalid Clover XML report 含对应
     受控错误。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture94
  文件0违规、`flutter analyze` 无问题、format182 文件0改；domain87、contracts2、
  adapters297、UI38、app59，总计 **483** 测试；Windows Release 构建成功（31.7s）。
- 限制：只按 type=stmt 计语句行，method/cond 不参与行覆盖；分支只用 file-level
  metrics、缺失则0/0，不声称逐分支行映射；Clover 仅 Cobertura 失败后 fallback，
  含 project 的错误归类；未运行真实 PHPUnit/Xdebug 报告（格式依据上游源码+
  结构化 fixture）；仅 Windows 实测。
- 回滚：移除 Clover parser/fallback/schema 描述/测试/文档即回 LH-221；无依赖/
  存储/schema 迁移。本地提交（未 push/tag）：`e73261c` —
  `feat: summarize Clover XML coverage reports read-only`；详见
  [lh222 任务卡](tasks/lh222-clover-xml-coverage.md#4-验证与提交)。
### 4.314 LH-223 run_check JUnit XML 路径边界回归（2026-12-21，仅 test）
- 测试：test_failure_parser_test.dart +1（adapters297→298，总483→**484**）：
  temp base/workspace 上真实 bash run_check custom exit0 check：
  1) junit_xml_path '../outside.xml'（workspace 外有效 testsuite/testcase
     classname=secret）→ isError=false、输出 `junit_xml: unavailable`、不含
     `secret`/`test_summary:`；evidence junit_xml_error 含 `outside the workspace`、
     无 test_summary_source；外部文件仍含 secret（不修改/不进摘要）。
  2) large.xml=1MiB+1 → unavailable `JUnit XML report is too large`，evidence
     junit_xml_error 含 too large、无 source。
  3) malformed.xml `<testsuite><testcase name="broken">` → unavailable 含
     `Invalid JUnit XML report`，evidence 无 test_summary/source。
  4) bom.xml 以 U+FEFF 开头 single testcase → isError=false、
     `test_summary: junit-xml failed=0 passed=1 skipped=0`，evidence source
     junit_xml/path bom.xml/test_summary map。
- 无生产代码改动；既有 integration 回归重跑通过。未覆盖 symlink race/声明与
  实际大小的并发攻击等（既有 containment/二次长度检查保留）；仅 Windows。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture94
  文件0违规、`flutter analyze` 无问题、format182 文件0改；domain87、contracts2、
  adapters298、UI38、app59，总计 **484** 测试；Windows Release 构建成功（21.5s）。
- 回滚：移除该 test/文档即回 LH-222；无依赖/schema/存储迁移。本地提交
  （未 push/tag）：`6e714ca` — `test: cover JUnit XML report path boundaries`；
  详见 [lh223 任务卡](tasks/lh223-run-check-junit-boundaries.md#3-验证与提交)。
### 4.315 LH-224 JaCoCo/Clover BOM 与 max_files/输出边界回归（2026-12-21，仅 test）
- `coverage_summary accepts UTF-8 BOM on every supported report format` 的
  cases 增 JaCoCo BOM+标准DOCTYPE+sourcefile 1行、Clover BOM+project/file
  stmt1+metrics0/0；仍要求工具成功、title 对应、文件 bytes 前后相同。
- 新 test `coverage_summary applies max_files and bounded output to JaCoCo and
  Clover`：同一 temp root 两格式各3文件（最差0/1、中间1/2、最好2/2），
  max_files=2 → files3、showing 2 of3、Truncated file budget2、Summary 2 shown
  of3、不包含被截掉的 b/Best.、输出≤12000、报告 bytes unchanged。
- 无生产改动；`coverage_summary_test.dart` +1（adapters298→299、总484→**485**）；
  format182/arch94 不变；未穷举 max_files 1/100/真实 PHPUnit/JaCoCo 工具报告；
  仅 Windows 实测。全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：
  architecture94 文件0违规、`flutter analyze` 无问题、format182 文件0改；
  domain87、contracts2、adapters299、UI38、app59，总计 **485** 测试；Windows
  Release 构建成功（4.9s）。
- 回滚：移除新增 cases/test/文档即回 LH-223；无依赖/schema/存储迁移。本地提交
  （未 push/tag）：`34f2254` —
  `test: cover JaCoCo and Clover XML coverage boundaries`；详见
  [lh224 任务卡](tasks/lh224-coverage-xml-bom-bounds.md#3-验证与提交)。
### 4.316 LH-225 真实 JaCoCo 0.8.13 报告验证与 fixture 回归（2026-12-21）
- 真实工具：本机 Zulu OpenJDK 25.0.4.1 + Maven Central 官方 JaCoCo 0.8.13
  runtime agent/nodeps CLI jar（仅系统 temp 下载与运行，未入仓库/pubspec/运行时）。
  临时 Java com.example.Calculator.classify(int) 两 if，main 只走 n<0 与 n==0；
  javac -g → javaagent 采 exec(output=file,includes=com.example.*) → jacococli
  report --classfiles --sourcefiles --xml --html；真实 XML 2762 bytes、exec73
  bytes、运行输出 -1/0。MSYS /tmp 传给 Java 不识别，改用 cygpath -m 的 Windows
  临时路径后正常；temp jar/class/报告已全部清理。
- 真实 XML（XML declaration+标准 JaCoCo DOCTYPE 同一行、sessioninfo、
  class/method/counter 嵌套、sourcefile 9 lines）经 coverage_summary 真只读路径：
  files1、line7/9(77.8%)、branch3/4(75.0%)、com/example/Calculator.java
  uncovered_lines=3,11；与报告 LINE missed2/covered7、BRANCH missed1/covered3
  聚合 counter 一致，bytes/sha 前后一致。
- fixture：`packages/slh_adapters/test/fixtures/jacoco_0_8_13_calculator.xml`
  来自真实输出，仅 sessioninfo id/start/dump 替换为固定 generated-local/
  1797871296/1797871297，其余真实内容不改（2757 bytes）；coverage_summary_test
  新增 real-report test（读 fixture→temp workspace→hash/bytes/count/path/
  uncovered_lines 断言），adapters299→**300**、总485→**486**；format182/arch94
  不变。生产代码/schema/依赖/网络测试不变。
- 限制：只一个小型 Java 类/一次 local dump，不代表多包/多源目录/大报告/其他
  JaCoCo 版本/全功能；仅 Windows 实测。全量（默认 env，未设 SLH_* gates/server
  路径；单次完整通过）：architecture94 文件0违规、`flutter analyze` 无问题、
  format182 文件0改；domain87、contracts2、adapters300、UI38、app59，总计
  **486** 测试；Windows Release 构建成功（6.1s）。
- 回滚：移除 fixture/test/文档即回 LH-224；无依赖/schema/存储迁移。本地提交
  （未 push/tag）：`952985b` —
  `test: validate coverage summary with a real JaCoCo report`；详见
  [lh225 任务卡](tasks/lh225-real-jacoco-report-validation.md#4-验证与提交)。
### 4.317 LH-226 slh_chat --list-profiles 只读目录（2026-12-21）
- 生产：slh_chat.dart 新增布尔 `--list-profiles`，在 help 后、profile 选择/
  provider/budget/图片/gateway 前短路；经既有 resolveCliPromptRegistryFile +
  resolveCliModelProfilesFile 读资产；cli_profile_assets.dart 新
  `renderCliModelProfileList`：header/footer、按 id 排序，字段去控制字符/折叠
  空白/trim 并限长，images=yes|no，不输出 baseUrlEnv/credentialEnv/密钥或
  endpoint 值。help 同步；坏资产 FileSystemException/FormatException →
  stderr `profile 配置错误`、stdout空、退出64；不要求 --model/key、无模型请求。
- 测试：cli_profile_assets_test.dart 新增2 tests（app59→**61**、总486→**488**）：
  1) renderer 排序 alpha 前 zeta、`Zeta\nInjected` 扁平化、长 model 裁剪、
     省略 PUBLIC_ENDPOINT_ENV_DO_NOT_PRINT/SECRET_CREDENTIAL_ENV_DO_NOT_PRINT；
  2) Flutter test 内真实 bundled dart subprocess：SLH_PROFILE 未知、真实
     endpoint 覆盖为 localhost:1、fake SLH_API_KEY；退出0、两真实 profile ids/
     display 前缀/images no yes/profiles2、无 fake key 或 endpoint env 名称；
     缺 prompt asset 时64/stdout空/stderr `profile 配置错误`。
  手工 CLI 同命令退0列出2 profiles。harness 初跑裸 dart 不存在→从
  resolvedExecutable 推导 flutter cache dart-sdk；Windows Process.run 默认
  stderr 编码乱码→指定 UTF-8；仅测试 harness 修正，无产品故障。
- format182/arch94 不变；无新依赖/prompt/schema/存储/工具/权限。全量（默认 env，
  未设 SLH_* gates/server 路径；单次完整通过）：architecture94 文件0违规、
  `flutter analyze` 无问题、format182 文件0改；domain87、contracts2、adapters300、
  UI38、app61，总计 **488** 测试；Windows Release 构建成功（6.5s）。
- 限制：只列公开字段（无预算/思考/策略/endpoint变量名/JSON/颜色/当前选择）；
  配置缺失/畸形 fail-closed；显式未知 flag 仍拒绝；--list-profiles 忽略
  SLH_PROFILE/env provider 选择（不是安全边界）；仅 Windows 实测。
- 回滚：移除 renderer/flag/接线/测试/文档即回 LH-225；无依赖/schema/存储迁移。
  本地提交（未 push/tag）：`a716fe8` —
  `feat: list registered CLI model profiles read-only`；详见
  [lh226 任务卡](tasks/lh226-cli-list-profiles.md#4-验证与提交)。
### 4.318 LH-227 slh_trace --summary-only 只读摘要（2026-12-21）
- 生产：domain renderTraceMetadataReplay(records,{summaryOnly=false})；true
  仍 `_checkedTraceSequence`（≤2000/strictly increasing）并统计全部记录
  counts/按source tokens/compression，在 header/摘要行后输出
  `timeline_omitted: true (summary-only output; summary counts cover all loaded records)`，
  不输出 timeline:/记录/timeline_empty/truncated。默认 false 输出逐字兼容。
  CLI usage `[--summary-only] <local-trace-file>`；parser 接受 flag 在路径前/后
  （重复幂等true），须恰好1个非flag路径，否则64；help 单参数仍0；读取原
  ≤1MiB/≤2000/UTF8 文件后调用渲染，坏格式65/缺失66、stdout/错误不回显原文。
  不联网/不模型/不工具/不写文件/不恢复。
- 测试：domain trace_replay_test +1：_sample 8 records summaryOnly → records8、
  counts model_request1/model_usage2/tool_started1/ok1/failed1/compression1/
  session_closed1、provider11/4、local7/3、compression100/60/3/2、
  timeline_omitted true、无 timeline:/[0] 、长度<200000；domain87→**88**。
  app trace_replay_cli_test +1：真实临时4记录 trace 用 `--summary-only` 在路径前/
  后两种顺序 exit0/err空，输出 records4/model_usage1/tool_ok1/provider11/4/
  timeline_omitted、无 timeline:/[1] timestamp=；bytes/mtime/目录条目不变；
  坏 trace 带 RAW_SECRET_SENTINEL 时 summary-only exit65/stdout空/stderr
  rejected 且不含 sentinel；app61→**62**。format182/arch94 不变；总488→**490**。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture94
  文件0违规、`flutter analyze` 无问题、format182 文件0改；domain88、contracts2、
  adapters300、UI38、app62，总计 **490** 测试；Windows Release 构建成功（25.8s）。
- 限制：仅摘要/时间线两模式（无 JSON/filter/replay），仍完整读/校验文件，
  不宣称降低读/校验成本；重复 flag 幂等；仅 Windows 实测。
- 回滚：移除 summaryOnly 分支/flag/接线/测试/文档即回 LH-226；无依赖/schema/
  存储迁移。本地提交（未 push/tag）：`3dffcf0` —
  `feat: add summary-only read-only trace replay option`；详见
  [lh227 任务卡](tasks/lh227-trace-summary-only.md#4-验证与提交)。
### 4.319 LH-228 slh_chat / slh_trace --version（2026-12-21）
- 生产：新 cli_version.dart 常量 slhCliVersion='0.1.0+1'（无I/O）；slh_chat
  `_Options` 新增 version flag，usage 同步；`_run` 在 help 后/listProfiles/
  profile资产/预算/gateway 前打印 `slh_chat 0.1.0+1` 并退出0。slh_trace
  runTraceReplayCli 单参数 `--version` 读取文件校验前打印 `slh_trace 0.1.0+1`
  并退出0；usage 同步。无新依赖/资产/密钥/网络/写入。
- 新 app test cli_version_test.dart 3 tests（app62→**65**、总490→**493**）：
  1) 读 pubspec.yaml version 并断言等于 slhCliVersion；
  2) runTraceReplayCli(['--version']) 退出0、out精确 `slh_trace 0.1.0+1\n`、
     err空，无需 trace path；
  3) Flutter test 内真实 bundled dart 子进程：slh_chat --version 同时缺失
     --prompt-assets/SLH_MODEL_PROFILES/SLH_PROMPT_ASSETS、未知 SLH_PROFILE、
     localhost:1 endpoint、fake key；退出0、stdout精确 `slh_chat 0.1.0+1\n`、
     stderr空（证明不读资产/密钥/网络）。
- 定向：dart analyze 无问题；新 version tests 3/3、既有 trace_replay_cli 5/5
  通过。新 lib/test 文件使 format182→**184**、arch94→**95**；无生产之外计数变化。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture95
  文件0违规、`flutter analyze` 无问题、format184 文件0改；domain88、contracts2、
  adapters300、UI38、app65，总计 **493** 测试；Windows Release 构建成功（4.8s）。
- 限制：版本常量与 pubspec 手工同步，测试只在本仓库校验；不嵌入 commit/平台；
  slh_trace --version 只接受单独参数；chat 与 help 同用 help 优先；仅 Windows。
- 回滚：移除常量/flag/usage/测试/文档即回 LH-227；无依赖/schema/存储迁移。
  本地提交（未 push/tag）：`4f755ee` —
  `feat: expose shared CLI version flag`；详见
  [lh228 任务卡](tasks/lh228-cli-version.md#4-验证与提交)。
### 4.320 LH-229 slh_trace --json 聚合摘要（2026-12-21）
- 生产：domain TraceReplaySummary.toJson + renderTraceMetadataSummaryJson
  固定 schema=slh.trace.metadata_summary.v1、scope=loaded_records、record_count、
  counts（model_request/model_usage/tool_started/tool_finished_ok/
  tool_finished_failed/compression_decision/session_closed）、tokens
  （provider_reported{input,output}/local_estimate{input,output}分别）、
  compression（before_tokens/after_tokens/retained_messages/dropped_messages）；
  仅聚合整数/固定字符串；无 timestamp/profile/toolName/文本/原始记录；单行
  JSON+\n。输入仍经同一 _checkedTraceSequence ≤2000/递增校验。
- CLI trace_replay_cli usage 加 `--summary-only|--json`；parser --json 独立
  flag，可路径前/后；与summary-only同用JSON优先；恰好1非flag路径否则64；
  readTraceMetadataFile 完整原校验后输出JSON；坏格式65/缺失66/错误不回显；
  --version 单参数仍0；不写/不模型/不网络/不执行/不恢复。无新依赖/权限/
  存储/prompt；原文本/summary-only默认输出不变。
- 测试：domain trace_replay_test +1（domain88→**89**）：JSON decode严格
  schema/scope/record_count8/counts/tokens provider11/4 local7/3/compression
  100/60/3/2，输出无cloud-profile/read_file/timestamp/timeline且结尾换行。
  app trace_replay_cli_test +1（app65→**66**）：真实4记录trace两参数顺序
  exit0/err空、JSON无timeline/loopback-profile/code_workspace.v11/read_file，
  decode schema/scope/record_count4/counts/tokens provider11/4 local0/0，
  bytes/mtime不变；坏trace带RAW_SECRET_SENTINEL用--json退出65/stdout空/
  stderr不泄 sentinel。定向 domain7/7、app6/6；format184/arch95不变；总493→**495**。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture95
  文件0违规、`flutter analyze` 无问题、format184 文件0改；domain89、contracts2、
  adapters300、UI38、app66，总计 **495** 测试；Windows Release 构建成功（29.8s）。
- 限制：JSON仅聚合摘要（非逐记录/full replay/filter/恢复）；scope loaded_records
  不代表完整会话；重复flag幂等；错误仍文本stderr；仅 Windows 实测。
- 回滚：移除toJson/renderer/flag/测试/文档即回 LH-228；无依赖/schema/存储迁移。
  本地提交（未 push/tag）：`12afbf6` —
  `feat: add aggregate JSON trace summary output`；详见
  [lh229 任务卡](tasks/lh229-trace-json-summary.md#4-验证与提交)。
### 4.321 LH-230 TOML 内置 preset（真实 taplo 0.10.0，2026-12-21）
- 生产：language_server_registry.dart 新 built-in preset id toml/displayName
  TOML/command taplo/args `['lsp','--no-auto-config','stdio']`/languageIds
  `.toml`→toml/pathEnvironmentKey SLH_TOML_LANGUAGE_SERVER_PATH；installHint
  官方 GitHub releases 或 env；`--no-auto-config` 禁止自动搜索 workspace 配置。
  命令仅来自可信 registry/env/内置，不从 workspace 注入；无依赖/权限/存储/
  prompt/工具变更。
- 真实工具：临时下载官方
  <https://github.com/tamasfe/taplo/releases/download/0.10.0/taplo-windows-x86_64.zip>
  （仅系统 temp，zip 5.18MB，taplo.exe --version `taplo 0.10.0`）；先临时 custom
  SLH_LSP_SERVERS 探针确认真实 LSP，再移除 custom 配置，经内置 preset+
  `SLH_TOML_LANGUAGE_SERVER_PATH=C:/.../taplo.exe` 做永久条件真实 test。
- 真实结果：pyproject fixture（project name/version/requires-python + tool.demo.
  enabled）→ code_symbols isError=false `TOML symbol outline (LSP documentSymbol
  via taplo language-server)`，7 shown of 7，Object project/String name
  container=project/Boolean enabled container=demo，file sha256不变；合法
  code_diagnostics server TOML (taplo)/No diagnostics matched；改坏 `[project` +
  `name = "broken"` 后 `ERROR pyproject.toml:1:9 [Even Better TOML] expected "]"`、
  server TOML (taplo)。定向真实 run24s通过（一次 test）。
- 测试：multi_language_preset_servers_test.dart +1 条件真实 test
  （adapters300→**301**、总495→**496**）；默认全量无 taplo PATH/env 时沿用既有
  真实 preset 条件约定提前返回，带 env 的定向真实运行才执行。format184/arch95
  不变；临时 taplo zip/exe/release JSON/探针 test 文件全部清理，未入仓库依赖。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过；taplo 不在
  PATH/env 时该条件真实 test 提前返回）：architecture95 文件0违规、
  `flutter analyze` 无问题、format184 文件0改；domain89、contracts2、adapters301、
  UI38、app66，总计 **496** 测试；Windows Release 构建成功（29.4s）。
- 限制：单 pyproject 风格 fixture 的 symbols+diagnostics，不含 hover/completion/
  format/rename/全部语法/schema/远端 schema 行为；--no-auto-config 只关自动配置
  搜索不是网络沙箱；需用户安装 taplo 或设置 env；仅 Windows 实测。
- 回滚：移除 preset/真实测试/文档即回 LH-229；无依赖/schema/存储迁移。本地提交
  （未 push/tag）：`3827eca` — `feat: add TOML built-in preset for taplo LSP`；
  详见 [lh230 任务卡](tasks/lh230-toml-taplo-preset.md#4-验证与提交)。
### 4.322 LH-231 slh_chat --list-profiles --json（2026-12-21）
- 生产：cli_profile_assets.dart 新 renderCliModelProfileListJson（dart:convert
  标准库）单行 JSON+`\n`：top schema slh.cli.model_profiles.v1/profiles 按 id；
  固定字段 id/display_name/gateway/model/prompt_profile/images(bool)，复用同一
  _cliProfileField 去控制字符/折叠空白/trim/长度cap；不输出 endpoint/credential
  env名或密钥/endpoint值；不读key/不模型/不网络。slh_chat 新 jsonOutput flag；
  usage 增 --json 仅与 --list-profiles 合用；单独--json在选项校验抛
  `--json 仅可与 --list-profiles 一起使用。`退64（--help仍优先显示帮助）；
  listProfiles 分支按 flag 选 JSON/文本。无新依赖/协议/权限/存储/prompt。
- 测试：扩展 renderer 既有 test（单行 JSON/omit env名/schema+profiles2/alpha
  字段精确/zeta display_name扁平化+imagesfalse+长model裁剪）；新 app test：
  real bundled dart subprocess `--list-profiles --json` 带未知 SLH_PROFILE、
  localhost:1 URL、fake key；exit0/单行JSON/schema/profiles按id两真实ids/
  local images true/gateway openai/prompt cloud_strong.v1、无fake key/env名；
  bare `--json` exit64/stdout空/stderr提示且无fake key。app66→**67**、
  总496→**497**；format184/arch95 不变。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture95
  文件0违规、`flutter analyze` 无问题、format184 文件0改；domain89、contracts2、
  adapters301、UI38、app67，总计 **497** 测试；Windows Release 构建成功（4.5s）。
- 限制：固定公开字段（不导出endpoint/budget/thinking/策略）；--json不匹配
  --list-profiles 时拒绝；不改 profile registry 安全/资产解析；仅Windows实测。
- 回滚：移除JSON renderer/flag/usage/测试/文档即回 LH-230；无依赖/schema/存储迁移。
  本地提交（未 push/tag）：`9fc67f6` —
  `feat: add JSON output for CLI profile listing`；详见
  [lh231 任务卡](tasks/lh231-list-profiles-json.md#4-验证与提交)。
### 4.323 LH-232 LuaLS 3.19.4 真实 LSP 调查（2026-12-21，不接入）
- 临时官方 LuaLS 3.19.4 win32-x64 zip（4,504,607 bytes；LICENSE MIT；
  bin/lua-language-server.exe --version 3.19.4）仅系统 temp 获取/探针；临时 zip/
  解压目录/release JSON/探针 test 已全部清理。未改生产/测试/依赖/prompt/权限。
- 真实 custom SLH_LSP_SERVERS（.lua→lua，args[]）探针：合法 Lua fixture
  `local function add`/config table/return → code_symbols isError=false，9 shown
  of9 symbols（Function add/Constant a,b/Object config/String name/Number count/
  Object return/Variable add/config，hash不变）。合法文件 code_diagnostics 在
  两次独立运行均30s超时（isError=true，Lua language server timed out after
  30000ms）；改坏缺end后823ms真实6 ERROR（[miss-end]、[keyword]等）。说明干净
  无诊断文件首次 publish 不符合当前适配器等待契约。
- 决策：不加入 built-in preset（符号可用但常见0诊断文件会超时/假失败）；不新增
  宽松超时/首次publish语义。需要等 LuaLS 更新/明确设置后重新验证。测试基线仍
  497（domain89/contracts2/adapters301/UI38/app67），format184/arch95；仅文档。
- 回滚/后续：移除本调查卡/quality段即回 LH-231；详
  [lh232 任务卡](tasks/lh232-lua-language-server-investigation.md)。
### 4.324 LH-233 Bash/Shell preset 的 shellcheck 诊断验证（2026-12-21）
- 核实 registry 早已有 built-in `bash`/displayName Bash/Shell preset（command
  bash-language-server、args start、.sh/.bash→shellscript、
  SLH_BASH_LANGUAGE_SERVER_PATH），不新增第二条；一度误加重复 preset/test 已
  移除，不计为成品。
- 临时工具：npm 安装 bash-language-server 5.8.1（MIT，36 packages）与官方
  shellcheck 0.12.0 Windows zip（GPLv3，仅系统 temp、ignore-scripts、未入
  repo/依赖、已清理）。无 shellcheck 时 bashls 符号成功但坏 `if true then`
  脚本也显示 No diagnostics matched（false clean）；让 test 进程实际 PATH 前置
  shellcheck 目录后，坏 fixture 返回4真实诊断 SC1073/SC1010/SC1050/SC1072
  （约864ms），合法 fixture0诊断（约870ms）；shellcheck CLI独立佐证。
- 生产：现有 Bash preset installHint 追加 shellcheck 依赖及官方 releases URL
  （command/args/languageIds/env名不变）。测试：原 Bash test 改名并加 shellcheck
  条件（缺任一依赖提前返回），保留合法 symbols/0诊断/源hash断言，追加写坏
  脚本后的真实诊断断言（server Bash/Shell、SC1073/SC1010/SC1050/SC1072）。
  定向带临时 PATH/SLH_BASH_LANGUAGE_SERVER_PATH/SHELLCHECK_PATH：3s 1/1通过。
  无新测试文件/计数变化（仍497/adapters301/domain89/UI38/app67、
  format184/arch95）；临时 bashls/shellcheck/release JSON/探针 test 已清理。
- 限制：shellcheck 是 bashls diagnostics 外部依赖，缺失可能 false-clean；本轮
  只更新安装提示/测试，不加运行时探测/gate/自动安装；只测单合法/坏 .sh
  fixture 的 symbols+diagnostics，不声称全部 Bash 语法/能力；仅 Windows。
- 后续对齐：LH-234 已补可信内置 Bash preset 缺 shellcheck 时 fail-closed
  guard（不自动安装/不执行用户脚本）；本条限制描述的是 LH-233 当轮状态。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过；无 bashls/
  shellcheck PATH/env 时该条件真实 test 提前返回）：architecture95 文件0违规、
  `flutter analyze` 无问题、format184 文件0改；domain89、contracts2、adapters301、
  UI38、app67，总计 **497** 测试；Windows Release 构建成功（50.0s）。
- 回滚：还原 Bash installHint/测试增强/文档即回 LH-232；无依赖/schema/存储迁移。
  本地提交（未 push/tag）：`e288a9c` —
  `test: verify Bash LSP diagnostics require shellcheck`；详见
  [lh233 任务卡](tasks/lh233-bash-preset-shellcheck-diagnostics.md#4-验证与提交)。
### 4.325 LH-234 Bash 诊断缺 shellcheck fail-closed（2026-12-21）
- 生产：LanguageServerSpec 新可选 diagnosticsUnavailableReason（默认null）；
  _BuiltinPreset 新可选 diagnosticHelperCommand/InstallHint；现有 Bash preset
  标 `shellcheck`+官方releases安装提示。_buildBuiltinServers 在可信env用既有
  _findExecutableOnPath 检查helper：缺→`Bash/Shell diagnostics require shellcheck
  on PATH. <install>`，有→null；不读workspace配置/不自动安装/不执行用户脚本。
  _codeDiagnosticsLsp 在读取/spawn 前 reason非空即 `_fail(reason)`（isError=true），
  覆盖单server与all_languages分组；不再返回 No diagnostics matched；custom及
  其他preset无新guard，无依赖/schema/存储/prompt变更。
- 测试：preset test helper `_tools` 改支持可选 environment（默认null保持）；
  新 test `Bash diagnostics fail closed ... shellcheck is absent`：
  dummy bash-language-server.exe+SLH_BASH_LANGUAGE_SERVER_PATH、PATH仅临时bin、
  无shellcheck → code_diagnostics isError=true含require shellcheck on PATH与
  官方URL、不含 No diagnostics matched；LanguageServerRegistry 的 Bash spec
  reason含require shellcheck；写 dummy shellcheck.exe 重建registry → reason null。
  adapters301→**302**、总497→**498**；format184/arch95不变。
- 定向：guard test 1/1通过，format/analyze无问题。加guard后尝试重新临时下载
  bashls+shellcheck 以复跑真实Bash test时 GitHub TLS被重置/超时（curl exit35/28，
  重试失败）；未声称 post-guard真实E2E，临时目录已清理。LH-233 pre-guard真实
  Bash运行仍留证；guard逻辑的present→null已由单测覆盖，后续网络恢复可补真实复跑。
- 补证 LH-235（2026-12-21）：GitHub恢复后重新临时 npm bashls 5.8.1 + 官方
  shellcheck 0.12.0，PATH前置shellcheck目录及SLH_BASH_LANGUAGE_SERVER_PATH/
  SHELLCHECK_PATH指向临时工具，真实原 Bash built-in test 2s 1/1通过
  （符号/合法0诊断/坏脚本SC1073/SC1010/SC1050/SC1072且guard未误伤）；临时目录
  已再次清理，无代码/测试/依赖/基线变化，不重跑全量门。详见
  [lh235 补证卡](tasks/lh235-bash-guard-real-validation.md)。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture95
  文件0违规、`flutter analyze` 无问题、format184 文件0改；domain89、contracts2、
  adapters302、UI38、app67，总计 **498** 测试；Windows Release 构建成功（54.4s）。
- 限制：guard仅可信内置Bash；custom SLH_LSP_SERVERS 覆盖不保证；shellcheck
  不在PATH但bashls另配找到时保守拒绝；若要换路径需放PATH；shellcheck本身
  运行问题仍可能报错；仅Windows实测。
- 回滚：移除新字段/计算/诊断前guard/test/文档即回 LH-233；无依赖/schema/存储
  迁移。本地提交（未 push/tag）：`ce9f6cf` —
  `fix: fail Bash diagnostics closed when shellcheck is missing`；详见
  [lh234 任务卡](tasks/lh234-bash-diagnostics-missing-shellcheck.md#4-验证与提交)。
### 4.326 LH-236 近期能力/文档一致性审计（2026-12-21，仅 docs）
- 核对 README/AGENTS/roadmap 当前基线一致：498 测试（domain89/contracts2/
  adapters302/UI38/app67）、format184/arch95，均对应 LH-234 全量门；无“待本轮/
  待全量/见紧随收尾”占位。历史 497/301 仅作为当轮记录保留。
- 本地 Markdown 链接审计 126 个（README/AGENTS/roadmap/quality + lh23*.md，
  跳过 HTTP/锚点）：1 缺失为 AGENTS 的 ADR 0010 相对链接指向 `decisions/...`
  （真实在 docs/decisions），改为 `docs/decisions/...`；重查0 missing。修复 LH-233 task/
  §4.324 的“未加运行时 guard”历史限制，补注 LH-234 已加可信 Bash fail-closed
  guard（仍不自动安装/不执行用户脚本）。
- 仅 docs，无生产/测试/依赖/存储变更；不重跑全量门。详见
  [lh236 审计卡](tasks/lh236-docs-consistency-audit.md)。
### 4.327 LH-237 Bash guard 的 all_languages 路径回归（2026-12-21，仅 test）
- 在既有 `Bash diagnostics fail closed with an actionable error when shellcheck
  is absent` test 追加 `code_diagnostics(paths:['sample.sh'], all_languages:true)`：
  同一 dummy Bash server/PATH 缺 shellcheck，`isError=true`、包含
  `Bash/Shell diagnostics require shellcheck on PATH.`、不含
  `No diagnostics matched.`；确认聚合路径经 `_codeDiagnosticsLsp` 同样传播
  guard 错误、不吞掉。
- 定向 guard test 1/1通过；无生产/测试数量变化（仍498/adapters302/domain89/
  UI38/app67），format184/arch95 不变；无依赖/存储/权限变更。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture95
  文件0违规、`flutter analyze` 无问题、format184 文件0改；domain89、contracts2、
  adapters302、UI38、app67，总计 **498** 测试；Windows Release 构建成功（4.8s）。
- 回滚：移除新增 all_languages 断言/本卡即回 LH-236。本地提交（未 push/tag）：
  `d2a611b` — `test: cover Bash guard through all-languages diagnostics`；详见
  [lh237 任务卡](tasks/lh237-bash-guard-all-languages.md#3-验证与提交)。
### 4.328 LH-238 LuaLS 干净文件诊断后续调查（2026-12-21，仍不接入）
- LH-232 真实 LuaLS 3.19.4：合法符号9/9、坏Lua诊断成功，合法无诊断文件两次
  30s等待首次publish超时。本轮复核 adapter：readDiagnosticsBatch/
  waitForInitialDiagnostics 只接受匹配URI的 publishDiagnostics，无 pull诊断、
  无“静默=clean”宽松推断；标准 capabilities 不额外声明pull诊断。LSP 对干净
  文件允许延迟/不发空诊断，静默不能当可靠0诊断信号。
- 本轮尝试重新下载 LuaLS 以测试合法 custom settings 时 GitHub 连续 TLS重置/
  超时（curl exit35/28，重试后跳过），临时目录已清理；未执行设置探针，不声称
  已验证设置无效。结论仍不接入内置 Lua preset、不改全局首次publish等待语义。
- 仅 docs；无生产/测试/依赖/存储变更，基线仍498/adapters302/format184/arch95，
  不重跑全量门。详见
  [lh238 后续调查卡](tasks/lh238-luals-clean-diagnostics-followup.md)。
### 4.329 LH-239 LuaLS 合法 settings 探针（2026-12-21，仍不接入）
- LH-238 GitHub release URL 超时后，本轮 GitHub API 可用；取 tag 3.19.4 Windows
  x64 asset id 873951861 经 API asset+Accept octet-stream 下载（首次超时重试
  成功，完整4,504,607 bytes zip，仅系统 temp）。custom server settings：
  Lua.diagnostics.enable=true/workspaceDelay=0/workspaceRate=100；合法 fixture
  local function add/config table/return。
- 结果：code_symbols isError=false（9 shown of9，hash正确）；code_diagnostics
  在30000ms后仍 isError=true `Lua diagnostics failed: Lua language server timed
  out after 30000ms; the server was stopped.`——settings未提供干净文件首次
  publish。结论继续不接入 built-in Lua preset，不改适配器等待语义。
- 临时 zip/解压目录/release JSON/探针 test 已清理；无生产/测试/依赖改动；
  基线仍498/domain89/contracts2/adapters302/UI38/app67、format184/arch95；
  仅 docs 不重跑全量门。详见
  [lh239 设置探针卡](tasks/lh239-luals-settings-probe.md)。
### 4.330 LH-240 HEAD 全量质量门最终快照（2026-12-21，仅验证/文档）
- 在 LH-239 后的干净 HEAD `bd19aef` 上按默认 env（清除相关 SLH_* gate/server/
  profile路径）执行完整门，单次通过：architecture95/0违规、flutter analyze无
  问题1.7s、format184 0改、domain89、contracts2、adapters302、UI38、app67，
  总计 **498 测试**、Windows Release 4.5s。
- 条件外部真实 LSP tests 在未装 taplo/bashls 的默认 env 提前返回（沿用约定）；
  Bash guard 的 dummy 缺 shellcheck/all_languages 断言在默认套件执行。无生产/
  测试/依赖改动；与LH-234基线一致，后续文档/审计/LuaLS调查无回归。详见
  [lh240 快照卡](tasks/lh240-head-full-gate-snapshot.md)。
### 4.331 LH-241 slh_chat --model-profiles 显式资产路径（2026-12-21）
- 生产：slh_chat.dart `_Options` 新 modelProfilesPath，usage 增
  `--model-profiles <path>`（优先 SLH_MODEL_PROFILES，默认 prompt资产旁）；
  parser trim/空值抛 `--model-profiles 不能为空。`；listProfiles 分支与正常
  profile选择分支均改为 explicitPath: options.modelProfilesPath ??
  _env('SLH_MODEL_PROFILES')。`--list-profiles` 说明同步；不改 prompt-assets/
  默认 resolver/秘密边界；无新依赖/权限/存储/prompt。
- 测试：cli_profile_assets_test.dart +1（app67→**68**、总498→**499**）：
  real bundled dart subprocess
  1) `--list-profiles --model-profiles assets/model_profiles.json` 带缺失
     env `SLH_MODEL_PROFILES`+fake key → exit0/profiles2/stderr空/无fake key；
  2) `--model-profiles missing-explicit-model-profiles.json --list-profiles`
     带有效 env+fake key → exit64/stdout空/stderr profile配置错误+
     Model profile registry file does not exist./无fake key。flag优先env且
     显式缺失fail-closed。定向该文件6/6通过；format184/arch95不变。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture95
  文件0违规、`flutter analyze` 无问题、format184 文件0改；domain89、contracts2、
  adapters302、UI38、app68，总计 **499** 测试；Windows Release 构建成功（4.3s）。
- 限制：仅显式模型profile资产路径，无环境展开/目录选择；仍须CLI用户显式
  提供/受信env；只覆盖list/profiles两条解析点；仅 Windows实测。
- 回滚：移除flag/字段/两处接线/测试/文档即回 LH-240；无依赖/schema/存储迁移。
  本地提交（未 push/tag）：`426ef7f` —
  `feat: add explicit model-profiles CLI asset path`；详见
  [lh241 任务卡](tasks/lh241-cli-model-profiles-flag.md#4-验证与提交)。
### 4.332 LH-242 --model-profiles 正常 profile 选择分支回归（2026-12-21，仅 test）
- 在既有 `--model-profiles overrides env and missing explicit path fails closed`
  test 追加正常 `--profile cloud-deepseek-v4.1-flash` 分支两个离线子进程断言：
  1) 显式有效 assets/model_profiles.json + env SLH_MODEL_PROFILES缺失 +
     `SLH_PROVIDER=definitely-not-a-provider` + fake key → exit64、stderr含
     `provider 配置错误:`、不含 `profile 配置错误:`/fake key（已越过profile
     选择并覆盖缺失env；`--provider` flag会在选项解析更早阶段报未知provider，
     所以用稍后才解析的env作为探针——一次测试时序修正，无生产故障）；
  2) 显式路径缺失 + env有效 + unreachable endpoint + fake key → exit64/stdout空/
     stderr `profile 配置错误:`+资产不存在/无fake key。
- 仅 test，无生产/计数变更（仍499/domain89/contracts2/adapters302/UI38/app68），
  format184/arch95不变；无依赖/存储变更。全量（默认 env，未设 SLH_* gates/
  server 路径；单次完整通过）：architecture95 文件0违规、`flutter analyze` 无问题、
  format184 文件0改；domain89、contracts2、adapters302、UI38、app68，总计
  **499** 测试；Windows Release 构建成功（5.9s）。
- 回滚：移除新增断言/本卡即回 LH-241。本地提交（未 push/tag）：`a93458d` —
  `test: cover model-profiles flag in normal profile selection`；详见
  [lh242 任务卡](tasks/lh242-model-profiles-normal-selection-regression.md#3-验证与提交)。
### 4.333 LH-243 真实 pytest 9.1.1 JUnit XML fixture（2026-12-21）
- 实测 pytest 9.1.1（Python314）在临时目录生成真实 `--junitxml`（pass/fail/
  skip 三用例，exit1 `.Fs` 1 failed/1 passed/1 skipped）；XML 853 bytes 包含
  嵌套 testsuite、failure message `&#10;`/`&gt;`、skipped type/message。
- 固化 `packages/slh_adapters/test/fixtures/pytest_9_1_1_junit_sample.xml`：
  仅 time/timestamp/hostname/temp路径/用户名脱敏，结构/计数字段保留807 bytes；
  `test_failure_parser_test.dart` 新 real-pytest test（adapters302→**303**、
  总499→**500**）复制 fixture→run_check(junit_xml_path) 真只读路径断言
  failed1/passed1/skipped1、failed_tests test_sample::test_fails、evidence
  source=junit_xml/path/framework、bytes不变。定向1/1通过；format184/arch95不变。
- 无生产/依赖/存储变更；未测 pytest parametrize/errors/collection errors/
  xfail/多级testsuite变体；fixture脱敏不算原始字节；测试不调用pytest/Python。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture95
  文件0违规、`flutter analyze` 无问题、format184 文件0改；domain89、contracts2、
  adapters303、UI38、app68，总计 **500** 测试；Windows Release 构建成功（6.9s）。
- 回滚：移除fixture/test/本记录即回 LH-242；无迁移。本地提交（未 push/tag）：
  `623eac0` — `test: validate run_check with a real pytest JUnit report`；详见
  [lh243 任务卡](tasks/lh243-real-pytest-junit-validation.md#3-回滚与验证)。
### 4.334 LH-244 交付前轻量完整性审计（2026-12-21，仅 docs）
- `git status` 干净 ahead562/HEAD ee74f84；README/AGENTS/roadmap 当前基线均
  LH-243 后500（domain89/contracts2/adapters303/UI38/app68）、format184、
  arch95，一致；本地 Markdown 链接审计134个 missing0。仓库无未跟踪产物；
  /tmp中早期test/probe遗留项未在项目内且未作不明来源的批量删除。
- 无生产/测试/依赖改动，不重跑全量门；仍保留完整CUA/跨平台/C5深化/C6宿主等
  未完成声明，不把基线绿当总目标完成。详见
  [lh244 审计卡](tasks/lh244-release-readiness-audit.md)。
### 4.335 LH-245 --model-profiles 等号/空值解析回归（2026-12-21，仅 test）
- 既有真实 CLI 子进程 test 追加：
  `--list-profiles --model-profiles=assets/model_profiles.json` 在 env缺失+fake key
  下 exit0/stdout profiles2/stderr空（equals 写法优先于缺失env）；
  `--list-profiles --model-profiles ''` 在 env有效+fake key下 exit64/stdout空/
  stderr `--model-profiles 不能为空。` 且不含fake key。
- 定向 test 1/1通过，format/analyze无问题；无生产/计数变化（仍500/domain89/
  contracts2/adapters303/UI38/app68）、format184/arch95不变。全量（默认 env，
  未设 SLH_* gates/server 路径；单次完整通过）：architecture95 文件0违规、
  `flutter analyze` 无问题、format184 文件0改；domain89、contracts2、adapters303、
  UI38、app68，总计 **500** 测试；Windows Release 构建成功（6.8s）。
- 回滚：移除新增等号/空值断言/本卡即回 LH-244。本地提交（未 push/tag）：
  `d9a7ee3` — `test: cover model-profiles equals and empty argument boundaries`；
  详见 [lh245 任务卡](tasks/lh245-model-profiles-parse-boundaries.md#3-验证与提交)。
### 4.336 LH-246 --model-profiles 真实 loopback profile 请求 E2E（2026-12-21，仅 test）
- 新 app test：在 Flutter test 内启 `HttpServer` loopback mock（Responses SSE
  返回 `Hello model profiles e2e`、usage11/4）；复制真实 assets/model_profiles.json
  到 temp，仅把 local-qwen4-35b-a3b-strata.model 改为 sentinel
  `explicit-profile-model`，以 `--profile ... --model-profiles <temp>
  --prompt-assets ... --context-window 4096 --max-output-tokens 32` 启动真实
  bundled dart CLI 子进程；env 的 SLH_MODEL_PROFILES 指向缺失文件，SLH_STRATA_BASE_URL
  指向本地 mock，fake key 仅进程 env。
- 断言 exit0/stdout含 `Hello model profiles e2e`/stdout+stderr无fake key/
  mock 收到的唯一请求 JSON `model == explicit-profile-model`：证明正常 profile
  分支真实加载显式 --model-profiles 并以其中model发请求，不是仅解析错误路径。
  定向 test1/1通过约2s；无生产/依赖改动；app68→**69**、总500→**501**；
  format184/arch95不变。http server/temp file仅test teardown清理。
- 限制：仅单轮loopback mock，未连真实Qwen/云端/视觉/thinking，未测多轮；仅Windows。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture95
  文件0违规、`flutter analyze` 无问题、format184 文件0改；domain89、contracts2、
  adapters303、UI38、app69，总计 **501** 测试；Windows Release 构建成功（5.5s）。
- 回滚：移除新增test/本卡即回 LH-245。本地提交（未 push/tag）：`db3c379` —
  `test: verify model-profiles flag with a real loopback request`；详见
  [lh246 任务卡](tasks/lh246-model-profiles-loopback-e2e.md#3-验证与提交)。
### 4.337 LH-247 C5/C6 剩余候选与确认门复核（2026-12-21，仅 docs）
- 复核 roadmap：C5 结构化长期记忆/子代理深化/高级工具/事件可视化仍未完成；
  C6 当前只有只读 manifest audit（ADR0012 Proposed），实际插件宿主/安装/
  执行需新 ADR+用户确认；跨平台验收已按用户指示暂缓；真实模型 A/B/预算/
  持久化会话等需外部决策/政策。
- 不将“其他全部确认推进”解释为任意执行/存储/跨平台授权；本轮不新建契约/
  存储/远程调用，仅记录建议优先级/确认门，保持 goal active；下一步高价值
  方向需用户选择 C5 长期记忆/子代理、trace UI/rotation、C6 宿主或跨平台/
  真实模型预算。无生产/测试/依赖变更，沿用 LH-246 的 501/format184/arch95
  基线，不重跑全量门。详见
  [lh247 复核卡](tasks/lh247-c5-c6-backlog-decision-review.md)。
### 4.338 LH-248 working_set 结构化 red_list（2026-12-21）
- 用户回复 ABC 自主决定、跨平台二期，目标恢复；按 A（C5结构化长期记忆）
  推进：现有 working_set 只有 goal/decisions/next_steps/files/constraints，
  新增 `red_list`（应避免的死路/危险做法）到 tool schema/description、
  set listKeys/错误提示、empty/read state 兼容与 workingSetDynamicContext
  hasLists；复用 20×1000 限制、trim/空项丢弃、16000 状态上限、get/set/clear、
  旧状态缺字段默认[]、maxChars bound/UTF-16 safe；无新依赖/权限/存储/prompt。
- 测试扩展既有 working_set persistence/dynamic context 两 test（无计数变化）：
  set/get red_list `Do not regex-match untrusted input`；invalid string
  red_list isError；context 含 `"red_list":["Avoid speculative broad refactors"]`。
  定向两 test各1/1通过；format/analyze无问题；仍501/format184/arch95。
- 限制：只补结构化字段，不是完整长期记忆/跨工作区同步；notes untrusted/
  可能 stale不能替代验证。全量（默认 env，未设 SLH_* gates/server 路径；单次
  完整通过）：architecture95 文件0违规、`flutter analyze` 无问题、format184
  文件0改；domain89、contracts2、adapters303、UI38、app69，总计 **501** 测试；
  Windows Release 构建成功（52.0s）。回滚：移除 red_list 字段/keys/测试/文档
  即回 LH-247。本地提交（未 push/tag）：`3b2aaf1` —
  `feat: add red_list to structured working set notes`；详见
  [lh248 任务卡](tasks/lh248-working-set-red-list.md#4-验证与提交)。
### 4.339 LH-249 只读 trace UI 安全设计评审（2026-12-21，仅 docs）
- A 首切片 LH-248 后转 B：现有 domain trace summary/render/JSON CLI，UI无入口。
  本轮仅做首切片设计：app composition root 显式读取一个 bounded trace file，
  UI只接收不可变 metadata summary/已清洗 timeline；UI不IO、不自动扫描/上传；
  展示只读/untrusted/partial 提示，不声称完整会话、不提供重演/恢复/执行。
- 验收需 widget tests+architecture+既有 fixtures 后续实现；rotation/加密/
  签名/恢复需单独 ADR/确认，本轮不做。无生产/测试/依赖改动，沿用 LH-248
  501/format184/arch95，不重跑全量门。详见
  [lh249 设计卡](tasks/lh249-trace-readonly-ui-design.md)。
### 4.340 LH-250 只读 TraceMetadataSummaryPanel 展示组件（2026-12-21）
- 实现 LH-249 B 首切片：新 slh_ui `TraceMetadataSummaryPanel`（导出
  slh_ui.dart），接收已校验 `TraceReplaySummary`+可选 domain 已清洗 timeline
  文本；主题 token 显示八项 counts、provider/local tokens 分列、compression
  recorded values、readonly/untrusted/非完整会话/非节省说明；timeline 为有界
  高度滚动纯文本 Text（不执行 Markdown/HTML），null/空不显示。无 IO/路径/
  回调/网络/存储/后台/新依赖；尚未有 app 可见入口或文件选择（下一片）。
- 新 widget test +2：light+timeline 精确校验所有摘要值与纯文本渲染；dark+
  null timeline 校验不显示 timeline/readonly note/无异常。定向2/2通过；
  format/analyze无问题；无生产工具行为/权限/schema变更。
- 限制：目前只是可测试 UI 组件，未接线 app；rotation/加密/恢复不在范围；
  仅 Windows。全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：
  architecture96 文件0违规、`flutter analyze` 无问题、format186 文件0改；
  domain89、contracts2、adapters303、UI40、app69，总计 **503** 测试；
  Windows Release 构建成功（40.2s）。回滚：移除组件/导出/测试/本卡即回
  LH-249。本地提交（未 push/tag）：`7263b5d` —
  `feat: add read-only trace metadata summary panel`；详见
  [lh250 任务卡](tasks/lh250-trace-metadata-panel.md#3-验证与提交)。
### 4.341 LH-251 只读 Trace 查看器 app 接线（2026-12-21）
- 在 LH-250 组件基础上新增 `traceMetadataLoaderProvider`（默认 null，UI不IO）、
  `SlhTraceViewerButton` 与 `SlhTraceViewerDialog`：设置对话框仅当 loader 注入
  时显示入口；手动输入本地 trace 路径→只读加载→summary panel+已清洗 timeline；
  空路径不调loader，loader异常只显示通用错误不回显raw；无执行/恢复/上传/写盘/
  自动扫描。`settings_dialog.dart` 条件挂载。
- app 新 `trace_viewer_loader.dart` 用既有 `readTraceMetadataFile`（bounded）→
  summarize+render；`main.dart` 两个 ProviderScope 均注入真实loader。
- 测试：新 UI widget tests +3（无loader隐藏；显式路径成功展示；空路径与异常
  时不回显raw）；新 app test +1（真实临时trace两条记录摘要/timeline，缺失文件
  抛FileSystemException）。定向 UI5/5、app2/2通过。计数 UI40→**43**、app69→
  **70**、总503→**507**；format186→**191**、arch96→**99**。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture99
  文件0违规、`flutter analyze` 无问题、format191 文件0改；domain89、contracts2、
  adapters303、UI43、app70，总计 **507** 测试；Windows Release 构建成功（32.6s）。
- 限制：未做真实桌面交互/截图；仅手动路径，无OS文件选择器；无rotation/加密/
  恢复；仅Windows。回滚：移除provider/dialog/entry/app loader/main overrides/
  tests/文档即回 LH-250；无依赖/schema/存储迁移。本地提交（未 push/tag）：
  `0155b48` — `feat: wire read-only trace viewer through the app loader`；详见
  [lh251 任务卡](tasks/lh251-trace-viewer-app-entry.md#3-验证与提交)。
### 4.342 LH-252 Trace 查看器窄屏与设置入口接线测试（2026-12-21，仅 test）
- 扩展 `trace_viewer_dialog_test.dart` 成功加载 test 的 viewport 为 360×800
  （dpr1）：打开查看器、输入路径、加载 fake summary/timeline 无异常；无新增
  test数。`settings_ui_test.dart` 新+1 widget test：真实 SlhApp+_FakeSettingsBackend
  首次 loader=null override 时设置对话框无 trace 入口；第二次/注入 fake loader
  （override数量相同）时入口出现→点击→只读加载→loader收路径/summary panel
  可见/无异常。首次 harness 仅增加 override 数触发 Riverpod debug assertion，
  改为两次都显式 backend+traceLoader override 后通过；这是测试代码修正，
  非生产故障。
- 定向两 UI 文件5/5通过，format/analyze无问题；无生产/依赖/权限/存储/prompt/
  schema变更；UI43→**44**、总507→**508**；format191/arch99不变。仍只有widget
  tests，无真实桌面截图走查。全量（默认 env，未设 SLH_* gates/server 路径；
  单次完整通过）：architecture99 文件0违规、`flutter analyze` 无问题、format191
  文件0改；domain89、contracts2、adapters303、UI44、app70，总计 **508** 测试；
  Windows Release 构建成功（17.6s）。回滚：移除新增测试/视口调整/本卡即回
  LH-251。本地提交（未 push/tag）：`047b13a` —
  `test: cover narrow trace viewer and settings entry wiring`；详见
  [lh252 任务卡](tasks/lh252-trace-viewer-wiring-tests.md#3-验证与提交)。
### 4.343 LH-253 C6 只读能力清单目录审计（2026-12-21）
- 用户授权ABC后已先后完成 A（LH-248）与 B（LH-249–252），本轮开始 C 的安全
  只读切片：同 `capabilityManifestRead` 门控新增只读
  `capability_manifest_catalog(paths:[1..8])`；每路径经 canonical containment、
  ≤64KiB strict UTF-8、LH-186 manifest decoder、重复 canonical 文件拒绝、
  整调用 fail-closed；按相对路径排序输出 `manifests: N` 与每份摘要/sha256，
  不含 raw prompt/evidence/limitation，明确 NOT installed/enabled/executed、
  默认关闭。抽取 `_manifestAuditDetail` 共享输出，单文件 audit 文案/行为不变；
  无 gate 时无 catalog 工具，无安装/启用/执行/自动扫描/存储/新依赖。
- 测试：默认gate断言加catalog缺失；新+1 adapters test（adapters303→**304**、
  总508→**509**）验证两份 manifest 排序/摘要/hash/无raw/源hash不变/无
  install_plugin、重复/空/9项/错类型拒绝。定向该文件5/5通过；format/analyze
  无问题；format191/arch99不变。ADR0012仍Proposed（追加只读实现注记）。
- 限制：只审计显式路径列表，不目录递归/glob/签名/市场/真实宿主；只证明声明
  schema形状，不证明可信或可运行；无 UI/权限政策变更。全量（默认 env，未设
  SLH_* gates/server 路径；单次完整通过）：architecture99 文件0违规、
  `flutter analyze` 无问题、format191 文件0改；domain89、contracts2、adapters304、
  UI44、app70，总计 **509** 测试；Windows Release 构建成功（31.8s）。
  回滚：移除catalog/测试/文档/ADR注记即回 LH-252。本地提交（未 push/tag）：
  `8ef5af2` — `feat: add read-only capability manifest catalog audit`；详见
  [lh253 任务卡](tasks/lh253-capability-manifest-catalog.md#4-验证与提交)。
### 4.344 LH-254 manifest catalog 重复 id 拒绝（2026-12-21）
- C6只读目录边界：catalog 在 decode 后以 seenIds 拒绝不同文件相同 manifest.id
  （即使路径/内容不同），整调用 fail-closed，输出不含部分目录/raw；
  canonical/≤64KiB/strict decoder/duplicate file 等既有检查顺序保留；单文件
  audit无变化；无新依赖/权限/存储/prompt。
- 扩展现有 catalog test（计数不变：仍509/adapters304/UI44/app70、format191/
  arch99）：alpha-copy同id不同路径→isError含duplicate manifest id/无raw
  sentinel；定向该文件5/5通过，format/analyze无问题。限制：仅调用内重复id，
  不建立跨调用注册表；仍只读声明形状，不安装/启用/执行。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture99
  文件0违规、`flutter analyze` 无问题、format191 文件0改；domain89、contracts2、
  adapters304、UI44、app70，总计 **509** 测试；Windows Release 构建成功（26.6s）。
- 回滚：移除seenIds/新增断言/本记录即回 LH-253。本地提交（未 push/tag）：
  `d6a16f7` — `fix: reject duplicate manifest ids in capability catalog`；详见
  [lh254 任务卡](tasks/lh254-catalog-duplicate-id.md#3-验证与提交)。
### 4.345 LH-255 C6 受控插件宿主 ADR 草案（2026-12-21，仅 docs）
- 按 ADR0012 要求先立新 ADR 处理真实安装/启用/执行：新增
  `docs/decisions/0014-c6-controlled-plugin-host.md` 状态 **Proposed**。提议首版
  仅本地显式插件包、无市场/自动下载/更新；安装与 session级启用分离、默认关；
  代码/命令/工具逐次经现有审批broker真实surface；无后台/超时cancel/资源
  上限/隔离先证明；记录hash/来源/启停/卸载动作可回滚；未签名不称可信。
- 未决：用户是否接受范围、是否需要签名/来源白名单、允许能力（prompt/tool
  模板 vs 子进程/FFI/网络）与隔离实现/存储/许可证。未接受前不实现安装/
  启用/执行或新增依赖/权限；当前仅只读manifest审计可用。本轮无生产/测试/
  依赖改动，沿用LH-254全量通过基线509/format191/arch99，不重跑全量门。
  详见 [lh255 任务卡](tasks/lh255-c6-plugin-host-adr.md) 与 ADR0014。
### 4.346 LH-256 Trace 查看器真实桌面走查受阻（2026-12-21，仅 docs）
- 为验证 LH-251 app 接线，读取 computer-use 安全说明并 `cua.getCapabilities()`：
  Windows/session unlocked、accessibility+screenRecording true、
  `systemInput:false`。调用 `cua.getApp(Release exe path)` 请求访问自建
  "Super Light Harness" 时返回 `APP_ACCESS_TIMED_OUT`（应用访问审批等待超时、
  未授予权限）；按规则未重试、未用其它输入路线替代。
- 因此本轮未启动/操作真实桌面、未取得真实桌面截图；只保留 widget/app loader
  自动化证据，不将 widget 渲染说成真实桌面验证。等待用户许可后重试或由用户
  手动按同步骤走查；仍等待 ADR0014 确认，不执行插件。仅 docs，无生产/测试/
  依赖改动；沿用 LH-254 509/format191/arch99 基线，不重跑全量门。详见
  [lh256 受阻卡](tasks/lh256-trace-viewer-desktop-walkthrough-blocked.md)。
### 4.347 LH-257 ADR0014 首切片：会话内 staged capability 声明（2026-12-22）
- 用户回复“按你的建议走”接受 ADR0014 首版边界后：同 `capabilityManifestRead`
  门控新增 `capability_manifest_stage(path)` / `capability_manifest_staged({})`。
  _Workspace 会话内存 Map 仅暂存已 canonical/≤64KiB/strict UTF8/manifest decoder
  校验的声明，最多8个、重复 id 拒绝、新工具实例清空；stage 返回 session-only/
  NOT persistently installed/enabled/executed/sha256/persist=false/enabled=false/
  injected=false；staged 按 id 排序列 id@vN/kind/file/sha256，无 raw prompt/
  evidence/limitation；无 gate 不注入；无写盘/联网/新依赖/权限/启用/执行。
- 测试：默认gate断言补两新工具缺失；新+1 adapters test（adapters304→**305**、
  总509→**510**）验 stage/list/重复id/invalid不写入/新实例清空/无raw；
  定向该文件6/6通过，format/analyze无问题；format191/arch99不变。
  ADR0014 更新 Accepted（分片实现中）+实现注记；真实安装/启用/执行/隔离等仍待做。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture99
  文件0违规、`flutter analyze` 无问题、format191 文件0改；domain89、contracts2、
  adapters305、UI44、app70，总计 **510** 测试；Windows Release 构建成功（44.6s）。
- 回滚：移除stage/staged工具/状态/测试/文档/ADR注记即回
  LH-255/256（保留Accepted变更以外的只读基线）。本地提交（未 push/tag）：
  `0d60e86` — `feat: stage validated capability manifests for the session only`；
  详见 [lh257 任务卡](tasks/lh257-session-staged-capabilities.md)。
### 4.348 LH-258 ADR0014 第二切片：持久化 manifest 声明安装存储（2026-12-22）
- 新公共 `CapabilityManifestInstallStore(Directory root)`（slh_adapters.dart
  导出）：installFromWorkspace 仅接受workspace-relative非绝对路径，canonical
  workspace/file 防symlink越界，≤64KiB strictUTF8+decoder，校验后原字节复制到
  显式root；sha256(id).json命名，最多32份、重复id/目标存在拒绝、唯一temp
  flush+rename失败清理不覆盖；listInstalled仅读匹配文件名元数据，id哈希/
  decoder校验，损坏/篡改fail-closed。无模型工具/app/UI/CLI接线，无enable/
  execute/inject/network/新依赖/prompt；全部条目默认禁用声明副本。
- 新 adapters test文件+2 tests（adapters305→**307**、总510→**512**）：真实temp
  安装/源hash不变/字节相等/list元数据/重复id拒绝/../outside拒绝/非法/超64KiB
  拒绝/存储篡改list FormatException；定向2/2。限制：仅库 primitive，无卸载/
  rollback接口，无真实启用/隔离/执行/签名；sourceRelativePath仅install返回，
  list不含；仅Windows。全量（默认 env，未设 SLH_* gates/server 路径；单次
  完整通过）：architecture100 文件0违规、`flutter analyze` 无问题、format193
  文件0改；domain89、contracts2、adapters307、UI44、app70，总计 **512** 测试；
  Windows Release 构建成功（32.3s）。回滚：移除store/导出/测试/本卡/ADR追加/
  quality即回LH-257。本地提交（未 push/tag）：`25741a8` —
  `feat: add persistent declaration-only capability manifest store`；详见
  [lh258 任务卡](tasks/lh258-persistent-manifest-install-store.md#4-提交)。
### 4.349 LH-259 manifest 声明存储受控卸载（2026-12-22，仅小幅扩展）
- `CapabilityManifestInstallStore.uninstall(id)`：空id/缺失false；store非目录/
  目标非普通文件/超64KiB/strict decoder失败/id不匹配 fail-closed不删除；
  仅校验通过后删除本store的sha256(id).json副本并返回true；不删源文件/目录/
  其它文件，之后可重新安装。无新依赖/权限/模型工具/执行/启用/注入。
- 扩展既有 install store test（无新计数，仍512/adapters307/UI44/app70、
  format193/arch100）：已知id卸载true→列表空→源字节不变→再次false→可重复
  安装并列出；未知id false；既有boundary/tamper tests继续。限制：仍只库
  primitive，无app/UI/CLI接线、无备份/版本升级/真实启用/隔离；损坏记录不删；
  仅Windows。全量（默认 env，未设 SLH_* gates/server 路径）：首轮完整门中
  adapters 真实 UIA `desktop_scroll posts approved single up and down wheel
  notches` 出现一次 `Expected contains 'Wheel up 1'` 失败（其它包通过）；保留
  原失败、单测隔离重跑通过、默认完整全量门重跑单次通过：architecture100
  文件0违规、`flutter analyze` 无问题、format193 文件0改；domain89、contracts2、
  adapters307、UI44、app70，总计 **512** 测试；Windows Release 构建成功（4.6s）。
  回滚：移除uninstall/新增断言/本卡/ADR追加/quality即回LH-258。本地提交
  （未 push/tag）：`29e063b` — `feat: allow safe uninstall of an installed manifest declaration`；
  详见 [lh259 任务卡](tasks/lh259-manifest-store-uninstall.md#3-提交)。
### 4.350 LH-260 ADR0014 声明存储版本升级（2026-12-22）
- `CapabilityManifestInstallStore.upgradeFromWorkspace`：抽出共用
  `_readWorkspaceManifest` source校验；只升级已安装同id且新version严格更高的
  声明副本，未安装/降级拒绝且不改旧文件；新字节写唯一temp flush→旧target改名
  `.slh-old-*`备份→new temp rename→read-back sha256核对→成功后删备份；失败
  清理temp、删除新target并恢复旧备份，不吞原异常。install行为不变；仍仅声明
  禁用的库primitive，未接app/UI/CLI/模型工具；无启用/执行/注入/联网/新依赖。
- 扩既有store tests（无新计数，仍512/adapters307/UI44/app70、format193/
  arch100）：v2安装→重复id拒绝→uninstall/reinstall→v3 upgrade成功并list/字节
  校验、无 `.slh-*`残留→v2降级upgrade拒绝且v3不变；未知id upgrade拒绝；
  boundary/tamper保持。定向2/2通过；format/analyze无问题。限制：无签名/语义
  兼容验证，升级故障回滚分支未做故障注入/意外中断恢复测试，无并发锁/降级/
  崩溃恢复；未接线；仅Windows。全量（默认 env，未设 SLH_* gates/server 路径；
  单次完整通过）：architecture100 文件0违规、`flutter analyze` 无问题、format193
  文件0改；domain89、contracts2、adapters307、UI44、app70，总计 **512** 测试；
  Windows Release 构建成功（17.3s）。回滚：移除upgrade/重构source helper
  （或保留install原逻辑）/断言/本卡/ADR追加/quality即回LH-259。本地提交
  （未 push/tag）：`5150eeb` — `feat: add rollback-safe manifest declaration upgrades`；
  详见 [lh260 任务卡](tasks/lh260-manifest-store-upgrade.md#4-提交)。
### 4.351 LH-261 声明安装 store 的受控 CLI 入口（2026-12-22）
- 新 bin `slh_capabilities.dart`+app `capability_manifest_cli.dart`：显式
  `--store <dir>`（可前后，唯一非空否则64）+ list/install <workspace>
  <relative>/upgrade .../uninstall <id>；复用 store；list输出元数据摘要和
  enabled=false executed=false；成功/64用法/65 manifest拒绝/66文件或未安装；
  --help/--version（共享slhCliVersion）短路；仅元数据无raw，无默认store路径/
  联网/密钥读取/模型工具/执行/注入；仍禁用声明副本。
- 新 app test文件+2（app70→**72**、总512→**514**）：直接CLI全流程成功/
  源bytes不变/重复uninstall66/裸list无store64/bad manifest65无raw/version；
  真实bundled Dart子进程install/list成功无raw/源不变。定向2/2通过；format/
  analyze无问题。限制：仅声明管理CLI，无交互式确认/UI/模型工具/启用审批/
  隔离执行/默认store；无真实桌面TTY走查；仅Windows。全量（默认 env，未设
  SLH_* gates/server 路径；单次完整通过）：architecture101 文件0违规、
  `flutter analyze` 无问题、format196 文件0改；domain89、contracts2、adapters307、
  UI44、app72，总计 **514** 测试；Windows Release 构建成功（5.7s）。回滚：
  移除新bin/CLI/测试/本卡/ADR追加/quality即回LH-260。本地提交（未 push/tag）：
  `a0133f0` — `feat: add local capability declaration management CLI`；详见
  [lh261 任务卡](tasks/lh261-capability-manifest-cli.md#4-提交)。
### 4.352 LH-262 声明管理 CLI 的 list --json 输出（2026-12-22）
- `slh_capabilities --store <dir> --json list`（`--json`可任意顺序、仅list可用）
  输出单行 `schema:'slh.capabilities.v1'` + `declarations`（按id，各仅id/version/
  kind/sha256/stored_file_name/enabled:false/executed:false；无raw/绝对路径/
  密钥）；usage更新；其它命令带--json返回64。
- 扩既有CLI test（无新计数，仍514/app72/adapters307/UI44/domain89/contracts2、
  format196/arch101）：decode JSON校验schema/单条字段/无raw sentinel；
  `install ... --json`=64；升级卸载与子进程测试继续。定向该文件2/2通过；
  format/analyze无问题。限制：JSON仅list，无机器可读install/upgrade/uninstall；
  仍禁用声明CLI，无UI/模型工具/启用审批/隔离/执行；仅Windows。全量（默认 env，
  未设 SLH_* gates/server 路径；单次完整通过）：architecture101 文件0违规、
  `flutter analyze` 无问题、format196 文件0改；domain89、contracts2、adapters307、
  UI44、app72，总计 **514** 测试；Windows Release 构建成功（4.8s）。
  回滚：移除--json/JSON分支/断言/文档即回LH-261。本地提交（未 push/tag）：
  `de35bf4` — `feat: add machine-readable capability declaration list`；详见
  [lh262 任务卡](tasks/lh262-capability-cli-json.md#4-提交)。
### 4.353 LH-263 声明管理 CLI 全部命令的 --json 结果（2026-12-22）
- install/upgrade --json 输出 schema slh.capabilities.v1+operation+declaration
  （id/version/kind/sha256/stored_file_name/enabled=false/executed=false）；
  uninstall --json 输出 operation/id/removed=true；取消--json仅list限制；
  文本输出/错误stderr/退出码64/65/66保持；无raw/绝对路径/密钥/新依赖权限。
- 扩既有CLI直接test（无新计数，仍514/app72/adapters307/UI44/domain89/
  contracts2、format196/arch101）：解析安装/升级/卸载JSON并校验schema/
  operation/declaration字段/false标志/removed；listJSON/子进程测试继续。
  定向2/2通过；format/analyze无问题。限制：错误仍纯文本stderr、无机器可读错误；
  仍禁用声明CLI，无UI/模型工具/真实启用/审批/隔离/执行；仅Windows。全量（默认
  env，未设 SLH_* gates/server 路径；单次完整通过）：architecture101 文件0违规、
  `flutter analyze` 无问题、format196 文件0改；domain89、contracts2、adapters307、
  UI44、app72，总计 **514** 测试；Windows Release 构建成功（6.3s）。回滚：
  移除新JSON分支/断言/文档即回LH-262。本地提交（未 push/tag）：`2b27e3d` —
  `feat: return JSON results for all capability declarations commands`；详见
  [lh263 任务卡](tasks/lh263-capability-cli-json-all.md#4-提交)。
### 4.354 LH-264 设置对话框只读能力声明查看器（2026-12-22）
- UI新增 `capability_declaration_loader.dart`/`capability_declaration_dialog.dart`
  （导出slh_ui.dart）：Summary仅公开声明元数据、Loader provider默认null、
  Button/Dialog显式store路径→只读列出id/version/kind/sha256/stored_file_name/
  enabled=false/executed=false；空路径/loader错误安全不回声；无IO/安装/升级/
  卸载/启用/执行/上传；settings_dialog仅在loader非null显示入口。
- app新 `capability_declaration_loader.dart` 调 store.listInstalled映射UI摘要，
  main两个ProviderScope注入。新UI tests+3（隐藏/360宽成功metadata/空与错误
  无回显）与新app test+1（真实temp store→摘要/不存在空）通过；无新依赖/权限。
- 限制：只读列表，无UI写操作/启用/执行；无真实桌面截图/TTY走查；仅Windows。
  全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture104
  文件0违规、`flutter analyze` 无问题、format201 文件0改；domain89、contracts2、
  adapters307、UI47、app73，总计 **518** 测试；Windows Release 构建成功（48.6s）。
  回滚：移除UI loader/dialog/导出/settings挂载/app loader/main override/tests/
  文档即回LH-263。本地提交（未 push/tag）：`8a6819a` —
  `feat: show installed capability declarations read-only in settings`；详见
  [lh264 任务卡](tasks/lh264-capability-declaration-viewer-ui.md#4-提交)。
### 4.355 LH-265 只读能力声明设置入口接线测试（2026-12-22，仅 test）
- `settings_ui_test.dart` +1 widget test：真实 SlhApp 设置对话框在
  capabilityDeclarationLoaderProvider=null 时无 capability-viewer-button；
  相同 override 数量注入 fake loader 后按钮出现→打开只读对话框→输入显式store
  路径→loader收路径→声明行 settings.plugin.sample/v2/custom/sha abc123/
  enabled=false/executed=false显示且无异常。
- 仅 test，无生产/依赖/权限/存储变更；UI47→**48**、总518→**519**；
  format201/arch104不变。仍只读声明元数据，无真实桌面/TTY走查。全量（默认
  env，未设 SLH_* gates/server 路径）：首轮完整门中 adapters 真实 LSP 边界
  `waiting for LSP diagnostics is bounded by timeout` 失败（fake server stderr
  报 Dart VM Out of memory、closed output；其它包通过）；保留原失败、单测隔离
  重跑1/1通过、随后默认完整全量门重跑单次通过：architecture104 文件0违规、
  `flutter analyze` 无问题、format201 文件0改；domain89、contracts2、adapters307、
  UI48、app73，总计 **519** 测试；Windows Release 构建成功（6.3s）。未弱化
  断言。回滚：移除新增test/本记录即回LH-264。本地提交（未 push/tag）：`0770273` —
  `test: cover capability declaration settings entry wiring`；详见
  [lh265 任务卡](tasks/lh265-capability-settings-entry-test.md#3-提交)。
### 4.356 LH-266 审批会话启用租约（2026-12-22）
- 新 domain `capability_activation.dart`（导出slh_domain）：不可伪造私有构造
  `CapabilityActivationLease` + `CapabilityActivationGate`；仅session scope可
  经现有 `SlhInputApprovalBroker.request` 真实approved后创建内存租约；
  审批请求 toolName capability_activate，target id@v，actions显示声明/权限/
  scopes/budget并说明只创建租约、不执行/不授权/不注入；denied/cancel/no surface/
  disposed fail-closed；同id同version复用、异version需revoke；revoke/revokeAll/
  dispose旧租约失效。无store/UI/CLI wiring/IO/存储/执行/注入/新依赖。
- 新domain test +3（domain89→**92**、总519→**522**）：批准/请求字段/复用/异版
  拒绝/revoke/re-activate；无surface/denied/cancel/无session scope；pending期间
  dispose迟到批准无效。定向3/3、format/analyze无问题。限制：纯domain状态门，
  无真实启用宿主/注入/审批UI wiring/过期时间。
- 全量尝试（默认env，清除SLH_* gates/server路径）：architecture105文件0违规、
  `flutter analyze`无问题、format203文件0改；domain92、contracts2、UI48、app73
  通过，Windows Release成功（19.4s）；**adapters未全通过**：4个既有浏览器观察
  测试超时/失败（`browser observation clipping...`、`browser_snapshot...`、
  `browser_screenshot...`、`concurrent browser screenshots...`），原因为
  `Headless browser screenshot timed out after 20s` 或超时；隔离重跑该文件后
  concurrent test仍重复超时，检查无残留测试自有Chrome进程。未弱化任何断言，
  不把本轮新domain改动归因于该失败；**不更新文档基线为522**，保留LH-265
  已通过519基线，待环境恢复后重跑全量门。回滚：移除新
  domain文件/导出/测试/本卡/ADR追加/quality即回LH-265。本地提交（未 push/tag）：
  `aba1fc7` — `feat: add approval-gated in-memory capability activation leases`；
  详见 [lh266 任务卡](tasks/lh266-capability-activation-lease.md#4-提交)。
- 复测（LH-266 round73）：隔离并发 headless 截图 test 1s 1/1通过；随后默认 env
  完整全量门单次通过：architecture105 文件0违规、`flutter analyze` 无问题、
  format203 文件0改；domain92、contracts2、adapters307、UI48、app73，总计
  **522** 测试；Windows Release 构建成功（17.4s）。先前浏览器并发失败为环境/时序
  问题，未弱化任何断言；文档基线更新为522。
### 4.357 LH-267 slh_trace 只读时间线 --kind 筛选（2026-12-22）
- domain `renderTraceMetadataReplay` 新增可选 `onlyKinds:Set<TraceEventKind>?`：
  空set/与summaryOnly同用抛ArgumentError；默认null输出严格不变；摘要覆盖全部
  加载记录，仅timeline行按enum顺序筛选，新增timeline_filter/timeline_empty_filtered
  文案；截断只计匹配事件、总摘要仍全部；新增traceEventKindFromName六种。
- CLI新增 `--kind <comma kinds>`（仅一次、非空项、未知/缺值/与summary-only/json
  同用64），仅时间线筛选，不写/不重演/不调用模型。
- domain test +1、app test +1（domain92→**93**、app73→**74**、总522→**524**；
  format203/arch105不变）：筛选8样本只显indexes1,2,4,5、摘要仍8；无匹配显
  timeline_empty_filtered0 of6；CLI筛选4记录/zero match及非法64；定向domain
  8/8、app7/7通过；format/analyze无问题。限制：只筛时间线文本，不筛摘要/JSON/
  GUI；全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：
  architecture105 文件0违规、`flutter analyze` 无问题、format203 文件0改；
  domain93、contracts2、adapters307、UI48、app74，总计 **524** 测试；
  Windows Release 构建成功（28.1s）。回滚：移除onlyKinds/CLI解析/测试/文档即回
  LH-266。本地提交（未 push/tag）：`464bdaa` —
  `feat: filter trace replay timeline by recorded event kind`；详见
  [lh267 任务卡](tasks/lh267-trace-kind-filter.md#4-提交)。
### 4.358 LH-268 只读 trace UI 接入事件类型筛选（2026-12-22，仅 UI 接线）
- `TraceMetadataLoader` 增可选 `onlyKinds:Set<TraceEventKind>?`；Trace 查看器新增
  六种 FilterChip（key trace-filter-<snake_kind>）、多选/取消，改变清空旧结果，
  只读加载传选中集合或null；description注明只筛时间线，摘要仍全量。
- app `loadLocalTraceMetadataView` 增 onlyKinds 并传 `renderTraceMetadataReplay`，
  仍用原bounded reader；UI不IO/不写/不执行。
- 扩UI成功test捕获只读筛选集合、error签名；extend settings trace loader签名；
  extend app loader真trace `onlyKinds:{modelUsage}` summary2/timeline filter line+
  model_usage且不含model_request profile行（counts仍全）。定向UI6/6、app2/2通过；
  format/analyze无问题。计数不变仍524/format203/arch105。限制：只读UI筛选，无
  真实桌面截图/TTY；全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：
  architecture105 文件0违规、`flutter analyze` 无问题、format203 文件0改；
  domain93、contracts2、adapters307、UI48、app74，总计 **524** 测试；
  Windows Release 构建成功（29.5s）。回滚：移除onlyKinds UI签名/FilterChip/
  loader转发/断言/文档即回LH-267。本地提交（未 push/tag）：`7d4c281` —
  `feat: filter trace viewer timeline by event kind`；详见
  [lh268 任务卡](tasks/lh268-trace-ui-kind-filter.md#4-提交)。
### 4.359 LH-269 近期 C6/trace 状态文档同步（2026-12-22，仅 docs）
- 审计发现 README 功能条目停LH-251、AGENTS C6段停LH-257且仍说卸载/UI未实现、
  roadmap缺LH-262/263/266–268汇总、README基线日期旧；已同步近期只读catalog、
  staged manifest、声明安装/升级/卸载store、slh_capabilities CLI/JSON、只读
  settings声明UI、CapabilityActivationGate审批租约、trace --kind CLI/UI筛选，
  并明确真实C6安装/启用/执行/隔离/审批宿主仍未实现。
- 仅 docs；roadmap保持CRLF最小基线标签LH-268；无生产/测试/依赖改动；沿用
  LH-268全量524/format203/arch105，不重跑全量门。详见
  [lh269 文档同步卡](tasks/lh269-status-docs-c6-trace-sync.md)；本地提交
  （未 push/tag）：`52b0ea5` — `docs: sync recent C6 and trace status summaries`。
### 4.360 LH-270 激活租约 session/task scope（2026-12-22）
- `CapabilityActivationLease.scope` + `activate(scope:)`（默认session）：scope须在
  manifest allowedScopes且仅session/task；global/profile或未允许scope不调用审批
  handler返回null；审批actions按scope写for this session/task only/in-memory
  session/task lease；同id同version同scope复用，异version/scope null需先revoke；
  revoke/dispose等既有fail-closed保持。仍纯domain状态gate，无执行/注入/IO/存储/
  新依赖/权限/wiring。
- 扩 `capability_activation_test.dart` +1 test（domain93→**94**、总524→**525**）：
  global0调用、task获批scope=task+actions、同id session再请求null(calls仍1)、
  revoke后session获批(calls2)。定向4/4通过；format/analyze无问题。限制：
  domain only，scope互斥，无过期/持久化/真实宿主/UI；全量（默认 env，未设
  SLH_* gates/server 路径；单次完整通过）：architecture105 文件0违规、
  `flutter analyze` 无问题、format203 文件0改；domain94、contracts2、adapters307、
  UI48、app74，总计 **525** 测试；Windows Release 构建成功（27.6s）。回滚：
  移除scope字段/参数/分支/测试/文档即回LH-269。本地提交（未 push/tag）：`04f98f5` —
  `feat: support task-scoped approval-gated capability leases`；详见
  [lh270 任务卡](tasks/lh270-capability-activation-task-scope.md#4-提交)。
### 4.361 LH-271 能力激活重叠审批/revokeAll 回归（2026-12-22，仅 test）
- `capability_activation_test.dart` +1（domain94→**95**、总525→**526**）：fake
  handler用Completer挂起首个activation.sample；第二个不同id activation.other的
  activate在首个审批完成前返回null且handler只收到首target（broker单活动
  approval_in_progress）；首个批准后仅其租约active；revokeAll后isActive=false。
  helper加可选id。仅test，无生产/依赖/权限/存储/执行/注入变化；format203/
  arch105不变。限制：单gate单broker重叠边界，无UI/CLI surface/宿主/过期；
  全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture105
  文件0违规、`flutter analyze` 无问题、format203 文件0改；domain95、contracts2、
  adapters307、UI48、app74，总计 **526** 测试；Windows Release构建成功（6.8s）。
  回滚：移除新增test/本记录即回LH-270。本地提交（未 push/tag）：`3be7fe2` —
  `test: cover overlapping capability approvals and revokeAll`；详见
  [lh271 任务卡](tasks/lh271-activation-overlap-test.md#3-提交)。
### 4.362 LH-272 已安装声明可信读取 API（2026-12-22）
- `CapabilityManifestInstallStore.readInstalledManifest(id)`新增：空id/缺store→
  null；非目录/非普通文件（含链接）/超64KiB/strict decode失败/id与记录名不匹配
  →FormatException；成功返回重新校验的 `CapabilityManifest?` 供受信host；只读、
  无启用/注入/执行/写workspace/模型工具。
- 扩既有store tests（无新计数，仍526/adapters307/format203/arch105）：缺失/未知
  null、安装后返回v2权限与RAW prompt fragment内容（库层受信）、卸载后null、升级
  后v3、tamper抛FormatException。定向2/2通过；format/analyze无问题。限制：
  仅库primitive读取，无host wiring/权限执行/隔离；全量（默认env，未设SLH_*
  gates/server路径；单次完整通过）：architecture105 文件0违规、`flutter analyze`
  无问题、format203 文件0改；domain95、contracts2、adapters307、UI48、app74，
  总计 **526** 测试；Windows Release构建成功（46.9s）。回滚：移除
  readInstalledManifest方法/断言/文档即回LH-271。本地提交（未 push/tag）：`8c0bdb6` —
  `feat: read validated installed capability manifest content`；详见
  [lh272 任务卡](tasks/lh272-read-installed-manifest.md#4-提交)。
### 4.363 LH-273 已安装声明→审批激活租约服务（2026-12-22）
- adapters 新 `InstalledCapabilityActivationService({store,gate})`/导出slh_adapters：
  `activateInstalled(id,{scope,cancel})` 只调用 store.readInstalledManifest
  取得校验manifest再交 `CapabilityActivationGate.activate`；缺失id/未允许scope
  返回null且不调用审批；tamper/格式错误传播FormatException且审批调用0；
  session/task租约由既有gate决定。仍无执行/注入/IO写/存储格式/权限/UI/CLI/app
  wiring/模型工具/新依赖。
- 新adapters test +2（adapters307→**309**、总526→**528**）：真实安装store→
  未知id null、session-only manifest task scope null且calls0、session批准
  request target id@v2/actions含read:fixture/in-memory session lease/源字节不变；
  tampered记录throws FormatException且calls0。定向2/2通过；format/analyze无
  问题。限制：仅库服务，无真实host执行/注入/过期/UI wiring；全量（默认env，
  未设SLH_* gates/server路径；单次完整通过）：architecture106文件0违规、
  `flutter analyze`无问题、format205文件0改；domain95、contracts2、adapters309、
  UI48、app74，总计 **528** 测试；Windows Release构建成功（47.6s）。回滚：
  移除service/导出/test/文档即回LH-272。本地提交（未 push/tag）：`5f32850` —
  `feat: activate verified installed declarations through approval gate`；详见
  [lh273 任务卡](tasks/lh273-installed-activation-service.md#4-提交)。
### 4.364 LH-274 roadmap 同步 C6 声明读取→审批租约链（2026-12-22，仅 docs）
- `docs/roadmap.md` C6 段补 LH-266–273 摘要：CapabilityActivationGate/Lease
  审批、session/task scope、重叠审批回归、store.readInstalledManifest可信读取、
  InstalledCapabilityActivationService 只激活校验安装声明；明确仍无真实 host
  wiring/注入/权限执行/沙箱；不改生产/测试/基线（仍528/format205/arch106）。
- 仅docs，保持roadmap CRLF最小diff；未重跑全量门；详见
  [lh274 任务卡](tasks/lh274-roadmap-c6-activation-sync.md#3-提交)；本地提交（未 push/tag）：
  `4576514` — `docs: sync C6 approval and verified read milestone in roadmap`。
### 4.365 LH-275 已安装激活服务租约复用/撤销回归（2026-12-22，仅 test）
- `capability_manifest_activation_service_test.dart` 成功用例扩展（无新计数，仍
  adapters309/总528）：首次获批后同version再次activate返回identical原租约、
  requests仍1；gate.revoke后旧租约isActive=false；再次activate返回新租约（非
  identical）isActive=true、requests2。定向2/2通过；format/analyze无问题。
- 仅test，无生产/依赖/权限/存储变化；format205/arch106不变。限制：无真实host
  wiring/执行/注入/过期；全量（默认env，未设SLH_* gates/server路径；单次完整
  通过）：architecture106文件0违规、`flutter analyze`无问题、format205文件0改；
  domain95、contracts2、adapters309、UI48、app74，总计 **528** 测试；Windows
  Release构建成功（24.0s）。回滚：移除新增断言/本记录即回LH-274。
  本地提交（未 push/tag）：`797f4dd` —
  `test: cover installed activation lease reuse and revocation`；详见
  [lh275 任务卡](tasks/lh275-activation-service-lifecycle-test.md#3-提交)。
### 4.366 LH-276 C6 真实宿主前用户决策门（2026-12-22，docs/阻塞）
- ADR0014 首版边界已接受，但真实宿主仍需用户确认：插件能力（声明型仅 prompt/tool
  或子进程/FFI/网络）、隔离实现/失败清理、签名/来源认证、持久化/备份/隐私与
  Windows 实测验收。无此确认不继续真实执行/prompt/tool注入/host wiring；
  现有禁用声明/纯domain租约/可信读取/审批服务切片保留。
- 仅 docs；基线沿用 LH-275 **528** tests/format205/arch106；阻塞恢复条件与待决策
  问题记录于 [lh276 决策门](tasks/lh276-c6-user-decision-gate.md)；本地提交
  （未 push/tag）：`9361c02` — `docs: record C6 real host user decision gate`。
### 4.367 LH-277 已激活声明的只读 prompt 贡献计划（2026-12-22）
- 用户确认最小边界：仅声明型 prompt/tool 模板贡献，不允许代码/子进程/FFI/原生DLL/
  网络/后台常驻；逐次审批/预算/默认关/不自动执行；未新增签名门槛，沿用本地未验证
  标记与现有持久化/隐私边界。
- adapters 新 `InstalledCapabilityPromptPlan` 与
  `InstalledCapabilityActivationService.planPromptContributionForLease`：先校验
  gate当前active且id一致；重新store.readInstalledManifest取校验manifest；
  要求id/version等于lease且allowedScopes含lease.scope；返回unmodifiable
  promptFragments与声明token累计（不称精确tokenizer），超过maxPromptTokens→null；
  篡改FormatException传播。仅计划数据，无prompt/tool注入/模型请求/IO写/UI/CLI。
- 扩adapters test +1（adapters309→**310**、总528→**529**）：有效计划fields/
  cost8；错id/撤销null；升级v3后旧v2租约null、revoke重新批v3计划；tamper抛错。
  定向3/3、format/analyze无问题。限制：仅prompt fragment计划（无tool template
  schema/宿主wiring）；全量（默认env，未设SLH_* gates/server路径；单次完整通过）：
  architecture106文件0违规、`flutter analyze`无问题、format205文件0改；domain95、
  contracts2、adapters310、UI48、app74，总计 **529** 测试；Windows Release构建
  成功（17.7s）。回滚：移除plan类/方法/测试/文档即回
  LH-276；本地提交（未 push/tag）：`f17ce1c` —
  `feat: plan bounded prompt contributions for active declarations`；详见
  [lh277 任务卡](tasks/lh277-declaration-prompt-plan.md#5-提交)。
### 4.368 LH-278 有界能力贡献动态文本渲染（2026-12-22）
- adapters新 `renderCapabilityPromptContribution(plan,{maxChars=12000})`：
  plan null/空fragments→''；头部标session-approved local declaration/untrusted
  content/not system policy+id@vN/scope/声明token；每fragment id@vN/token_cost/
  content；maxChars范围1..12000否则ArgumentError；渲染超限→''（fail-closed
  不截半段）；无IO/执行/网络/模型请求/assembler/tool注入。
- 扩既有service test（无新计数，仍adapters310、总529）：有效渲染字段/RAW内容/
  untrusted标记、null空、maxChars不足空、0抛ArgumentError；定向3/3通过；
  format/analyze无问题。限制：仅格式化helper，无真实host wiring/tool template；
  全量（默认env，未设SLH_* gates/server路径；单次完整通过）：architecture106
  文件0违规、`flutter analyze`无问题、format205文件0改；domain95、contracts2、
  adapters310、UI48、app74，总计 **529** 测试；Windows Release构建成功（17.1s）。
  回滚：移除renderer/常量/断言/文档即回LH-277。本地提交（未 push/tag）：`ff78770` —
  `feat: render bounded optional capability contribution context`；详见
  [lh278 任务卡](tasks/lh278-capability-contribution-render.md#4-提交)。
### 4.369 LH-279 已批准能力动态上下文读取器（2026-12-22）
- adapters新 `CapabilityPromptContext({service,leases})`：leases unmodifiable
  map；`render()`空→''，按id排序逐项planPromptContributionForLease（gate/store
  重验）并渲染，撤销/失效/超限单项跳过，合并总长>12000→''整体，全无active→''，
  tamper FormatException传播；仅dynamic-context provider，未改assembler/模型请求/
  CLI/app wiring/执行/窗口。
- 扩既有service test（无新计数，仍adapters310/总529）：context.render()等有效
  plan文本、空leases空、revoke后空。定向3/3通过；format/analyze无问题。限制：
  仅库provider，无真实模型请求证据/桌面走查；全量（默认env，未设SLH_* gates/
  server路径；单次完整通过）：architecture106文件0违规、`flutter analyze`无问题、
  format205文件0改；domain95、contracts2、adapters310、UI48、app74，总计 **529**
  测试；Windows Release构建成功（16.7s）。回滚：移除class/
  测试/文档即回LH-278。本地提交（未 push/tag）：`8434cd8` —
  `feat: compose validated capability dynamic context provider`；详见
  [lh279 任务卡](tasks/lh279-capability-prompt-context.md#4-提交)。
### 4.370 LH-280 CLI 能力声明终端审批 helper（2026-12-22）
- app新 `cli_capability_activation.dart` 的 `activateCliCapabilityPromptContext`：
  显式store路径+1..8唯一id+必须交互终端；独立broker/gate/service，装现有
  promptCliInputApproval handler（y/yes/批准/同意），逐id activateInstalled；
  任一denial/EOF/缺失/未允许scope→null+提示不返回部分context；成功后返回
  CapabilityPromptContext，finally clearHandler/dispose broker；无执行/网络/
  工具/模型请求/存储写。
- 新app test +2（app74→**76**、总529→**531**）：真实temp store→yes获批
  context.render含id@v2/RAW内容/writes含capability_activate/id@v2/in-memory
  session lease/源字节不变；no返回null+提示；缺失id不读终端；无终端/空ids/
  重复ids抛FormatException。定向2/2通过；format/analyze无问题。限制：尚未接
  slh_chat flags/dynamicContextProvider/模型请求；全量（默认env，未设SLH_* gates/
  server路径；单次完整通过）：architecture107文件0违规、`flutter analyze`无问题、
  format207文件0改；domain95、contracts2、adapters310、UI48、app76，总计 **531**
  测试；Windows Release构建成功（4.4s）。回滚：移除
  helper/test/文档即回LH-279。本地提交（未 push/tag）：`6d61b54` —
  `feat: add CLI terminal approval helper for capability declarations`；详见
  [lh280 任务卡](tasks/lh280-cli-capability-approval-helper.md#4-提交)。
### 4.371 LH-281 slh_chat 能力声明 flags 与动态上下文接线（2026-12-22）
- `slh_chat.dart` 新 `--capability-store`/可重复`--capability-id`（同用、1..8）；
  在gateway/网络前 `activateCliCapabilityPromptContext`要求交互终端逐id审批，
  denied/Format/FileSystem/无终端→stderr提示退出64；成功后
  `composeCliDynamicContextProviders`把workingSet与CapabilityPromptContext.render
  按空行连接给HarnessPromptAssembler.dynamicContextProvider；默认无flags旧行为。
  仅声明型prompt片段，无执行/工具注入/子进程/FFI/网络。
- 扩app test +1（app76→**77**、总531→**532**）：bundled Dart子进程验证仅id/
  仅store/空store退64 stdout空；workspace+store+fake loopback model但无交互终端
  的单条prompt模式退64于“需要交互终端批准”；既有helper测试验证compose组合/
  仅cap/两者空null。定向3/3通过；format/analyze无问题。限制：无真实交互终端/
  Windows桌面模型请求走查；全量（默认env，未设SLH_* gates/server路径；单次完整
  通过）：architecture107文件0违规、`flutter analyze`无问题、format207文件0改；
  domain95、contracts2、adapters310、UI48、app77，总计 **532** 测试；Windows
  Release构建成功（7.4s）。回滚：移除flags/接线/测试/文档即回
  LH-280。本地提交（未 push/tag）：`bed904b` —
  `feat: wire approved capability context into CLI dynamic prompt`；详见
  [lh281 任务卡](tasks/lh281-cli-capability-flags-wiring.md#4-提交)。
### 4.372 LH-282 审批能力动态上下文进入 prompt 组装回归（2026-12-22，仅 test）
- 扩app `cli_capability_activation_test.dart` 成功用例（无新计数，仍app77/总532）：
  获批context+compose创建真实HarnessPromptAssembler(stableInstructions
  STABLE_PREFIX_SENTINEL,dynamicContextProvider:combined)；assemble后stablePrefix
  exact sentinel，dynamicContext含WS_CONTEXT/RAW_PROMPT_SENTINEL/session-approved
  local declaration，systemPrompt以stable前缀+空行开始。仅test，无生产/执行/
  网络变化；format207/arch107不变。限制：真实assembler输出验证，不是真实终端
  模型HTTP请求/桌面走查；全量（默认env，未设SLH_* gates/server路径；单次完整
  通过）：architecture107文件0违规、`flutter analyze`无问题、format207文件0改；
  domain95、contracts2、adapters310、UI48、app77，总计 **532** 测试；Windows
  Release构建成功（7.2s）。回滚：移除新增断言/记录即回LH-281。
  本地提交（未 push/tag）：`746fb49` —
  `test: verify approved capability context in assembled prompt`；详见
  [lh282 任务卡](tasks/lh282-assembled-capability-context-test.md#3-提交)。
### 4.373 LH-283 已批准能力动态上下文进入真实 loopback 请求回归（2026-12-22，仅 test）
- 扩app `cli_capability_activation_test.dart` +1（app77→**78**、总532→**533**）：
  helper以fake readLine yes批准真实store manifest→compose WS_CONTEXT→真实
  HarnessPromptAssembler(stable STABLE_PREFIX_SENTINEL)→真实
  OpenAiResponsesGateway(baseUrl本机loopback)→HttpServer捕获1请求，SSE返回
  capability-ok；断言instructions startsWith stable sentinel且含WS_CONTEXT/
  RAW_PROMPT_SENTINEL/session-approved local declaration，input含hello
  capability，无enabled=true。
- 仅test，无生产/依赖/存储/权限变化；无真实交互终端/外网/工具执行；format207/
  arch107不变。限制：测试内fake readLine+真实gateway loopback，不是终端子进程
  完整模型E2E；全量（默认env，未设SLH_* gates/server路径；单次完整通过）：
  architecture107文件0违规、`flutter analyze`无问题、format207文件0改；domain95、
  contracts2、adapters310、UI48、app78，总计 **533** 测试；Windows Release构建
  成功（7.8s）。回滚：移除新增test/本记录即回LH-282。本地提交（未 push/tag）：
  `d750182` — `test: verify approved capability context in loopback model request`；详见
  [lh283 任务卡](tasks/lh283-capability-loopback-request-test.md#3-提交)。
### 4.374 LH-284 roadmap 同步 LH-277–283 声明型模板与 CLI 接线（2026-12-22，仅 docs）
- `docs/roadmap.md` C6 段补用户确认的仅声明型模板边界、LH-277计划/278渲染/
  279context/280终端approval/281 flags wiring/282 assembler/283 loopback证据及
  限制（无真实交互终端子进程E2E/桌面走查/tool模板/执行/沙箱）；更新C6末尾
  “尚无真实插件安装”为已有声明store/声明型prompt动态上下文但无真实可执行宿主。
- 仅docs，保持CRLF最小diff；不重跑全量门，基线仍533/format207/arch107；详见
  [lh284 任务卡](tasks/lh284-roadmap-cli-capability-milestone.md#3-提交)；本地提交
  （未 push/tag）：`a9d341f` — `docs: sync declared-template capability CLI milestone in roadmap`。
### 4.375 LH-285 CLI 动态上下文失效 fail-closed 守卫（2026-12-22）
- `slh_chat.dart` `_ChatSession.ask` 在assembler.assemble周围新增FormatException
  捕获：动态上下文无效/已变更→stderr `[上下文错误] ...未发送模型请求。`并
  return false，发生在cancel/审批/gateway前，不泄露异常原文。
- 扩助手测试（无新计数，仍app78/总533）：获批context+combined后篡改store记录，
  context.render与combined均throwsFormatException，证明失效不会返回旧/部分能力
  文本。定向该文件4/4通过；format/analyze无问题。限制：私有_ChatSession守卫由
  analyze/编译及既有loopback路径覆盖，无子进程序中途篡改自动用例；全量待本轮
  完成。回滚：移除新增catch/断言/文档即回LH-284。全量（默认env，未设SLH_*
  gates/server路径；单次完整通过）：architecture107文件0违规、`flutter analyze`
  无问题、format207文件0改；domain95、contracts2、adapters310、UI48、app78，
  总计 **533** 测试；Windows Release构建成功（6.1s）。本地提交（未 push/tag）：
  `0b17010` — `fix: fail closed when capability dynamic context becomes invalid`；详见
  [lh285 任务卡](tasks/lh285-dynamic-context-error-guard.md#3-提交)。
### 4.376 LH-286 能力声明审批专用文案（2026-12-22）
- `promptCliInputApproval` 新增可选heading/note/promptLine（默认逐字不变）；
  能力helper传专用`能力声明启用审批`/“以上声明尚未启用，也不会自动执行插件代码；
  批准只创建本次会话的内存租约，拒绝/EOF不会启用。”/`同意启用本次声明`；
  y/yes/批准/同意判定与拒绝/EOF/cancel保持；仍仅声明型内存租约。
- 扩capability helper成功断言writes含专用标题/不执行提示/确认语（无新计数，仍
  app78/总533）；定向cli_input_approval 2 + capability 4均通过；format/analyze
  无问题。限制：仅文案，无真实交互终端子进程E2E/桌面走查；全量（默认env，未设
  SLH_* gates/server路径；单次完整通过）：architecture107文件0违规、`flutter
  analyze`无问题、format207文件0改；domain95、contracts2、adapters310、UI48、
  app78，总计 **533** 测试；Windows Release构建成功（4.8s）。
  回滚：移除可选参数/专用文案/断言/文档即回LH-285。本地提交（未 push/tag）：
  `e48609f` — `fix: clarify capability declaration approval terminal copy`；详见
  [lh286 任务卡](tasks/lh286-capability-approval-copy.md#4-提交)。
### 4.377 LH-287 多能力声明逐 id 审批/无部分 context 回归（2026-12-22，仅 test）
- 扩app `cli_capability_activation_test.dart` +1（app78→**79**、总533→**534**）：
  真实store安装alpha/beta两manifest；`ids:['beta','alpha']`+readLine `y,y`→
  context.render含两id@v2且“能力声明启用审批”标题writes恰2次；再以`y,n`→
  activate返回null且writes含“未获批准或不可启用”，不产生部分context。
- 仅test，无生产/依赖/权限/存储/执行/网络变化；format207/arch107不变。限制：
  无真实交互终端子进程/结合模型请求多id/桌面走查；全量（默认env，未设SLH_*
  gates/server路径；单次完整通过）：architecture107文件0违规、`flutter analyze`
  无问题、format207文件0改；domain95、contracts2、adapters310、UI48、app79，
  总计 **534** 测试；Windows Release构建成功（4.5s）。回滚：移除
  新增test/本记录即回LH-286。本地提交（未 push/tag）：`a6340a6` —
  `test: cover multiple capability approvals without partial context`；详见
  [lh287 任务卡](tasks/lh287-multi-capability-approval-test.md#3-提交)。
### 4.378 LH-288 关闭能力路径的 loopback 请求零残留回归（2026-12-22，仅 test）
- 扩app loopback成功test（无新计数，仍app79/总534）：同真实OpenAiResponsesGateway
  再发仅WS_ONLY_SENTINEL/无capability provider请求，解析SSE得到capability-ok，
  bodies2；第二轮instructions以STABLE_PREFIX_SENTINEL开头/含WS_ONLY_SENTINEL、
  不含capability贡献标记/RAW_PROMPT_SENTINEL/session-approved local declaration；
  验证关闭能力不残留注入。
- 仅test，无生产/依赖/存储/执行变化；format207/arch107不变。限制：真实loopback
  gateway但测试内fake终端/assembler，现有winpty不提供可用伪终端控制，不宣称真实
  交互终端子进程E2E/桌面走查；全量（默认env，未设SLH_* gates/server路径；单次
  完整通过）：architecture107文件0违规、`flutter analyze`无问题、format207文件
  0改；domain95、contracts2、adapters310、UI48、app79，总计 **534** 测试；
  Windows Release构建成功（4.5s）。回滚：移除新增断言/记录即回LH-287。
  本地提交（未 push/tag）：`c22d349` —
  `test: verify disabled capability path leaves no contribution in request`；详见
  [lh288 任务卡](tasks/lh288-disabled-capability-request-test.md#3-提交)。
### 4.379 LH-289 撤销后下一轮组装动态区移除能力贡献回归（2026-12-22，仅 test）
- 扩app loopback成功test（无新计数，仍app79/总534）：批准并组装后
  context.service.gate.revoke('cli.capability.alpha')→context.render空、
  combined()仅WS_CONTEXT_SENTINEL、再assemble stablePrefix不变/dynamicContext
  含WS_CONTEXT不含RAW_PROMPT_SENTINEL或session-approved local declaration；
  证明撤销即时移出下次组装。
- 仅test，无生产/依赖/权限/存储/执行/网络变化；format207/arch107不变。限制：
  组装层回归非真实终端/模型HTTP全链路；无桌面走查；全量（默认env，未设SLH_*
  gates/server路径；单次完整通过）：architecture107文件0违规、`flutter analyze`
  无问题、format207文件0改；domain95、contracts2、adapters310、UI48、app79，
  总计 **534** 测试；Windows Release构建成功（4.3s）。回滚：移除
  新增断言/本记录即回LH-288。本地提交（未 push/tag）：`8971903` —
  `test: cover capability revocation in next assembled prompt`；详见
  [lh289 任务卡](tasks/lh289-capability-revoke-assembly-test.md#3-提交)。
### 4.380 LH-290 声明型 prompt 路径完成后的 tool 模板决策门（2026-12-22，docs/阻塞）
- 用户确认边界内prompt片段路径LH-277–289已闭环并全量**534**测试/format207/
  arch107通过；无tool模板schema/安全执行桥，注入不可执行工具会误导模型，真实
  tool执行需用户另定权限/隔离/审批/失败清理，当前授权排除了插件代码/子进程/
  FFI/网络，不能自行实现。建议C6于此收束或另行授权新ADR范围；详见
  [lh290 决策门](tasks/lh290-tool-template-decision-gate.md)；本地提交（未 push/tag）：
  `baf6a6d` — `docs: record tool template decision gate after prompt path completion`。
### 4.381 LH-291 v1 内部候选版收尾闭路设计（2026-12-22，docs）
- 新增 [v1-closure-loop.md](v1-closure-loop.md)：v1=Windows-first 内部候选版
  （Internal RC），冻结已有C1–C5+C6声明型prompt片段能力；不含tool模板/代码执行/
  跨平台/发布工程。闭路G0范围冻结→G1同一HEAD全量门（534/format207/arch107）→
  G2 CLI/制品哈希/loopback冒烟→G3用户10分钟桌面手动冒烟（Computer Use此前超时）
  →G4 P0/P1最多2轮小修→G5验收记录+本地commit停止；P2/P3仅入已知限制/backlog。
- 仅docs设计，不改生产/测试/基线；未重跑全量门。范围/手动冒烟是否接受/仅本地
  commit不push-tag等待用户确认；详见 [LH-291 任务卡](tasks/lh291-v1-closure-loop-design.md)
  与[收尾闭路](v1-closure-loop.md)；本地提交（未 push/tag）：`f968f86` —
  `docs: define v1 internal release candidate closure loop`。
### 4.382 v1 RC G0/G1/G2 执行证据（2026-12-22 Round 97）
- G0：冻结起始HEAD `e87cc85`，写入验收记录与 README/AGENTS/roadmap v1 RC状态；
  范围冻结（C1–C5+C6声明型prompt片段），不新增功能。
- G1（本轮真实全量门通过）：architecture107文件0违规、analyze无问题、format207
  文件0改、domain95/contracts2/adapters310/UI48/app79=**534**测试、Windows Release
  6.5s成功；adapters单包耗时5:47但全通过。
- G2（通过）：`slh_chat --version`=0.1.0+1；`--list-profiles --json` schema
  slh.cli.model_profiles.v1 两profile可解析；临时store `slh_capabilities` install/
  list JSON（enabled=false/executed=false）/uninstall removed=true/空列表且源hash
  不变；真实loopback capability request test 1/1重跑通过；Release exe SHA256
  `db30a872...f5356`，Release目录21文件树SHA256 `75c116f1...2975`。
- G3真实桌面手动冒烟仍待用户（Computer Use之前超时）；G4/G5未开始，不宣称v1 RC
  完成。差距：非对外完整产品（无安装器/签名/图标/发布渠道/全平台；无tool模板/
  执行；无真实交互终端子进程E2E；未人工UI走查）；详见
  [v1.0-rc-acceptance.md](releases/v1.0-rc-acceptance.md)。
### 4.383 v1 RC 发布说明草稿（2026-12-22 Round 98，docs）
- 新增 [v1.0-rc-notes.md](releases/v1.0-rc-notes.md)（DRAFT）：范围/运行方式/
  G1-G2证据与hash/G3待人工/已知限制/回滚；未宣称完成或可发布。
- 仅docs；无生产/测试/依赖/基线变化；未重跑全量门（沿用Round97真实G1通过）。
### 4.384 v1 RC G3–G5 最终验收完成（2026-12-22）
- G3 PASS（用户真实 Windows 10 19045 桌面操作）：G2配置好的 Release app 选中
  local-qwen4-35b-a3b-strata，发送`Reply with OK only`→助手`OK`，界面已回复/1轮/
  Strata·Responses/qwen4；provider-reported in38/out19/1.1s/17.3tok/s；用户截图
  SHA256 fd836e7d...8dc1。API key由用户填在DPAPI；endpoint仅本机settings，不入库。
- G4 PASS：无P0/P1，无需代码修复/P2P3入已知限制。G5 PASS（代码HEAD afae422）：
  architecture107文件0违规、analyze无问题、format207文件0改、domain95/contracts2/
  adapters310/UI48/app79=**534**测试、Windows Release 6.8s成功。G5后仅docs-only
  验收/发布说明/状态更新；不push/tag。v1=Windows-first Internal RC（非完整对外产品）。
### 4.385 LH-292 可用 v1 工作区/会话持久化第一切片（2026-12-22，用户反馈驱动）
- 用户试用指出：只有单个工作区路径、会话只在内存，不能算可用第一版。文档状态改回
  “v1 可用性修复中”；新目标补齐工作区打开/切换/最近列表 + 会话保存/恢复/列表/
  新建/切换/删除。
- 新 ChatSessionStore/JSON版本1模型（不含密钥/图片/usage/耗时）；ChatController
  异步恢复active会话、new/open/delete、send结束保存、从completed history继续请求；
  FileChatSessionStore按workspace root原子写 `%LOCALAPPDATA%\slh_app\chat_sessions.json`；
  main注入；recentWorkspaces后端保存；WorkspaceSwitcherDialog输入路径/最近列表；
  SessionPane真实会话列表/删除/加载错误提示。store=null保持旧内存行为。
- 新测试6（UI4/app2）覆盖模型roundtrip、重启重建恢复并继续prompt、new/switch/delete
  与workspace隔离、Widget会话列表/工作区切换、文件存储跨实例与损坏不覆盖、最近
  工作区排序/重启。本轮全量：architecture110文件0违规、analyze无问题、format213
  文件0改、domain95/contracts2/adapters310/UI52/app81=**540**测试、Windows Release
  45.1s成功。限制：无原生目录选择器/删除确认、图片/usage/耗时未持久化、真实桌面
  重启/切换验收待做；未push/tag。详见
  [LH-292 任务卡](tasks/lh292-usable-v1-workspaces-sessions.md)；实现提交
  （未 push/tag）：`e37379a` — `feat: persist chat sessions and switch remembered workspaces`。
### 4.386 LH-293 可用 v1 工作区/会话闭环验证（2026-12-22）
- 修复无workspace仍回退内存：store注入即持久化，空workspaceRoot=纯聊天独立桶；
  新增回归。输入区上方加入当前工作区/切换入口与只读分析/允许编辑+bash权限下拉
  （复用saveCodeToolSettings）；widget补新会话/删除会话真实点击断言。
- 真实Windows/CUA验收：重建后纯聊天自动写chat_sessions.json，种子会话
  `重启恢复验证`(SESSION_SMOKE_SEED→种子回复)重启后UI恢复；切到D:\GitHub\slh重启
  显示独立新会话不串历史；通过真实对话框关闭工作区恢复纯聊天、点最近工作区slh
  切回。键盘输入仍因FOREGROUND_DENIED不可用，种子由文件写入，发送保存链路由
  controller/file-store测试覆盖；无原生目录选择器/删除确认，图片/usage等不持久化。
- 最终全量门ALL_PASS：arch110文件0违规、analyze无问题、format213文件0改、domain95/
  contracts2/adapters310/UI53/app81=**541**测试、Windows Release8.8s成功。
  之前一次arch是VirtualAlloc环境瞬时失败，重跑arch+最终整单全绿。未push/tag；
  本地提交：`458c920` — `fix: persist pure-chat sessions and add composer workspace controls`。
### 4.387 LH-294 工作流 Skill/Prompt 插件首片（2026-12-22）
- 新UI模型/provider + app loader：`%LOCALAPPDATA%\slh_app\plugins\skills\*.json`
  `slh.skill.v1`严格schema/长度/大小/数量，坏文件跳过且不回显原文；main注入。
  输入区插件菜单显示数量/名称/描述/技能目录；选择仅把prompt可见写入输入框，不自动
  发送、不执行代码。
- 新loader测试2 + widget测试扩展（插入后gateway无请求）；真实Windows/CUA新构建
  显示“插件1”菜单，选中“只读代码审查”后输入框出现完整prompt/发送启用/未请求。
- 全量门ALL_PASS：arch112文件0违规、analyze无问题、format216文件0改、domain95/
  contracts2/adapters310/UI53/app83=**543**测试、Windows Release45.5s成功。
  用户追加MCP后调整三件套并记录ADR0015；MCP stdio与项目验证插件尚未实现。
  本地提交（未push/tag）：`a4341a0` — `feat: add local workflow skill prompt plugins`。
### 4.388 LH-295 本地 stdio MCP 工具插件 MVP + 真实 Chrome Browser MCP（2026-12-22）
- adapter新MCP client/tool：每次call先逐调用approval再启动server(no shell/清洗env/
  工作区cwd)，initialize+notifications/initialized+tools/list/call，超时1..60/
  输出≤24000/拒绝/错误fail-closed，调用结束关闭无daemon；app严格`slh.mcp.v1`
  loader enabled默认false；main只discover enabled，工具+共享broker经backend
  attach注入真实连接；UI菜单显示MCP工具数量。
- 测试：adapter fake stdio1（未审批不启动/批准echo/拒绝/失败/超时）；app
  loader2（严格配置/extraTools/broker注入无工作区不误加controlled tools）；
  全量门ALL_PASS arch114/format220/analyze、domain95/contracts2/adapters311/
  UI53/app85=**546**测试、Windows Release37.9s。
- 真实Browser MCP 2.5.0（Chrome）经SLH adapter：discover 1工具
  mcp_browsermcp_browser；审批mcp_call；空参/无tab错误真实；只读tab list成功
  返回2 tabs。将config写AppData不入库，新Release重启后UI菜单显示“MCP工具：1个
  已加载（调用时逐次审批）”。未由真实SLH模型在UI里发起tool-call（adapter实测+
  原审批链路测试），无MCP resources/prompts/远程/OAuth；非系统沙箱。
  本地提交（未push/tag）：`2cd77aa` — `feat: add local stdio MCP tool plugins with per-call approval`。
### 4.389 LH-296 项目验证检查插件 + 单条10张图片（2026-12-22）
- 新验证检查tool：`slh.check.v1` enabled默认false；每个生成固定argv无参
  `verify_<id>` SlhAgentTool；调用先逐调用审批(plugin_check)，允许后才
  Process.start(no shell/清洗env/工作区cwd)、输出24k/6k上限、超时终止并诚实
  报告子进程/副作用不保证、原样退出码；app严格loader、坏文件跳过；UI显示验证
  检查数量。adapter真实临时Dart脚本测试(未审批不执行/批准echo/exit3/超时) +
  app loader测试；本机配置后重启UI显示“验证检查：1个已加载”。
- `MessageImage.maxImagesPerMessage=10`；message测试10接受/11拒绝；待发图片
  92×70缩略图+移除按钮、已发送图片缩略图确认。
- 全量测试/构建通过：domain95/contracts2/adapters312/UI55/app87=**551**测试、
  Windows Release35.7s、arch116、analyze无问题；format检查曾因一个测试未format
  失败，`dart format`后225文件0改。
### 4.390 LH-297 会话级审批 + 新建工作区入口（2026-12-22）
- ChatController内存`_sessionApprovedTools`/`_sessionApprovedMcpServers`；命中
  approvalHandler直接approved；respondInputApproval新增rememberForSession/
  rememberMcpServer（仅mcp_call/plugin_check可记，server级仅mcp_call）；resetRuntime
  清空（新会话/切换/重连/工作区/profile变化），browser_interact/desktop不扩大；
  审批面板增加“本会话允许此工具”“本会话允许此MCP server”（后一项仅mcp_call）。
  新controller测试2验证重复自动通过、新会话重置、server级跨工具通过。
- 侧栏“打开/切换”文字按钮；对话框新增app注入的“新建文件夹并打开”，app
  createWorkspaceFolder做绝对路径/存在拒绝并创建空目录；新app/widget测试。
  未加撤销/已授权列表UI（backlog）。同最终run 551测试/Release35.7s。
  本地提交（未push/tag）：`dc13f97` — `feat: add verification plugins, session approval grants and workspace creation`。
### 4.391 README / AGENTS 入口文档重写（2026-12-22）
- README 1109→221行、AGENTS 478→122行；按“当前版本/快速开始/可用功能/三类插件/
  数据位置/架构/验证/限制/文档索引”重写，删除过期截图嵌入（旧docs/assets文件
  仍供历史文档引用）及流水账历史；链接检查 README14/AGENTS9 均无缺失。
- AGENTS 改为精简代理手册（必读文档、目标与边界、数据/UI规则、命令、工作流与完成
  定义），细节指向 roadmap/quality/ADR。文档只改README/AGENTS与质量记录；未重跑
  全量门（不影响代码）。随后更新`1.0-rc1` tag并推送双远端（用户当次明确授权）。
### 4.392 v1.0-rc1 README 最新截图与总目标/平台说明修正（2026-12-22）
- 用户指出目标被写窄：总目标为**本地优先（服务本地推理小模型）的轻量级Harness**，
  追求效率/效能/快速/节省，目标平台 Windows10/11、macOS27+、Ubuntu26.04+、
  Android、iOS、鸿蒙。README/AGENTS已写回；明确当前v1.0-rc1只在Windows实现并
  验收，其他平台是目标/未验证，不拿Windows结果背书。
- CUA窗口截图持续`WINDOW_CHANGED`；改用Win32 PrintWindow对当前真实SLH窗口抓
  2560×1440截图（CUA可访问性树验证状态后）：`docs/assets/v1-workspace-sessions.png`
  （浅色新会话/工作区/会话列表/上下文）、`v1-plugins-menu.png`（2 Skill+MCP1+
  验证检查1+技能目录）、`v1-workspace-switcher.png`（路径/最近/新建文件夹并打开）。
  三图均在README嵌入；workspace/plugin/switcher图中的局域网endpoint经Pillow
  高斯模糊脱敏，检查不含可读IP；旧docs/assets图不再嵌入README。链接检查README
  含3图无缺失(AGENTS 0图)；纯docs/图片变更，未重跑代码测试；随后再次重打
  `1.0-rc1`并双远端force-with-lease更新（用户当次明确要求）。
### 4.394 4K真实qwen4调用截图：深色、Markdown/代码/MCP（2026-12-22）
- 用户反馈上一组演示会话没有真实 usage/速度、使用了模糊、要求深色主题与真实调用。
  新增3个本地Skill提示并用SLH分别新建会话真实发送至qwen4（Strata Responses）；
  provider-reported可读：Markdown in6112/out185/cache3325/11.4s/16.2tok/s；
  Dart in6107/out652/cache3325/23.5s/27.7tok/s；MCP in12444/out612/cache9529/
  26.3s/23.2tok/s。MCP真实调用`mcp_browsermcp_browser` commands=`tab list`，
  首次审批点击“本会话允许此工具”，工具输入/结果展开，qwen4总结真实Chrome标签页。
- 三张图覆盖`v1-markdown-rendering.png`/`v1-code-rendering.png`/`v1-mcp-result.png`，
  深色主题、3840×2160、无模糊/无合成会话；README图注改为真实调用、usage与速度。
 新增3个Skill保留在AppData；真实会话保留在用户本机会话历史。纯docs/图片变更，
  未跑代码测试；随后重打1.0-rc1并推双远端。
### 4.395 MCP截图重做：真实qwen4元宝搜索新闻（2026-12-22）
- 用户要求MCP截图改用元宝搜新闻。新增临时本地Skill“元宝要闻搜索 · Browser MCP”，
  在之前成功的Browser MCP会话继续真实发送给qwen4；模型实际调用
  `mcp_browsermcp_browser`，commands链：tab select 59003228→click div.ql-editor→
  type“请搜索2026年12月21日（昨天）的重要新闻和要闻…”→wait300→press Enter→
  wait12000→eval读取正文；首次审批点击“本会话允许此工具”。工具完成，qwen4
  返回5条2026-12-21要闻摘要及央视/腾讯/界面等来源链接（AI生成未独立核验）。
  UI真实显示provider-reported in15749/out1380/cache12832、端到端1m01s、22.4tok/s。
- 新`v1-mcp-result.png`为深色3840×2160真实窗口截图（未模糊），展示完整元宝搜索
  命令提示、工具调用完成行、要闻摘要及右侧速度面板；README MCP图注更新为本次
  元宝结果与实测数字。另一次尝试因模型误称无浏览器工具未调用，已弃用不采用；
  MCP工具加载菜单仍为1个。纯docs/图片改动，未跑代码测试；随后重打1.0-rc1并推双远端。
### 4.396 新会话真实元宝 TOP3：MCP截图最终版（2026-12-22）
- 用户反馈新会话自然语言请求被qwen4误称“没有浏览器工具”；检查插件菜单仍显示
  MCP工具1个已加载，确认不是未加载。用短提示点名`mcp_browsermcp_browser`，并将
  本地Skill改为元宝搜索“2026-12-21昨天最重要的三条新闻”；从全新0轮会话点击发送。
  模型真实发起mcp_call，首次审批点击“本会话允许此工具”；工具完成并读回元宝。
  真实回复列出3条（习近平听取港澳特首述职/人大常委会会议；辽宁舰编队远海训练
  返航；LPR连续19月不变+世行上调2026中国增速至4.5%+36.6亿元冬春救助金）。
  界面显示`达到输出上限`（out1,603，第三条来源链接被截断），如实写README图注。
  provider-reported in16,454/out1,603/cache10,066，端到端1m09s，平均23.0tok/s。
- 用PrintWindow重抓`v1-mcp-result.png`，3840×2160深色；新会话截图包含完整元宝
  搜索命令链、工具调用完成行、三条要闻、输出上限、usage/速度。README图注更新；
  保留真实会话在app数据。纯docs/图片变更，未跑代码测试；提交并同步1.0-rc1双远端。
### 4.393 README 4K 截图重做：Markdown / 代码 / MCP结果（2026-12-22）
- 用户指出上一组截图未展示对话渲染、代码能力、MCP结果，且要求全屏4K。删除上一组
  `v1-workspace-sessions/plugins-menu/workspace-switcher` 引用与文件；以 Win32
  PrintWindow 抓真实SLH窗口3840×2160三张：`v1-markdown-rendering.png`（标题/
  列表/表格/引用/行内代码）、`v1-code-rendering.png`（Dart+JSON语法高亮）、
  `v1-mcp-result.png`（展开的mcp_browsermcp_browser输入/结果+元宝要闻摘要）。
- 为演示临时写入3个本地演示会话（Markdown周报、Dart代码、元宝要闻MCP；备份原
  local settings/chat_sessions后恢复，不留在app数据）；图左下endpoint用Pillow
  高斯模糊脱敏，截图确为3840×2160 PNG。纯docs/图片改动，未跑代码测试；
  随后再次重打`1.0-rc1`并推双远端（用户前次明确授权修复README后重打推送）。
## 5. 安全与持久化检查（后续步骤）

- 搜索测试、日志和生成物，确认没有真实 API Key 或未脱敏会话；密钥只用
  `flutter_secure_storage` 写入系统 keychain，不写 drift 或配置文件。
- drift 的表结构变更带迁移测试；历史存储/读取后领域对象等价，策略元数据与来源
  一起恢复。
- 删除会话/丢弃上下文块要真删对应数据，不能只从 UI 隐藏；错误路径也不能把内容
  意外写进日志。
- 未授权工具执行不能只靠 UI 隐藏按钮；执行层必须检查确认状态（实现工具能力时）。

## 6. 各步的完成定义

每一步只有同时满足以下条件才可汇报完成并申请确认：

- 范围只包含已确认的那一步，非目标没有被“顺手”引入。
- 代码和文档一致；边界、依赖、接口、命令、状态变化都已同步。
- 架构检查、格式检查、静态分析、相关自动测试实际通过。涉及 UI 时看过真实渲染。
- 汇报列出环境、执行的命令、结果、未验证的平台/能力与已知限制，不夸大完成度。
- 停下等待用户确认，不自动进入下一步。

## 7. 第 1–4 步与第 5 步（进行中）实际验证记录

环境：Windows 10 22H2，Flutter 3.50.1 stable，Dart 3.14.0。

| 检查 | 结果 |
| --- | --- |
| `flutter pub get` | 通过；解析 `agentic_harness 2.2.0`、`highlight_fork 1.1.0`、`flutter_markdown_plus 1.1.0`、`markdown 7.4.0`（均为精确版本/锁定、无 override），lockfile 已更新；fonts 资产已声明 |
| `dart run tool/check_architecture.dart` | 通过，扫描 55 个库文件，0 违规 |
| 防火墙探针 | 临时在 `slh_ui/lib/src/` 放入 `agentic_harness` import，检查失败并报告该文件；移除后复查通过 |
| `flutter analyze` | 通过，无问题 |
| `dart format --output=none --set-exit-if-changed apps/slh_app/lib apps/slh_app/bin apps/slh_app/test packages tool` | 通过，84 个文件无待格式化变更 |
| `(cd packages/slh_domain && dart test)` | 34 个纯 Dart 领域测试通过 |
| `(cd packages/slh_contracts && dart test)` | 2 个纯 Dart 契约组合测试通过 |
| `(cd packages/slh_adapters && dart test)` | 45 个纯 Dart adapter 测试通过（29 个 harness 测试，含真实 SubagentTool/思考/截断与摘要 fail-closed、确定性原文 digest；12 个 provider mock-HTTP/推理兼容/manager factory/私有 LAN opt-in 测试；4 个 R4 清理截断测试；无网络） |
| `(cd packages/slh_ui && flutter test)` | 24 个 UI/状态/高亮/Markdown/策略测试通过（5 个响应式壳 + 9 个 ChatController + 6 个真实 UI/策略交互 + 2 个完整语法引擎 + 1 个 GFM 表格/引用/任务列表/嵌套列表/强调测试 + 1 个主题 bundled Noto 主/回退 family 测试） |
| `(cd apps/slh_app && flutter test)` | 4 个入口冒烟/策略 bootstrap 测试通过（含私有 LAN opt-in 与 reasoning/key env） |
| 第 5 步策略/仪表盘自动测试 | 覆盖真实 `ContextManager` 接线（可控假实现替代模型调用）、压缩历史提交、校准 usage 传入、配置重建 manager、策略开关/阈值对话框、真实分项构成、R4 截断、摘要 fail-closed 与确定性原文 digest；另增 Mature Markdown GFM/字体主题测试、P2 profile/prompt/capability 测试与持久化/密钥/设置 UI/时间戳测试；合计 domain 38 + contracts 2 + adapters 46 + UI 26 + app 11 = **123** 个测试通过。真实质量回归见 §4.4–4.16；用户批准零硬回退 + 总体下降 ≤3%（30 条观察下允许 0 条失败），normal-v6/r2 gate_met；用户确认后 app bootstrap 已默认开启滚动摘要与工具输出截断，低层配置仍安全默认关闭；本地 B baseline 冒烟10/10、cloud_strong transfer 四 arm×3重复 gate_met |
| `(cd apps/slh_app && flutter build windows)` | 通过（Release），产物 `build/windows/x64/runner/Release/slh_app.exe` |
| 界面渲染检查 | 通过 Flutter 测试渲染器生成并查看浅色/深色各三张快照（PC 16:9 3840×2160、PC 16:10 3840×2400、手机 1:2 1080×2160）；无真实窗口/真机交互式走查 |
| 名称与平台范围复查 | 源码、配置和文档无旧名称；`apps/slh_app` 仅保留五个受支持平台壳；`.metadata` 与分析排除项无 Web，旧名快照已替换 |
| 第 2 步边界复查 | `slh_domain` / `slh_contracts` 零 Flutter、零厂商、零 IO；`agentic_harness` 未加入依赖；`slh_adapters` 仍为空入口 |
| 第 3 步依赖与边界复查 | `agentic_harness: 2.2.0` 只在 `slh_adapters` 的依赖中；当时只有 `src/harness/harness_model_gateway.dart` 与 `harness_context_manager.dart` 导入厂商包；当时公共入口只导出 `HarnessPromptAssembler` |
| 第 4 步 provider 与边界复查 | 公开入口只新增 `OpenAiResponsesGateway` / `AnthropicGateway`；所有 `agentic_harness` 导入仍在 `src/harness/`（含 `providers/`），公共构造器没有 vendor 类型；`http ^1.7.0` 是 adapters 直接依赖，不 re-export；文档无旧本地后端支持表述 |
| 思考、工具披露、时间线与语法引擎复查 | `ModelThinkingDelta` / `ModelToolCall*` 不进入可见文本；DSH 式统一图标栏的四个 leading icon 在 widget 测试中断言同 x；折叠/展开由测试覆盖；`highlight_fork 1.1.0` 精确锁定并只加入 `slh_ui`；实际注册 194 个 grammar；19 类 scope 颜色全部读 `SlhColors.syntax*`；代码字体为随包 JetBrains Mono + Noto SC/TC/JP/KR 回退，真实4K截图已人工确认中文注释/字符串正常、无方块字；临时截图探针已删除 |
| 云端兼容端口的 Responses 探测（手动，临时 key） | 主机 `<redacted-cloud-endpoint>`，模型 `deepseek-v4.1-flash`（服务未报告版本），prompt 为 `Reply with exactly one word: pong`，`max_output_tokens=24`、`store=false`。`GET /v1/models` HTTP 200；非流式 `POST /v1/responses` HTTP 200，返回 `pong`（约 0.73s）；`stream=true` 的 `POST /v1/responses` HTTP 200，收到 `response.output_text.delta` 与 `response.completed`，文本 `pong`（约 0.71s）；未打印/写入 key |
| 第 4 步真实 CLI 冒烟（手动） | 主机/模型同上，`--provider openai --base-url $SLH_CLOUD_BASE_URL`，默认 system 指令，`--context-window 4096`。最终代码单条 `max-output-tokens=64`：输出 `pong`，usage `prompt 44 providerReported · completion 19 providerReported · cached 未知`。此前同一 CLI 的 stdin 两轮 `max-output-tokens=48`：分别输出 `alpha` / `beta`，usage `41/18` 与 `51/39` providerReported，cached 未知。CLI 总时长未单独计时；key 仅临时注入进程环境，仓库内无 key |
| 第 4 步真实云端 UI 探针（手动，临时 key） | 主机/模型同上，`SLH_CONTEXT_WINDOW=16384`、`SLH_MAX_OUTPUT_TOKENS=2048`，bootstrap 默认开启云端子代理与 thinking。最终探针 **29 秒通过**：真实 4 轮（助手字符 80 / 599 / 555 / 141），输出 8 条消息、2 个 `delegate_task` 子代理（已完成）、2 次工具调用、4 段思考（334 / 199 / 1,739 / 510 字符）和 1 个真实 Dart 代码围栏（中文字符串/注释均正常显示）；最后 usage prompt 1,263 / completion 196 / cache 896，累计 prompt 5,185 / completion 1,774、4/4 已回报，累计平均 70.2 tok/s，最近首 token 1.4s / 总耗时 1.7s / 该轮 115.0 tok/s；线程 `maxScrollExtent=745.5`，右栏 `contextMaxScrollExtent=40.0`。六张 3840×2160 截图写入 `docs/assets/chat-live-*`（DSH 式时间线 + 右栏滚动 + 思考/工具折叠行展开）。最终探针已删除；不属于自动测试。 |
| 官方 OpenAI / Anthropic live | 未执行，不声称通过；没有使用 OpenAI 官方 key 或 Anthropic live key。Anthropic 只通过标准 SSE mock-HTTP 测试 |
| 本地 Strata live（2026-12-20） | 用户提供并实测 `qwen4-35b-a3b-ud-iq4_xs` 的 OpenAI Responses 端点：`/models`、原生 Responses、真实 SLH gateway baseline smoke 10/10、B trace 四 arm×3重复 gate_met（见 §4.12–4.13）。明文私有 LAN 仅显式 `--allow-private-http`/`SLH_ALLOW_PRIVATE_HTTP=1`；凭据只在环境变量，不落盘。该结果只对 B 本地配置/当前语料有效 |
| Windows 11 构建 | 未执行，不声称通过 |
| macOS 27+（M 系列）/ Ubuntu 26.04+ / iOS / Android 构建 | 未执行，不声称通过 |
| HarmonyOS | 计划后续支持，尚未生成平台壳或构建目标 |
| Web | 不支持；平台壳与目标已移除，不执行构建 |
