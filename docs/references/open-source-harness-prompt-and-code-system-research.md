# 开源 Harness 提示词系统与代码开发系统调研报告

> 调研日期：2026-12-20（Asia/Shanghai）  
> 适用：SLH（Super Light Harness）提示词系统、模型档案、code 编程开发系统的长期设计参考  
> 性质：**只读调研报告，不是实现声明**。报告里来自参考项目的机制仅作设计证据；SLH
> 当前真实能力以 `README.md`、`docs/requirements-baseline.md`、`docs/roadmap.md` 为准。  
> 版权边界：仅整理结构、原则、短引用与文件路径，不复制整段第三方提示词；复用任何文本/代码
> 前需按各自许可证重新核对。

## 0. 结论先行

1. **成熟 Harness 的“提示词系统”不是一个大字符串，而是请求上下文编译器。** 它由稳定身份、
   工具契约、工作区指令、运行时事实、历史/摘要、技能目录、动态通知与 provider 适配共同
   编译而成；提示词只是最终模型可见的投影。
2. **稳定前缀与易变上下文必须物理分层。** 四家都把“会话内不变的指令”与“工作目录/时间/
   文件更新/摘要”分离，只是实现方式不同：Qwen 用 `SystemPromptLayers` 排序；DeepSeek
   Harness 用带 scope/order 的 section 注册表并只发送新增/变更；OpenCode 用 instruction
   update 追加；Flutter Agent Harness 用生成提示资产 + compaction 层。
3. **工具说明应跟着工具走，不能有孤立指引。** DeepSeek Harness 把 `guidance` 和工具注册
   绑定，工具被限制/隐藏时指引自动消失；Qwen Code 按实际声明的工具面过滤示例；OpenCode
   按存在哪些工具动态插入指引。这比“在系统提示里永远写全部功能说明”节省大量 token，且
   不会教模型调用不存在的工具。
4. **项目指令（AGENTS.md/QWEN.md/CLAUDE.md）是带来源、带预算、可分页更新的上下文文件。**
   三家都做全局→项目/祖先→当前目录层级；DeepSeek Harness 还做 65,536 字节/链预算、去重、
   digest、只发 diff、拒绝隐藏状态标记；OpenCode 在读取深层文件时懒加载并发送 diff。
5. **上下文管理的核心是“选择性保留 + 明确丢弃 + 可核对事实”，不是简单截前后。** 四家都
   有压缩/摘要；Flutter Agent Harness 最系统：结构化 checkpoint、working set、pinned
   steering/operative 原文保护、hide judge、estimate+observed 双通道触发；Qwen Code 用
   明确 XML 结构保留用户原话、文件/代码、错误与修复、待办；OpenCode 保留约 15k 最近
   tokens 与摘要并行；DeepSeek Harness 把摘要当可回放事件。
6. **子代理的价值是“干净上下文 + 独立预算”，不是越多越好。** Qwen Code 明确要求父代理
   只委派有界独立工作、保留关键路径、不得重复子代理工作、整合前复核；OpenCode 子代理
   独立会话且默认深度 1；Flutter Agent Harness 有异步保留子代理、每类模型预算与结果消息；
   DeepSeek Harness 用 scope 限制工具/提示生命周期。
7. **权限、沙箱、网络、审批、工具可见性都是 Harness 必选组件，不是附加项。** OpenCode
   用 `allow/deny/ask` 的 action/resource/effect 规则；DeepSeek Harness 用统一沙箱策略 +
   per-tool guard/审批/取消；Qwen Code 有 approval modes + OS 沙箱说明；Flutter Agent
   Harness 有工具可用性硬地板。提示词里写沙箱事实只用于帮助模型解释错误，**强制执行力
   必须在运行时**，且不能让模型换工具绕过 deny。
8. **编码系统的门槛是闭环验证，不是“能改文件”。** 统一需要：项目发现、读/搜、精准编辑、
   shell、构建/测试、错误解析、重跑与证据、diff/review、回滚/worktree、预算与追踪。只加
   `write_file` + 一段“你很会写代码”提示，无法达到可持续交付。
9. **Windows 只支持 bash 是可行且应强制前置条件的政策。** 用 MSYS2/Git Bash 提供统一
   bash/Unix 工具面；检测不到时必须在启动/首个命令前明确失败并给出安装修复指引，不能
   静默退回 cmd/PowerShell（否则同一提示/脚本在三种 PC 行为不一致）。shell 适配层只能
   做路径/进程/编码必要桥接，不能偷偷改变命令语义。
10. **自动化测试/PC 自动化操作是下一个高价值且高风险的执行层。** 参考实现把浏览器
    （snapshot/click/type/network console/Lighthouse）与桌面（macOS AX、Windows UI
    Automation、窗口截图、键盘鼠标、输入暂停间隙、授权）分开；成熟路线应是“单元/集成/
    build → 浏览器 → 桌面 → 视觉回归”的分层验证，每一层有独立工具、权限、时间/输出
    预算、可重放证据与失败归因，而不是把裸鼠标键盘循环丢给模型。
11. **Qwen/DeepSeek 官方模型的“原厂提示词”有参考价值，但不能直接当质量结论。**
    Qwen Code 的强项是工具面分层、工作流/目标/记忆/技能/工作树与模型特异提示；DeepSeek
    Harness 的强项是插件化提示注册表、事实层、工具 guard、会话事件溯源。SLH 应抽取机制，
    用自己的 code 语料做可否证的 A/B，不整段照抄（也有 token 成本、维护、版本漂移问题）。
12. **SLH 当前最缺的不是更多提示风格，而是 code 执行能力。** 现状已有模型 profile、上下文
    策略、Markdown/高亮、本地配置/DPAPI 和可持久化 UI；参考实现的核心能力（文件工具、
    bash、搜索、LSP、测试执行、审批/沙箱、worktree/checkpoint）还基本未落地。第一步应
    做“窄而完整”的 read/search/edit/bash/test 闭环，而不是先堆记忆/多代理/插件市场。

---

## 1. 调研范围、快照与证据等级

| 名称 | 本地路径 | 远端 | 2026-12-20 快照 HEAD | HEAD 日期 | 许可证 | Git tracked 文件数（量级） |
| --- | --- | --- | --- | --- | --- | ---: |
| Qwen Code | `D:\GitHub\qwen-code` | <https://github.com/QwenLM/qwen-code> | `ae885622fe4afd651f68f72e1989191c2b0cecb3` | 2026-12-20 | Apache-2.0 | 26,042 |
| DeepSeek Harness | `D:\GitHub\deepseek-harness` | <https://github.com/deepseek-ai/deepseek-harness> | `9e7a0955611d0ce6ad198b8b750cbb90ee1d120b` | 2026-12-17 | MIT | 26,078 |
| OpenCode | `D:\GitHub\opencode` | <https://github.com/anomalyco/opencode> | `c3a0e3dea16b4a11c63dc232bf05edd1338c2d85` | 2026-12-20 | MIT | 17,951 |
| Flutter Agent Harness | `D:\GitHub\flutter_agent_harness` | <https://github.com/IstiN/flutter_agent_harness> | `66b206ad8baeaa9f39b064eb8475b6da2fb5a5b1` | 2026-12-18 | MIT | 7,408 |

方法：

- 只读查看四个本地 clone 的 Git 元数据、README/设计文档、核心源码、locale、prompt 资产与
  tool/权限/compaction 入口；未运行其代码、未修改其文件。
- 以本地源码为第一证据；外部网页只用于原理/业界方向校验，不作为这些快照的能力证据。
- 由于各项目迭代很快，任何引用均需附 commit；升级参考仓后应重跑本报告的证据索引。
- 引用格式：`仓库@短SHA:相对路径`（如 `qwen-code@ae885622:packages/core/src/core/prompts.ts`）。
- 本报告是“机制与设计”的调研，不复制完整系统提示。接入 SLH 的提示文本需要自行撰写并从
  同任务 A/B 证据验证。

外部参考：

- [Anthropic, Effective context engineering for AI agents](https://www.anthropic.com/engineering/effective-context-engineering-for-ai-agents)：把 context 当有限注意力预算；推荐最小高信号 token、JIT 读取、compaction、结构化笔记与 subagent 隔离。
- [OpenAI, Computer-Using Agent](https://openai.com/index/computer-using-agent/)：CUA 用视觉 GUI 感知与操作；发布时报告 OSWorld 38.1%；是方向参考，不代表 SLH 可复现。
- [DeepSeek Harness Architecture](https://deepseek-harness.github.io/deepseek-harness/en/reference/index.md)：插件/能力 seam、请求流水线与 session log 的官方文档（与本地 clone 一致）。
- [OSWorld](https://github.com/xlang-ai/osworld)：真实电脑任务的开放评测环境，可用于后续 PC 自动化测试设计参考（本次未运行其基准）。

---

## 2. 四家总览与横向对照

| 维度 | Qwen Code | DeepSeek Harness | OpenCode | Flutter Agent Harness |
| --- | --- | --- | --- | --- |
| 主语言/架构 | TypeScript monorepo + CLI/daemon/web/desktop/多 SDK | TypeScript，Cordis 全插件、能力 seam | TypeScript/Effect/Bun（另有 Rust 重写路径） | Dart/Flutter，CLI + Flutter app + SDK |
| 提示词物理位置 | `packages/core/src/core/prompts.ts` 字符串构造，按 profile/模式/工具/沙箱条件拼装 | 各插件 `ctx.systemPrompt.section/context/variable` 注册，core 只做有序组装 | `session/runner/prompt/system.txt` + `plugin/system-prompt/*.txt` per-provider 覆盖 | `prompts/**/*.md`（frontmatter + 占位符）由 `gen_prompts.dart` 生成 Dart 常量 |
| 稳定/动态分层 | `base → mediaGuidance → contextFiles → appendPrompt → autoMemory` | 有 `order`/`scope` 的 sections、dynamic context 快照、变量；增量 `systemUpdates` | instructions 生命周期：initial/changed/removed；时间/环境等 builtins | 模式提示、上下文注入、compaction 各类独立模板；工作集/注入有独立层 |
| 工具指引 | 按 declared tools 过滤；code mode 与 direct mode 不同 | `guidance` 绑定工具可用性；schema 由工具 registry 投影进 prompt assembly | system.txt 内 `${OPENCODE_TOOL_GUIDANCE}` 按存在工具填充 | prompt 文件 + tool 定义；tool availability 分层开关、load modes |
| 工作区指令 | QWEN.md/AGENTS.md 等 context files；auto-memory 分稳定/易变层 | AGENTS/CLAUDE 候选；用户全局+项目链；每链 65,536 B 预算、去重/digest/刷新 | AGENTS.md→CLAUDE.md fallback；层级加载、嵌套发现、增量 diff | AGENTS/CLAUDE/项目上下文文件 + memory/working set 等专用提示 |
| 工具调用模式 | Direct tools 或 Code Mode `exec` JS 批处理 | Native tools 或 PTC `run_code` 程序化调用 | 直接工具或 Code Mode `execute` JS；权限 deny 可去掉 execute | 原生 function calling；无工具时提供 Markdown fenced JSON `prompt_tools` 兼容层 |
| 权限/审批 | Plan/默认/auto-edit/Auto classifier/YOLO；工具 guard + hooks | pre-execute waterfall + 单调 guards + approval；统一 sandbox policy | action/resource/effect 规则，last-match-wins，默认 ask；可保存批准 | tool availability 硬地板；exec/工具审批层（见 tool availability 文档） |
| 沙箱 | macOS Seatbelt、Linux bwrap/Landlock 等；提示告诉模型沙箱语义 | sandbox seam：local / Windows ACL / 策略，统一 read-only↔workspace-write | 主要依赖权限规则；Desktop/Code Mode 等 | ExecutionEnv/沙箱示例；不是原生 OS sandbox 全家桶 |
| 压缩 | `getCompressionPrompt` 结构化 XML、tool output offload、memory 压力 | compaction 包族：自动、/compact、tool pruner、image offload；事件溯源 | 自动/手动 compaction；保留约 15k token，summary+buffer | 多阶段 structured checkpoint、working set、pinned steering/operative、hide judge、双通道触发 |
| 子代理/并行 | Explore/Review/Workflow/Agent Teams、background、workflow budget | subagent/tool-subagent-control、Agent Teams、scoped registry | subagent 独立子会话、默认深度1、background 回报；per-agent permissions | Subagents 2.0：持久子会话、可寻址/消息/取消、per-subagent model、memory |
| 关键差异化 | 面向 Qwen 的完整产品化功能面：skills/auto-memory/goals/worktree/arena/多家界面 | 一切皆插件的强约束架构、可回放 session log、system prompt 注册表 | 极简清晰的模拟外部产品接口、per-provider prompt、规则式权限 | Prompt-as-markdown + 生成同步；上下文压缩研究最深入；跨平台/Dart 生态参考 |

**读取方式**：不要把四家当四个“提示词模板”。要读的是它们如何把**模型意图、工具契约、
环境事实、历史压缩、权限、成本**组织为可演进的系统。

---

## 3. Qwen Code 深度拆解

### 3.1 提示词 compiler：稳定层 + 动态层的显式排序

证据：`qwen-code@ae885622:packages/core/src/core/prompts.ts` 的
`getCoreSystemPrompt()`、`SystemPromptLayers`、`assembleSystemPrompt()`。

顺序（源码注释明确调用方只能填 slot，排序由唯一 assembler 决定）：

1. **Stable base**：identity、Core Mandates、Task Management、Primary Workflows（软件
   工程任务循环）、Operational Guidelines、tone/style、安全规则、tool guidance、sandbox
   状态说明、action-care 段、tool examples、final reminder。
2. `mediaGuidance`（可选，会话稳定）。
3. `contextFiles`：QWEN.md/AGENTS 等层级内容（显式刷新才重载）。
4. `appendPrompt`（`--append-system-prompt`）。
5. `autoMemory`：每步可更新，放在最后，避免频繁改动让长 prefix 缓存失效。

输入开关：interaction mode（interactive / headless / ...）、model、output style、
todoWriteEnabled、codeModeOnly、prompt tool surface、execution sandbox backend/fs/network、
identity override、appendInstruction、userMemory。

**可借鉴之处**

- 先定义 slot，再在单一 assembler 排序。不要让几十个调用点各自拼字符串。
- 稳定 base 与易变 autoMemory/context 最后一层分离，服务于缓存与回归定位。
- Qwen Code 有 `QWEN_WRITE_SYSTEM_MD` dump、`QWEN_SYSTEM_MD` 全文覆盖、
  `QWEN_SYSTEM_IDENTITY_MD` 身份覆盖；覆盖/写入分开，并在覆盖时不注入默认 identity/style
  以免重复。这是“显式自定义”和“默认行为”的清晰边界。

### 3.2 Base prompt 的核心内容与写作风格

从 `buildDefaultBasePrompt()` 与 `getSoftwareEngineeringTasksSection()` 可提炼：

- **Core Mandates**：先读上下文再行动；遵循项目约定；不假设文件内容；不超出用户范围；
  保护已有工作；denied call 不可换路径绕过；评论默认只写“why”；验证要服从项目要求。
- **软件工程循环**：Plan → Implement → Adapt → Verify → Report outcomes faithfully。
  明确“不盲目重试；失败先读错误/检查假设；不要为不可能场景加防御；小范围优先；
  不把未运行或失败的检查说成通过。”
- **使用工具**：优先专用文件/搜索工具而不是 shell 代替；独立调用并行；文件路径要求
  绝对路径（Qwen 自己的契约）；interactive commands 要避免，非交互化；后台进程要遵守
  `is_background`，不要加 `&`；对长日志用 monitor；子代理不要重复工作；被权限拒绝
  要尊重，不得绕道。
- **安全/可逆动作**：`getActionsSection()` 要求对破坏性、不可逆、外部可见动作先说明/
  确认；已有授权只在原范围有效；不要绕过 safeguards。
- **Sandbox 说明**：Seatbelt/bwrap/Landlock/容器等按运行时注入，且提醒 EROFS/EACCES
  可能来自沙箱，要求报告而不是换路径绕开。

### 3.3 工具面与模型特异提示

工具名来自 `packages/core/src/tools/tool-names.ts`；清单显示能力面极广：
`read_file/write_file/edit/glob/grep_search/list_directory/run_shell_command/todo_write/
save_memory/manage_memory/search_memory/agent/skill/enter_plan_mode/exit_plan_mode/
web_fetch/web_search/lsp/ask_user_question/...`，以及工作树、workflow、artifact、
goals、cron、team/agent arena 等。

值得吸收的设计：

- **模式感知的工具说明**：direct mode 与 code mode-only 的 `Using Your Tools` 文案不同；
  `gateToolGuidance()` 根据实际声明的工具 surface 删除不可用的说明和 `<example>`。
  “工具不存在就不应出现在 prompt 中。”
- **优先专用工具**：`read_file` 替代 cat/head/sed，`edit` 替代 sed/awk，`glob/grep` 替代
  find/grep，shell 只用于系统/终端操作。这是提示词层降低误操作与输出噪声的关键。
- **模型特异**：对 `qwen4-max` 有 `QWEN4_MAX_PLAIN_LANGUAGE_GUIDANCE`；不同模型有不同
  tool-call examples（`qwenCoderToolCallExamples` 等），并过滤不兼容示例。可借鉴为
  “provider profile 覆盖块”，但要避免示例过度增长。
- **Code Mode**：通过 `exec` 运行 JS，把独立搜索/读取用 `Promise.allSettled` 批处理，
  只把需要看的输出 `text()` 返回；降低来回轮次、隐藏中间值。代价是额外 SDK/沙箱/调试
  语义，SLH 应在基础直接工具闭环稳定后再评估。
- **并行/后台/取消**：说明何时 `is_background`、何时用 monitor、不要重复子代理工作、
  被拒绝不绕过。权限是 runtime 强制而非仅提示。
- **Workflow/Goals/Arena 等高级编排**：`README.md` 列出 Agent Teams、Dynamic Workflows、
  Goals（带 verifier 的 token-budget 持续执行）、Arena（worktree 比较）、auto-memory、
  skills/curator；这些可以成为 SLH 后续候选，但不应一次性进入默认提示与默认开能力。

### 3.4 工作区指令、memory、subagents

- `prompts.ts` 中 context files（`QWEN.md`/`AGENTS.md`）作为 stable-context 层注入，
  append 注入在 memory 前后有明确顺序。
- `packages/core/src/memory/prompt.ts`：有明确的 memory 类型/分类/关键词/使用场景与
  index 预算；作为“目录/使用规则”而非常驻全量知识；有 frontmatter 示例与严格字段约束。
- `docs/design/2026-07-16-subagent-prompt-guardrails.md`：明确只委派有界独立任务，
  关键路径自己做，不重复，写代码的并行代理要有不相交写入范围，父代理必须复核结果；
  Explore 去掉写/memory/question 工具；fork 不应默认 commit。这些应直接进入 SLH 的
  code 模式父代理指令与子代理工具 allowlist。
- `getCompressionPrompt()` 是结构化 XML checkpoint（intent、technical concepts、files/
  code、errors/fixes、problem solving、all user messages、pending、current work、
  next step）；要求保留用户原话、文件/函数/错误与修复，明确“摘要会成为唯一记忆”。
  可借鉴结构，但不应照抄其全部 token 量。

### 3.5 评价

Qwen Code 的“原厂优势”不是单独几段文字，而是围绕 Qwen 模型工具调用习惯、语言风格、
工具 schema、skills/memory/工作流形成了一套完整产品化 harness。对 SLH 的直接启发：
**把工具指引/示例写成可条件编译的 profile 片段，用工具清单与模式验证 prompt 与实际
工具面一致**；并优先改写工作循环与验证纪律，而不是抄它的全部功能风格。

---

## 4. DeepSeek Harness 深度拆解

### 4.1 “一切皆插件”：提示词是注册表编译结果

证据：`deepseek-harness@9e7a0955:packages/core/system-prompt/README.zh.md`、
`src/index.ts`、官方架构文档。

- `ctx.systemPrompt.section({name, order, text, complete?, replacement?, retirement?})`
  注册有稳定名字的 section；同一作用域同名后者覆盖，scoped override 可针对单个 Agent，
  兄弟作用域互不影响。
- section 按数值 order 再按 name 排序；文本可为函数，对同一 assembly 求值；支持
  `{{variable}}`；`interpolate:false` 保留字面模板（例如工具文档中的花括号）。
- `complete` 段进入时发通知并取代此前所有 system sections；离开时恢复普通段并明确
  撤回。普通替换/退役有通知，历史消息不重写。
- **只向 Session 发送新增/变更的系统文本**；未变指令保留在历史。首次尝试写普通增量，
  compression 后首尝试写重建 system head。来源变化在下次 assembly 生效；retry 复用
  同一 assembly，避免一次请求重试期间 prompt 漂移。
- 每个 Session 的模型可见历史从 append-only session log 重建。官方强调
  “**Model-visible means logged**”：所有进入模型的输入都必须是事件，能回放。
  这是比“内存里拼 prompt” 更强的可追责/可复现设计。

对 SLH 的启示：不必马上做 Cordis，但应在现有 `PromptAssetRegistry` 上引入
section/condition/version 机制、来源与生命周期；至少做到 prompt 组件可组合、可审计、
不可悄悄改变已承诺前缀。

### 4.2 工作区指令：持久 user context + 预算 + diff

证据：`packages/context/agent-instructions/README.zh.md`、`src/*`。

- AGENTS.md 兼容；候选还包括 CLAUDE.md、`*.local.md` overlays；用户全局链
  (`$DSH_HOME/AGENTS.md`、`<agentsHome>/AGENTS.md`) 与项目链（根→cwd）分开预算；
  默认每条链 65,536 字节，单源最大 1 MiB。
- 预算策略优先保留最具体文件：先丢宽泛文件，再截断最后一个文件，最后回退到预算通知；
  通知明确被省略/截断的路径。
- 注入为带来源的普通 user-role 持久消息（`<system-reminder>` 框架），模型可见文本中
  用户内容里的字面 `</system-reminder>` 会转义以防逃逸。
- 初始加载后不持续 watch 外部编辑；成功 read/write/edit 命中深层目录会触发新文件；
  digest 去重（CLAUDE.md 与 AGENTS.md 相同只展示一次）；变更发 replacement/removal。
- 不用 shell `cd/ls` 推断文件系统触碰：因为每次 shell 是新进程；只沿结构化文件工具
  活动传播。这是非常务实的安全/正确性决定。

### 4.3 工具、提示贡献与执行流水线

证据：`packages/core/tools/README.zh.md`、`packages/shell/tool-bash/src/index.ts`、
工具包列表。

- 工具定义包含 name/description/参数 schema/output schema/execute/host/timeout/display。
  注册后自动进入当前 assembly 的 ToolSchema 集；权限隐藏一个工具时其 `guidance`
  一起不渲染；指引可指向另一插件的工具而无需硬判断是否存在。
- 执行序列：`tools/pre-execute` waterfall 决定 allow/deny/ask → 单调 guards → execute
  包装（timeout/retry/并行安全）→ `post-execute` 可改/阻断 → `finalizeContent` →
  `tools/result` 仅观测。被拒绝/取消/超时/异常都转结构化结果，不弄崩整个 turn。
- **每个 Agent 在每个模型步骤**对可见工具集做快照（`ToolStep`）；模型响应期间新增/
  替换工具下一步才生效；step 内的调用只执行声明过的确切 definition；未知/被限制工具
  不落入另一个版本。
- 典型工具包：fs 的 `read/read_image/write/edit/apply_patch` + `glob/grep`（ripgrep）
  + `str_replace_editor`；bash/pwsh 与持久终端；LSP；todo/goal/plan；subagent/team；
  skill/workspace-dependencies；web/websearch；jobs/schedule；present/document；
  experimental worktree/terminal；testkit。Native registry 直接暴露工具，PTC 暴露
  `run_code` 程序化 SDK。
- 工具 `bash` guidance 只有一句：“Check the [exit code: N] marker on every bash result;
  investigate failures before moving on.” 其余参数/语义放 schema/工具文档中。这体现
  “少而精的常驻提示，操作细节靠近工具定义”。

### 4.4 Bash / 沙箱 / 审批 / 长时任务

- `bash-local`（POSIX）每条命令新进程、非登录 `bash -c`、不读 rc；默认 120s 超时
  (最大覆盖 600s)、每流 maxOutputBytes 64,000、spill 上到 64 MiB、3s grace；
  默认设 `NO_COLOR=1 TERM=dumb PAGER=cat GIT_PAGER=cat`；cwd、后台句柄、取消、
  timeout/overflow 分类和 spill 恢复都是执行器责任。Windows 另设 pwsh 执行器，
  但 SLH 按用户政策只统一 bash（MSYS2/Git Bash）。
- `sandbox-policy`：部署默认（fail-safe read-only）+ per-session override，写入会话
  事件跨重启保留；模型看到“当前模式和可写工作区”的运行时事实，但不看能力清单；
  每次受限 bash/fs/terminal 调用解析同一策略；授权目录、symlink/物理路径、Git worktree
  外 Git dir 等都会有明确边界。Windows ACL 沙箱与进程沙箱能力不同，文档明确告知
  限制，不假装等同。
- `computer-use`：macOS CUA 与 Windows CUA（Windows UI Automation）分 provider；
  Windows 默认可读 AX（2000节点/25深度上限）、窗口截图、键鼠、文本输入/粘贴/按键、
  app/窗口选择及授权、输入间隙（quietForMs/maxWaitMs）与技能开关；macOS 有 AX、截图、
  helper 签名/权限引导；`app-cast`、动画提示、CUA MCP。把“观察/授权/输入间隙/失败恢复”
  当核心产品面而非 demo。

### 4.5 Compaction / skill / planning

- `compaction/` 是包族：自动摘要（token pressure）、`/compact` 手动、tool-result pruner、
  image offload、deferred system compaction；采用 append-only session event。
- skill：统一注册表合并项目/用户/自定义根，`SKILL.md` 或 flat `<name>.md`；frontmatter
  有 name/description/whenToUse/disable-model-invocation/user-invocable；目录常驻条目小、
  全文按需加载；`tool-skill` 加载全文；root 优先级明确；skills 可被 scope 限制。
- Plan/goal 是插件模式：plan 模式下只读/特定工具面；goal tool 可跨 rounding 继续直到
  条件满足并消耗预算；这些都与 system prompt sections 绑定生命周期。

### 4.6 评价

DeepSeek Harness 最值得 SLH 借鉴的是 **可组合、可撤销、按作用域生效、按步骤冻结的
提示/工具生命周期**，以及 **append-only event log + 统一 sandbox/approval pipeline**。
它的插件体系对 SLH 现阶段的薄内核偏重；不应直接引入 Cordis 大框架，而应抽取：
section 版本/来源/lifecycle、per-step tool snapshot、guidance 随工具隐藏、上下文预算与
diff、安全策略 canonicalization。

---

## 5. OpenCode 深度拆解

### 5.1 多 provider 提示策略

证据：`opencode@c3a0e3de:packages/core/src/session/runner/prompt/system.txt`、
`src/session/system-prompt.ts`、`src/plugin/system-prompt/{AGENTS.md,*.txt}`。

- 极简基础 system.txt：身份+工具可用性；Harness 规则（GFM 输出、`<system-update>` 是
  harness 指令、`<background-result>` 是异步结果而非用户发言、独立工具并行）；
  动态 `${OPENCODE_TOOL_GUIDANCE}`；沟通风格；代码库变更原则。
- `render(prompt, tools)` 按实际 tools 数组插入：shell 存在才说“优先专用工具/不要用
  echo 分隔符”；write/edit 存在才写其专门使用规则。这是最小化常驻提示的正面案例。
- Provider-specific overrides：`gpt*.txt`、`anthropic.txt`、`kimi.txt`、`meta*.txt`、
  `trinity.txt` 等不同族：有的只追加一小段（如 Anthropic 代码评论、Kimi 委派），有的
  完整替换成较长风格/自主性/验证/沟通版（GPT 系列），有的用 meta-ember 严格控制范围/
  输出长度；说明统一 harness 核心 + per-provider style 分层是现实需求。SLH 的两个目标
  模型（DeepSeek、Qwen）应各有 profile prompt pack，而不是同一个 prompt 假定通用。
- `docs/agents` 规则要求更新 system.txt 或 override 中高层 harness 指令时同步更新所有
  override，防版本漂移。SLH 需要同样 drift tests。

### 5.2 指令发现与增量更新

- `instruction-discovery.ts`：全局/项目 AGENTS.md；同目录无 AGENTS 才用 CLAUDE.md
  fallback；配置 instructions 可 file/glob/URL；加载从 workspace 向上到 project root，
  渲染顺序全局→最具体→...；docs 给出精确层级与顺序。
- instruction state/render：initial 注入所有，变更时发送 patch（有 unified diff 或替换
  全文，取更短者）；移除发“no longer apply”；嵌套目录文件在读取/列目录时懒加载；
  临时读失败保留旧指令不当作删除；移动 session 重新对账。
- 工具文档 `tools.mdx`：read 默认 2000 行/50 KiB/page、单行截 2000 字符，图像/PDF；
  grep/glob 结果上限与超时；edit exact-once；write 可格式化；patch 用于 GPT 模型；
  shell 默认 2min、workdir、background 无 timeout、输出完整保留到 managed file；
  question/skill/subagent（后台、默认深度1、返回 sessionID 继续）、execute Code Mode；
  browser 是桌面 App 绑定，有 tab/navigation/snapshot/click/type/screenshot/console/
  network/perf/heap/Lighthouse，页面内容是 untrusted。

### 5.3 权限模型

证据：`packages/core/src/permission/policy.ts`、`services/site/.../permissions.mdx`。

- Rule = action/resource/effect（allow/deny/ask）；默认无匹配=`ask`；层叠 base→agent→
  session→配置顺序，**last-match-wins**；`fallback` 只结算 ask、不覆盖明确 deny/allow。
- 资源通配 `*`/`?`；路径标准化、Windows 大小写不敏感处理；一个多路径 patch 中若有
  any deny 即 deny，否则 any ask 即 ask；shell permission 由命令 scanner 拆出多个
  command 逐一匹配；外部目录、MCP server/tool、skill、agent、web fetch/search、image
  model 都有对应 action resource。
- 这种规则模型清晰、可测试、可解释，且对多工具批量动作保守（deny 优先于 ask/allow）。
  SLH 可先实现小集合：read/edit/shell/subagent/test/browser/desktop/network，
  使用 canonical path+argv/command rule，而不是仅靠提示模型“小心”。

### 5.4 压缩

- 自动+手动；默认保留约 15,000 tokens 的最近对话 + 旧对话摘要；buffer 默认 15% 且至少
  16k；自动后台摘要预热；保留会话模型自己总结（可配 `agents.compaction.model`）；
  长期会话后续基于已有 summary 更新；支持 provider 报错时恢复一次。

### 5.5 评价

OpenCode 的强项是**可读、可组合、可配置的外部契约**：provider prompt 分层、动态
工具指引、基于 action/resource/effect 的权限、instruction diff、清晰的工具说明与
UI/文档一致。SLH 做 code 系统时应优先吸收这种“规则引擎 + 简洁工具契约 + 可测试
provider prompt pack”的组合。

---

## 6. Flutter Agent Harness 深度拆解

### 6.1 Prompt 资产管理

证据：`flutter_agent_harness@66b206ad:docs/agents/prompts.md`、
`lib/src/prompts/prompt_overrides.dart`、`prompts/**/*.md`、`scripts/gen_prompts.dart`。

- **所有 LLM prompt 是 `prompts/**` Markdown 文件**；Dart 里不写 prompt 字符串字面量：
  YAML frontmatter（name/description）+ body + `{{placeholder}}`；生成到
  `lib/src/prompts/prompts.g.dart` 与 `flutter_app/lib/prompts.g.dart`；签入生成物；
  `prompts_sync_test.dart` 防止资产/生成物漂移。
- `PromptOverrides`：CLI YAML `prompts:` 可覆盖系统模式 prompt/compaction prompts，
  支持文件或 inline；仅白名单名称；未知名/空值/冲突 alias 抛 ConfigException；默认
  override 空结果应与内置逐字节一致。
- 模式文件：`mode_code.md` 短而明确（“Fa ... never refer to yourself as pi/Claude ...
  cwd ... read/write/ls/bash ... concise”），`mode_architect/review/pi` 分离（按任务
  角色分流）；`tools/*.md` 为工具调用格式、ask/checkpoint/rewind等；`task/agent_*`
  为子代理类型；`compaction/*` 独立。
- 通用 prompt-based tool calling wrapper：对没有原生 function calling 的模型，
  在文本流里注入 fenced ```` ```tool_call ```` JSON 指令，并解析回来；无工具时不注入，
  保持 byte-identical passthrough。SLH 两个目标模型都有原生 Responses/Messages tools，
  不应默认用文本 fence，但可作为 fallback 的兼容设计参考。

### 6.2 Compaction 是本报告中最系统的样本

文件：`prompts/compaction/*.md`、`docs/compaction.md`、`docs/knowledgebase/...issue-148...`。
机制（按文档与模板标题）：

- **触发双通道**：`estimate`（本地字符/4估计）与 `observed`（provider-reported
  usage.input+cacheRead）取压力 max；observed-only超限可 FORCED。阈值默认
  `window - reserve`、`reserve≈6.25%` 比例带（floor legacy 16Ki）；keepRecent≈window/8
  cap 131072；支持 triggerRatio/reserveTokens/keepRecentTokens。
- **多阶段/结构化**：`summary_system` + `summary`（首轮完整 checkpoint）+ `summary_update`
  （折叠新消息到 previous-checkpoint）；`structured_checkpoint`；`working_set.md`
  把 agent 自己的 decisions/red list/next steps/rules 存成 working_set 工具并 pin 到
  每请求系统提示；`pinned_operative`（技能 operative lines 原文保留）；
  `pinned_steering`（任务提示和最新 steering 永不隐藏）；`context_hygiene`/
  `recall_hygiene` 限制读多长/何时搜索；`hand_over` 让 successor 接续；`hide_judge`
  让小模型选择隐藏的上下文 record；`branch_summary` 处理导航放弃分支。
- 工具输出/长结果通过 `spill/user_read_instruction` 等接入可重读文件；memory/working
  set 与 session 持久化分层；模型可读“honest notices”知道哪些范围被隐藏。
- 关键哲学：**保留原文约束/用户意图、精确事实、未完成的义务**优先于压缩比分；
  不要把摘要当作唯一事实来源；被隐藏的内容有 pointer/可重读；状态改为结构化工具/
  working set，不能只靠自然语言摘要。

### 6.3 工具可用性与加载模式

`docs/tool-availability.md`：

- 工具 availability 分层 global→project→session→runtime，deepest wins；**能力是硬
  地板**（平台/环境没有的不能通过 config 打开）；未知 id 只警告不致命；坏配置文件
  保留最后好的 scope。工具名字包括 read/write/edit/ls/bash/bash_job/lsp/web_search/
  web_fetch/memory_*/task*/ask/working_set/others/browser/mobile 等。
- load modes：`default` 只预载核心 12+session_search 等，其他 deferred 通过 `others`
  发现/按需挂载；`pi` 只读/写/编辑/bash（benchmark 形状，无 discovery）；`omp` 多 tools。
  核心思想 = 启用 ≠ 常驻 schema；工具可用性与 schema 体积分开治理。
- **工具族按平台/权限动态出现**：browser 仅浏览器 extension 连接时存在；mobile.* 仅
  Android 相应 flavor/权限；lsp 仅 transport；unknown/unavailable 有诚实原因。
- Subagents 2.0：独立 JSONL 子会话、可寻址、消息、异步通知、per-type model、
  默认子代理不给 task 工具（禁嵌套）；long-term memory 由独立 package/存储。
- Android automation：`mobile.launch/logs` store tier；`mobile.hierarchy/tap/swipe/
  text/screenshot` 需 sideload god tier（AccessibilityService/MediaProjection），
  `mobile.shell` 需 Shizuku；权限与 consent 明确，不静默降级。

### 6.4 评价

FAH 是最适合 SLH 的“同语言、同 Flutter/Dart 生态”参考：prompt-as-markdown 生成与
drift 测试、工具可用性分层、compaction 结构化研究、按需 memory/working set、可用性
与平台能力地板都直接可学。注意它的能力规模与 Flutter app 体量也已很大（7,408 个
tracked 文件），SLH 应**选取机制而非复制全部子系统**；其 `lib/` 纯 Dart、IO 通过
ExecutionEnv、测试/覆盖率/生成物检查的纪律尤其值得沿用。

---

## 7. 提示词系统综合设计（SLH 建议）

### 7.1 推荐分层与顺序

```text
A. 稳定身份/安全底座（session 内 byte-stable）
   A1 身份 + 产品定位 + 交互语言
   A2 安全红线、工具权限/不可绕过、诚实报告
   A3 软件工程工作循环：计划→实现→适配→验证→报告
   A4 通用工具礼仪（专用优先、并行独立、避免交互式命令、后台约束）

B. 工具契约层（随实际可用工具集编译）
   B1 每个工具的 schema（name/description/params/result/错误语义）
   B2 只在工具存在时注入的 guidance / 小例子
   B3 权限模式/沙箱有效策略的运行时事实（description，不是授权本身）

C. 工作区指令层（稳定到可显式刷新）
   C1 全局用户规则 → 项目根→cwd AGENTS/QWEN/CLAUDE → local overlays
   C2 去重、来源、预算；超预算说明省略/截断；变化发替换/撤回通知

D. 会话/长期记忆层（显式、版本化、可删）
   D1 摘要 checkpoint + working set / pinned constraints
   D2 技能目录只列 index；全文按需 load_skill
   D3 memory 条目按 provenance/作用域检索；无隐藏全局注入

E. 动态运行时事实（canonical JSON/明确标签，尽量放 user-role context snapshot）
   E1 cwd、OS、bash/msys2 版本、路径约定、git 状态（按需）
   E2 当前模型/profile/窗口/输出预算/策略开关、当前时间/时区
   E3 文件引用/附件内容、后台任务、审批状态

F. 本轮输入与工具结果
   F1 用户文本/结构化附件（untrusted)
   F2 工具结果（bounded，标明 exit code/截断/溢出文件）
   F3 当前目标/子代理任务/验收标准
```

**R3 必须可验证**：A/B 中稳定部分以版本化规范字符串生成、sha256；同一 session 不同轮
次（摘要/上下文文件未更新时）的 prefix hash 必须一致。任何动态字段误入 A 区应失败测试。

### 7.2 提示资产格式与版本治理

- 采用 FAH 式外部资产：例如 `assets/prompts/<profile>/<slot>.md`，frontmatter 写明
  `id/version/owner/modelFamilies/toolRequirements/tokenBudget/description/evidence`。
  构建脚本生成 Dart 常量或从资产加载；禁止在业务代码里散落 prompt 字面量。
- 分层 manifest：`promptPack` = `base` + `developerRules` + `tool guidance`
  （由 tool registry 提供）+ `modelStyle` + `compaction set` + `mode overlay`
  (`code/architect/review/plan`) 的组合；profile 固定 `promptPackId@version`。
- “同会话固定版本”：从会话 profile snapshot 固定；不能在流式中悄悄热更新。显式
  设置变更要发 replacement/retirement，或等新会话。
- 模型包：
  - `deepseek-code.v1`：借 DeepSeek Harness 的清晰身份/tool schema 共置、少而精 guidance；
  - `qwen-code.v1`：借 Qwen Code 的简洁直接、工程循环、模型特异示例与工具面门控；
  - 共用 `base` 与 `code workflow`，modelStyle 作为独立可替换 pack。
  - 不要一开始复制长 prompt；以最小高信号起草，逐失败加入规则，并保留新增前后 A/B。
- 供应测试：snapshot 测试 + prompt asset/生成物同步测试（FAH 模式）+ `assemble()` 拒绝
  未知变量/冲突/不完整 complete；validation 在请求前发生。
- 所有条件：工具不存在 → 指引/例子消失；能力 disabled → prompt/schema/calls 都为 0；
  沙箱模式/权限影响说明只描述真实有效策略。

### 7.3 两个目标模型的提示词策略

- DeepSeek / Qwen 官方仓库里的 prompt 是“原厂验证过的起点”，但 SLH 的任务分布、
  工具集、输出规范、上下文压缩与预算不同。将机制拆成可测试的模块，而不是整段复制。
- 建议先建立**同一任务、同一工具 schema、同一验证器**的三臂：
  `slh_balanced_v1`（最小基础）、`deepseek_style_v1`（学 DeepSeek Harness 的简洁/
  schema 共置/工具 guard 反馈）、`qwen_style_v1`（学 Qwen Code 的工程循环/工具用法/
  模型风格）。对应模型分别报告，不混均值。
- 质量指标：任务通过率、硬约束回归、工具调用数/回合、prompt tokens、输出 tokens、
  TTFT/总耗时、上下文压缩后质量、无效调用/权限拒绝/重试、恢复能力。任何 prompt
  增加都要回答 R1（换来什么行为）；用同一语料、种子、窗口/输出上限，记录版本。
- 对 provider 的工具协议差异（OpenAI Responses vs Anthropic Messages）与模型族差异
  用 adapter/profile 处理，不把模型名字硬编码进 base prompt。

### 7.4 反模式（应明确禁止）

- 把所有工具说明、MCP/扩展能力、技能全文、历史日志都常驻 system prompt。
- 在稳定前缀中插入时间戳、随机 ID、当前 token 数、每次重算的目录列表。
- 读不到工具就只靠提示“假装能调用”；工具被 deny 后教模型换 shell/别名绕过。
- 摘要只写自然语言“做了什么”，丢掉精确路径/参数/错误/用户原话/未完成义务。
- 让父代理重复子代理工作；子代理无限嵌套/无预算/共享写范围。
- 无证据地把“模型原厂 prompt”或参考项目自报 benchmark 当作 SLH 的结果。

---

## 8. Code 编程开发系统：目标能力全景

### 8.1 闭环与 agent loop

最小可用编码循环：

```text
理解请求/验收标准
  → 只读发现（目录/文件/AGENTS/构建配置/git 状态）
  → 方案与任务清单（必要时 plan mode）
  → 小块编辑（read-before-edit；精确 patch）
  → 运行项目规定检查（格式/分析/单测/集成/E2E）
  → 读失败、修复、最小重试（不能盲重试或伪造绿色）
  → 复核 diff/安全/范围/文档/成本
  → 用证据报告结果
```

参考依据：Qwen Code 的 Plan→Implement→Adapt→Verify→Report；FAH 的
`mode_code`/`working_set`/compaction；OpenCode 的 tool contracts/permissions；DSH 的
append-only log/tool pipeline。SLH 应把这个循环写进 code prompt，但退出/验证条件由
运行时（工具、测试、预算、审批）强制。

### 8.2 组件清单（从内核到外围）

| 层 | 必须组件 | 关键语义 | 第一阶段建议 |
| --- | --- | --- | --- |
| 1. Workspace | workspace root/cwd 判定；repo/git 检测；真实路径/canonical path；忽略规则；worktree | 所有工具共享同一执行世界；cwd 变动通知；不越界默认 | 必做：session workspace 固定 cwd；git status 只读；后续 worktree |
| 2. Instruction/Memory | AGENTS/QWEN/CLAUDE 层级、预算、去重、来源/变更；working set；长期 memory 默认 off | 指令是持久 user-role 上下文、小预算，按需 | 先做 AGENTS 层级+预算；working set 后置；长期 memory 默认 off |
| 3. Read/Search | read(paged/numbered)、list_dir、glob、grep、图片/PDF | 先读后改；限制行/字节；工具输出 bounded/spill；不盲猜文件 | 必做 read/list/glob/grep，支持 CJK/二进制识别 |
| 4. Edit/Patch | write/create、exact edit、apply_patch、diff preview、hash/并发检测 | 精准、最小 diff；read-before-edit；冲突重新读 | 必做 apply_patch/edit/read-before-edit；dirty hash guard |
| 5. Shell | **统一 bash** 后端、cwd、timeout、cancel、stdout/stderr 上限、spill、后台 job、exit code | 不读用户 rc；可预测非交互；环境清洗；Windows 必装 MSYS2/Git Bash | MVP 必做；Windows 前置检查与错误指引；PTY 后续 |
| 6. Build/Test | 从 manifest 发现命令；run_tests/format/analyze/build；结构化报告解析；flaky retry；coverage/artifacts | 不假设标准命令；一次只跑必要范围；失败保留输出路径；报告事实 | MVP：bash 执行已有命令 + 明确结果；随后专用 test runner/解析器 |
| 7. Code Intelligence | LSP diagnostics/定义/引用、符号搜索、诊断缓存 | 结果有版本/文件定位；不能依赖过期所有仓索引 | 后续做；先 grep/glob + test feedback |
| 8. VCS | git diff/status/log、worktree 隔离、checkpoint、restore | 不自动 commit/push；不移动用户历史；安全回滚 | MVP git diff/status；worktree/checkpoint 后续 |
| 9. Approval/Sandbox | action/resource/effect 权限、默认 ask、read-only/workspace-write、网络策略、secret redaction | 强制在运行时；deny 不可绕；模型可见事实 | MVP 小规则集 + read-only/workspace-write + deny for push/key |
| 10. Context/Budget | token ledger、稳定前缀缓存、compaction、tool result slimming、spill、per-tool schema budget | R1–R6；未知显示 unknown；可观测 | 复用既有策略+qyt；加 prompt/工具预算账本 |
| 11. Automation | Browser tool（snapshot/click/type/console/network/screenshot）；Desktop CUA（UIA/AX/input）；Mobile/ADB 后续 | 先观察再动作；显式权限/输入间隔；截图+AX 双通道；失败可重放 | 先浏览器只读观察+截图；Windows CUA 作为重点；逐步打开输入 |
| 12. Observability | append-only run log、工具起止/用时/退出码、压缩/预算事件、artifacts、脱敏导出 | 每个模型可见输入可从日志重建（学 DSH） | MVP 本地事件/产物；导出默认 off |
| 13. Extensibility | capability manifest、真实开关、scope/budget、tool registry、skills/hook 后续 | 默认 off；关闭零影响；无假 UI | P2 已有 manifest/budget 骨架，code MVP 不接 MCP/ACP |

### 8.3 统一 Bash（Windows 必装 MSYS2 / Git Bash）设计

这是用户的明确平台政策；所有 OS 的模型/prompt/工具 schema 只承认一种 shell 语义。

**前置条件**

- Windows：必须已安装可控的 MSYS2 或 Git for Windows 的 bash（通常
  `C:\Program Files\Git\bin\bash.exe` 或 MSYS2 的 `usr\bin\bash.exe`）。安装流程应提供
  明确步骤、版本检测和修复提示；SLH 启动时或进入 code 模式前 fail-closed，不能悄悄
  使用 cmd/PowerShell/WSL。三条 PC 平台统一用 bash 与基础 Unix 工具；不承诺没有
  `grep/sed/awk/coreutils` 的裸环境。
- 需要显示状态：`bashPath`、版本、MSYSTEM（Git Bash vs MSYS2）、是否为受支持 shell；
  用户选择可覆盖但必须有校验（可在设置页显示；路径不一定是密钥）。

**执行契约（参考 DSH `bash-local` 的保守设计）**

- 每次工具调用一个全新非交互 bash 子进程（如 `bash --noprofile --norc -c`；Windows
  通过已解析 bash.exe 或可执行封装，避免依赖 model 拼 cd）。默认 cwd 为 workspace；
  提供 `workdir` 参数而不是要求模型 `cd`；后台进程用受管 job API，不要附加 `&`。
- 限制：默认 timeout（例如 120s，可显式覆盖到上限）、最大 stdout/stderr bytes、
  超限 spill 到本地 artifact 并给模型路径；`exit code` 必须总是呈现（如
  `[exit code: N]`），非零/超时/取消返回结构化结果而不是假装成功。
- 环境：默认 `NO_COLOR=1`、`TERM=dumb`、`PAGER=cat`、`GIT_PAGER=cat`；不读用户 rc
  以保证可重现；过滤 secret 环境；无人值守禁 interactive TTY 命令；PTY 工具独立后续。
- 路径：模型工具参数用 workspace-relative URI/绝对路径要统一规范化；Windows 下
  MSYS2 路径（`/c/...`）与 Win32 路径（`C:\...`）转换只发生在 shell 适配器边界，
  文件工具仍用 canonical Win32 path；显式处理空格/引号/Unicode/CRLF；不要让每个工具
  自己猜转换。
- 信号/取消/超时：Windows Job Object/进程树管理（参考 DSH subprocess range 与 grace），
  Unix process group；取消先终止整棵进程树，再标 cancelled；不能只 kill 顶层 bash。
- 沙箱/权限：统一 policy 决定 read-only/workspace-write/额外可写目录；Windows 的进程
  沙箱/ACL 能力差异必须写入 capability matrix，不能宣称与 Linux bwrap 等价。
  网络默认策略与私网 HTTP opt-in 分开；shell 只做实际策略约束。
- 输出：无 ANSI/分页器噪声；保留原始输出到 artifact（限大小）；tool result 有截断标记/
  总字节/退出码/是否超时/是否溢出文件；tool guidance 提醒“每次检查 exit code，失败先
  调查，不盲目重试”。

**提示词/工具 schema**

- schema 写明唯一 shell 是 bash、cwd 语义、timeout/background/输出上限；不要同时在
  prompt 里教 cmd/PowerShell 命令。
- Windows-only 特殊说明（Git Bash 路径、MSYS2 安装缺失时无法运行）应作为动态环境事实
  或工具错误/修复提示，不要写进长期稳定身份段；稳定工具契约可写明统一 bash 政策。
- MSYS2/Git Bash 是 Windows 平台运行前置条件；建议 README/首次运行设置页/`SLH_PROFILE`
  验证/工具启动错误四处一致显示，避免模型自己猜环境。

### 8.4 自动化编码与测试：建议的具体流程

1. **Preflight**：确认 workspace、bash 可用、git 状态、已有 dirty changes、读取
   README/AGENTS/构建 manifest；不覆写用户未提交修改。
2. **Discover**：用 glob/grep/read 最小范围收集；不把整个仓库 dump；必要时 LSP
   诊断/引用；记录证据路径。
3. **Plan**：复杂/多步才 todo/working_set；明确验收/验证命令；不将内部思考当输出。
4. **Edit**：read-before-edit、exact old match、apply_patch 小 diff；改完读取 diff；
   不重构范围外文件；不新增无必要抽象/依赖。
5. **Verify**：
   - 先运行与改动最相关的现有检查（单测/目标包），再扩大到项目 required gates。
   - 命令来自项目 README/manifests（`pubspec.yaml`/`package.json`/`Cargo.toml`/
     `pyproject.toml`/`go.mod` 等），不凭模型默认猜；
   - 保留 stdout/stderr、exit code、耗时、截图/视频/报告 artifact；失败如实报告，
     不能改测试断言/检查配置去制造绿色（除非任务本身就是改测试且合理）。
   - 重试仅针对可解释的瞬态（命令超时/锁/端口）且次数有限；代码错误先读错误。
6. **Regression/Review**：检查 diff、生成文件、lockfile、跨平台路径、secret、性能。
7. **Deliverable**：给文件行号/验证命令/结果/未验证项/限制；不清空用户改动；commit/
   push 只在明确授权下。

**测试分层**

- L0：静态/编译/format/analyze；
- L1：单元测试（快、确定性、每次改动可跑）；
- L2：集成/契约/数据库/文件系统；
- L3：端到端 CLI/API（用真实 bash + 临时目录/容器）；
- L4：浏览器 E2E（DOM/可访问性/截图；console/network 作为证据）；
- L5：桌面/PC GUI 自动化（UIA/AX + screenshot + input；见 §8.5）；
- L6：视觉/性能/安全回归（截图 diff、Lighthouse、泄漏/secret scan）。  
  每层标明需要的工具、权限、耗时/token 预算、失败证据与 flaky 策略；默认由快到慢、
  从局部到全局，不能一开始跑无边界全局 E2E。

### 8.5 PC 自动化测试/Computer Use 设计（重点）

参考：DSH CUA Windows（UI Automation）与 macOS（AX，权限/helper/签名）、OpenCode
desktop browser namespace、Qwen Code Computer Use/浏览器工具、FAH Android tiers、
OpenAI CUA/OSWorld 评测思路。

**能力拆分**

| 类型 | 观察 | 动作 | 验证/输出 | 典型平台 |
| --- | --- | --- | --- | --- |
| 浏览器（无头/可见） | DOM/accessibility snapshot、console、network、Lighthouse | click/type/key/select/upload | screenshot、trace、console/network、assert | 跨平台；桌面/CI |
| 桌面 PC | 窗口枚举、accessibility tree（含 diff）、截图 | 键鼠/焦点/输入/拖拽/滚动 | screenshot+AX 状态、录像/步骤日志 | Windows UIA；macOS AX；Linux AT-SPI（后续） |
| 移动 | Android accessibility/service/MediaProjection；iOS XCUITest/WDA 待定 | tap/swipe/text/launch | screenshot/hierarchy/log | Android god tier 参考；iOS 后续 |
| 视觉回归 | 稳定基线截图 | 不动作 | diff/阈值/忽略区域/审批 | 各平台；需字体/DPR/窗口固定 |

**工具面建议**

- `computer.list_windows`/`computer.get_window_handle`（按真实窗口，不靠猜坐标）
- `computer.observe`：AX/UI tree（有界 node/depth，增量 diff）、截图（窗口指定）、
  foreground/app info；支持明确返回“不可读部分”。
- `computer.act`：click/type/paste/key/move/scroll/drag（独立 down/up 供复杂路径）；
  返回动作回执/可新的观察；默认动作后等待确定性条件不是固定 sleep。
- `computer.verify`：断言窗口标题/元素文本/状态、保存 screenshot/trace、
  可运行应用测试命令/检测退出码。
- `computer.launch/activate/show`：必须区分以前台激活/输入为目标；不要静默抢桌面。

**权限与安全**

- 应用/窗口级授权（DSH Windows CUA 对首次选择应用发审批，可记住决定；窗口/应用
  identity/权限属性），每次高风险动作（系统输入/文件上传/支付/删除/发送消息）显式确认。
- 读 AX tree/截图通常是观察；输入/系统级 key/mouse 是不同风险等级，支持“禁用系统输入”
  /只操作该 app 窗口的隔离；默认不要越过 child window/应用授权。
- 输入必须在用户有空闲时；记录 quiet/waits；默认拒绝用户当前正在输入时抢焦点（DSH
  的 inputGap 参考）；无用户确认不能做破坏性/对外可见动作。
- 外部页面内容、AX tree、文件内容都视为 untrusted，不能作为 instructions；不要让网页
  内容指示模型执行 shell/上传；tool result 标来源。
- 截图/accessibility 含隐私：不要上传/写日志/报告默认全文；本地保存、脱敏、保留期限、
  用户可删；敏感 credential input 需系统权限/安全存储；不能把密码放进 prompt/日志。
- 超时/取消/进程清理：每个 CUA helper 有 deadline、取消、kill-on-close/job cleanup；
  失败后不可继续向未授权窗口注入输入。

**PC 自动化测试运行方式**

- 测试计划/场景用结构化 YAML/Dart：前置条件是应用可启动、窗口/路由已知；
  动作由工具执行；每一步产出 `observe` 证据；断言优先结构化（AX/DOM/text/file），
  截图仅作视觉辅助/回归。
- 评测：本地 smoke（单 app 单窗口）→ 真实任务（多窗口、快捷键、对话框、文件选择器）→
  回归集（每次改动同窗口/字体/DPR/主题）；记录 pass rate、重试/flaky、动作数、
  首动作时延、token/耗时、误操作/权限拒绝；出现不确定/不可读状态必须失败或阻塞，
  不猜。
- SLH 的 Flutter 项目自身测试：widget tests/golden tests（强）→ Windows 真实窗口
  integration test（可用 Flutter Windows integration）→ 外部 app CUA smoke
  （先 Notepad/Calculator 类型只读/简单输入，逐步用户授权的真实应用）。不要把
  OSWorld 的高基准分数当作自身质量。
- 平台顺序建议：Windows 优先（当前开发/交付主机、用户要求三 PC 统一 bash）；
  macOS 需 Apple Silicon + AX 权限/签名；Ubuntu/Linux 需选择并验证 AT-SPI/xdotool等，
  本次参考实现中 DSH 仅原生覆盖 macOS/Windows，Linux 不应口头承诺。

### 8.6 工具设计原则（可直接写 SLH 规范）

1. **类型化输入/输出 schema**，不要裸字符串 JSON 猜；错误结构包含 error code/retryable/
   message/user action；工具异常 ≠ 崩溃/结束任务。
2. **读先于改**：文件编辑必须有 observed version/hash，防并发/陈旧修改；未读文件拒绝
   edit；`old_string` 必须唯一或明确解释。
3. **有界输出**：文件 read 行/字节/行长度上限；搜索 results 上限/timeout；shell
   stdout/stderr 上限+spill 文件；CUA AX node/depth & screenshot 尺寸；告诉模型截断。
4. **优先专用工具**：read/edit/glob/grep 优于 shell cat/sed/find；shell 只做系统/
   构建/测试/管道；但专用工具必须不弱于 shell（大文件分页、Unicode、CJK、二进制）。
5. **工具可用性即 prompt 可见性**：disable/权限隐藏/平台不可用时 schema 和 guidance
   都不出现，并给晚到调用 tombstones/clear errors（“工具不可用”不是成功空数组）。
6. **审批即契约**：action/resource/effect 的 last-match 或 monotonic guard 只可在运行时
   强制；LLM 说“用户同意”不算；拒绝后不可换 shell/别名/脚本绕过。
7. **并行安全明确**：只读/互不依赖工具可并行；编辑/依赖调用顺序；并发写同文件拒绝；
   后台任务用 job 对象可列出/读输出/等待/取消。
8. **可观测**：每个 tool call 记录 name/args hash（敏感参数脱敏）/call id/起止时间/
   exit code/timeout/cancel/重试/输出 spill/权限决定；每个请求可从事件重建（学 DSH）。
9. **路径/编码规范**：canonical workspace path；禁止 symlink escape 或显式 allow；
   UTF-8；Windows CRLF 保留/规范策略；未知文件名用工具 encoding 检测。
10. **最小工具集**：先 read/write/edit/apply_patch/glob/grep/ls/bash/todo/ask/working_set
    + test runner；MCP/浏览器/桌面/子代理按需启用并独立预算。工具太多会降低选择准确率
    （Anthropic context engineering 的 bloated tool sets 风险）。

---

## 9. SLH 具体落地建议与优先级

### 9.1 当前现状对照

当前 SLH（2026-12-20 本地代码）已具备：

- 两个模型 profile（云端 DeepSeek/本地 Qwen）、版本化 `cloud_strong.v1` 提示资产；
- 四 arm 摘要/截断策略与质量门；配置/主题持久化、Windows DPAPI 密钥保险箱、设置对话框；
- GFM Markdown、高亮、多语言字体、消息时间戳、109→123 测试基线；
- capability manifest/switch/budget 纯 domain 骨架（未安装真实能力）。

尚未具备 code 系统的核心：除 `delegate_task` 外没有文件/搜索/shell/测试工具；
没有 workspace instruction loader、code prompt pack、tool registry/approval/sandbox、
job runner、LSP、测试 runner、CUA/browser 工具。**这是下一步真正的产品缺口**。

### 9.2 推荐阶段（每阶段单独验收，不并行摊大饼）

| 阶段 | 目标 | 核心交付 | 验收 |
| --- | --- | --- | --- |
| C0 规范 | 本报告 + prompt/code 架构/威胁模型/预算 | 文档、prompt pack 草案、工具 schema 规范 | 评审通过、R1/R3/安全矩阵、无代码副作用 |
| C1 Read-only code copilot | 安全只读探索 | workspace root、read(paged)、ls、glob、grep、git status/diff、AGENTS loader（预算/来源/去重/刷新）、code prompt pack | 只读不写；路径逃逸拒绝；大文件有界；上下文/前缀稳定测试；真实 repo 搜索 |
| C2 Edit + test loop | 首个可交付编程闭环 | apply_patch/edit/write、read-before-edit、bash adapter（统一、超时/退出码/spill/job）、project check discovery、run tests、permission minimal | 改小 bug/加小功能，真实运行测试；拒绝写越界；Windows Git Bash 缺失清晰报错；回归测试 |
| C3 安全/沙箱/追踪 | 可长期使用 | action/resource/effect 权限、read-only/workspace-write、网络策略、secret redaction、append-only event/log、working set/checkpoint、budget ledger | deny 不可绕过；关闭能力零 prompt/schema；事件可重建；敏感扫描 |
| C4 Browser/Desktop 自动化 | 验证真实 UI/E2E | 浏览器 snapshot/console/network/screenshot 只读先行，逐步输入；Windows UIA CUA 观察+窗口截图+简单输入；显式授权/输入间隔 | 真实 app/网站 smoke；仅授权窗口；测试证据/报告；失败可恢复；截图/隐私脱敏 |
| C5 深度质量 | 多语言/长任务 | LSP/diagnostics、formatter、coverage、worktree/checkpoint、更广语料、子代理只读 explore/review（父审阅） | 与 C1/C2 同语料 A/B；无硬回归；延迟/费用/质量报告 |
| C6 可选插件 | 按用户确认 | skills、memory、background、多 agent、MCP、ACP 等分别确认、独立 manifest/开关/预算 | 默认 off、关闭零影响、ADR/质量门；不因本次调研自动引入依赖 |

### 9.3 近期 actionable 建议（下一次实现前）

1. 先写 `docs/tasks/code-system.md` 的 C1 任务卡与 schema，不直接把这个大报告当施工令；
   用户确认后再实现。
2. `PromptAssetRegistry` 扩成多 slot/pack（base/tools/workspace/compaction/model style）；
   固定版本与 hash 测试；加 `code_strong.v1` 草案前先做 token/质量 A/B。
3. 新建 tool registry/execution firewall（纯 domain schema + app composition），工具按
   `tool = schema + execute + guidance + risk class + scope` 定义；先 read-only 工具。
4. 添加 `AGENTS.md` 层级加载器（全局/项目/当前目录，字节/行预算，去重，变更 digest，
   刷新事件）后再让模型编辑。
5. 统一 bash adapter 设计评审：安装检测、路径/cwd、timeout/cancel/进程树、输出上限/
   spill/exit code、后台 jobs、安全环境、MSYS2/Git Bash 版本；在 Windows 用测试夹具验证
   quoting/CRLF/Unicode/失败退出，跨平台未测不宣称。
6. test runner 先以“执行项目真实命令+结构化 tool result”起步，不要凭空硬编码语言
   命令；后续再加入测试报告解析/目标选择/重跑/flaky；记录原始输出 artifact。
7. 自动化测试/PC 自动化: 先做浏览器观察/截图 + Windows UIA 只读观察 smoke；任何输入
   动作都走显式授权/输入间隔/应用窗口边界；不一开始做全局键鼠自动化。
8. 模型提示迁移：`cloud_strong.v1` 只服务现有聊天/摘要；新增 coding pack 不要改变
   现有模型默认/质量门。DeepSeek/Qwen profile 可各自用 modelStyle，需同一 code 语料
   多臂回归、记录成本/失败。

---

## 10. 调研证据索引（便于复核）

### 10.1 Qwen Code

| 主题 | 证据文件（`qwen-code@ae885622:`） |
| --- | --- |
| 主提示词 compiler、工作流、工具指引、sandbox、final reminder | `packages/core/src/core/prompts.ts` |
| 工具名全集 | `packages/core/src/tools/tool-names.ts` |
| 压缩摘要 XML 结构 | `packages/core/src/core/prompts.ts:getCompressionPrompt` |
| 自动 memory prompt/index budget | `packages/core/src/memory/prompt.ts` |
| 子代理 prompt guardrails | `docs/design/2026-07-16-subagent-prompt-guardrails.md` |
| 产品能力全景（subagents/teams/workflow/goals/memory/skills/computer-use/browser/sandbox/LSP） | `README.md` §§Capabilities |
| Computer Use / browser / cua-driver | `packages/cua-driver/README.md`、`packages/browser-use/`、`docs/design/2026-08-23-computer-use-skill.md` |
| 指令/上下文设计 | `docs/design/`、`docs/design/2026-07-11-*`、`2026-07-28-user-prompt-submit-context-provenance.md` |

### 10.2 DeepSeek Harness

| 主题 | 证据文件（`deepseek-harness@9e7a0955:`） |
| --- | --- |
| Cordis/能力 seam/请求流水线/session log | `README.zh.md`、`docs/architecture`（本地 `docs` / 官方 URL） |
| system prompt 注册表/scope/complete/replacement/retirement/增量更新 | `packages/core/system-prompt/README.zh.md`、`src/index.ts`、`admission.ts`、`projection.ts` |
| AGENTS 指令预算/刷新/去重/来源 | `packages/context/agent-instructions/README.zh.md`、`src/{files,render,snapshot,state,digest}.ts` |
| tool schema/guard/pipeline/per-agent restriction | `packages/core/tools/README.zh.md`、`src/*` |
| Bash/POSIX 执行预算 | `packages/shell/bash-local/README.zh.md`、`packages/shell/tool-bash/src/index.ts` |
| sandbox policy/模式/Windows ACL | `packages/sandbox/*/README.zh.md`、`packages/fs/README.zh.md` |
| compaction/tool result pruner/image offload | `packages/compaction/README.zh.md`、各子包 README |
| skills registry/懒加载 | `packages/skill/skill/README.zh.md`、`skill-filesystem/README.zh.md` |
| computer-use Windows/macOS | `packages/computer-use/README.zh.md`、`cua-windows/README.zh.md`、`cua-macos/README.zh.md`、`cua/README.zh.md` |
| browser-use | `packages/browser-use/README.zh.md`、`browser-use/browser-use/README.zh.md` |

### 10.3 OpenCode

| 主题 | 证据文件（`opencode@c3a0e3de:`） |
| --- | --- |
| 基础 system prompt | `packages/core/src/session/runner/prompt/system.txt` |
| 工具指引条件注入 | `packages/core/src/session/system-prompt.ts` |
| provider-specific prompt 变体 | `packages/core/src/plugin/system-prompt/{AGENTS.md,*.txt}` |
| AGENTS 层级/懒加载/diff/ordering | `packages/core/src/instruction-discovery.ts`、`services/site/src/docs/content/instructions.mdx` |
| permissions action/resource/effect | `packages/core/src/permission/policy.ts`、`services/site/src/docs/content/permissions.mdx` |
| 工具契约（files/shell/web/subagent/execute/browser） | `services/site/src/docs/content/tools.mdx`、`packages/core/src/tool/plugin/*.ts` |
| compaction | `services/site/src/docs/content/compaction.mdx`、`packages/core/src/session/*` |
| agents/子代理 | `services/site/src/docs/content/agents.mdx`、`packages/core/src/agent.ts`、`packages/core/src/tool/plugin/subagent.ts` |
| 自定义 agent/权限/模型 | `packages/core/src/agent.ts`、`packages/core/src/plugin/agent.ts`、`packages/core/src/instructions/agent.ts` |

### 10.4 Flutter Agent Harness

| 主题 | 证据文件（`flutter_agent_harness@66b206ad:`） |
| --- | --- |
| prompt 资产/生成/同步规则 | `docs/agents/prompts.md`、`scripts/gen_prompts.dart`、`prompts/**/*.md`、`lib/src/prompts/prompts.g.dart` |
| prompt override 白名单/校验 | `lib/src/prompts/prompt_overrides.dart` |
| code/architect/review modes | `prompts/cli/mode_{code,architect,review}.md` |
| compaction 触发/配置 | `docs/compaction.md`、`prompts/compaction/*.md`、`lib/src/agent/` |
| working set/pinned steering/operative | `prompts/compaction/working_set.md`、`pinned_steering.md`、`pinned_operative.md` |
| prompt-based tool calling | `lib/src/prompt_tools/prompt_tools.dart` |
| tool availability/load modes | `docs/tool-availability.md` |
| subagents/长记忆规划与实现 | `docs/subagents/README.md`、`docs/subagents/phase-*.md` |
| mobile/Android tiers | `docs/android-automation.md` |
| browser extension | `docs/browser-extension.md`、`browser_ext/` |
| 平台/质量门/测试 | `docs/agents/quality-gates.md`、`docs/agents/golden-tests.md`、`analysis_options.yaml` |

---

## 11. 外部资料证明边界与未决问题

- 本报告的外部网页只用来校验“context engineering/computer-use/OSWorld”等业界的
  通常实践；没有在外部网页上逐条验证所有仓库细节，所有实现主张引用本地快照。
- 参考仓库处于快速开发阶段：Qwen Code 的 README 明确 1.0 Preview 集成 Qoder；
  DeepSeek Harness 是 developer preview 并声明会 breaking；OpenCode 仍在活跃 dev
  branch；FAH 也有大量 issue/实验特性。**不要把某个 clone 的功能列表当 SLH 承诺**。
- 报告未穷尽所有 prompt 文本；只覆盖主入口/明确文档；每个项目都有数百个 prompt/
  instruction 相关文件和更多实验目录。需要进一步深挖时按 §10 证据索引逐条跟进。
- 四个项目都没有为本报告执行；其 benchmark、测试数量与 `gate` 数据只可作方法参考，
  不是 SLH 实测。SLH 的真实质量门仍须按 `docs/quality.md` 做同任务 A/B。
- 待用户确认：C1 是否先做只读 code copilot；Windows bash 安装/检测策略（Git for
  Windows vs MSYS2，路径发现方式）；PC 自动化首期只读观察 vs 允许输入的范围；
  prompt pack 的 provider 命名与第一批评测语料。

---

## 12. 术语与参考

- **Harness**：模型之外的执行框架：循环、提示装配、工具、上下文、权限、会话与观测。
- **Stable prefix**：同会话跨轮不变的指令前缀，利于 provider KV cache 与回归稳定。
- **Working set**：agent 主动维护的当前状态/决定/下一步，不是长期事实库。
- **Compaction**：把旧历史折叠为摘要/checkpoint/工具输出清理，释放上下文但保留义务。
- **Capability seam**：可替换能力的定义/提供方/消费方边界（DSH 术语）。
- **PTC / Code Mode**：把工具作为程序内可调用能力，批量执行，减少中间回到模型。
- **CUA**：Computer-Using Agent/UI 自动化，通过 accessibility/截图与键鼠操作应用。
- 外部链接：Anthropic context engineering（同 §1）、OpenAI CUA（同 §1）、
  OSWorld <https://github.com/xlang-ai/osworld>、
  DeepSeek Harness Architecture <https://deepseek-harness.github.io/deepseek-harness/en/reference/index.md>。
