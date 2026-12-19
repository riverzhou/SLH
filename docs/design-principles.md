# SLH 设计原则

本文件是 Super Light Harness 的工程宪法。产品优先级、上下文纪律、依赖边界和命名
规则都以这里为准。其他文档可以解释细节，但不能放宽这里的约束。

若需求与本文件冲突，先停下来说明冲突、影响和建议，再决定是否修订本文件；不要在
实现里悄悄绕开。只有用户明确同意的规则变更才能写入。

工作方法（调研→决策→实现→验证→记录）见 [methodology.md](methodology.md)；阶段顺序与
当前允许范围见 [roadmap.md](roadmap.md)。本文件规定**为什么与不可绕过的约束**，路线图
规定**何时做什么**，方法论文档规定**怎么做与如何证明**，三者必须一起读。

## 0. 总宗旨与总目标（不可动摇）

SLH 的总宗旨是 **效率、效能、快速、节省**：在保证任务正确性、可靠性和安全性的
前提下，用尽可能少的上下文、token、工具 schema、调用次数、等待与资源，让用户
更快、更稳、更省地完成任务。这是所有硬件平台、模型 profile、提示档、上下文策略、
插件能力、UI 和后续步骤共同的最高约束；任何新功能若增加常驻成本却没有可证明的
收益，就不应默认开启。

| 宗旨 | SLH 的具体含义 | 不能偷换成 |
| --- | --- | --- |
| **效率** | 每轮只发送完成当前任务所需的信息、工具与步骤；减少无效上下文、重复读取、重复调用和人机往返 | 为了少发 token 而省略承重信息、隐藏工具/错误或让任务失败 |
| **效能** | 任务完成质量、硬约束/原文/格式保真、可靠性、安全与可验证性；是本宗旨的底线 | 用未经证实的“质量不降”、no-op 策略或自报基准替代证据 |
| **快速** | 更快首 token（TTFT）与完成时间；流式输出、按需加载、尽快取消/恢复、不在主链路上等待无关能力 | 以卡住/丢请求、跳过确认或后台常驻换瞬时速度 |
| **节省** | 省 provider/本地 prompt 与输出 token、工具 schema 与缓存失效成本、费用、存储、带宽、内存和电量；显示真实来源 | 假省 token、假缓存命中、把成本转给隐藏常驻调用或让用户买单 |

四条共同成立：**效能是硬底线，效率/快速/节省是持续优化目标**。不能用质量、事实、
安全去换 token 或速度；也不能用“功能丰富”做借口让提示词、工具表和后台活动无限
膨胀。每项新增能力必须说明它省了什么/提升了什么、成本是多少、如何测、如何关闭；
无法证明收益的默认关闭。具体质量/上下文/R1–R6 规则见下文，未来插拔能力的具体
预算、开关与架构见 [docs/target-architecture.md](target-architecture.md) 和
[docs/tasks/pluggable-capabilities.md](tasks/pluggable-capabilities.md)。

**当前阶段性目标（2026-12-20 用户选定）**：先做 **code 编程开发系统**。
成功定义是：在真实仓库里可靠地理解、精准编辑、用统一 bash 运行项目验证、通过自动化
测试/证据闭环交付，并逐步把浏览器与 PC 自动化验证纳入受控工具面。它是践行四个宗旨的
主战场，不是放弃效率/效能/快速/节省去做“功能大全”。阶段 C0–C6、每阶段范围/退出条件
和非目标以 [roadmap.md](roadmap.md) 为唯一真源；调研依据是
[四家 Harness 报告](references/open-source-harness-prompt-and-code-system-research.md)。

## 1. 定位与优先级

SLH 是一个本地优先的多模型 harness 客户端与编程开发系统。推理交给现成引擎/已验证
provider；我们做两件承重的事：

1. **Harness 编排**：用刚好够用的上下文、工具与安全边界，让第一阶段的两个目标模型
   （云端 DeepSeek V4.1 Flash、本地 Qwen4-35B-A3B/Strata）在真实代码任务中可靠工作。
2. **透明 UI**：把 token 花在哪里、为什么花、省下了什么，变成可看、可调、可验证的事实。

冲突时按以下顺序裁决：

| 优先级 | 目标 | 判断标准 |
| --- | --- | --- |
| P0 | 安全、权限、任务正确性与真实证据 | 不越权、不泄密、不伪造绿色/通过；硬约束零回退；失败与未验证项诚实呈现 |
| P1 | 效率与节省（省 token，也就提速度） | 每轮只发送完成当前任务所需的信息，资源/时间成本透明 |
| P2 | 精简提示词与工具契约 | system prompt 只放承重信息，不堆边缘情况；不可用工具不进 prompt/schema |
| P3 | 六端一套代码 | 目标平台见下；UI、状态和业务逻辑都用 Dart，不按平台复制业务实现 |
| P4 | UI 精美且透明 | 信息可解释、可控制，不以装饰掩盖真实状态 |
| P5 | 可长期演进 | 接缝切在领域稳定的轴上，内核可替换而骨架不动 |

不自研推理引擎、模型或训练；全局快捷键、语义缓存、小模型路由继续不做。当前五步
已完成；除 ADR 0004 限定的**云端前台有界子代理**外，不启用后台常驻/后台子代理、
多 agent 编排、MCP、ACP 等扩展。用户 2026-12-20 已要求把这些（以及后台任务、
长期 memory、轨迹系统）**纳入后续考虑并做成可插拔能力**，原则见
[docs/tasks/pluggable-capabilities.md](tasks/pluggable-capabilities.md)：未启用时
零提示/零工具 schema，开关分层且真实，token 预算硬约束；具体步骤、依赖、默认值
必须先确认，不得提前实现或把功能说明堆进稳定提示词。

**编程系统的新增原则**：

- **先有可验证的窄闭环，再有广度。** 先 read-only 理解，再受控 edit+bash+项目检查，
  再测试/证据、自动化。没有真实任务/失败/验证证据，不宣称“编程能力已就绪”。
- **统一 bash 是三 PC 的硬契约。** macOS/Ubuntu/Windows 只承认 bash 语义；Windows 必须
  安装 MSYS2/Git Bash，缺失时明确前置检查失败与修复指引，不能静默退回 cmd/PowerShell。
- **权限在运行时强制，提示词只解释边界。** 文件/网络/命令/浏览器/桌面操作有最小权限、
  默认 ask/read-only、路径与资源规则；模型拒绝/审批不可绕路。
- **工具、schema 与说明同生命周期。** 不可用/未授权/无平台能力的工具不进入 prompt/
  schema；关闭能力零提示、零工具、零调用、零后台。
- **验证是交付的一部分。** 修改后要运行项目真实检查并保留退出码/失败原文/未测项；
  假绿色、跳过失败、未跑却声称通过均是原则违反。
- **每阶段确认后只做该阶段。** 调研/路线规划不等于实现授权；开始下一阶段等用户明确
  确认（见 roadmap 的 Stage Gate）。

### 目标平台

| 类别 | 目标 | 要求 |
| --- | --- | --- |
| 桌面 | Windows | Windows 10/11 |
| 桌面 | macOS | macOS 27+，仅 Apple Silicon（M 系列）；不面向 Intel Mac |
| 桌面 | Ubuntu | Ubuntu 26.04+ |
| 移动 | Android | 支持 |
| 移动 | iOS | 支持 |
| 移动 | HarmonyOS（鸿蒙） | 计划后续支持；当前不生成平台壳、不引入工具链，启动时另定方式和最低版本 |
| Web | — | **不支持**；不保留 `web/` 平台壳，不作为发布或兼容目标 |

第 1 步只生成 `windows/`、`macos/`、`linux/`（对应 Ubuntu）、`android/`、`ios/`
五个平台壳。macOS 27+ / M 系列与 Ubuntu 26.04+ 等系统、架构基线必须随对应打包步骤
落到构建配置并实测，不能只靠文档声明“支持”。Android、iOS 的最低版本待定。

## 2. 上下文纪律

把 context 当作**有限的注意力预算**。Context Rot 意味着 token 越多，召回可能越差；
所以精简的首要目的是行为质量，其次才是费用和速度。

### R1：每条 prompt 变更都要说明新增 token 换来了什么

任何对 system prompt、模板、摘要提示或工具说明的改动，都必须回答：

> “新增的 token 换来了什么具体行为改善？”

同时记录预期行为变化、怎样观察或测试、如何回滚。没有证据的“更全面”“更像专家”
不算理由。纯措辞改动若声称不改变行为，也应通过回归样例证明没有副作用。

### R2：每轮请求前先查 token 预算，超阈值才触发压缩

预算检查属于请求前的必经路径，不是 UI 里的装饰进度条。预算和压缩阈值必须可配置。
没有超阈值时不要为了“看起来省”而无故改写历史。压缩策略关闭时，行为必须等同于
未启用该策略。

### R3：system prompt 前缀必须逐字节稳定

稳定前缀只放不随轮次变化的内容，按固定顺序渲染。时间戳、随机 ID、当前文件列表
等易变信息放在动态区，不回流到前缀。要用测试锁定前缀稳定性，不能只靠开发者记忆。
稳定前缀也是 KV-cache 友好的前提；不要为了追求命中而虚构数据。

### R4：工具输出超长只留头尾，并做保守清洗

超长工具输出采用确定的头尾保留规则，去掉无意义的重复和 ANSI 控制序列，压缩无信息量
的空白；截断处留下明确标记，让模型知道内容被截断。截断长度可配、可关闭。清洗和截断
不得成为执行任意脚本来“摘要”输出的借口。

### R5：默认主 agent 负责；多 agent 作为显式可插拔能力考虑

本地推理默认单会话、单 agent，不启用子代理。用户已明确批准云端连接使用**有界的
前台子代理**（[ADR 0004](decisions/0004-cloud-subagents.md)）：唯一工具是
`delegate_task`，使用上游 `SubagentTool`，独立新上下文、共享同一云端模型、父 run
等待并综合结果；嵌套深度为 1。这是当前唯一已实现的子代理形态。用户现已要求把
多 agent、后台任务、MCP、ACP、长期 memory、轨迹纳入未来插拔能力考虑
（[docs/tasks/pluggable-capabilities.md](tasks/pluggable-capabilities.md)），
但**尚未排期/未获实现批准**：不引入 handoff、后台常驻 agent、后台子代理或自治循环，
不默认启用任何扩展；界面中的后台任务空态卡仍是如实的空态。未来扩大子代理/后台/
工具范围必须按能力 manifest 默认关闭、显式开关、独立 token 预算和用户确认/ADR 进行，
不能把扩展指令常驻主提示。先把单条对话链路与第一阶段两模型验证做好。

### R6：压缩只删废话，不动承重信息

文件路径、符号和参数、错误码与关键报错、格式约束、不可违反的指令都属于承重信息。
压缩或截断后必须原样保留这些内容。任何会改写承重信息的策略都需要质量回归，不能只测
“token 变少了”。

## 3. 防火墙与依赖方向

内核可换、可 fork、可停更，骨架不能受伤。因此 UI 与业务代码只依赖 SLH 自己的领域
模型和以下三个接口：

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

上述三个接口与配套领域模型已由第 2 步落地在 `slh_contracts` / `slh_domain`；
`ContextManager.maybeCompress` 依真实异步上游 API 在第 3 步改为 `Future` 并经用户
批准（[ADR 0002](decisions/0002-async-compaction.md)）。实际签名、类型和语义以
源码公共入口与 [docs/architecture.md](architecture.md) 的公共类型表为准。

依赖规则：

- `slh_domain` 是纯 Dart 领域层，零 Flutter、零数据库驱动、零推理厂商依赖。
- `slh_contracts` 只依赖 `slh_domain`，声明三个防火墙接口；不依赖 Flutter 或 adapter。
- `slh_adapters` 是实现层。`agentic_harness` 只能从
  `packages/slh_adapters/lib/src/harness/` 内导入，且其类型不得越过这层出现在公开
  API、领域模型、UI 或 app 中。
- `slh_ui` 只依赖 Flutter/Riverpod/`material_ui`、`slh_contracts`、`slh_domain`，以及
  经架构检查批准、由当前步骤需求驱动的纯 UI/解析包（`highlight_fork 1.1.0` 语法高亮、
  `flutter_markdown_plus 1.1.0` + `markdown 7.4.0` GFM 渲染）；不得依赖 adapter、
  数据库或模型厂商 SDK。多语言/代码字体采用随包发布的 OFL 资产：Noto Sans（拉丁/
  希腊/西里尔及主要西方语言）+ Noto Sans SC/TC/JP/KR（简中/台繁/日/韩）+
  JetBrains Mono（代码，CJK 回退 Noto），不依赖各平台系统字体存在与否。
- `slh_app` 是组装根：只做进程入口、平台壳、Provider 组装和生命周期。它可以连接
  UI 与 adapter，但不能写业务规则，也不能直接 import `agentic_harness`。
- 后续的 `slh_storage` 属于基础设施 adapter。drift 类型不得泄漏到领域层或 UI。

`dart run tool/check_architecture.dart` 是这些规则的机器检查。检查失败时修边界，不要
为了方便 import 放宽规则；确需改变分层时先改架构文档、检查脚本并取得确认。

### 地基依赖的使用方式

- 把 `agentic_harness` 当依赖和设计参考，默认不改它的源码。
- 第 3 步只在 `pubspec.yaml` 写入真实存在的**精确版本**，不用 `^`、不用 submodule。
  锁定方式见 [ADR 0001](decisions/0001-agentic-harness-distribution.md)。
- 只适配 `Runner`、`AgentRun.events`（sealed `RunEvent` 事件流）、`ModelClient`、
  底层的 `ContextManager`，以及实现我们 `ContextManager` 所需的最小能力。云端可选
  的前台 `SubagentTool`（ADR 0004）是当前唯一例外；后台任务、handoff、多 agent 编排、
  沙箱、MCP、ACP、工具搜索和 Skills 当前不启用，已登记为未来可插拔能力候选（见
  [docs/tasks/pluggable-capabilities.md](tasks/pluggable-capabilities.md)），
  未确认步骤前不实现。
- 不修改上游的核心循环。若必须 fork，补丁只通过 adapter 引入，并另行记录原因与版本。
- 上游字符数除以 4 的估算只可作内部参考；对 UI 和预算决策负责的是 SLH 自己的
  `TokenCount` 和带来源的 `Usage`。
- 与运行时依赖并列的还有**外部设计参考地基**
  [IstiN/flutter_agent_harness](https://github.com/IstiN/flutter_agent_harness)
  （MIT，2026-12-20 查阅快照；只读参考，不是依赖、不复制代码）。其角色、许可边界、
  查阅笔记与对 SLH 的启发见 [docs/reference-foundations.md](reference-foundations.md)
  和 [docs/references/flutter-agent-harness.md](references/flutter-agent-harness.md)。
  参考仓库有大量超出 SLH 范围的功能，不能因参考而变更非目标或引入额外依赖。

## 4. 透明 UI 与 token 事实

UI 的价值是把黑盒变透明，而不只是“聊天好看”。

- 三栏是稳定的信息架构：会话、对话、上下文/文件。桌面宽屏并排；手机与窄窗口通过
  底部导航在同等三个面板间切换。参考形态是 PC（16:9 / 16:10）与手机（约 1:2），
  不另设中屏/平板专版；不允许因为屏幕窄就悄悄删功能。
- 视觉语言由 [docs/ui-design.md](ui-design.md) 的 Prism / Lightfield 规范定义：
  浅色 Iris 与深色 Midnight Iris 两套完整主题（珠光鸢尾 / 午夜紫墨、深鸢尾预算
  仪表、珊瑚高光）、唯一 Light Orb 与克制的动效。深浅主题都由同一组语义 token
  驱动，深色独立设计、不做简单反色；主题按钮必须真实可用，切换保留当前面板。
  UI 可以漂亮、有记忆点，但必须服从透明、可读、真实和
  跨端一致；不能用假数据或假控件换取“炫酷”。
- 流式渲染是必需能力。本地模型慢，首 token 延迟和持续输出必须能被看见。
- Token 仪表盘必须能解释本轮 prompt、压缩节省、缓存命中和上下文构成；每个数字都
  带来源：后端回报的 usage、本地估算，或尚未估算。
- **不知道就写“尚未估算”**，不能用 0、假进度或占位随机数冒充事实。省的 token 必须
  有可复算基线，例如策略前 token 数减去策略后 token 数；不能把“理论上可能省”写成
  “已经省了”。
- 缓存命中只报告后端实际回报；后端不提供时显示未知，不用稳定前缀的存在暗示命中。
- 上下文构成要可解释、可丢弃；摘要、阈值、截断长度等策略可开关、可调，默认值由
  质量与预算证据决定，不硬编码在组件里。
- 工具调用要展示“要做什么、依据是什么、是否已确认、能否撤销”。没有真实工具结果时
  不画一个看起来能执行的按钮。
- 上下文检查器保留「后台任务」列表卡，但空态必须诚实：没有任务执行层时显示“尚无任务 /
  待接入”，不放假任务、假进度或伪取消按钮。用户已要求把后台任务纳入未来可插拔
  能力考虑（见 [docs/tasks/pluggable-capabilities.md](tasks/pluggable-capabilities.md)），
  但当前仍未实现/未排期；真实任务只能由用户手动触发并如实展示排队、运行、完成、
  失败、取消状态；这张卡不等于“后台常驻 agent”，也不自动启用 `agentic_harness`
  的后台任务能力，相关执行语义须另行确认。
- 「子代理」卡只显示云端连接真实发生的 `delegate_task` 任务及其状态、进度和结果摘要；
  本地 Strata 默认明确显示“单会话、不启用子代理”。没有真实子代理事件时不得画演示
  任务，也不能把普通文本增量伪装成子代理进度。
- 视觉设计服务于扫读、对照和长时间使用：克制、清晰、一致的间距与层级；本地优先、
  透明和可控制的信息优先于装饰。

移动端只做前台交互与用户手动触发，不伪装成后台常驻服务。

## 5. 目录、文件与命名

完整细则见 [docs/conventions.md](conventions.md)。下面是不可随意打破的骨架：

```text
apps/slh_app/                   可执行 Flutter 应用：平台壳 + 组装根
packages/
  slh_domain/                   纯 Dart 领域模型与规则
  slh_contracts/                三个防火墙接口
  slh_adapters/                 实现适配器（含 harness/ 与 providers/）
  slh_ui/                       Flutter UI、主题、组件、界面状态
docs/                           架构、规范、质量、路线图与 ADR
tool/                           仓库级检查与开发脚本
```

- 目录和 Dart 文件用 `snake_case`；类、枚举、扩展用 `UpperCamelCase`；变量和方法用
  `lowerCamelCase`；缩写按普通单词处理（`SlhTheme`，不是 `SLHTheme`）。
- Dart 文件名应表达主要概念或主要公开符号，例如 `workspace_shell.dart` 包含
  `SlhWorkspaceShell`。测试文件为 `<被测单元>_test.dart`。
- 三个接口保持角色名 `PromptAssembler`、`ContextManager`、`ModelGateway`，不加 `I`
  前缀或 `Abstract`。实现以技术/来源前缀加角色名命名（如
  `HarnessContextManager`、`AnthropicGateway`）；只有纯类型翻译类才用 `Adapter`
  后缀。
- Riverpod provider 以 `Provider` 结尾，`Notifier`/控制器以 `Controller` 结尾；
  文件按它主要提供的概念命名，不按 widget 类型命名。共享可变业务状态走 Riverpod，
  只影响单个组件的悬停、动画、滚动等短暂状态可以留在 widget 内。
- 每个包只有 `lib/<package>.dart` 是公共入口，具体实现放在 `lib/src/`。外部包不得
  import 另一个包的 `src/`；包内用相对导入，跨包用 `package:` 导入。
- 按领域概念建目录（`session/`、`tokens/`、`workspace/` 等），不建万能的
  `utils/`、`helpers/`、`common/` 或 `core/` 堆放杂物。只有真实复用时才抽取共享。
- 根规范文档用 `UPPER_SNAKE_CASE.md`（`README.md`、`AGENTS.md`、本文件）；
  `docs/` 下的文档用小写 kebab-case；ADR 用 `NNNN-kebab-title.md`。
- Flutter 生成的 `android/`、`ios/`、`linux/`、`macos/`、`windows/` 是平台壳，
  不为命名规范手工重命名其中的生成结构。仓库不支持 Web，也不保留 `web/` 目标；
  HarmonyOS 壳在后续确认支持方式时再增加。

## 6. 工程纪律

- **按步交付**：一次只推进 `docs/roadmap.md` 中当前获得确认的一步。完成、验证并汇报
  后停下等确认，不顺便开始下一步。
- **少而准的依赖**：不引入与当前步骤无关的包、框架或抽象。每个新运行时依赖都要有
  当前需求作理由；`agentic_harness` 用精确版本，每季度对照 changelog 复核一次。
- **策略可配置**：system 前缀缓存、滚动摘要、工具输出截断均是可开关、可配阈值的
  模块，不是写死在页面或请求循环里的常量。
- **凭证据改压缩**：压缩或精简改动必须用同一批任务、同一模型与参数，对比策略前后
  的通过率和约束保持情况；门槛与回滚方法见 [docs/quality.md](quality.md)。
  没有质量数据时，不宣称压缩合格，也不默认启用它。
- **本地与密钥**：会话、历史、配置用 drift 持久化；API Key 只存系统 keychain
  （`flutter_secure_storage`），绝不明文进入 drift、日志、提示词或测试夹具。
- **六端打包**：目标为 Windows 10/11、macOS 27+（M 系列）、Ubuntu 26.04+、
  Android、iOS 和后续的 HarmonyOS。用 GitHub Actions 构建/验证目标平台；各平台的
  构建结论必须来自对应主机与工具链的真实运行，不能拿 Windows 的结果代替
  macOS/Ubuntu/iOS/Android。Web 不建目标。
- **文档同改**：改了边界、命令、依赖、公开接口、策略或当前状态，就在同一次变更中
  更新对应文档。README 面向人，`AGENTS.md` 面向编码代理，两者都要真。
- **Git 发布授权**（用户 2026-12-20 夜间明确指令）：自动执行期间可在每个验证通过的
  里程碑创建本地 commit；**push、创建/移动/删除远端 tag 必须等待用户逐次明确指令**，
  不得因为此前授权过推送就把后续提交自动推送。不得改写已发布的 commit/tag 历史。

## 7. 提交前的七个问题

1. 当前只做了已确认的那一步吗？
2. 新增内容有没有让 UI/业务碰 `agentic_harness` 或 vendor 类型？
3. 新增 token 或新策略的理由、证据和回滚方式写清楚了吗？
4. 稳定前缀是否仍逐字节稳定，动态内容是否留在动态区？
5. UI 的数字、状态和开关是否对应真实数据与真实能力？
6. 边界检查、格式、静态分析和相关测试真的跑过了吗？
7. 文档、路线图与验证结论是否与实际一致，仍未验证的部分有没有明确标出？
