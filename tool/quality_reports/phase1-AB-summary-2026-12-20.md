# 第一阶段 A/B 对照记录（2026-12-20）

> 范围：A=云端 `deepseek-v4.1-flash`；B=本地 Qwen `qwen4-35b-a3b-ud-iq4_xs`/Strata。  
> 协议：[docs/config/ab-testing.md](../../docs/config/ab-testing.md)；
> 配置卡：[A](../../docs/config/models/cloud-deepseek-v4.1-flash.md) /
> [B](../../docs/config/models/local-qwen4-35b-a3b-strata.md)。  
> 结论：两边各自在 normal v2026-12-20.3、四 arm×3 重复均 `gate_met`；这是一次
> 有条件的 transfer/稳定性结果，不是统计保证，也不代表所有语料/默认阈值/工具场景。

## 1. 运行与报告

| 项 | A 云端 | B 本地 |
| --- | --- | --- |
| 报告 | [phase1-A-deepseek-v4.1-flash-2026-12-20-r2.json](phase1-A-deepseek-v4.1-flash-2026-12-20-r2.json) | [phase1-B-qwen4-35b-a3b-transfer-2026-12-20.json](phase1-B-qwen4-35b-a3b-transfer-2026-12-20.json) |
| gateway/端点 | openai, `$SLH_CLOUD_BASE_URL` | openai Responses, `$SLH_STRATA_BASE_URL`（私有 LAN 明文 HTTP，显式 `--allow-private-http`） |
| model | `deepseek-v4.1-flash` | `qwen4-35b-a3b-ud-iq4_xs` |
| 提示档 | 当前保真提示+digest+回答提醒 | **cloud_strong transfer**（同一提示/机制直接用于本地） |
| reasoning | runner 未显式传 reasoning effort（默认） | `--reasoning-effort max` → provider `xhigh` |
| 语料/条件 | normal v2026-12-20.3：窗口2048/maxOutput1024/阈值0.50/keep2/工具700/10任务×3重复 | 同左（保持与 A 对照；**不是** app profile 的262144窗口/1.0阈值条件） |
| 主请求 tokens | 36,916 | 44,854 |
| 预算上限 | 30,000/重复，未触及 | 30,000/重复，未触及 |

## 2. 各自质量门结果

| Arm | A 通过 | B 通过 | A 硬回退 | B 硬回退 | A 摘要应用 | B 摘要应用 | A 截断应用 | B 截断应用 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| baseline | 30/30 | 30/30 | — | — | — | — | — | — |
| summary | 30/30 | 30/30 | 0 | 0 | 6/6 | 6/6 | — | — |
| truncation | 30/30 | 30/30 | 0 | 0 | — | — | 6/6 | 6/6 |
| combined | 30/30 | 30/30 | 0 | 0 | 6/6 | 6/6 | 6/6 | 6/6 |

两边各 arm 的 `overallFailures=0`、`allowedOverallFailures=0`（30 条观察、3% 取整数
floor 仍是 0），应用覆盖完整，因此各自 **gate_met**。B 的 summary/combined 实际
压缩后 afterTokens 约 250–427（limit 512），非 no-op。B 的旧 baseline-only smoke
（10/10、1重复）仅作接入记录，不作为正式 gate。

## 3. 延迟与 token（描述性，不是受控速度 benchmark）

数据均为报告内 provider-reported usage 汇总（cached 字段由各端点报告；未独立验证
其计价语义），延迟为质量 runner 的 wall time，不包含真实模型价格（没有报价输入）。

| Arm | A 平均耗时/ms | B 平均耗时/ms | A 平均 TTFT/ms | B 平均 TTFT/ms | A prompt/completion/cached | B prompt/completion/cached |
| --- | ---: | ---: | ---: | ---: | --- | --- |
| baseline | 1049.4 | 5770.9 | 966.3 | 5137.7 | 8175 / 2742 / 5760 | 8073 / 3731 / 507 |
| summary | 1060.5 | 4580.8 | 975.1 | 3955.8 | 6773 / 2674 / 3712 | 7489 / 4166 / 4983 |
| truncation | 1000.7 | 5913.1 | 918.7 | 5336.0 | 6144 / 2316 / 3840 | 6174 / 4827 / 1458 |
| combined | 1096.1 | 5328.8 | 1008.3 | 4701.0 | 5140 / 2952 / 1664 | 5477 / 4917 / 3084 |

观察：

- B 本次 `cloud_strong transfer` 四 arm 质量门全部通过，不需要因缺乏证据立刻另造
  `local_small` 提示档；若后续更长中文/代码语料暴露问题，再按协议验证本地保守档。
- B 平均延迟约 4.58–5.91 秒、TTFT 约 3.96–5.34 秒，明显慢于 A 的约 1.0 秒量级；
  B 的 reasoning 显式 xhigh、A 未显式设 effort，硬件/局域网/加载也不同，故延迟
  只能作运行观察，不能归因于模型或用于“速度并列排名”。B token/cache 由本地端点
  上报，cached 统计语义待确认；未做真实费用估算。
- 对比是 normal 小语料（英文技术约束为主）及 runner 的 2048 窗口/0.50 阈值条件；
  不是 app 本地 profile 的 262144 窗口/1.0 阈值/中文长上下文实测。

## 4. 默认与下一步

- A 端已有 normal-v6 + r2 两轮 gate_met，摘要/截断 app bootstrap 默认开启（用户
  确认）。
- B 端本次四 arm×3重复 gate_met，但**本地摘要默认启用仍是待用户确认项**；当前
  bootstrap 全局默认不按 profile 分支，所以 B 测试/保守运行仍需显式
  `SLH_SUMMARY=0`。不把 A 的默认直接当 B 的自动许可。
- 下一步（如用户确认）：更新本地 profile 的默认策略/测试断言与本地档文档；
  之后按目标架构进入运行时 profile/提示资产/能力开关骨架等已确认阶段。更大语料、
  多语言、长上下文、工具调用、第二重复稳定性等是后续验证，不在本报告中宣称。
