# LH-206 编程助手长程任务卡：CLI 支持显式 SLH_PROFILE 配置

> 状态：**已完成（2026-12-21）**。修复 CLI 完全忽略 `SLH_PROFILE` 的缺口：
> `slh_chat.dart` 现在加载 `model_profiles.json`，按选定 profile 应用既有
> gateway/model/endpoint 环境变量名/凭据环境变量名/预算/thinking/reasoning/
> private-http/subagents/prompt 资产/strategyDefaults；未知 profile、缺失 endpoint
> 或缺失 prompt 资产 fail-closed。未设置 `SLH_PROFILE` 时保持 legacy CLI 行为。

## 1. 目标与范围

- 新 `apps/slh_app/lib/src/cli_profile_assets.dart`：
  `resolveCliModelProfilesFile(promptRegistryFile, {explicitPath})` 优先显式路径/
  `SLH_MODEL_PROFILES`；否则查找 prompt 资产目录旁的 `model_profiles.json`；
  显式文件不存在或候选缺失抛 FormatException，从不猜测/静默生成。
- `cli_code_session.dart` 公开 `resolveCliPromptRegistryFile(explicit)`（复用原有
  默认路径候选逻辑，供 profile 模式校验 prompt 资产）。 
- `apps/slh_app/bin/slh_chat.dart`：
  - 仅当 `SLH_PROFILE` 非空时加载 ModelProfileRegistry/PromptAssetRegistry；未知
    profile 或 profile.promptProfile 缺失输出 `profile 配置错误` 退出64；不静默回退
    公网或 legacy prompt；
  - 有效 provider = 显式 `--provider` 优先，否则 profile.gateway；model =
    `--model` > `SLH_MODEL` > profile.model；baseUrl = `--base-url` > `SLH_BASE_URL` >
    对应 profile.baseUrlEnv；profile 缺 baseUrlEnv 且无覆盖时退出64；
  - api key 解析 `--api-key-env` > `SLH_API_KEY` > profile.credentialEnv > provider
    专用变量；loopback keyless 规则仍按有效 provider/baseUrl 判断，不在错误中回显
    secret；
  - 预算 `--context-window`/`--max-output-tokens` 显式值优先，否则 profile 的
    contextWindow/maxOutputTokens，再否则旧默认；仍走 LH-204 early cliBudget；
  - thinking = 显式 `--thinking` 或 profile.thinkingEnabled；reasoningEffort =
    `--reasoning-effort` 或 profile.reasoningEffort；allowPrivateHttp/subagents =
    显式 flag 或 profile 默认；subagents 仍受现有 loopback/private-http 强制关闭；
  - 普通模式使用 profile.promptProfile 的 stableInstructions（`--system` 可覆盖）与
    summaryInstructions；代码模式仍用 CliCodeSession 选定的 code prompt/工具；网关
    收到对应 summaryInstructions；
  - 策略默认：未显式设置 `SLH_SUMMARY`/`SLH_TOOL_TRUNC` 时沿用 profile 的
    strategyDefaults；显式 `0/false/no/off` 可关闭，显式 `1` 可开启，阈值/上限仍可
    env 覆盖；无 profile 时保持原 CLI 默认关闭 opt-in；
  - trace 的 profileId 记录实际 profile.id（无 profile 仍 cli-legacy-profile），
    promptProfileId 记录 codeSession 或 profile prompt id；无 trace 不产生文件；
  - `--help` 说明 `SLH_PROFILE`、`SLH_MODEL_PROFILES` 与继承/覆盖语义。
- 非目标：不新增 provider/model/推理引擎；不读取 UI settings.json/DPAPI vault
  （CLI 仍按环境变量与资产配置）；不添加 `--profile` flag；不改变无 profile 的
  legacy CLI 默认；不新增 prompt 文本/资产版本/依赖/工具。

## 2. 测试与真实证据

- `cli_context_compactor_test.dart` 6→7：profile strategyDefaults 继承 summary
  ratio0.8/keep4 与 tool max1200；显式 `SLH_SUMMARY=0`/`SLH_TOOL_TRUNC=0` 关闭；
  env threshold/keep/max 覆盖默认。
- 新 `cli_profile_assets_test.dart` 2 tests：显式模型 profile 文件路径优先且缺失
  显式路径抛 FormatException；无显式路径时在 prompts 旁的父目录找到
  model_profiles.json，缺失时报错。app52→55，总463→**466**；format178→180，
  architecture91→92。
- 真实 loopback CLI 探针（清理所有 legacy env，仅给 SLH_PROFILE 与 profile
  endpoint env）：`SLH_PROFILE=cloud-deepseek-v4.1-flash`、
  `SLH_CLOUD_BASE_URL=http://127.0.0.1:<port>/v1` 运行真实 `slh_chat.dart`；
  exit0、stdout PROFILE_ANSWER/usage9+3；server 记录 `/v1/responses`、
  model=`deepseek-v4.1-flash`、reasoning.summary=auto、instructions_len=28。
  更正（LH-209）：cloud_strong.v1 与 legacy 默认同文，长度28不具判别性；后续用
  自定义 prompt 资产 sentinel 的真实请求确认 profile prompt 路径，见 LH-209/quality
  §4.300；model/endpoint/thinking 的解析证据仍成立。
- 同 loopback server 下 `SLH_PROFILE=not-a-registered-profile` 退出64、stdout空、
  stderr `profile 配置错误: SLH_PROFILE is not registered.`、server 请求数不增；
  `SLH_PROFILE=local-qwen4-35b-a3b-strata` 缺 `SLH_STRATA_BASE_URL` 时退出64、
  stdout空、stderr 指明缺失 env name、server 请求数不增。

## 3. 成本、限制、回滚

- 仅显式设置 `SLH_PROFILE` 时读取两个本地 JSON 注册表（已有资产）；普通 legacy
  CLI 不加载 profile 文件、不改变默认值。无新 prompt token/模型/provider/依赖/
  持久化/权限模型；profile 文件属于本机可信配置资产，错误不回显 secret 值。
- 限制：仅支持两个已有 profile id 与现有资产 schema；CLI 不读取 UI settings/DPAPI；
  `--thinking`/`--subagents`/`--allow-private-http` 目前仅能显式开启，没有对应
  `--no-*` flag（要关闭这些 profile 默认时需改走无 profile legacy；summary/tool
  truncation 可按 env 显式 `0` 关闭）；未用真实云端/本地模型服务做 profile E2E
  （loopback HTTP 验证实际请求字段）；仅 Windows 实测。
- 回滚：移除新 profile 资产 helper、CLI profile block/参数化 helper/默认策略
  fallback/测试/文档即可回 LH-205；无 schema/存储迁移。

## 4. 验证与提交

- 定向：`cli_context_compactor_test.dart` 7/7、`cli_profile_assets_test.dart` 2/2、
  `cli_code_session_test.dart` 7/7 通过；修改文件 `dart analyze` 无问题。真实
  loopback profile 探针/未知 profile/缺 endpoint 证据见上。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture92
  文件0违规；`flutter analyze` 无问题；format180 文件0改；domain87、contracts2、
  adapters284（默认包级配置 `dart test` 通过）、UI38、app55，总计 **466** 测试；
  Windows Release 构建成功。
- 本地提交（未 push/tag）：`3efadad` —
  `feat: support explicit model profiles in CLI`；随后 docs 收尾提交。
