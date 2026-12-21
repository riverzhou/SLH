# LH-201 编程助手长程任务卡：代码模式 CLI 显式 opt-in 滚动摘要压缩

> 状态：**已完成（2026-12-21）**。补齐 CLI 长会话的关键缺口：此前 `slh_chat.dart`
> 的 `_history` 无限增长、没有 `ContextManager`，最终只能因预算失败；现在显式
> `SLH_SUMMARY=1`（仅代码模式/已加载 prompt 资产）可复用既有版本化摘要提示与真实
> `ContextManager` 做滚动摘要。默认不开启，不改变现有 CLI 行为。

## 1. 目标与范围

- `apps/slh_app/lib/src/cli_code_session.dart`：`CliCodeSession` 增加
  `summaryInstructions`（由 `buildCliCodeSession` 从已选版本的 `PromptAssetProfile`
  携带；不新增提示文本/资产版本）。
- 新 `apps/slh_app/lib/src/cli_context_compactor.dart`：
  - `CliContextCompactor.prepare(history)` 把上一完成轮 usage 传入
    `ContextManager.maybeCompress`，并在调用前清零，避免失败/取消后复用陈旧用量；
    `wasCompressed=true` 时采用不可变压缩结果，否则保持原历史；
  - `recordCompletedUsage(usage?)` 保存真实 provider/local usage（缺失归零）；不显示
    本地估算为 provider-reported；
  - `cliSummaryStrategyFromEnvironment` 默认返回 null；只把 truthy `SLH_SUMMARY`
    打开，没有 code session 时抛 FormatException；读取并校验
    `SLH_SUMMARY_THRESHOLD`（有限 double，(0,1]，默认1.0）与
    `SLH_SUMMARY_KEEP`（整数 1..1000，默认6），返回真实 `ContextStrategyConfig`。
- `bin/slh_chat.dart`：
  - 创建 gateway 前解析 summary 配置；错误输出 `摘要配置错误` 并退出64；
  - 开启时把所选 prompt 的 `summaryInstructions` 传给真实 gateway，使用
    `OpenAiResponsesGateway/AnthropicGateway.createContextManager` 构造真实 manager
    并注入 `_ChatSession`；关闭时不构造 manager、不传 summary instructions；
  - 每轮先压缩后组装；压缩成功且实际压缩时在 stderr 标明
    `[上下文摘要] 消息 A → B；本地估算 X → Y tokens`；取消/失败/压缩异常不会提交
    新的用户消息，压缩异常输出 `[上下文压缩错误]` 并终止本轮不调用模型；
  - 完成时 `_history` 采用压缩后的 promptHistory + 新 assistant 消息，并记录本轮
    `completed.usage`；`--help` 环境变量说明与 README/路线卡同步。
- 非目标：不改 low-level `ContextStrategyConfig` 默认关闭；不在 CLI 默认开启摘要；
  不新增提示文本/模板/依赖/工具/schema/存储/UI；不做 CLI profile 解析；不实现
  历史持久化、工具重演、后台摘要、重试或跨平台实测。

## 2. 成本、风险与回滚

- 默认开销量为零（未设 `SLH_SUMMARY` 时无 manager/无摘要调用/无新输出）；显式开启
  后仅在阈值触发且历史足够时额外调用模型摘要（真实费用/延迟由用户 opt-in）；
  阈值/保留数可配置且构造期校验。摘要 prompt 复用版本化资产与现有 fidelity 保护，
  `HarnessContextManager` 保持本地估算口径，provider usage 只校准不下发假值。
- 限制：摘要仅支持现有 `HarnessContextManager` 的 user/assistant 文本与用户图像，
  CLI 历史符合；摘要请求由 manager 内部 provider client 发出，不经过 trace
  recorder（既有 UI/CLI 共享限制）；非流式 prompt 输入时 Ctrl+C 的既有 exit(130)
  路径仍可能跳过 finally；摘要失败时 fail-closed 不静默丢消息，不自动降级；没有
  默认行为 A/B 或跨平台/长压测证据，因此默认关闭。
- 回滚：移除新 helper/调用/字段与测试，恢复 `slh_chat` 原 `_history` 路径即可回
  LH-200；无 schema/存储/依赖迁移。

## 3. 测试与真实证据

- 新 app `test/cli_context_compactor_test.dart` 4 tests：策略默认/校验与非法阈值/
  keep 拒绝；未压缩保持原历史与零 usage 起步；压缩结果采用 + provider usage 只
  消费一次 + 不可变；压缩异常传播且之后不复用陈旧 usage。
- `test/cli_code_session_test.dart` 增 1 test：readonly/edit 两种 code session 都
  携带版本化 `You compress conversations.` 摘要指令。
- 真实 loopback 手动 E2E：临时 Python server 记录请求并区分摘要 prompt 与普通
  prompt；`SLH_SUMMARY=1 SLH_SUMMARY_THRESHOLD=0.5 SLH_SUMMARY_KEEP=1` +
  真实 `slh_chat.dart --workspace <temp> --prompt-assets <repo> --context-window 1000
  --max-output-tokens 200`；stdin 两轮（首条1000字符、第二条 follow-up）。
  stdout 两次 ANSWER_SENTINEL 与真实 provider usage；stderr 实际出现
  `[上下文摘要] 消息 3 → 2；本地估算 498 → 255 tokens`；请求序列
  `normal, summary, normal`，最后 normal 请求体确实包含
  `[Summary of the earlier conversation]` 与 `SUMMARY_SENTINEL`。
  首次用600字符未跨阈值（normal/normal），调大测试输入后复现真实压缩，未改断言。

## 4. 验证与提交

- 定向：新 helper 4/4 与 `cli_code_session_test.dart` 7/7 通过；修改文件
  `dart analyze` 无问题；真实 loopback CLI 两轮摘要在上述参数下通过（normal→
  summary→normal，末次 normal 含摘要历史）。
- 全量（默认 env）：architecture 91 文件0违规；`flutter analyze` 无问题；格式178
  文件0改；domain87、contracts2、adapters280、UI38、app48，总计 **455** 测试通过；
  Windows Release 构建成功。本轮单次完整通过，无新增时序失败。
- 本地提交（未 push/tag）：`ea024d5` —
  `feat: add opt-in summary compaction to CLI code mode`；随后 docs 收尾提交。
