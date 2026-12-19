# 策略质量回归报告

这些报告由 `apps/slh_app/bin/slh_quality.dart` 生成，用于检查第 5 步策略是否伤害
关键约束、路径/参数和输出格式。报告不包含 API key。

> **提交脱敏说明（2026-12-20）**：原始报告中的真实模型 endpoint 在首次提交前已统一
> 替换为 `<redacted-cloud-endpoint>` / `<redacted-strata-endpoint>`；质量数值、回答、
> 失败样例和 gate 均未改变。操作者本地 shell 用私有变量
> `$SLH_CLOUD_BASE_URL` / `$SLH_STRATA_BASE_URL` 运行，值不入库。

## 语料与运行

- 语料：`tool/quality_corpus.json`（版本 `2026-12-20.1`）
- 模型/端点：`deepseek-v4.1-flash` / 用户临时提供的兼容 Responses 端点
- 命令（key 只临时注入进程环境）：

```bash
SLH_API_KEY=... dart run apps/slh_app/bin/slh_quality.dart \
  --provider openai --model deepseek-v4.1-flash \
  --base-url $SLH_CLOUD_BASE_URL \
  --report tool/quality_reports/latest.json
```

runner 使用同一模型、同一 systemPrompt 和同一任务，在同一进程里对照
`baseline`、`summary`、`truncation`、`combined` 四个 arm；对每个 arm 记录
是否通过 JSON/必需事实/禁止词、失败项、TTFT、总耗时、usage、压缩前后与实际截断。

## 已保留的两次真实试跑

1. `2026-12-20-deepseek-v4.1-flash.json`：最初 conditions（1024 窗口、0.55 摘要
   阈值）。baseline 有 1 个任务因总 prompt 883 > 768 无法组装，说明语料基线设计
   有误；而且长历史因上游估算器 223 tokens 未过阈值，summary arm 实际没有触发。
   保留为失败/校准样例，不用于质量结论。
2. `2026-12-20-deepseek-v4.1-flash-run2.json`：修正 conditions 为 1536 窗口、
   0.17 摘要阈值（长历史 223 tokens 触发）。5 个任务：baseline 5/5；truncation
   5/5（0 个硬回退）；summary 3/5（2 个失败任务响应 TTFT 为空、completion=256，
   触达 256 的输出预算上限）；combined 4/5。summary 的两个失败任务没有产生可见
   JSON，因此不能断定是摘要丢失事实还是预算被隐藏推理耗尽——需要更大
   `maxOutputTokens` 与重复运行来区分。
3. `2026-12-20-v2-3x.json`：按建议扩到 10 个任务（每类 2 个）并重复 3 次；
   corpus v2026-12-20.2，窗口 2048、输出预算 1024、摘要阈值 0.17、保留 2 条，
   每重复主请求 token 上限 30000（实际总主请求 33,577 tokens，未触发预算停止）。
   结果：baseline **30/30**；truncation **30/30**（0 硬回退）；summary **21/30**
   （9 个硬回退、下降 30%）；combined **20/30**（10 硬回退、下降 33.33%）；
   gate 判定 **gate_not_met**。在这些失败中，压缩已触发但结果没有摘要消息、
   消息数从 7/2 降到 1，且 completion 低于 1024、TTFT 有值：不是预算耗尽；
   上游摘要阶段未产出可用/可容纳的摘要后回退到 stage 3 丢掉旧消息，模型因而
   输出空值字段。对照 truncation 单独使用全部通过。
   据此新增 fail-closed：如果开启摘要后上游没有摘要且准备丢弃旧消息，
   `HarnessContextManager` 返回原历史、`wasCompressed=false`，宁可由
   assembler 报超预算也不静默丢事实（新增 adapter 测试）。
4. `2026-12-20-normal-3x.json`：正常摘要阈值复跑，语料
   `tool/quality_corpus_normal.json` v2026-12-20.3-normal：两组长历史扩为约
   2,000 字符的英文约束记录加开放讨论干扰；窗口 2048/输出 1024、阈值 **0.50**、
   保留 2 条，10 任务 × 4 arm × 3 重复。baseline **30/30**、truncation **30/30**
   （0 硬回退）、summary **27/30**（3 硬回退、下降 10%）、combined **27/30**
   （3 硬回退、下降 10%）；在你批准的 ≤3% 门槛下 **gate_not_met**。摘要实际应用
   6/30 条记录（两个长历史任务×3；工具输出任务只有 2 条消息，上游保留 2 条时
   不摘要，fail-closed 不丢消息）；相关 arm 的工具截断实际生效 12/60 条记录。
   失败为摘要后原文/字段忠实度回退：`refresh_skew_seconds=45` 被写成 `"45"`、
   `patch production` 被改写为 `patching production`、字段 `timeout` 被写成
   `timeout_ms`。这些不是输出预算问题（响应有 TTFT、completion <1024）。
5. `2026-12-20-normal-v2-3x.json`：在 adapter 层给摘要请求加入**保真增强提示**
   （逐字复制标识符、路径、参数赋值、字段名、错误码、禁止项原文，不改写/不重命名字段）
   后用同一 normal 语料再跑。baseline **29/30**（一次模型自己把参数简写为 `"45"`）、
   summary **30/30**、 truncation **30/30**、combined **30/30**，表面上通过通过率门槛。
   但报告逐记录显示：summary 仅在 **3/6** 个应触发的长历史运行里真正产出摘要，combined
   仅 **1/6**；其余运行因增强后的摘要更长/无法容纳被 fail-closed 返回原历史——它们是
   **未执行策略的 no-op**，不能算摘要质量通过。把应用覆盖加入 gate 后重算并写回
   报告：`gate_not_met`（`gateRecomputedAfterStrategyApplicationFix: true`）。
   summary/combined 中已实际执行摘要的 4 条均通过，但覆盖不足、证据仍不足。
   truncation 在目标工具输出任务 **6/6** 实际生效并通过；继续默认开启。
   下一步：让保真摘要稳定地在预算内产出（例如限制摘要输出长度/降低冗长度并复跑），
   而不是拿 no-op 当通过。
6. `2026-12-20-normal-v3-3x.json`：在保真提示上加入**摘要输出上限 320 tokens**，
   先写 `Exact constraints (verbatim)`，再极简总结；用同一 normal v2026-12-20.3
   语料（阈值 0.50）复跑。baseline 30/30、truncation 30/30（6/6 实际生效）、
   summary **29/30**（1 硬回退、下降 3.33%，略高于 3%）、combined 30/30。
   实际摘要覆盖 summary 4/6、combined 4/6，仍不足；summary 的一次真回退为
   压缩后摘要丢掉了 timeout/forbidden/JSON 原文。gate 判 **gate_not_met**
   （应用覆盖不足且 summary 下降 3.33% >3%），摘要仍默认关闭。
   另做过一次 0.60 阈值 + 略扩长历史的校准（2 个长历史任务、1 重复）：baseline
   自己两次出现参数改写/简写，summary 多条未实际应用，未作为正式报告保留，
   已回退 normal 语料到 v2026-12-20.3。说明模型输出的波动本身也会影响严格
   精确原文评分，不能靠放宽阈值“蒙混过关”。
   诊断探针（两组长历史 × summary/combined × 2 重复，临时报告已删除）显示：实际
   生成的摘要会包含 `Exact constraints (verbatim)` 小节，多个摘要保留了正确的
   `refresh_skew_seconds=45`、`timeout_ms=750` 等原文；一条失败中摘要本身写对了
   `timeout_ms=750`，但最终回答仍写成 `"timeout":"750"`。因此剩余问题同时包含
   摘要放不下时 fail-closed 不应用，以及模型最终回答的格式忠实度波动，不是单纯
   摘要器完全没有原文。
7. `2026-12-20-normal-v4-3x.json`（负结果，已回退该尝试）：进一步把摘要压到
   **256 tokens**、只允许两段（Exact constraints / Status），并在摘要消息后加
   “回答时逐字使用字段与值”的提醒。结果更差：summary **28/30**（2 硬回退、
   6.67% 下降、实际应用 **2/6**）、combined **28/30**（6.67% 下降、实际应用
   **3/6**）、baseline 30/30、truncation 30/30；gate_not_met。部分摘要极端压缩
   后漏掉事实，最终回答甚至声称“记录里没有事实”。因此生产代码已回退到 v3
   （保真提示 + 320 上限）；此报告保留为失败证据，不采用 v4 提示。
8. `2026-12-20-normal-v5-3x.json`：在 v3 保真提示基础上给摘要 client 加**本地确定性
   原文 digest**（从旧消息抽取路径、赋值参数、错误码、禁止项、格式词，不经过模型
   生成），并让摘要模型输出上限 256 + digest；同 normal 语料结果：baseline 30/30、
   truncation 30/30、summary **29/30**（1 硬回退、3.33% 下降）、combined **29/30**
   （1 硬回退、3.33% 下降）；摘要应用覆盖已从 4/6 提升到 **summary 6/6、combined
   6/6**，两者各剩 1 条最终回答把精确值写成纯数字（`timeout_ms=750`→`750`、
   `refresh_skew_seconds=45`→`45`）。gate_not_met（1 失败超过 3% 等效允许 0 失败）。
9. `2026-12-20-normal-v6-3x.json`：v5 的 digest + 在摘要消息后追加回答保真规则
   （精确值必须逐字复制为字符串、不能去掉参数名前缀或变成数字）。同 normal 语料：
   baseline **29/30**（一次 baseline 自己把 `timeout_ms=750` 写成 `750`）、
   truncation **30/30**、summary **30/30**、combined **30/30**；三个 arm 的
   硬回退均为 0，摘要应用 coverage 6/6，工具截断应用 coverage 6/6（truncation/combined），
   主请求 36,553 tokens 未触及每重复预算。3% 门槛按整数失败数计算允许 0 条；
   三个 arm 均 0 失败，因此 gate **gate_met**。这是 10 任务×3 重复的一次完整运行；
   因 baseline 有一次自身波动且没有 seed 控制，不宣称统计上绝对稳定；当时尚未
   切换默认（用户随后确认启用）。
10. `phase1-A-deepseek-v4.1-flash-2026-12-20-r2.json`：A 端云端稳定性复测（同
    normal v2026-12-20.3、阈值 0.50、10 任务×3 重复、同提示/代码；用户确认执行）。
    baseline/summary/truncation/combined **均 30/30**、硬回退 0、摘要应用 6/6、
    工具截断应用 6/6，`gate_met`；主请求 36,916 tokens（未触及每重复 30,000 的
    预算上限）。与 v6 相比 baseline 从 29/30 变为 30/30，v6 的一次波动未复现；
    两轮都 gate_met，但仍是无 seed 的有限重复（2 轮），不能宣称统计上绝对稳定，
    也不涉及本地 Qwen。报告名按第一阶段 A 端配置/A-B 命名，旧报告未覆盖。
11. `phase1-B-qwen4-35b-a3b-baseline-smoke.json`：本地 B **baseline 冒烟**（不是完整
    质量门）：normal v2026-12-20.3，10 任务 × baseline × 1 重复，真实
    `OpenAiResponsesGateway` + `--allow-private-http --reasoning-effort max`
    + `STRATA_API_KEY` 环境（key 不落盘）。**10/10 通过**，无错误；主请求 3,780
    tokens（prompt 2,691 / completion 1,089 / cached 0），延迟 2.24–9.54s（平均
    5.50s），TTFT 平均 4.89s。`repeat=1` 低于 requiredRepeats=3，gate 为
    `evidence_insufficient`；未跑 summary/truncation/combined，不代表本地压缩策略
    通过；完整四 arm×3 重复、transfer/本地提示档与 A/B 仍待做。摘要本地仍关。
12. `phase1-B-qwen4-35b-a3b-transfer-2026-12-20.json`：本地 B 的 **cloud_strong
    transfer 完整回归**（同 normal v2026-12-20.3、四 arm×3重复、`--reasoning-effort
    max`、`--allow-private-http`、`STRATA_API_KEY`）：**四 arm 均 30/30、硬回退0、
    摘要应用6/6、工具截断应用6/6、gate_met**；主请求 44,854 tokens（未停预算）；
    summary/combined 实际压缩 afterTokens 约250–427，非 no-op。cloud_strong 提示
    可迁移到本地配置；无需立刻另造 local_small。B 仍待用户确认本地摘要默认。
    A/B 对照记录见 [phase1-AB-summary-2026-12-20.md](phase1-AB-summary-2026-12-20.md)：
    A-r2 与 B-transfer 两边各 gate_met；B 延迟/TTFT 明显高于 A 且 reasoning 设置
    不完全相同（B xhigh，A未显式），仅描述性比较，不宣称统计或速度排名。

## 结论与限制

- v2 已满足拟议样本量（10 任务）与 3 次重复；但 summary 与 combined 未通过
  “零硬回退、通过率下降 ≤ 0%”的严格门槛；truncation 单独通过 30/30 配对。
- 当前 threshold（0.17）是低于 UI 允许最小值 0.50 的压力测试设定，用于强制小语料
  触发压缩；它不代表正常 UI 阈值下的质量结论。即使如此，失败暴露的回退路径
  （摘要失败后静默丢旧消息）已通过 fail-closed 修复；不能因 fail-closed 仍不能
  给出足够上下文就把 summary 默认打开。
- 没有 seed/temperature 控制、摘要/子调用 usage 未计入主请求 usage；下一轮需在
  正常阈值（0.5–0.9）和更长历史下重新跑 summary/combined。
- **用户决定（2026-12-20）**：总体通过率允许下降 **≤3%**，关键约束/路径/参数/
  格式零回退。按该门槛 truncation 单独通过并已设为 app bootstrap 默认开启
  （`SLH_TOOL_TRUNC=0` 可关闭）；summary 下降 30%、combined 下降 33.33%，仍默认
  关闭。v2 报告本身记录的是当时 0% 的门槛输入，不追溯修改原始报告；3% 门槛已写入
  `tool/quality_corpus.json`。
- 正常阈值复跑仍是 summary/combined 下降 10% > 3% 门槛，摘要保持默认关闭；下一步
  要改进摘要的原文保留与输出格式忠实度（加强摘要指令/保留更多最近消息），再以
  同一 normal 语料复跑。当前 `tool/quality_corpus_normal.json` 使用的阈值 0.50
  低于应用默认 1.0，属于正常范围的下沿设置，不代表 100% 默认已通过质量门。
- **保真提示试跑（normal-v2）**：增强摘要提示后实际产出的摘要 4/4 通过，但大部分
  长历史运行摘要变长后放不下、由 fail-closed 返回原历史（no-op），不能算通过。
  runner gate 已改为必须核对策略应用覆盖（summary 必须应用于每个长历史任务，truncation
  必须应用于每个大工具输出任务）；因此 normal-v2 重算为 `gate_not_met`，摘要仍默认
  关闭。下一步是压缩保真摘要长度/改摘要预算后复跑，直到实际应用覆盖充分且质量达标。
- **保真摘要 320 输出上限（normal-v3）**：应用覆盖提高到 summary 4/6、combined 4/6，
  但 summary 仍有 1 次真回退（3.33% 下降略高于 3%），且覆盖仍不足；gate_not_met，
  摘要默认关闭。当前尝试已把“模型生成结果波动、摘要遇阻后不应用”的问题分开：
  真正应用摘要的 8 条（summary 4 + combined 4）里 7 条通过、1 条失败；仍需更好的
  摘要指令/摘要预算控制与更多重复，不能开启摘要。
- **3% 阈值的样本量问题（用户指出，2026-12-20）**：30 条配对观察下
  `floor(30×0.03)=0`，所以 3% 与 0% 无差别；1 条失败就是 3.33%。而且 hard
  constraint 本就零容忍，v3 的那 1 条失败是丢失硬原文，不能被百分比容错吸收。
  runner 现在在 gate arms 中显式记录 `overallFailures` /
  `allowedOverallFailures`。要让 3% 允许 1 条总体失败，至少需 34 条配对观察
  （更推荐 ≥100 个独立观察）；在此之前应如实称为“零总体失败”，不得称为 3% 容错。
- **历史中间实现**：v3（保真提示 + 320 tokens 上限）在 v4 过度压缩回退后曾是最佳；
  v5/v6 在此基础上增加确定性原文 digest 与回答保真提醒，v4 的提示未保留。
- **当前最新实现与用户决定**（2026-12-20，v6）：保真提示 + 模型摘要上限 256 +
  确定性原文 digest + 回答保真提醒。normal-v6 三个 arm 均 0 硬回退，摘要/截断应用
  覆盖完整，`gate_met`。用户看结果后确认启用滚动摘要；app bootstrap 现默认开启
  滚动摘要与工具输出截断（`SLH_SUMMARY=0`/`SLH_TOOL_TRUNC=0` 可关闭），低层配置
  仍安全默认关闭。一次运行、无 seed 的统计限制已记录。
- **A 端复测**（2026-12-20，r2）：同条件第二轮四 arm 全 30/30、gate_met；A 端目前
  有两轮 gate_met 证据，但仍不替代本地 B 的验证。下一卡点仍是用户补本地 Qwen/
  Strata 接口与凭据引用后做 B 端 transfer/本地档与 A/B。
- **B 端接入（2026-12-20）**：本地接口/metadata/Responses/baseline 冒烟已通过
  （10/10，1 重复）；本地窗口262144、maxTokens65536、reasoning max→xhigh。正式四
  arm×3 重复未跑，尚不能称本地质量通过；`SLH_SUMMARY=0` 继续作为本地暂定默认。
- **B 端 transfer 完整回归（2026-12-20）**：本地 Qwen 四 arm×3重复全部 30/30、
  应用覆盖完整、gate_met；cloud_strong 提示直接迁移成功。本地摘要默认启用仍待
  用户确认；在此之前本地运行仍显式 `SLH_SUMMARY=0`（当前 bootstrap 全局默认不能
  自动视为 B 已批准）。A/B 对照见 summary 文件。
- **C5b 真实本地 Qwen 代码任务端到端验证（2026-12-20）**：
  [2026-12-20-code-e2e-local-qwen.json](2026-12-20-code-e2e-local-qwen.json)。
  临时 `.local` Dart 包 `add(2,3)` 故意写成减法、真实单测失败；经真实
  `chatConnectionFromEnvironment`（local profile、`SLH_CODE_MODE=edit`、
  `SLH_OBSERVE` 未开、prompt `code_workspace.v4`、`--reasoning-effort low` 覆盖、
  max output 8192）由本地 Qwen/Strata 完成：38,463ms、TTFT 11,307ms、prompt
  50,368 / completion 640 / cached 43,019 tokens。工具序列
  `list_directory → project_checks → list_directory → list_directory → read_file →
  read_file → edit_file → run_check("test" 错 id 明确失败) → run_check("dart-test" PASS)`；
  最终 `lib/math.dart` 为 `int add(int a, int b) => a + b;`，测试未被修改，
  独立 `dart test` exit 0、passed=true。报告已脱敏（无真实 endpoint/key/用户目录），
  临时探针已删除，不计入自动测试；本轮未调用云端模型（0 tokens）。
- **C5c 纯 Dart CLI 真实 code-mode 端到端验证（2026-12-20）**：
  [2026-12-20-code-e2e-local-qwen-cli.json](2026-12-20-code-e2e-local-qwen-cli.json)。
  通过 `dart run apps/slh_app/bin/slh_chat.dart --workspace <fixture> --code-mode edit
  --allow-private-http --thinking --reasoning-effort low ...` 真实运行本地 Qwen；工具序列
  `list_directory → project_checks → glob → read_file ×2 → edit_file →
  run_check(错 id 失败) → run_check(dart-test PASS)`，CLI exit 0，修复结果独立
  `dart test` 通过；usage prompt 18,673 / completion 628 / cached 15,896；报告脱敏，
  真实 endpoint/key 未写入，本地 logs 仅 `.local` 不提交。单次 low reasoning smoke。
