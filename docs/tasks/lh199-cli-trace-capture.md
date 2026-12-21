# LH-199 编程助手长程任务卡：聊天 CLI 显式 trace capture 接线

> 状态：**已完成（2026-12-21）**。把既有 UI opt-in metadata capture 接到真实
> `slh_chat.dart`：只在 `SLH_TRACE_CAPTURE` 显式开启且 `SLH_TRACE_EXPORT_PATH`
> 为新路径时包装网关，close 时先关原始 gateway 再导出；默认零包装/零文件。

## 1. 目标与范围

- 新 app `lib/src/cli_trace_capture.dart`：
  - `CliTraceCapture.fromEnvironment(environment, {promptProfileId})`：识别
    `1/true/on/yes`，trim 后空路径视为缺失；委托 `OptInTraceCapture.maybeCreate`，
    profile 标识诚实使用 `cli-legacy-profile`，prompt 标识用 CLI 实际选中的
    `codeSession.promptProfileId` 或普通聊天的 `legacy-prompt`；
  - 默认/关闭返回 null；开启但缺路径抛 ArgumentError；非 Windows 由现有 helper
    抛 UnsupportedError；这两类配置错误由 `slh_chat.dart` 在创建 gateway 前报错并
    返回 64，不发网络请求；
  - `wrap(inner)` 复用 metadata-only recorder；`closeAndExport(inner)` 先关闭
    具体 provider gateway（OpenAI Responses/Anthropic），finally 中调用现有
    Windows-first writer；导出/关闭失败不吞；`closeCliGateway` 供无 trace 的 CLI
    路径共用一个关闭入口。
- `bin/slh_chat.dart`：
  - 在 code session 创建后、gateway 创建前解析 trace 配置；session 使用 wrapped
    gateway，同时保存 raw gateway 供真正关闭；
  - `--help` 环境变量说明增加 trace opt-in；正常 prompt/交互结束后在 finally
    取消 signal、关闭 raw gateway 并导出（有 trace 时）；有 trace 的关闭/导出失败
    以固定提示输出并把退出码置 1；无 trace 时行为/错误语义不变；
  - 不新增 CLI flag、依赖、prompt、tool schema、默认采集、rotation、UI 或模型调用；
    不记录 raw prompt/正文/工具参数/结果/错误信息。导出仍是整会话 close 时一次写出，
    长会话超 2000条/1MiB 仍会按既有 writer 拒绝，不称完整采集。

## 2. 测试

- 新 app `test/cli_trace_capture_test.dart` 4 tests：默认关闭且路径不生效；开启缺
  path 在 gateway 前拒绝；fake gateway 透传 events/countTokens、关闭导出只含
  modelRequest/toolStarted/toolFinished/modelUsage/sessionClosed、profile/prompt
  标识与 provider usage 21/8、无 raw sentinels；已有目标拒绝且失败不被吞、原文件与
  目录不变。
- 真实手动 CLI 探针：本机 Python loopback OpenAI Responses SSE + 真实
  `dart run apps/slh_app/bin/slh_chat.dart` + 显式 env；退出 0，回答/usage 正常，
  trace 文件存在且 3 条记录（modelRequest/modelUsage/sessionClosed）、
  providerReported 11/4，无正文 `Hello CLI trace e2e`；随后
  `bin/slh_trace.dart` 成功输出摘要/时间线。

## 3. 成本、限制、回滚

- 默认无 trace env 时与 LH-198 相同：不包装、不创建文件；新增一个默认返回 null 的
  小 helper 调用和共享 close 函数。显式开启的录制/导出成本沿用 OPT-IN 内存保留 /
  同步 close 写出，无新依赖、无 prompt/tool/schema、无自动后台或上传。
- 限制：仍只 Windows 验证；CLI 无 profile 解析；没有 rotation/分片/失败后继续写盘；
  退出时整文件写入失败保留明确非零退出，不重试；交互模式非流式时 Ctrl+C 的既有
  `exit(130)` 路径不会走 finally 导出（未改信号语义）；没有 UI 回放/会话恢复/工具重演。
- 回滚：移除 helper/调用/4 tests/文档恢复 LH-198；无 schema/存储迁移。

## 4. 验证与提交

- 定向：新 helper 4/4、修改文件 `dart analyze` 无问题；真实 Python loopback SSE +
  真实 `slh_chat.dart` 探针退出0（回答/usage11+4 正常、trace 464 bytes含3条记录且
  无正文），随后 `slh_trace.dart` 只读回放成功。
- 全量（默认 env）：architecture 90 文件0违规；`flutter analyze` 无问题；格式176
  文件0改；domain87、contracts2、adapters280、UI38、app40，总计 **447**；Windows
  Release 构建成功。本轮 adapters 单次完整通过（01:56），无新增失败。
- 本地提交（未 push/tag）：`3b315f9` —
  `feat: wire explicit trace capture into chat CLI`；随后 docs 收尾提交。
