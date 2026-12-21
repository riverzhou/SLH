# LH-209 编程助手长程任务卡：CLI legacy 预算/系统提示环境变量补齐

> 状态：**已完成（2026-12-21）**。README 已声明的 `SLH_CONTEXT_WINDOW`、
> `SLH_MAX_OUTPUT_TOKENS`、`SLH_SYSTEM_PROMPT` 此前仅在 app bootstrap 生效，
> CLI 完全忽略；本轮补齐为显式 flag > env > profile 默认/旧默认，并保留 fail-closed。

## 1. 目标与范围

- `apps/slh_app/lib/src/cli_context_compactor.dart` 新增
  `cliEffectiveIntOption(explicitFlag, environmentValue, fallback, minimum, envName)`：
  显式 flag 优先；空/缺失 env 用 fallback；非整数或 `<minimum` 抛 FormatException
  并指明 env 名。`SLH_CONTEXT_WINDOW` minimum1、`SLH_MAX_OUTPUT_TOKENS` minimum0。
- `slh_chat.dart`：
  - 预算优先级 `--context-window` > `SLH_CONTEXT_WINDOW` > profile.contextWindow >
    1000000；`--max-output-tokens` > `SLH_MAX_OUTPUT_TOKENS` >
    profile.maxOutputTokens > 1024；解析在 profile 加载后、任何图片/workspace/
    gateway 前，非法 env 输出 `预算配置错误` 退出64；仍走 `cliBudget`；
  - `systemPromptOverride = options.systemPrompt ?? _env('SLH_SYSTEM_PROMPT')`：
    显式 `--system` > 非空 `SLH_SYSTEM_PROMPT` > profile.prompt stableInstructions >
    默认 `You are a helpful assistant.`；同一 override 传入 buildCliCodeSession，
    因此代码模式也支持 env 覆盖 code prompt base（仍保留 workspace instructions）；
  - `--help` 增加三个 env 与优先级/fail-closed 说明。
- 非目标：不改 app bootstrap、不改 `SLH_PROVIDER`/模型/provider/工具/prompt 资产/
  依赖/权限/持久化；不新增 prompt 文本；不改变有效输入下的既有请求语义。

## 2. 测试与真实证据

- `cli_context_compactor_test.dart` 8→9：整数选项 flag 321 胜 env999；env333 胜
  fallback1024；空白 env fallback262144；非整数/小数/负/0 在 min1 下均抛
  FormatException 且消息含 `SLH_CONTEXT_WINDOW`。app56→57，总467→**468**；
  format180/arch92 不变。
- 真实 loopback CLI（清理 legacy env，cloud profile + `SLH_CLOUD_BASE_URL=
  127.0.0.1:<port>/v1`）四次请求体：`SLH_MAX_OUTPUT_TOKENS=333`→
  max_output_tokens333；再显式 `--max-output-tokens 222`→222；
  `SLH_SYSTEM_PROMPT=ENV_SYSTEM_SENTINEL`→instructions 精确为 ENV sentinel；
  再 `--system FLAG_SYSTEM_SENTINEL`→instructions 精确为 FLAG sentinel。
- 非法 env：`SLH_CONTEXT_WINDOW=abc` 输出
  `预算配置错误: SLH_CONTEXT_WINDOW must be an integer >= 1.` 退出64、stdout空；
  `SLH_CONTEXT_WINDOW=100 SLH_MAX_OUTPUT_TOKENS=100` 输出 leave no prompt budget
  退出64、stdout空；server 请求数未增加。两轮真实错误验证均通过。
- profile prompt 证据更正（判别性）：此前 LH-206 探针的 `instructions_len=28`
  被写成 profile prompt 证据，但 `cloud_strong.v1` 与 legacy default 恰好同文，
  长度/文本不具判别性。本轮用临时 prompt 资产把 cloud_strong.v1.stableInstructions
  设为 `PROFILE_PROMPT_SENTINEL`（配同结构 model_profiles.json），真实 CLI 带
  `SLH_PROFILE`+`--prompt-assets` 的服务器请求 instructions 精确等于 sentinel，
  才证明 profile prompt 路径真实加载；已同步修正 LH-206 质量/任务卡措辞。

## 3. 限制、回滚

- 限制：仅 CLI 这三个 env；其他 app env（如 SLH_PROVIDER legacy 等）行为不在本轮
  扩展；代码模式 env/flag system override 会替换 code prompt base 但保留 workspace
  instructions（既有 `--system` 语义）；非法 env 走 fail-closed，与 app 的静默回退
  不同（更严格，文档明示）；仅 Windows 实测。
- 回滚：移除 helper/三 env 解析/systemPromptOverride 接线和测试/文档即可回
  LH-208；无 schema/存储/依赖迁移。

## 4. 验证与提交

- 定向：`cli_context_compactor_test.dart` 9/9 通过；修改文件 `dart analyze` 无问题。
  真实 loopback env/flag 请求体与非法 env 探针结果见 §2。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture92
  文件0违规、`flutter analyze` 无问题、format180 文件0改；domain87、contracts2、
  adapters284（默认包级配置 `dart test`）、UI38、app57，总计 **468** 测试；
  Windows Release 成功。
- 本地提交（未 push/tag）：`93a1316` —
  `feat: honor CLI budget and system prompt env overrides`；随后 docs 收尾提交。
