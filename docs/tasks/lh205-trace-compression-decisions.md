# LH-205 编程助手长程任务卡：trace 旁路记录真实压缩决策

> 状态：**已完成（2026-12-21）**。`TraceRecord.compressionDecision` 已有纯 domain
> 模型但此前没有任何采集入口；本轮新增 `TraceMetadataRecorder.recordingContextManager`
> 包装真实 `ContextManager.maybeCompress`，只在实际 `wasCompressed=true` 时记录
> 有界元数据，并接入 UI bootstrap 与 CLI summary 的 opt-in trace capture。

## 1. 目标与范围

- `packages/slh_adapters/lib/src/strategies/trace_metadata_recorder.dart`：
  - `recordingContextManager(inner)` 返回 `_RecordingContextManager`；
  - 调用真实 `maybeCompress(history, usage)` 后原样返回同一 `CompressionResult`；
    `wasCompressed=false` 不写记录；异常原样向上抛且不写记录；
  - `wasCompressed=true` 时经同一 `_safe` 记录器追加
    `TraceRecord.compressionDecision(index, beforeTokens=result.beforeTokens.value,
    afterTokens=result.afterTokens.value, retainedMessages=result.messages.length,
    droppedMessages=max(0, history.length-result.messages.length), timestamp=UTC)`；
    `tokenSource` 由 domain factory 固定为 `localEstimate`；不存 summary/原文/usage
    内容；捕获异常/超界仍计入 dropped 不破坏调用方。
- `apps/slh_app/lib/src/trace_capture.dart` 与 `cli_trace_capture.dart`：各自暴露
  `wrapContextManager(inner)`，委托同一 recorder；无新 recorder 实例。
- `apps/slh_app/lib/src/chat_bootstrap.dart`：`contextManagerFactory` 创建真实
  manager 后仅当 opt-in `traceCapture` 非 null 时包装；关闭 trace 时返回原 manager。
- `apps/slh_app/bin/slh_chat.dart`：summary 开启并创建 manager 后仅在显式 trace
  capture 时包装，再交给 `CliContextCompactor`；默认关闭 trace/summary 无变化。
- 非目标：不记录摘要调用的 provider token usage（ContextManager 契约不暴露），
  不把摘要正文/dropped 原文写入 trace，不新增 schema/kind/字段/依赖/权限/prompt。

## 2. 测试与真实证据

- adapter `test/strategies/trace_metadata_recorder_test.dart` 6→8 tests：
  - 压缩结果实例原样返回、只记录一条 compressionDecision（before321/after87/
    retained2/dropped1/localEstimate/UTC），与随后 gateway 的 modelRequest/
    sessionClosed 共享严格递增序号 [0,1,2]，编码中无 prompt/answer/summary/delta
    sentinel；
  - 无压缩不记录；ContextManager 抛 StateError 原样传播、无记录/dropped。
- app `trace_capture_test.dart` 8→9：`OptInTraceCapture.wrapContextManager` 与
  gateway 同 recorder 导出 kinds `compressionDecision/modelRequest/sessionClosed`，
  before200/after45/retained2/dropped1，无任何 raw sentinel。
- app `cli_trace_capture_test.dart` 5→6：`CliTraceCapture.wrapContextManager` 经
  close/export 后仅见 compressionDecision（before180/after42/retained2/dropped1），
  无 raw sentinel。
- 真实 loopback CLI E2E：前一轮 LH-201 两轮摘要探针参数（1000字符首条、阈值0.5/
  keep1、context-window1000/max-output200）再加 `SLH_TRACE_CAPTURE=1` 与新路径；
  CLI 退出0，stderr 仍 `[上下文摘要] 消息 3 → 2；本地估算 498 → 255 tokens`；
  `slh_trace.dart` 回放 records=7/kinds=model_request2/model_usage2/session_closed2/
  compression_decision1，timeline 的压缩条目为 before498/after255/retained2/
  dropped1/local_estimate；导出文件无大段原始 prompt。请求序列 normal/summary/
  normal 且末次 normal 含摘要历史。

## 3. 成本、限制、回滚

- 仅显式 trace capture + ContextManager 存在时多一层转发；每次实际压缩多一次有界
  元数据编码/存储（沿用 ≤2000 records/≤1 MiB 上限）；无压缩无记录；默认 pipeline
  不构造 wrapper，无新 prompt/tool token/依赖/存储/权限。
- 限制：summary 模型调用自身 token 仍不在 trace（manager 内部 usage 未上抛），
  所以 trace 的 usage 仍不代表全部 provider 计费；compressionDecision 记录的是
  ContextManager 返回的本地估算与实际返回消息净数量，dropped=max(0,原始-结果)，
  不是原始对话中精确删除的历史条数（可能含合成 summary 消息）；仍无 UI 回放/
  rotation/签名/跨平台。
- 回滚：移除 recorder 方法/类、app 两个 wrapper 与两处调用/测试/文档即可回 LH-204；
  无 schema/存储迁移。

## 4. 验证与提交

- 定向：adapter trace recorder 8/8、app trace_capture 9 与 cli_trace_capture 6
  通过；修改文件 `dart analyze` 无问题。真实 loopback 两轮摘要+显式 trace 探针
  退出0，回放 records=7 / compression_decision=1 / 498→255 / retained2 dropped1，
  无原始 prompt。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture91
  文件0违规；`flutter analyze` 无问题；format178 文件0改；domain87、contracts2、
  adapters284（默认包级配置 `dart test` 通过）、UI38、app52，总计 **463** 测试；
  Windows Release 构建成功。
- 本地提交（未 push/tag）：`25b2ca5` —
  `feat: record trace compression decisions from context managers`；随后 docs 收尾提交。
