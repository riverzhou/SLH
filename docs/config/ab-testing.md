# A/B 切换与模型验证协议（第一阶段）

> 适用：A=`cloud-deepseek-v4.1-flash`，B=`local-qwen4-35b-a3b-strata`（待接入）  
> 任务背景：[docs/tasks/model-capability-profiles.md](../tasks/model-capability-profiles.md)  
> 配置卡：[cloud](models/cloud-deepseek-v4.1-flash.md) /
> [local](models/local-qwen4-35b-a3b-strata.md)  
> 日期：2026-12-20

> 端点脱敏：**真实模型地址不在仓库中**。`$SLH_CLOUD_BASE_URL` /
> `$SLH_STRATA_BASE_URL` 是操作者本地 shell 的私有环境变量，运行前自行导出；
> 报告/本协议的端点只用变量或 `<redacted-*-endpoint>` 记录。

## 1. 两个对照维度

1. **模型维度 A/B**：同一语料/提示，比较云端 DeepSeek 与本地 Qwen 的绝对表现、
   延迟和成本；这是产品想知道的“本地小模型能否胜任”。
2. **策略维度（每个模型内部）**：`baseline` vs `summary` vs `truncation` vs
   `combined`，判断该模型是否适合开启压缩策略。

两者不能混在一起：**不能用云端 summary 的 gate 结果代表本地 summary 通过。**
先分别跑 A、B 各自四 arm，再看跨模型差异。

## 2. 固定变量与必须记录的变量

### 固定（同批对照内不变）

- 语料文件与 `version`（文件内容 hash/版本号记入报告）；normal 语料当前为
  `tool/quality_corpus_normal.json` v`2026-12-20.3-normal`；
- 每个任务的 system prompt、用户消息、任务顺序、评分规则；
- 提示档/模型摘要提示文本、摘要输出上限、digest/回答提醒开关；
- 每个 arm 的重复次数、阈值、保留最近消息数、工具输出截断上限；
- 模型请求参数（temperature/top_p 如提供；不提供则报告注明未控制）；
- A/B 角色和测试日期。

### 可以不同但必须记录（因模型能力不同）

- `baseUrl`、`model` ID、认证环境变量名；
- 真实 `contextWindow`、`maxOutputTokens`（尤其本地小模型不能继承 1M/1024）；
- provider/gateway 类型与 endpoint 实现；
- 成本/延迟和本地运行环境。

不得为了“对齐通过率”在 A/B 中暗改任务、删失败样例或放宽硬约束。

## 3. A/B 切换操作（独立进程）

> 同一会话绝不切模型；切换模型需新进程/新会话。不得把 key 写进文件；下面的
> `SLH_API_KEY` 由当前 shell/系统安全存储提供，文档只给变量名。

### A：云端 DeepSeek

```bash
export SLH_PROVIDER=openai
export SLH_BASE_URL=$SLH_CLOUD_BASE_URL
export SLH_MODEL=deepseek-v4.1-flash
export SLH_CONTEXT_WINDOW=1000000
export SLH_MAX_OUTPUT_TOKENS=1024
export SLH_SUMMARY=1
export SLH_SUMMARY_THRESHOLD=1.0
export SLH_TOOL_TRUNC=1
# export SLH_API_KEY=... 从安全存储注入；不要写入文档/仓库
cd apps/slh_app && flutter run -d windows
```

### B：本地 Qwen/Strata（2026-12-20 接口已确认；baseline 冒烟通过）

```bash
export SLH_PROVIDER=openai            # 已确认 OpenAI Responses 兼容
export SLH_BASE_URL=$SLH_STRATA_BASE_URL
export SLH_MODEL=qwen4-35b-a3b-ud-iq4_xs
export SLH_CONTEXT_WINDOW=262144
export SLH_MAX_OUTPUT_TOKENS=1024
export SLH_SUMMARY=0                  # 本地质量门通过前保守关闭
export SLH_TOOL_TRUNC=1
export SLH_REASONING_EFFORT=max       # provider 映射 xhigh
export SLH_THINKING=1
export SLH_ALLOW_PRIVATE_HTTP=1       # 私有 LAN 明文 HTTP 显式 opt-in
# 从 shell/安全存储注入 STRATA_API_KEY；不要写入文件
cd apps/slh_app && flutter run -d windows
```

切换前后核对：窗口不是 1,000,000 的错配、模型 ID 正确、loopback 子代理关闭、
`SLH_SUMMARY` 在 B 验证前为 0；终端/日志无 key 输出。

## 4. 配对质量 runner 命令

runner 当前不读取 `docs/config/models/*.md`，也不自动读 profile；用显式参数运行。
它当前从语料 conditions 读取 contextWindow/maxOutputTokens/阈值等，不读取 app
bootstrap 默认。因此报告必须记录使用的语料版本和这些 conditions；如果要按本地
真实窗口改 conditions，应新建/固定语料版本，不能悄悄改变原 normal 文件。

### A（云端）

```bash
# 凭据由当前 shell/安全存储导出为 SLH_API_KEY；runner 不打印也不落盘 key
dart run apps/slh_app/bin/slh_quality.dart \
  --provider openai \
  --base-url $SLH_CLOUD_BASE_URL \
  --model deepseek-v4.1-flash \
  --api-key-env SLH_API_KEY \
  --corpus tool/quality_corpus_normal.json \
  --repeat 3 \
  --report tool/quality_reports/phase1-A-deepseek-v4.1-flash-YYYYMMDD.json
```

### B（本地，baseline 冒烟已验证；完整四 arm 待跑）

```bash
dart run apps/slh_app/bin/slh_quality.dart \
  --provider openai \
  --base-url $SLH_STRATA_BASE_URL \
  --model qwen4-35b-a3b-ud-iq4_xs \
  --api-key-env STRATA_API_KEY \
  --allow-private-http \
  --reasoning-effort max \
  --corpus tool/quality_corpus_normal.json \
  --repeat 3 \
  --report tool/quality_reports/phase1-B-qwen4-35b-a3b-YYYYMMDD.json
```

本地 profile 已确认 contextWindow 262144、model maxTokens 65536、reasoning effort
映射 max→xhigh；初始 A/B 仍用与云端相同的语料 conditions（contextWindow 2048/
maxOutputTokens 1024）以保持对照。若未来按真实 262144 窗口新建语料，要新固定
版本，不能改既有 normal 文件。

## 5. 提示档 A/B（避免把两件事混为一谈）

1. **Transfer 测试**：B 先直接使用云端 `cloud_strong` 提示（保真提示 + 摘要上限
   256 + digest + 回答提醒），看小模型能否正确遵循；报告明确写
   `promptProfile=cloud_strong transfer`。
2. **本地档测试**：若 transfer 失败或需要简化，再定义并测试 `local_small`
   保守提示（例如更短指令、确定性 digest、保留更多最近原文、模型摘要默认关闭）。
3. 两档的结果分别写报告；只有通过对应 gate 的提示档可成为该模型默认。
4. 任何提示/摘要上限/语料改动都产生新报告，不复用旧 gate。

## 6. 判定规则（每个模型独立）

- 四个 arm：`baseline`、`summary`、`truncation`、`combined`；
- 同模型内与自己的 baseline 配对；
- 硬回退必须 **0**；总体允许失败数：
  `allowedOverallFailures = floor(pairedTasks × maxPassRateDropPercent / 100)`。
  当前 10 任务 × 3 重复 = 30 条，用户批准 3% → `floor(0.9)=0`：一条失败也不允许。
  若需真正 3% 容错，需增加配对观察至 ≥34 条（推荐 ≥100 个更独立任务），并重新确认；
- summary/combined 必须在每个 `long_history` 任务实际产出摘要
  (`compression.summaryPresent=true`)；truncation/combined 必须在每个
  `large_tool_output` 任务实际截断 (`truncation.changed=true`)；no-op 不算通过；
- baseline 总体通过率过低（当前 gate 的建议下限 0.8）时证据不足，先修语料/任务；
- 只有该模型该配置的报告 `gate_met` 且用户确认后，才改对应 profile 的默认；
- 30 条一次运行、无 seed → 报告为单次实验，不宣称统计确定；多重复/新语料是新证据。

## 7. 跨模型比较要报告什么

每份 A/B 报告/对比页至少列出：

| 项 | A 云端 | B 本地 |
| --- | --- | --- |
| profile/status/gateway/model/真实端点（无凭据） | 填 | 填 |
| contextWindow/maxOutputTokens 来源 | 填 | 填（未知不能沿用 A） |
| corpus version/conditions/提示档 | 填 | 填（若 transfer/本地档分别列） |
| 重复次数、日期、报告路径 | 填 | 填 |
| baseline/三 arm 通过率、整数失败、硬回退 | 填 | 填 |
| 摘要/截断实际应用覆盖 | 填 | 填 |
| TTFT/耗时/主请求 token/估算成本（如有） | 填 | 填 |
| gate decision 与用户确认 | 填 | 填 |
| 限制/未验证项 | 填 | 填 |

跨模型结果只做描述性比较（如通过率差、延迟差、成本差）；**不把 A 的 gate 继承给
B，不把两模型票数相加**。若 B 的质量/窗口/速度明显不同，先记录限制再决策。

## 8. 第一阶段 A/B 执行顺序

1. A 的 normal-v6 报告已存在（可作基线参照；若提示/语料改动则重跑 A）。
2. 用户提供本地信息 → 更新 `local-qwen4-35b-a3b-strata.md` 的待补表与状态
   `testing` → 做健康/能力探针并记录。
3. B transfer 测试（每模型内四 arm；先小规模校准，再全量 3 重复；先
   `SLH_SUMMARY=0` 启动保守档，runner 内四 arm 照常可测）。
4. B 本地档测试（若 transfer 不理想）；两档分别报告。
5. 对照 A/B 报告与限制，决定 B 的提示档与默认；用户确认后才启用。
6. 任何失败保留原报告与原始 failure；不改评分或删记录来“洗绿”。

## 9. 报告命名与留档

- 新报告：`tool/quality_reports/phase1-A-<model-slug>-<日期>.json`、
  `tool/quality_reports/phase1-B-<model-slug>-<日期>.json`；
  提示档不同可加 `-transfer`/`-local-prompt` 后缀。
- 不覆盖历史报告；`tool/quality_reports/README.md` 记录每份报告的结论/限制，
  配置卡链接到对应报告。
- 报告可包含模型输出样本（合成语料）与 usage；**不包含 API key/token 或带认证
  URL**；上传/提交前按 secret 检查。
- 凭据值由用户持有；测试后清理由当前 shell 管理，文档不记录值。
