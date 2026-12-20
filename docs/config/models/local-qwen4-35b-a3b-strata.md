# 模型配置卡：本地 Qwen4-35B-A3B / Strata（B）

> profileId：`local-qwen4-35b-a3b-strata`  
> 状态：`testing`（接口、baseline 冒烟、cloud_strong transfer 四 arm×3重复
> gate_met 通过；**用户 2026-12-20 夜间批准本地摘要默认开启**；2026-12-21
> 多模态截图 strict 13/13 + read_image/browser_screenshot 真实工具循环通过）
> 第一阶段角色：**B（本地待验证）**  
> 更新：2026-12-20（用户提供接口信息后）

## 1. 连接配置（用户提供并实测）

| 字段 | 值 | 证据/备注 |
| --- | --- | --- |
| gateway | `openai`（OpenAI Responses 兼容） | 用户指定 **OpenAI Responses**；本机 Strata 以 `/v1/responses` 兼容；仍走现有 `OpenAiResponsesGateway`，不新增 provider |
| `baseUrl` | `$SLH_STRATA_BASE_URL` | 用户提供；2026-12-20 实测可访问；**私有网段明文 HTTP**，必须显式 opt-in（见下） |
| `model` | `qwen4-35b-a3b-ud-iq4_xs` | 用户配置；`GET /v1/models` 返回同一 ID（owned_by=strata） |
| `supportsImages` | `true` | 2026-12-21 本地实测严格13/13+真实工具循环；profile 字段控制 UI 附件按钮；`SLH_VISION=0/1` 可显式覆盖 |
| `credentialEnv` | `STRATA_API_KEY` | 凭据值由用户通过环境/安全存储提供，**未写入任何文件**；当前 app/quality runner 支持该本地回退 |
| `contextWindow` | `262144` | 用户配置；`/v1/models` 的 `context_length: 262144` 一致 |
| `maxTokens`（模型能力） | `65536` | 用户提供的模型 maxTokens；SLH 每轮 `SLH_MAX_OUTPUT_TOKENS` 是输出预留/本次请求上限，初始 A/B 与云端统一用 1024（可后续调整并重测），不要把它误当模型最大输出 |
| `reasoningEfforts` | `off → none`、`low → low`、`high → high`、`max → xhigh` | 用户提供的 provider 映射；SLH 的 `SLH_REASONING_EFFORT=max` 归一为 wire `xhigh` 并使用 reasoning 请求 |
| 用户默认 reasoningEffort | `max`（wire `xhigh`） | 冒烟使用同一设置（`--reasoning-effort max`） |
| 配置来源备注 | 用户给出的 `provider: strata` 是其 Strata 配置标签 | SLH 没有 `strata` provider 类型；映射为 `SLH_PROVIDER=openai` + `SLH_BASE_URL` + `SLH_MODEL`；Strata 的 Responses 协议不变 |

### 1.1 局域网明文 HTTP 的显式 opt-in

该 base URL 是私有网段 (`192.168.0.0/16`) 的明文 HTTP，不是 loopback。SLH 默认仍
拒绝非 loopback HTTP；为本地 Strata 增加**显式**开关：

- 应用：`SLH_ALLOW_PRIVATE_HTTP=1`（只对 RFC1918/私有/链路本地 IPv4、IPv6 ULA/
  link-local 字面 IP 生效；其他远程 HTTP 仍拒绝）；未设置时此 URL 配置无效。
- quality runner：`--allow-private-http`。
- opt-in 后该端点按本地 Strata 处理：`SLH_PROVIDER=openai`、标签 `Strata · Responses`；
  loopback/私有端点的子代理强制关闭；thinking 默认关闭，除非显式开启
  `SLH_THINKING=1` 或设置了非 none 的 `SLH_REASONING_EFFORT`（本次就用后者）。
- **安全提醒**：明文 HTTP 下 `Authorization` 凭据可被同一可信局域网窃听；只应在
  受信任 LAN 上显式启用，优先后续改为 HTTPS/隧道；URL 不写凭据/query token。
  该 opt-in 只适用于本地 Strata profile，不改变云端的 HTTPS 校验。

### 1.2 当前替换/配置差异

用户 Strata 配置片段里的 `provider: strata`、`reasoningEffort: max` 映射到 SLH：

| Strata 配置 | SLH 环境/参数 |
| --- | --- |
| provider: strata | `SLH_PROVIDER=openai` (OpenAI Responses) + `SLH_BASE_URL=$SLH_STRATA_BASE_URL` |
| model: qwen4-35b-a3b-ud-iq4_xs | `SLH_MODEL=qwen4-35b-a3b-ud-iq4_xs` |
| reasoningEffort: max | `SLH_REASONING_EFFORT=max`（归一为 provider `xhigh`）+ `SLH_THINKING=1`（可选，非 none effort 默认启用 thinking） |
| 密钥（`STRATA_API_KEY`） | 环境/安全存储注入；配置卡只记录变量名，不记录值 |
| contextWindow 262144 | `SLH_CONTEXT_WINDOW=262144`；不要沿用云端 1,000,000 |
| maxTokens 65536 | 模型能力上限；初始 A/B 用 `SLH_MAX_OUTPUT_TOKENS=1024`（云端同条件），可按后续需要调整 |

## 2. 当前验证与推荐启动（信息阶段）

### 2.1 已做（2026-12-20）

- `GET /models`：无认证 401；Bearer `STRATA_API_KEY` 200，返回 `qwen4-35b-a3b-ud-iq4_xs`
  `context_length: 262144`、`owned_by: strata`。
- 原生 Responses 探针：普通/`reasoning.effort=xhigh` 均 HTTP 200、`status=completed`、
  返回 `OK`；响应 usage 中可看到 `input_tokens/output_tokens` 与 reasoning tokens；
  `reasoningEffort=max` 映射 xhigh 可用。
- 通过真实 SLH `OpenAiResponsesGateway` + quality runner 的 **baseline-only 冒烟**
  （normal v2026-12-20.3，10 任务 ×1 重复，`--reasoning-effort max`）：
  **10/10 通过**，无错误；主请求 3,780 tokens（prompt 2,691 + completion 1,089，
  cached 0），单任务延迟约 2.24–9.54 秒（平均 5.50 秒），TTFT 平均 4.89 秒。
  报告：`tool/quality_reports/phase1-B-qwen4-35b-a3b-baseline-smoke.json`。
  **这是 baseline 冒烟，不是四 arm 质量门**；1 重复也低于 3 重复最低要求，gate 为
  `evidence_insufficient`。
- 配置接入测试：未 opt-in 时该 LAN URL 被拒绝；带 `SLH_ALLOW_PRIVATE_HTTP=1` +
  `STRATA_API_KEY` + `SLH_REASONING_EFFORT=max` 时 bootstrap 成功、窗口 262144、
  Strata 标签、thinking 开启、子代理关闭、`SLH_SUMMARY=0` 可禁用摘要。
- **完整 B transfer 回归（2026-12-20）**：同 normal v2026-12-20.3、同提示档
  `cloud_strong`（保真提示+digest+回答提醒）、四 arm ×3 重复，`--reasoning-effort max`
  （provider xhigh）与本地配置；报告
  `tool/quality_reports/phase1-B-qwen4-35b-a3b-transfer-2026-12-20.json`：
  **baseline/summary/truncation/combined 均 30/30、硬回退0、摘要应用6/6、工具截断
  应用6/6、gate_met**；主请求44,854 tokens（未停预算）；summary/combined 各自实际
  压缩6/6，afterTokens约250–427；无错误。四 arm 平均延迟约4.58–5.91s、TTFT约
  3.96–5.34s（具体见A/B对照）。因此 cloud prompt transfer 在本地通过，无需在本轮
  另造 `local_small` 提示档；未来中文/长上下文/更大语料仍另测。

### 2.2 启动命令（应用，含真实操作所需 opt-in）

```bash
export SLH_PROVIDER=openai
export SLH_BASE_URL=$SLH_STRATA_BASE_URL
export SLH_MODEL=qwen4-35b-a3b-ud-iq4_xs
export SLH_CONTEXT_WINDOW=262144
export SLH_MAX_OUTPUT_TOKENS=1024
export SLH_REASONING_EFFORT=max
export SLH_THINKING=1
export SLH_ALLOW_PRIVATE_HTTP=1
export SLH_SUMMARY=1                # 用户已批准默认开启，可设 0 关闭
export SLH_TOOL_TRUNC=1
# 从环境/安全存储提供 STRATA_API_KEY；不要写入脚本/文档/仓库。
cd apps/slh_app && flutter run -d windows
```

### 2.3 SLH quality runner 本地命令（B，smoke 已验证）

```bash
# 凭据通过当前 shell 提供为 STRATA_API_KEY；runner 不打印/落盘 key
STRATA_API_KEY=<由环境提供> dart run apps/slh_app/bin/slh_quality.dart \
  --provider openai \
  --base-url $SLH_STRATA_BASE_URL \
  --model qwen4-35b-a3b-ud-iq4_xs \
  --api-key-env STRATA_API_KEY \
  --allow-private-http \
  --reasoning-effort max \
  --arms baseline \
  --repeat 1 \
  --corpus tool/quality_corpus_normal.json \
  --report tool/quality_reports/phase1-B-qwen4-35b-a3b-baseline-smoke.json
```

完整四 arm ×3 重复的 B 回归已完成（cloud_strong transfer，报告
`phase1-B-qwen4-35b-a3b-transfer-2026-12-20.json`）；云端保真提示/digest/回答提醒
直接用于本地，四 arm 均通过，未另测 `local_small` 保守档。用户据此在 2026-12-20
夜间批准本地摘要默认开启，同时保留 `SLH_SUMMARY=0` 退出开关。

### 2.3 多模态图像识别实测（2026-12-21）

- SLH 通过 OpenAI Responses `input_image`（PNG/JPEG/WebP/GIF 的 data URL）
  发送用户图片与工具截图；本地 `qwen4-35b-a3b-ud-iq4_xs` 能返回视觉内容。
- **严格 13/13 通过**（15 个确定性 PIL 截图中13个严格用例；约137s）：
  三行 OCR（`SLH VISION 42`/`E_AUTH_409`/`8080`）、形状颜色位置、数红色
  方块=5、英文 UI `database is locked`+`Retry`、代码截图找出 `a - b` 应为
  `a + b`、终端 `add adds two numbers` Expected5/Actual-1、柱状图 Beta27、
  双图 before/after 蓝→红且左→右、中文 UI `保存失败/数据库已锁定/重试`、
  JPEG/WebP/GIF 形状图、空白图返回 BLANK。
- 探索性：小字 `TINY TOKEN X9` 通过；**90°旋转图失败**（384-token 预算没有
  最终文本；放宽到1200后返回错误的 `Roshan Hashemi`）。旋转/极低对比/小字
  不是通用 OCR 保证；动画 GIF 多帧未测。
- 真实工具循环：模型调用只读 `read_image screenshot.png` 后答出
  `Save failed`/`database is locked`/蓝色 `Retry`（26.7s）；在本地 HTTP 页面
  调用 `browser_screenshot` 后答出标题/`Error: payment declined (code 402)`/
  `Retry payment`（39.5s），证明截图像素实际进入下一轮模型请求。
- 完整脱敏报告：`tool/quality_reports/2026-12-21-multimodal-local-qwen.json`；
  实现、自动化测试与限制见 [quality §4.100](../../quality.md)。
- 2026-12-21 LH-74 补齐桌面 composer 附件选择/预览/移除/图片-only发送/用户气泡显示/
  历史图片复用、`supportsImages` gating 与交互式 CLI `/image`；quality §4.101。

## 3. 尚待验证/风险

- 多模态仅当前本地 Qwen + 静态/确定性截图实测；云端模型视觉、动画 GIF 多帧、
  旋转/超低对比/极小文字和桌面聊天 composer 图片选择未验证/未实现（CLI
  `--image`、`read_image`、`browser_screenshot` 图像结果已实现）。

- **完整 transfer 已通过**（四 arm 各30/30、0硬回退、摘要/截断应用完整、gate_met）；
  早先 baseline-only smoke 10/10 仍保留为接入测试记录，其 gate 仍是
  `evidence_insufficient`，不代表完整门。摘要默认开启已获用户批准。
- 本地 `xhigh` reasoning 的延迟明显高于云端（四 arm 平均约4.58–5.91s、TTFT约
  3.96–5.34s；A端 r2约1.0–1.1s）；长输出可能更慢。质量门代价/每轮超时需实测；
  不能把云端速度写成本地预期。
- 仅验证 normal v3 语料的四 arm；未验证工具调用、MCP/ACP、后台、长期 memory
  等候选（均未来、未启用），中文/代码工程更长语料仍待独立验证。
- 明文局域网 HTTP 是可信 LAN 的显式 opt-in；不建议跨不可信网络使用；后续可评估
  TLS/隧道，不用未加密公网端点。
- `OpenAiResponsesGateway` 当前是否完整映射本地 `reasoningEffort=xhigh` 见冒烟；
  更复杂思考/长上下文/中文代码语料待独立验证。
- 运行时 profile 默认（P2，2026-12-20）：`SLH_PROFILE=local-qwen4-35b-a3b-strata`
  使用 `contextWindow=262144`、`maxOutputTokens=1024`、`reasoningEffort=xhigh`、
  `allowPrivateHttp=true`、子代理关闭、`rollingSummaryEnabled=true`（用户批准）、
  `toolOutputTruncation=true`；profile 版本化提示为 `cloud_strong.v1`。
  仍可用 `SLH_SUMMARY=0`、`SLH_MAX_OUTPUT_TOKENS`、`SLH_THINKING` 等显式覆盖。
  legacy（未设 `SLH_PROFILE`）默认行为保持兼容。

## 4. 参考

- [配置系统 README](../README.md)、[A/B 协议](../ab-testing.md)、
  [云端 DeepSeek 配置卡](cloud-deepseek-v4.1-flash.md)。
- 环境切换前先填好 `STRATA_API_KEY`（只记录名字），不得把 key 写入文件。
