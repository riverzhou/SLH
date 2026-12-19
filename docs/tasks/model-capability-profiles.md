# 工作任务：模型能力档案、分档提示与 A/B 验证（第一阶段）

> 状态：**第一阶段进行中**：本地接口信息已收到（2026-12-20），metadata/Responses/真实
> gateway baseline 冒烟通过；完整四 arm×3 重复/B-A B/本地提示档待做；profile 运行时
> 分支/提示资产实现尚未开始。
> 第一阶段范围：两个模型，集中验证，不扩到其他云端或本地模型。  
> 配置权威：[docs/config/README.md](../config/README.md)；A/B 协议：
> [docs/config/ab-testing.md](../config/ab-testing.md)。

## 1. 用户指示与背景

用户指出：提示词设计与模型能力高度相关，云端强模型和本地小模型的效果可能不同，
需要考虑按模型定制或区分提示词；云端与本地应做可切换的 A/B 对照验证。
用户随后明确第一阶段只做两个模型：

1. **A（云端基准）**：`deepseek-v4.1-flash`，经 OpenAI 兼容端点
   `$SLH_CLOUD_BASE_URL`。
2. **B（本地已接入）**：`qwen4-35b-a3b-ud-iq4_xs`（Qwen4-35B-A3B，Strata 推），
   `$SLH_STRATA_BASE_URL`（OpenAI Responses），窗口262144、模型
   maxTokens65536、reasoning max→xhigh、`STRATA_API_KEY`（值不入库）。

本任务的方案先落盘，再加实际验证；本地端点已通过 → 真实 gateway
baseline 冒烟 10/10（1 重复），完整四 arm 质量门尚未跑，不宣称本地压缩质量通过。

## 2. 当前证据边界

- 现有正常阈值质量报告是
  [`2026-12-20-normal-v6-3x.json`](../../tool/quality_reports/2026-12-20-normal-v6-3x.json)：
  baseline 29/30、truncation 30/30、summary 30/30、combined 30/30；三个 arm 硬回退
  0、摘要应用覆盖 6/6、工具截断目标应用 6/6，按零硬回退 + 下降 ≤3% 门槛
  `gate_met`。
- 该结论只对 `deepseek-v4.1-flash`（经上述云端兼容端点）和 normal v2026-12-20.3
  语料、阈值 0.50、10 任务 × 3 重复成立；是一次运行、无 seed 控制，baseline 自身
  有一次波动。**不能继承给本地模型或其他云端模型。**
- 当前质量实现“模型保真提示 + 256 摘要输出上限 + 本地确定性原文 digest + 回答
  保真提醒 + fail-closed”是生产代码里的全局实现，**尚未按模型能力分支**；
  `cloud_strong` 等名称是本任务定义的目标档位，不是已上线代码。
- 当前 app bootstrap 默认 1,000,000 窗口来自云端 DSH 显示值；本地小模型若实际
  窗口更小，必须显式配置真实窗口，不能沿用此默认。
- normal 语料主要是英文技术约束；digest 是英文技术 token 正则，对中文长会话、
  代码 diff、更多工具输出和本地小模型的召回率尚无证据。

## 3. 第一阶段目标与非目标

**目标**

- 建立模型配置文档系统与 A/B 切换测试协议；
- 先保存云端 DeepSeek 配置，再登记待补的本地 Qwen/Strata 配置；
- 为两个模型分别跑配对质量回归（baseline / summary / truncation / combined），
  按同一用户门槛独立判定，不做跨模型平均；
- 根据实测决定每个模型的提示档与摘要默认：本地未过关前保持保守档，不默认开摘要；
- 形成可复现命令、报告、结论和回滚路径。

**非目标（本阶段不做）**

- 不接入第三家云端/本地模型，不做模型路由、自动选模、自动任务分派；
- 不按请求或上下文长度动态换稳定 system prompt；
- 不改变只支持 OpenAI Responses / Anthropic Messages 的边界；Strata 继续走
  现有兼容端点，不新增 provider 类型；
- 不把 API key/token 写进文档、配置、日志、prompt、质量报告或提交；
- 不因模型切换而重置/丢弃用户正在进行的会话历史；切换模型是新会话/新 profile。

## 4. 设计假设与风险

| 编号 | 假设 / 风险 | 验证与处理 |
| --- | --- | --- |
| H1 | 云端强模型能承担“保真摘要 + digest”；本地小模型可能更适合纯确定性保留 | B 先保持 `SLH_SUMMARY=0`；用同批任务测四个 arm，再决定本地档 |
| H2 | 提示词有模型相关的最优形态，但不应按品牌写死 | 以能力档（profile）为单位；同一档可被多模型复用，先验证 A/B 两档 |
| H3 | 每轮自适提示会破坏 R3 稳定前缀与缓存 | profile 在会话开始选择；同会话前缀逐字节不变，切模型开新会话 |
| H4 | 云端 1,000,000 窗口不能直接用于本地 | 每个 profile 明确真实窗口/输出上限；`/models` 无窗口元数据时必须由用户/实测确认 |
| H5 | digest 目前偏英文技术约束，小模型可能忽略复杂指令 | 增加中文与代码工程语料；无覆盖时不得称已解决中文/长上下文质量 |
| H6 | 30 条观察下 3% 允许 0 条总体失败，且硬约束永远零容忍 | 每 arm 输出整数 `overallFailures`/`allowedOverallFailures`；不靠放宽阈值通过 |
| H7 | 摘要 no-op 会伪装成通过 | gate 必须验证 `summaryApplications`/`truncationApplications` 覆盖；no-op 不算质量证据 |
| H8 | 本地运行可能慢或波动大，重复成本高 | 先小规模校准（2 个长历史任务、少量重复），再全量；设定每重复主请求 token 上限 |

## 5. 分层设计（待实现）

### 5.1 模型能力档案（capability profile）

每个模型/部署一份配置卡（见 `docs/config/models/`），至少记录：

- `profileId`、状态（`awaiting-info` / `testing` / `validated` / `rejected`）、
  A/B 角色；
- provider/gateway（仅 `openai` 或 `anthropic`）、API root、准确 model ID；
- 凭据**环境变量名**（不记录值）；
- 真实 `contextWindow`、`maxOutputTokens` 与来源；thinking、tools、子代理能力；
- 提示档、摘要/截断是否默认，依据哪份质量报告；
- 已知语言/领域限制、A/B 命令和报告链接。

### 5.2 提示档（prompt profile，不按品牌硬编码）

初始建议只有两档，均待实现和分别验证：

| 档位 | 适用 | 系统/摘要提示与策略 |
| --- | --- | --- |
| `cloud_strong` | 当前云端 DeepSeek（已测） | 现有保真提示 + 256 摘要上限 + 确定性 digest + 回答保真提醒；摘要/截断经 normal-v6 gate 后默认启用 |
| `local_small` | 本地 Qwen/Strata（待测） | 保守档：确定性 digest、保留更多最近原文、工具输出头尾截断；**模型摘要默认关闭**，除非本地单独跑过 gate 并由用户确认 |

未知模型用保守档并显式要求真实窗口；不允许默默继承云端默认。提示档选择在
连接/会话创建时确定；同会话内不改 system 稳定前缀。切换模型属于新会话/profile。

### 5.3 运行与测试接入（后续代码任务，不在本次文档改动中）

- bootstrap 需要能读取/选择 profile，并设置对应窗口、输出上限、策略默认和提示档；
- CLI 质量 runner 需要能按 profile 读取条件/提示档，报告写入 profileId 与
  promptProfile；当前 runner 仍只读 `--model`/`--base-url` 和语料 conditions；
- 环境变量切换方式在当前版本可行（见配置 README 与 A/B 文档）；本地 profile
  启动前显式 `SLH_SUMMARY=0`，验证通过前不沿用云端摘要默认；
- 任何 profile 配置改动先改文档配置卡，再改实现与测试；同一事实只保留一个权威来源。

## 6. 第一阶段工作分解

| 编号 | 工作 | 产出 | 当前状态 |
| --- | --- | --- | --- |
| D1 | 分析任务落盘、配置文档系统、两模型配置卡、A/B 协议 | 本文件 + `docs/config/` | 本次完成 |
| D2 | 用户补充本地 Qwen/Strata 接口、模型 ID、凭据环境变量名、真实窗口/输出 | 填满本地配置卡（口径/凭据引用/模型信息） | 用户已提供（2026-12-20）；密钥值不写文件，配置卡 `testing` |
| D3 | 本地端点健康探针（不写 key）：简单对话、JSON 严格输出、工具/思考能力、usage、延迟 | 本地 profile 观察记录 | `/models`/Responses/baseline 冒烟完成；工具调用等能力细项待补 |
| D4 | 扩展/冻结语料：保留 normal v3，并增加中文/代码工程场景；两模型共用同一语料版本 | 新语料版本 + 说明 | 待确认范围 |
| D5 | 对 A、B 分别跑 baseline/summary/truncation/combined 重复回归 | 各自报告、整数 gate、覆盖率 | A：v6/r2 gate_met；B：cloud_strong transfer 四 arm×3重复 gate_met（2026-12-20） |
| D6 | 决定每个模型的提示档与默认；本地不达标就保持摘要关闭 | profile 状态、默认值、用户确认记录 | A 已确认；B transfer 通过，摘要默认启用待用户确认，确认前 `SLH_SUMMARY=0` |
| D7 | 必要时实现 profile 选择/配置加载、测试与文档 | 代码 + 单测/组件测试 + 更新文档 | 后续代码任务 |

## 7. A/B 对照测试要求（摘要）

详细协议见 [ab-testing.md](../config/ab-testing.md)：

- A = 云端 DeepSeek，B = 本地 Qwen；两边跑**同一语料版本**、同样任务顺序/提示文本；
- 每个模型内仍按 `baseline` vs `summary`/`truncation`/`combined` 配对；
- 每个模型有自己的 baseline、硬回退与通过率门槛，**禁止把云端结果算到本地头上**；
- 同一会话不切模型；用独立进程/profile 切换，记录模型、端点、窗口、阈值、
  提示档、日期、报告路径；
- 若本地需要不同提示档，先作为“直接迁移云端提示”的 transfer 测试记录，再单独
  验证本地提示档；两者不能混在一起报喜。

## 8. 第一阶段完成标准

- 两个模型配置卡字段齐全、无任何秘密值；本地接口信息由用户确认并记录来源。
- A、B 各有一份可复现的真实模型配对报告，包含四个 arm、整数失败数、策略实际
  应用覆盖、成本/延迟观察和限制；报告不覆盖旧报告。
- A 保持通过；B 的每个默认开关都有本模型证据；未过 gate 的能力保持关闭并写入
  profile。
- 稳定前缀同会话不变；切换模型不串历史；A/B 命令可直接复制执行（key 以环境
  变量方式提供，不入文档）。
- 文档、路线图、配置系统与代码实际默认一致；不夸大模型能力，不声称未跑过的
  平台或语料已验证。

## 9. 本地 B 已确认信息与待验证项

2026-12-20 用户已提供并实测确认：

1. 接口：`$SLH_STRATA_BASE_URL`，OpenAI Responses；私有 LAN 明文 HTTP
   需显式 opt-in（`SLH_ALLOW_PRIVATE_HTTP=1` / runner `--allow-private-http`）；
2. model：`qwen4-35b-a3b-ud-iq4_xs`（`/models` context_length=262144 一致）；
3. contextWindow 262144、模型 maxTokens 65536；初始 A/B 用每一轮输出1024（与 A
   对照）；reasoningEfforts off/low/high/max→none/low/high/xhigh、默认 max；
4. 凭据环境变量名 `STRATA_API_KEY`；**值不入库/文档**，只通过环境注入测试进程；
5. baseline 冒烟：真实 SLH gateway 10/10、1重复、3,780 main tokens、平均5.5s；
6. 待验证：完整 summary/truncation/combined×3重复、cloud prompt transfer/本地档、
   A/B、工具调用/长上下文/中文工程语料、跨平台实机；本地 `SLH_SUMMARY=0` 暂定。

## 10. 回滚与重审

- 本地 profile 在未验证前保持 `SLH_SUMMARY=0`；若接入后出现事实/格式回退，
  立即停用模型摘要、仅保留确定性 digest/截断，并在 profile 标 `rejected` 或
  `testing` 与失败报告链接。
- 任何提示/摘要上限/窗口/语料改动都需要新报告；不能用旧 `gate_met` 给新配置背书。
- 本任务文档与路线图在用户确认后更新状态；实现前不提前把 profile 代码标为完成。

## 11. 参考地基（用户 2026-12-20 指示查阅）

- 外部设计参考 [IstiN/flutter_agent_harness](https://github.com/IstiN/flutter_agent_harness)
  （Fa）已与运行时依赖 `agentic_harness 2.2.0` 并列登记在
  [docs/reference-foundations.md](../reference-foundations.md)；阅读快照/笔记见
  [docs/references/flutter-agent-harness.md](../references/flutter-agent-harness.md)。
  它仅作**只读设计参考**，不是 SLH 依赖，不复制代码、不引入其额外 provider 等
  当前范围外的功能。用户另已将 MCP、ACP、多 agent、后台任务、长期 memory、轨迹
  登记为未来可插拔候选，见 [pluggable-capabilities.md](pluggable-capabilities.md)；
  第一阶段仍不实现/不启用，也不能往当前两模型提示里塞其说明。
- 对本任务的直接启发：
  1. 提示词可资产化/版本化并支持 override，与模型/角色配置分开；不等于按品牌复制
     提示，仍由能力档 + 实测决定。
  2. 压缩触发可用“字符估算 + provider 已观察 usage”双通道及按模型部署的触发/
     保留配置；SLH 可把它列入后续独立评估，不能未经验证就改默认。
  3. 它明确区分紧急确定性 tier 与质量 LLM tier，支持我们继续走“模型摘要 + 本地
     digest + fail-closed”的分层方向；勿整包引入其庞大引擎。
  4. 摘要来源安全（防止工具内容被摘要成用户要求）是真实风险；我们的纯文本映射/
     regex digest 尚无该证明，需在本阶段限制与后续任务中登记。
  5. 外部 README 的基准/自报成绩不是 SLH 质量证据；本地 Qwen 仍需我们自己的
     A/B 四 arm 报告。
