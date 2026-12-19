# 模型配置卡：云端 DeepSeek V4.1 Flash（A）

> profileId：`cloud-deepseek-v4.1-flash`  
> 状态：`validated`（normal-v6，2026-12-20）  
> 第一阶段角色：**A（云端基准）**  
> 更新：2026-12-20

## 1. 连接配置

| 字段 | 值 | 证据/备注 |
| --- | --- | --- |
| gateway | `openai`（`OpenAiResponsesGateway`，OpenAI Responses 兼容） | `chat_bootstrap.dart`；只支持 `openai` / `anthropic` 两种 gateway |
| `baseUrl` | `$SLH_CLOUD_BASE_URL` | 用户临时提供的云端兼容端点，2026-12-20 实测 |
| `model` | `deepseek-v4.1-flash` | `/models` 返回该 ID；实测使用同一 ID |
| `credentialEnv` | `SLH_API_KEY`（也支持 `OPENAI_API_KEY`） | **只记录环境变量名；真实 key 从未落盘** |
| `contextWindow` | `1000000` | DSH 参考客户端显示 1.0M；`/models` 不返回窗口元数据，这是配置/观察值，不是 provider 官方保证；可用 `SLH_CONTEXT_WINDOW` 覆盖 |
| `maxOutputTokens` | `1024` | app bootstrap 默认输出预留；实际 provider 最大输出未单独确认 |
| 模型最大上下文证据 | 用户环境 DSH 显示 `1.0M tokens`；云端 `/models` 仅返回 id/object/created/owned_by/name | 更换端点/模型名必须重新确认 |

兼容端点可能变化；若地址、模型 ID 或服务商配置改变，先更新本卡再重跑，不沿用旧
gate。不要把真实 key 或带认证参数的 URL 写进本卡。

## 2. 应用默认（2026-12-20）

`apps/slh_app/lib/src/chat_bootstrap.dart` 对云端连接当前默认：

| 配置 | 默认 | 说明 |
| --- | --- | --- |
| 稳定 system prompt | `You are a helpful assistant.` | `SLH_SYSTEM_PROMPT` 可覆盖；同一会话不变（R3） |
| 滚动摘要 | **开启** | `SLH_SUMMARY=0` 关闭；用户确认 normal-v6 后启用 |
| 摘要触发阈值 | `1.0` | 占可用窗口比例，默认用尽 `窗口−输出预留`；`SLH_SUMMARY_THRESHOLD` 可设 0.5–1.0（UI 滑块 50%–100%） |
| 摘要保留最近消息 | `6` | `SLH_SUMMARY_KEEP` 可设 1–1000；UI 对话框 2–20 |
| 工具输出截断 | **开启** | `SLH_TOOL_TRUNC=0` 关闭 |
| 工具输出最大字符 | `8000` | `SLH_TOOL_MAX_CHARS` 可设 256–24000；UI 滑块 1,000–24,000 |
| 思考请求 | **开启**（非 loopback） | `SLH_THINKING=0` 关闭 |
| 云端前台子代理 | **开启**（非 loopback） | `SLH_SUBAGENTS=0` 关闭；仅云端 foreground bounded subagent |
| 可用 prompt | `1,000,000 − 1,024 = 998,976` tokens | `Budget.availablePromptTokens`；无额外百分比预扣 |

### 摘要保真实现（当前全局代码，尚未按 profile 分支）

- 摘要请求用同 provider 的 `ModelClient`；`_PreservingSummaryModelClient` 只重写上游
  `You compress conversations.` 摘要请求的 system prompt，要求逐字保留路径、参数
  赋值、字段名、错误码、禁止项、输出格式；模型摘要请求 `maxOutputTokens=256`。
- 摘要流末尾追加**本地确定性原文 digest**（路径、`name=value`、错误码、
  带编号标识符、禁止项短语、JSON 等格式词；去重，最多 24 条；不经过模型生成）。
- 摘要消息末尾附回答保真提醒（精确值按字符串逐字复制，不能去掉参数名前缀或转数字）。
- 摘要不可用/无摘要/超限不回退静默丢弃：`HarnessContextManager` fail-closed 返回原历史，
  `wasCompressed=false`；宁可由 assembler 报超预算。
- 摘要调用的 usage **不计入主请求 usage**（已知限制）；本地 digest 的额外 tokens
  计入压缩后的本地 prompt 构成。

## 3. 质量证据

| 项目 | 值 |
| --- | --- |
| 通过报告（首轮） | [2026-12-20-normal-v6-3x.json](../../../tool/quality_reports/2026-12-20-normal-v6-3x.json) |
| A 端稳定性复测（2026-12-20） | [phase1-A-deepseek-v4.1-flash-2026-12-20-r2.json](../../../tool/quality_reports/phase1-A-deepseek-v4.1-flash-2026-12-20-r2.json)：同 normal v2026-12-20.3、同条件；baseline/summary/truncation/combined **均 30/30**、硬回退 0、摘要/截断应用 6/6、gate_met；主请求 36,916 tokens，未触及每重复预算；摘要/截断应用覆盖完整 |
| 语料 | [tool/quality_corpus_normal.json](../../../tool/quality_corpus_normal.json) v`2026-12-20.3-normal` |
| 测试条件 | contextWindow 2048、maxOutputTokens 1024、阈值 0.50、保留 2、工具上限 700 字符、3 重复、每重复主请求 token 上限 30000 |
| 通过条件 | 10 任务 × 4 arm × 3 重复；用户门槛零硬回退 + 总体下降 ≤3%；30 条观察允许失败数 `floor(30×3%)=0`；必须核对策略实际应用覆盖 |
| 结果 | baseline 29/30（一次自身把 `timeout_ms=750` 写成 `750`）、truncation 30/30、summary 30/30、combined 30/30；三个 arm 硬回退 0；摘要实际应用 6/6；工具截断应用 6/6；主请求 36,553 tokens 未触及预算上限 |
| 判定 | **gate_met**；用户看过结果后确认启用摘要默认 |
| 历史失败/负结果 | 见 [tool/quality_reports/README.md](../../../tool/quality_reports/README.md)（v2 压力阈值、normal-v3/v4/v5 与回退），不覆盖旧报告 |

**限制**：normal-v6 是一次 10 任务×3 重复运行，无 seed 控制，baseline 自身有一次
波动，不能宣称统计上绝对稳定；测试语料主要是英文技术约束，不是所有中文/代码
工程场景；测试阈值 0.50 比 app 默认 1.0 更早触发摘要。r2 是第二次同条件复测，
两轮均 gate_met（r2 全部 30/30）；仍只是有限重复、无 seed，不宣称统计确定，也
不代表本地 Qwen 或其他模型。

## 4. A/B 中 A 的命令

### 4.1 应用（切到云端 A）

```bash
export SLH_PROVIDER=openai
export SLH_BASE_URL=$SLH_CLOUD_BASE_URL
export SLH_MODEL=deepseek-v4.1-flash
export SLH_CONTEXT_WINDOW=1000000
export SLH_MAX_OUTPUT_TOKENS=1024
export SLH_SUMMARY=1
export SLH_SUMMARY_THRESHOLD=1.0
export SLH_TOOL_TRUNC=1
# 从当前 shell 或系统安全存储提供 SLH_API_KEY；不要把值写入文件
cd apps/slh_app
flutter run -d windows
```

### 4.2 质量 runner（A/B 对照时 A 端）

```bash
# 先在当前 shell/安全存储提供 SLH_API_KEY；runner 只读环境变量，不打印/写 key
dart run apps/slh_app/bin/slh_quality.dart \
  --provider openai \
  --base-url $SLH_CLOUD_BASE_URL \
  --model deepseek-v4.1-flash \
  --api-key-env SLH_API_KEY \
  --corpus tool/quality_corpus_normal.json \
  --repeat 3 \
  --report tool/quality_reports/phase1-A-deepseek-v4.1-flash-2026-12-20.json
```

runner 目前的 conditions 来自语料 JSON（不是上表 app 默认）；它尚不读取 config
profile 文件。新报告用新文件名，不覆盖已有 normal-v6 报告。

## 5. A/B 时的注意点

- 只把本模型结果用于云端档结论；不能把本报告算作本地 Qwen 的证据。
- 跨模型对照时，B 先跑 cloud prompt transfer 和本地保守档，分别记录；不能把两档
  混平均。
- 任何提示/摘要上限/窗口/语料更改都产生新报告和新的 profile 更新时间；不用旧
  normal-v6 替新配置担保。
- 未独立确认：1,000,000 窗口的 provider 上限保证、Anthropic 原生消息接口、
  多语言/代码工程全覆盖、摘要子调用 usage 与成本。
