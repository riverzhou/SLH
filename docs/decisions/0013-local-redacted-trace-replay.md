# ADR 0013：本地脱敏诊断轨迹与只读回放（Proposed，尚未实现）

> 日期：2026-12-21。状态：**Proposed**。用户总体授权包含 C5 回放方向；当前没有
> trace 持久化/回放工具或 UI。本 ADR 定义先做“不重跑的元数据诊断轨迹”边界。

## 背景

模型流、工具调用/结果、压缩前后 tokens 与耗时是排障和成本分析的关键，但原始
prompt、工具参数/输出、截图、文件内容、reasoning summary 可能含秘密/用户数据；
真实 HTTP/工具副作用不能通过回放重演。现有内存事件/证据文件不是完整可回放 trace。

## 提议的最小切片（未来实现）

1. 纯 domain `TraceRecord` 版本化 schema（字符串 `slh.trace.v1`）仅记录允许的
   **元数据**：单调 event index、kind（model.request/model.usage/tool.started/
   tool.finished/compression.decision/session.closed 等枚举）、时间戳/耗时（可缺失）、
   provider/model/profile/prompt 版本、工具名（固定 allowlist）、成功/失败类别、
   本地或 provider token 计数明确来源、压缩 before/after token 与 retained/dropped
   message count、session id 随机不透明。未知字段/kind 拒绝；文本字段长度受限。
   不记录原始 prompt、reasoning、tool arguments/results、图像、用户消息、路径内容、
   endpoint/reminder 文本、API key、headers、错误堆栈；错误只保留分类代码。
2. 仅显式 opt-in gate `SLH_TRACE_CAPTURE=1` + 显式用户选择输出位置才采集；
   默认关闭时零 trace/零文件/零 UI 变化。由 app composition 写本地，不写
   workspace 默认文件，不自动上传/telemetry/network，不进入 prompt/working_set。
   写文件用唯一临时文件+close/rename，文件/记录/单字段/总字节硬上限，轮转需显式
   新文件不静默覆盖；错误不得回显原始事件内容。磁盘位置/清理策略在实现卡先决定。
3. 回放第一切片只读本地 trace 文件：不调用模型/HTTP、不执行工具、不写 workspace、
   不打开 trace 中任意路径/URL；输出仅重建实际记录的元数据时间线/计数，不生成
   隐藏推理。trace 内容是 untrusted 数据，HTML/Markdown 转义；坏记录/超界拒绝或
   明确截断，不臆造缺失字段。不可把部分 trace 称完整会话恢复。
4. 与现有事件/压缩/审批等解耦：只旁路观察已发生事实，不能修改 model/tool 执行、
   权限、审批结果或质量结论；不记录用户批准字段原文；不新增自动持久化历史。
5. 后续若需要含内容的会话恢复/回放执行，必须另立 ADR：加密/用户密钥、按字段
   脱敏、同意与删除、跨版本迁移、重放工具的安全影响和真实 UI/模型证据；本ADR
   不授权该范围。

## R1/R5 成本与未决验收

- 默认关闭 0 prompt token/0 schema/0 持续写盘；开启只旁路元数据但仍有 I/O/cpu，
  必须量测开销并保证不阻塞模型流；无新依赖。
- 未决：精确 JSONL schema/版本迁移；捕获写入失败是否影响主流程必须 fail-open且
  有界；时间/隐私（时间戳泄漏）；日志文件权限与清理/卸载；UI 回放可访问性；
  真实模型轮次、压缩、工具失败与截断的端到端证据。
- 在此之前只保留 Proposed 设计，不实现 trace sink、replay UI、历史持久化或
  模型/工具重演；不把旧证据/日志称可回放 trace。

## 已实现的最小纯 domain 记录模型（2026-12-21，LH-188）

- 新增 `trace_record.dart`：`traceSchemaVersion`、六种`TraceEventKind`、两种
  `TraceTokenSource`、不可变`TraceRecord` factories；仅元数据字段（identifier/
  timing/counts/tool name/success），kind-specific禁止无关字段、非法/超界值拒绝，
  compression只能localEstimate，记录不含raw prompt/reasoning/tool args/results/
  error文本字段；5个domain单测通过。
- 仍无捕获/JSON/文件/sink/cleanup/replay/UI；ADR仍Proposed，不把纯记录模型称已
  交付trace/replay。
+- LH-189新增纯domain `trace_record_codec.dart` map↔TraceRecord：JSON-compatible
  snake_case字段、version/kind/未知/跨kind拒绝、canonical UTC Z、类型/必需字段
  校验；5项tests通过。仍不是JSONL文本/文件格式，无capture/sink/replay；原始
  duplicate-key/字节上限/写盘/UI/真实事件尚未实现。
- LH-190新增纯domain单行JSON codec：encode≤4KiB无换行；decode code-units/UTF8
  上限、CRLF/多值/非object拒绝、顶层重复key(含转义别名)在jsonDecode前拒绝，复用
  严格Map decoder；5 tests。仍无文件sink/捕获gate/清理/回放UI/真实事件/加密签名。
- LH-191新增纯domain批次decoder：最多2000记录/UTF8总≤1MiB/单行≤4KiB、事件
  index严格递增、错误带行号不回显原文；5 tests。仍无流式文件读取/写入/清理/
  capture/replay UI/真实模型事件，ADR仍Proposed。
- LH-192新增adapter library primitive `readTraceMetadataFile(path)`（非模型tool）：
  显式本机普通文件、≤1MiB、严格UTF8、LineSplitter处理CRLF、复用批decoder；空文件
  合法；missing/directory/invalid/bad records拒绝；4项真实temp文件tests，文件sha/
  目录不变。仍无writer/capture/UI/app接入/签名，不称产品回放交付。
- LH-193新增Windows-first library primitive `writeNewTraceMetadataFile(path,records)`：
  显式新路径/父目录不自动创建/≤2000记录与1MiB/temp exclusive+flush+rename不覆盖，
  失败清理并rethrow；4项真实temp文件tests（reader roundtrip/empty/existing不变/
  无效参数无残留）。仅Windows当前验证，其他平台显式Unsupported；仍无自动捕获/
  模型tool/CLI-UI接入/replay/签名，不能把writer称采集或回放完成。
- LH-194新增显式opt-in decorator `TraceMetadataRecorder.recordingGateway(inner)`：
  原样转发events/countTokens，旁路modelRequest/toolStarted/toolFinished/modelUsage
  (both provider→providerReported else localEstimate)/sessionClosed，不存储delta/
  arguments/output/images/error message；异常/cancel仍传播且finally收尾；无效metadata
  忽略不破坏main stream（无drop计数）。4项fake ModelGateway tests。仅library
  primitive，尚未app composition wiring/自动capture/文件写/UI回放；不能称完整采集。
- LH-195新增app `OptInTraceCapture` helper并接入chat_bootstrap UI组合：
  `SLH_TRACE_CAPTURE=1`+非空`SLH_TRACE_EXPORT_PATH`才wrap gateway，默认无包装/
  无文件；dispose先关闭原始gateway再调用Windows-first writer导出records，失败
  不吞；profile/prompt缺省用明确legacy标签；3 app tests使用fake gateway验证默认/
  参数/转发/导出无raw/已有文件不覆盖。无CLI接线/自动后台/轮转/UI回放或错误呈现，
  长会话可能超1MiB/2000records导致导出失败，未解决前不称完整采集。
- LH-196 recorder内存保留受exporter上界限：≤2000记录且编码累计≤1MiB；超限/无效
  不增index、计dropped，不破坏ModelGateway转发。仍只有保留前缀、无rotation/
  持久化dropped总数/完整会话保证；6 recorder tests。
- LH-197仅新增真实loopback OpenAI Responses SSE→显式app capture→close导出测试：
  reader确认modelRequest/modelUsage(sessionClosed)且usage providerReported11+4，
  导出不含SSE正文；仍无rotation/UI回放/云provider质量证据。
- LH-198首块只读回放：纯domain `summarizeTraceMetadata`/`renderTraceMetadataReplay`
  只统计实际记录、分列provider/local token来源、缺失显示unknown、输出≤200000字符
  并在截断时明确标注；独立 `bin/slh_trace.dart <file>` 经显式文件reader输出摘要+
  时间线，不初始化gateway/tool/workspace，不执行/写文件；坏输入不回显原文。
  仍无UI、会话恢复、工具重演、加密/签名、rotation或完整会话保证。
- LH-199新增 app `CliTraceCapture.fromEnvironment` 并接线 `slh_chat.dart`：仅显式
  truthy `SLH_TRACE_CAPTURE`+非空新 `SLH_TRACE_EXPORT_PATH` 才包装；配置错误在
  gateway 创建前退出64，普通/代码/交互 CLI 结束 finally 先关原始 gateway 再导出，
  关/导出失败不吞（提示并置结果1）；默认无包装/文件。CLI无profile解析使用明确
  `cli-legacy-profile`，仍无rotation/分片/聊天UI回放/会话恢复，目标active。
- LH-200在 `OptInTraceCapture.maybeCreate` 创建期预检目标 notFound/父目录 directory，
  失败抛受控ArgumentError（不回显内容/不写盘）；CLI在gateway前退出64，UI返回null；
  预检后的外部竞态仍由writer close二次拒绝，不覆盖。无依赖/schema/权限/默认行为变化。
- LH-205新增 `recordingContextManager` 旁路：只在实际 `wasCompressed=true` 时经同一
  有界record流写 `compressionDecision`（before/after localEstimate、retained/dropped
  消息净数、UTC；不含summary正文/原文/usage），无压缩不写、异常透传；UI/CLI
  opt-in trace在真实ContextManager外包装。摘要模型调用自身usage/token仍不进入
  trace（现有ContextManager契约未暴露）；仍无UI回放/rotation/加密签名。

## 结论

定义 C5 诊断回放的最小隐私边界：先本地、opt-in、仅元数据、只读呈现；任何有
副作用的执行回放/长期存储另需 ADR 与真实证据。
