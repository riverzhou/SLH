# LH-212 编程助手长程任务卡：CLI legacy SLH_PROVIDER 环境变量

> 状态：**已完成（2026-12-21）**。README 已声明的 `SLH_PROVIDER` 此前仅 app
> bootstrap 生效，CLI 只认 `--provider`；本轮补齐统一 provider 解析/别名/受控
> 错误，显式 flag 仍优先于 env，再优先于 profile gateway。

## 1. 目标与范围

- `cli_context_compactor.dart` 新 `cliEffectiveProvider(explicitFlag,
  environmentValue, profileDefault)`：
  - 优先级显式 flag（非 null 即使用，含空值则报错）> 非空
    `SLH_PROVIDER` > `profile.gateway` > `'openai'`；trim+lower；
  - 与 app 相同别名：`openai`/`openai-responses`/`openai_responses` → `openai`；
    `anthropic`/`anthropic-messages` → `anthropic`；其他值抛
    `FormatException('未知 provider "<normalized>"；只能是 openai 或 anthropic。')`。
- `slh_chat.dart` 在 profile 加载后、预算/图片/workspace/gateway 前解析：
  非法 `SLH_PROVIDER` 输出 `provider 配置错误: ...` 退64，不回显 secret/不启动
  网络；`_Options.parse` 的 `--provider` 复用 helper，因此 flag 也接受上述别名
  并仍以受控 usage 错误退出（未知值不变旧行为）；有效 provider 继续决定
  gateway/baseUrlEnv/keyOptional 逻辑。`--help` 增加 `SLH_PROVIDER` 说明。
- 非目标：不新增 provider/协议/模型路由（仍 OpenAI Responses/Anthropic Messages
  两协议）；不改 profile 资产、gateway 实现、依赖/prompt/权限/存储。

## 2. 测试与真实证据

- `cli_context_compactor_test.dart` 9→10：fallback openai；profile anthropic；
  env openai-responses 胜 profile anthropic；env anthropic-messages 胜 profile
  openai；flag `' OpenAI_Responses '` 胜 env anthropic；env gemini 抛
  FormatException 含未知 provider。app57→58，总471→**472**；format180/arch92
  不变。
- 真实 loopback CLI（清理 legacy env，cloud profile + `SLH_BASE_URL=
  127.0.0.1:<port>/v1` + fake-key；mock server同时支持 OpenAI Responses SSE 与
  Anthropic Messages SSE）：
  - `SLH_PROVIDER=anthropic`（profile gateway=openai）→ server path
    `/v1/messages`、anthropic header true、stdout `ANTHROPIC_ANSWER`；
  - 同 env 再 `--provider openai` → `/v1/responses`、anthropic header false、
    stdout `OPENAI_ANSWER`（flag 胜 env）；
  - `SLH_PROVIDER=gemini` → 退出64、stdout空、stderr
    `provider 配置错误: 未知 provider "gemini"；只能是 openai 或 anthropic。`，
    server 请求数未增。

## 3. 限制、成本、回滚

- 限制：仅接入 `SLH_PROVIDER`（其他 legacy app env 未在本轮全线审计）；别名
  只与 app 当前完全相同（不含 anthropic_messages 下划线等未支持变体）；未知 env
  fail-closed 而 app bootstrap 是未配置；真实 probe 只使用 loopback mock 的
  Anthropic/OpenAI SSE，不是真实云/本地模型质量证据；仅 Windows 实测。
- 成本：已存在环境读取+字符串归一，无新依赖/IO/存储/prompt 字面量；未配置保持
  旧默认。回滚：移除 helper/两处接入/测试/help 文档即可回 LH-211；无 schema/
  存储/依赖迁移。

## 4. 验证与提交

- 定向：`cli_context_compactor_test.dart` 10/10 通过；修改文件 `dart analyze`
  无问题；真实 loopback provider env/flag 三探针见 §2。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture92
  文件0违规、`flutter analyze` 无问题、format180 文件0改；domain87、contracts2、
  adapters287、UI38、app58，总计 **472** 测试；Windows Release 成功（4.5s）。
- 本地提交（未 push/tag）：`a0d512c` —
  `feat: honor CLI SLH_PROVIDER with app-compatible aliases`；随后 docs 收尾提交。
