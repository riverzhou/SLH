# LH-188 编程助手长程任务卡：ADR 0013 纯 domain 元数据 TraceRecord

> 状态：**已完成（2026-12-21）**。仅实现版本化、不可变、kind-specific 的元数据
> 记录模型；没有捕获、JSON/文件、sink、replay、UI、提示或工具。

## 1. 生产

- 新 `packages/slh_domain/lib/src/trace/trace_record.dart` 并从 domain library 导出：
  - `traceSchemaVersion = 'slh.trace.v1'`；
  - `TraceEventKind` modelRequest/modelUsage/toolStarted/toolFinished/
    compressionDecision/sessionClosed；
  - `TraceTokenSource` localEstimate/providerReported；
  - `TraceRecord` 私有构造+命名 factories，仅允许以下有界元数据：
    index/time UTC/duration、profile/prompt/id、toolName、success、token counts及
    来源、压缩 before/after 与 retained/dropped counts。
  - 数值/长度/UTC/identifiers校验；kind-specific禁止无关字段；压缩必须本地估算；
    modelUsage必须input/output/source；工具名固定标识符形状；记录无 raw prompt/
    reasoning/arguments/results/errors文本字段。
- 无新依赖/IO/存储/网络/工具/prompt/schema/设置/后台；format155→157（新增2文件）、
  架构81→82文件0违规。

## 2. 测试

- 新5 domain tests：modelRequest version/id metadata；modelUsage local/provider来源
  与timing；tool started/finished name/success/duration；compression counts/local source；
  非法index/slug/nonUTC/negative token/duration/too many messages/tool path拒绝。
- domain62→**67**，总394→**399**，format157/arch82。

## 3. 成本/限制/回滚

- 默认无任何采集/持久化；纯不可变对象；无prompt tokens/无R1常驻成本。
- 尚无JSONL/文件schema、字节/记录上限执行器、capture gate、清理、只读 replay UI、
  真实模型/压缩事件摄入、签名/加密；不把模型称trace/replay已交付。ADR0013仍
  Proposed（只有此纯domain前置切片）。
- 回滚删trace_record/export/test/docs恢复LH-187。

## 4. 验证/提交

- 挂载temp真实servers并unset manifest/trace gates后：domain`+67`、contracts`+2`、
  adapters`01:07 +266`、UI`00:04 +38`、app`00:02 +26`、format157、架构82 0违规、
  analyze/Windows Release成功；日志未入库。
- 本地提交（未push/tag）：`<LH188_FEAT_HASH>` —
  `feat: add metadata-only trace record domain model`；随后docs收尾。
