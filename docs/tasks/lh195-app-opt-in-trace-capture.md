# LH-195 编程助手长程任务卡：app composition 显式 opt-in metadata trace capture

> 状态：**已完成（2026-12-21）**。新增 `OptInTraceCapture` app helper，接入
> chat_bootstrap：默认不包装 gateway、不创建文件；仅 `SLH_TRACE_CAPTURE=1` 且
> 显式 `SLH_TRACE_EXPORT_PATH` 新路径时包装并保留内存元数据，在连接 close 时
> 调用Windows-first writer。不接CLI/自动UI导出/replay页。

## 1. 生产

- 新 `apps/slh_app/lib/src/trace_capture.dart`：
  - `maybeCreate(enabled,exportPath,profileId,promptProfileId)`默认false返回null；
    enabled但path空→ArgumentError；非Windows→UnsupportedError；否则构造
    `TraceMetadataRecorder`；
  - `wrap(inner)`、`droppedRecords`、`exportOnClose()`→
    `writeNewTraceMetadataFile(path, recorder.records)`。
- `chat_bootstrap.dart`：
  - 从 `value('SLH_TRACE_CAPTURE')`/`value('SLH_TRACE_EXPORT_PATH')`读取；
    invalid trace配置返回null（不创建未证实捕获）；
  - profile/prompt标识缺失时使用明确的`legacy-profile`/`legacy-prompt`；
  - `gateway`传给ChatConnection时若显式启用才wrap；contextManagerFactory仍用
    原始inner gateway；dispose关闭inner后调用exportOnClose，异常不会被吞（由调用方处理，
    UI错误呈现未专项验证）。
  - 默认路径无wrap/无file/listener/无新prompt/schema/依赖/存储设置。
- 无CLI wiring、自动后台/定时导出、UI时间线/replay页/秘钥加密。format167→169,
  架构86→87（新增app helper），无依赖变更。

## 2. 测试

- 新app `trace_capture_test.dart` 3 tests：
  默认null/空白路径ArgumentError；enabled fake gateway转发events/countTokens，
  export前无文件，close导出后reader roundtrip kinds/modelUsage/provider、
  dropped=0、raw label/arg/output不入文件；existing target拒绝且USER DATA不变、
  无temp残留。
- app26→**29**，total427→**430**，format169/arch87。

## 3. 成本/限制/回滚

- 默认0 trigger/0 wrap/0写入；显式开启后逐event录制内存元数据、最后写盘，性能/大
  会话≥1MiB或≥2000 records writer/recorder边界：超出时export失败不截断/不宣称
  成功，未做轮转；长会话可能无法导出需要后续分片/预算设计。
- 仅在Windows验证；chat_bootstrap配置错误返回null；未验证UI用户提示、CLI组合、
  多连接并发/中途crash/进程退出清理/自动后台导出；writer新建失败会从dispose传播，
  UI是否安全呈现未验证。没有replay UI。
- 回滚删helper/import/wiring/test/docs恢复Round401基线。

## 4. 验证/提交

- 全量（temp真实servers env，trace/manifest gates未设）：domain`+82`/
  contracts`+2`/adapters`00:53 +279`/UI`00:04 +38`/app`00:06 +29`、format169、
  架构87 0违规、analyze/Windows Release成功；日志未入库。
- 本地提交（未push/tag）：`<LH195_FEAT_HASH>` —
  `feat: wire explicit opt-in trace capture into chat bootstrap`；随后docs收尾。
