# SLH 模型配置文档系统

本目录是 SLH 的**模型配置权威文档**：每个模型/部署一份配置卡，记录可复现的
接口、窗口、凭据环境变量名、策略默认、质量证据和限制。运行时已加入
`ModelProfileRegistry`（`apps/slh_app/assets/model_profiles.json`）和版本化提示资产
`PromptAssetRegistry`（`apps/slh_app/assets/prompts/prompt_profiles.json`）；环境变量
`SLH_PROFILE` 可选择档案，显式 `SLH_*` 仍可覆盖档案默认值。

> 建立日期：2026-12-20。当前第一阶段只登记两个模型：
> `cloud-deepseek-v4.1-flash` 与 `local-qwen4-35b-a3b-strata`。
> 分析任务：[docs/tasks/model-capability-profiles.md](../tasks/model-capability-profiles.md)。

> **端点脱敏约定**：仓库不保存真实模型主机/IP/完整 endpoint。文档里的
> `$SLH_CLOUD_BASE_URL`、`$SLH_STRATA_BASE_URL` 是操作者本地 shell 的私有环境变量，
> 实际值只保存在本地环境/私有配置中，不提交。质量报告中的 `baseUrl` 以
> `<redacted-cloud-endpoint>` / `<redacted-strata-endpoint>` 占位，其余证据数据保留。

## 1. 目录与单一事实源

```text
docs/config/
├── README.md                                  # 本文件：规则/字段/切换方式
├── ab-testing.md                              # A/B 对照测试协议
└── models/
    ├── cloud-deepseek-v4.1-flash.md           # A：云端基准，已测
    └── local-qwen4-35b-a3b-strata.md           # B：本地 Qwen，已填接口/baseline 冒烟通过
```

- **接口值、窗口、模型 ID、默认策略、证据**只写在对应模型卡；其他文档链接到卡，
  不复制整张卡造成两处漂移。
- 运行命令和环境变量名写在卡里；真实凭据值不写。质量报告在
  `tool/quality_reports/`，默认值以本目录卡与 `apps/slh_app/lib/src/chat_bootstrap.dart`
  当前实现互相核对为准。
- 报告是历史证据，不覆盖旧报告；配置变更要新建报告，不能用旧 gate 给新配置背书。
- 运行时资产在 `apps/slh_app/assets/model_profiles.json`（模型/窗口/开关/环境变量名）
  与 `apps/slh_app/assets/prompts/prompt_profiles.json`（版本化稳定指令/摘要指令）；
  资产只允许环境变量**名字**，不得写真实 URL/key，配置卡与资产改动需互相核对。

## 2. 配置卡固定字段

每份模型卡必须说明以下项；未知写 `待用户补充` 或 `未验证`，不得猜：

| 字段 | 含义 |
| --- | --- |
| `profileId` | kebab-case 唯一档案名；用于报告/A-B 对照命名 |
| `status` | `awaiting-info` / `testing` / `validated` / `rejected`；附日期 |
| `phaseRole` | 第一阶段 `A=云端基准` 或 `B=本地待测` |
| `gateway` | 只能是 `openai`（OpenAI Responses）或 `anthropic`（Anthropic Messages）；本地 Strata 走 `openai` 兼容端点 |
| `baseUrl` | API root；完整 URL；若含路径以 `/v1` 等实际为准 |
| `model` | 请求中实际发送的 model ID，不是展示名 |
| `credentialEnv` | 凭据所在环境变量**名字**（如 `SLH_API_KEY`），不是值 |
| `contextWindow` | 实际最大窗口（tokens）及证据来源；未确认不继承其他模型 |
| `maxOutputTokens` | 本轮输出预留/请求上限及证据 |
| `promptProfile` | 提示档：`cloud_strong` / `local_small` / 待确认；是否已实现 |
| `strategyDefaults` | 滚动摘要、工具截断、阈值、保留条数、触发滑块等；区分 app bootstrap 与测试语料条件 |
| `capabilities` | thinking、tool calls、subagents、JSON 严格输出等；未测写未验证 |
| `qualityEvidence` | 报告路径、语料版本、阈值、重复次数、gate、实际应用覆盖、限制 |
| `pendingUserInput` | 该卡还缺哪些信息 |

## 3. 秘密与配置边界

- **API key / token 永远不写进本目录、代码、日志、prompt、质量报告或提交。**
  配置卡只记录环境变量名；测试时由 shell/系统安全存储临时注入。
- 不要把完整带 token 的 URL 写进配置卡；base URL 只保留 scheme/host/path。
- 本地 key 也不要贴进 Markdown 或质量报告；如果接口不需要认证，写 `无` 并记录
  该事实即可（由用户确认）。
- profile 在接口/key 未确认前保持 `awaiting-info`，不填猜测的端口、模型 ID、窗口
  或认证方式；信息确认并测试后才写 `testing`。`STRATA_API_KEY` 的值仍不入文档。

## 4. 当前两个模型卡

| 角色 | profileId | 模型 | 状态 |
| --- | --- | --- | --- |
| A | [cloud-deepseek-v4.1-flash](models/cloud-deepseek-v4.1-flash.md) | DeepSeek `deepseek-v4.1-flash` @ `$SLH_CLOUD_BASE_URL` | 已有 normal-v6 `gate_met`，当前云端默认策略已验证 |
| B | [local-qwen4-35b-a3b-strata](models/local-qwen4-35b-a3b-strata.md) | `qwen4-35b-a3b-ud-iq4_xs` @ `$SLH_STRATA_BASE_URL`（Strata/OpenAI Responses） | `testing`：接口/baseline 冒烟10/10；**cloud_strong transfer 四 arm×3重复均30/30、应用6/6、gate_met**；**用户 2026-12-20 夜间批准 B 摘要默认开启**（仍可 `SLH_SUMMARY=0`）；profile 默认 `allowPrivateHttp=true`、`reasoning=xhigh`、子代理关闭，凭据引用 `STRATA_API_KEY` |

## 5. 当前可用的切换方式（环境变量）

应用一次进程只连接一个模型；切换 A/B 用独立进程，不在同一会话中切换。
凭据先由你们的 shell/安全存储导出为环境变量，以下命令不包含真实 key。

### 运行时 profile（推荐，2026-12-20 P2）

```bash
# 本地 Qwen（需本地 shell 已有 SLH_STRATA_BASE_URL / STRATA_API_KEY）
SLH_PROFILE=local-qwen4-35b-a3b-strata flutter run -d windows

# 云端 DeepSeek（需本地 shell 已有 SLH_CLOUD_BASE_URL / SLH_API_KEY）
SLH_PROFILE=cloud-deepseek-v4.1-flash flutter run -d windows

# CLI 同样可直接选择 profile（需对应 endpoint/凭据环境变量已由 shell 提供）
SLH_PROFILE=cloud-deepseek-v4.1-flash dart run apps/slh_app/bin/slh_chat.dart '解释这个仓库'
# 也可显式 --profile <id>（优先于 SLH_PROFILE；--profile=<id> 同样支持）
dart run apps/slh_app/bin/slh_chat.dart --profile cloud-deepseek-v4.1-flash '解释这个仓库'
# 显式 --model/--base-url/--context-window 等覆盖 profile 默认
# 未知 profile/缺 endpoint 或 prompt 配置会退出64，不静默回退到公网/legacy prompt
# 可选 SLH_MODEL_PROFILES 指定 model_profiles.json（默认在 prompt 资产旁查找）
# 显式 SLH_THINKING/SLH_SUBAGENTS/SLH_ALLOW_PRIVATE_HTTP=0 可关闭 profile 默认，
# SLH_REASONING_EFFORT 可按 app 相同规则覆盖；显式 CLI flag 优先于这些 env。
# CLI 也支持 SLH_CONTEXT_WINDOW / SLH_MAX_OUTPUT_TOKENS / SLH_SYSTEM_PROMPT
# （flag > env > profile 默认；非法预算 env 在创建 gateway 前退出64）。
# CLI 的 SLH_PROVIDER=openai|anthropic（含 openai-responses 等 app 同款别名）
# 覆盖 profile.gateway；显式 --provider 又覆盖 env，非法 env 退64。
```

桌面应用也可在界面右上角"模型与密钥设置"对话框中快速选择 profile、输入 endpoint/API key（key 只写、不回显）并持久保存；主题、策略阈值同样写入本机 `settings.json`。Windows 密钥用 DPAPI 加密保险箱（其他平台暂显示安全存储不可用，请用环境变量）。`SLH_PROFILE` 未设置且未在 UI 选过 profile 时走下方 legacy 环境变量；设置后缺失 URL/未知 profile/提示资产版本
时返回未配置，不静默回退到公网。显式 `SLH_*` 覆盖档案默认；`SLH_STRATA_BASE_URL`
等 endpoint 值仍在本地私有环境，不在资产/仓库内。façade 见
[apps/slh_app/lib/src/model_profiles.dart](../../apps/slh_app/lib/src/model_profiles.dart)
与 [apps/slh_app/lib/src/prompt_assets.dart](../../apps/slh_app/lib/src/prompt_assets.dart)。

### A：云端 DeepSeek

先在本地 shell 设置私有变量（值不入库）：

```bash
export SLH_CLOUD_BASE_URL='<local-private-cloud-api-root>'
export SLH_STRATA_BASE_URL='<local-private-strata-api-root>'
```

```bash
export SLH_PROVIDER=openai
export SLH_BASE_URL=$SLH_CLOUD_BASE_URL
export SLH_MODEL=deepseek-v4.1-flash
export SLH_CONTEXT_WINDOW=1000000
export SLH_MAX_OUTPUT_TOKENS=1024
# 密钥只在当前 shell/安全存储提供：export SLH_API_KEY=...（绝不写入文件）
cd apps/slh_app && flutter run -d windows
```

### B：本地 Qwen/Strata（transfer gate_met；用户已批准摘要默认开启）

```bash
export SLH_PROVIDER=openai            # 走 Strata 的 OpenAI Responses 兼容端点
export SLH_BASE_URL=$SLH_STRATA_BASE_URL
export SLH_MODEL=qwen4-35b-a3b-ud-iq4_xs
export SLH_CONTEXT_WINDOW=262144
export SLH_MAX_OUTPUT_TOKENS=1024     # 与 A 统一 A/B 条件；模型 maxTokens 能力上限 65536
export SLH_SUMMARY=1                  # 用户 2026-12-20 批准本地摘要默认开启（可设 0 关闭）
export SLH_REASONING_EFFORT=max       # 归一 provider xhigh；非 none effort 默认启用 thinking
export SLH_THINKING=1
export SLH_ALLOW_PRIVATE_HTTP=1       # 私有网段 HTTP 的显式 opt-in（可信 LAN）
# 从当前 shell/安全存储提供 STRATA_API_KEY（不要写入文件）
cd apps/slh_app && flutter run -d windows
```

说明：当前 app bootstrap legacy 默认 `SLH_SUMMARY=1` 是云端 normal-v6/v6-r2 用户确认的
结果；本地于 2026-12-20 夜间由用户批准摘要默认开启（基于 cloud_strong transfer
四 arm×3 重复 gate_met），仍可用 `SLH_SUMMARY=0` 关闭。`STRATA_API_KEY`
只在本地端点（loopback 或显式 opt-in 的私有网段）作为回退凭据读取，不会用于云端。
`SLH_THINKING` 对 loopback 默认关闭（可 `SLH_THINKING=1`）；`SLH_SUBAGENTS`
对 loopback 强制关闭。`SLH_TOOL_TRUNC` 是确定性截断，本地是否有效仍按 profile
说明；本地子代理被强制关闭时，工具截断不会在本地子代理上凭空生效。

## 6. A/B 切换与测试规则（摘要）

- A = 云端 DeepSeek；B = 本地 Qwen。质量 runner 以独立参数指向 A 或 B，报告分别
  写盘，不合并成“平均成绩”。
- 每个模型仍做四个 arm：`baseline`、`summary`、`truncation`、`combined`；
  同一语料版本、同一系统/用户提示、同样任务顺序；不同窗口/输出上限必须在报告
  与 profile 明确记录，不能暗改。
- 先做“云端已批准提示直接用于本地”的 transfer 测试（看指令迁移效果），再单独
  验证本地保守提示档；两者分别报告。若本地要不同提示，先改 profile 卡与任务文档。
- 详细协议、报告命名、命令与门槛见 [ab-testing.md](ab-testing.md)。

## 7. 修改流程

1. 先改对应 `docs/config/models/*.md`（或新增 profile 卡）。
2. 若影响 runtime 默认/提示/窗口，再改实现、测试、`docs/architecture.md`、
   `docs/quality.md`、`README.md`、`AGENTS.md`（如工作方式变化）。
3. 跑该模型自己的质量回归，保留报告路径与日期；更新配置卡 `status`/证据。
4. 未通过或未运行的项不改默认，不写“已验证”。用户确认后才启用新的模型默认。
