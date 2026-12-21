# LH-197 编程助手长程任务卡：真实本地 Responses 流到 trace 文件端到端测试

> 状态：**已完成（2026-12-21，仅测试/文档）**。该切片补上真实 loopback
> `OpenAiResponsesGateway` 流式事件经显式 opt-in capture 导出 metadata trace 的
> 端到端证据；不改变生产代码、默认开关、schema 或权限。

## 1. 范围

- 在 `apps/slh_app/test/trace_capture_test.dart` 启动真实本机 loopback
  `HttpServer`，返回标准 OpenAI Responses SSE（created、output item、text delta、
  item.done、completed usage）。
- 经真实 `chatConnectionFromEnvironment` 构造实际 gateway，仅有显式
  `SLH_TRACE_CAPTURE=1` + 新 `SLH_TRACE_EXPORT_PATH` 的路径才包装捕获；调用真实
  gateway 得到 `ModelCompleted`，close 后由现有 writer 导出。
- 不接真实云端/本地模型服务、不调用外网、不验证模型质量；不新增 provider、
  依赖、prompt、工具、rotation、UI 回放或自动上传。

## 2. 验收与证据

- SSE 请求路径为 `/v1/responses`；完成事件的 provider-reported usage 为
  prompt 11 / completion 4。
- `close()` 后 `readTraceMetadataFile` 读到且仅读到
  `modelRequest`、`modelUsage`、`sessionClosed`；usage 来源为
  `providerReported`、数值 11/4。导出文件不含 SSE 原始正文
  `Hello trace e2e`。
- 初版 fixture 的 prompt 缺 user message，实际得到 `ModelFailed`；补上真实
  user `Message` 后通过，没有放宽或伪造断言。
- app tests 31→32，总测试 433→434；相关测试、format/analyze/architecture 与
  Windows Release 已通过。详见 quality §4.288。

## 3. 限制与回滚

- 只证明本机真实 gateway 解析 + 显式 metadata 导出的组合；不等于真实云
  provider/本地模型质量、大流量性能、完整会话、rotation、UI 回放或跨平台。
- 回滚移除该测试即可恢复 LH-196 测试数；生产行为不变。

## 4. 提交

- 本地提交（未 push/tag）：`ace634b` —
  `test: verify real Responses stream exports metadata trace end to end`。
