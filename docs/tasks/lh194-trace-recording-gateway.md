# LH-194 编程助手长程任务卡：显式 opt-in 元数据 trace 观察 ModelGateway decorator

> 状态：**已完成（2026-12-21）**。新增 adapters library primitive
> `TraceMetadataRecorder.recordingGateway(inner)`：转发 model events不变，仅旁路
> 记录有界TraceRecord；无自动app接线/文件写/UI/新依赖。

## 1. 生产

- 新 `packages/slh_adapters/lib/src/strategies/trace_metadata_recorder.dart` 并adapters
  导出：`TraceMetadataRecorder(profileId,promptProfileId)`；`records`不可变视图；
  `recordingGateway(inner)`。
- Decorator实现 ModelGateway countTokens转发；stream async*逐event原样转发：
  - subscribe后记modelRequest（时间UTC）；
  - ModelToolCallStarted按toolCallId记name+startStopwatch；
  - ModelToolCallFinished匹配remove，记录name/success=!failed/elapsedMs；
  - ModelCompleted且usage!=null记modelUsage input/output tokens；both provider
    reported→providerReported，otherwise→localEstimate（不臆造缺失usage）；
  - finally对未完成tools停表并记sessionClosed总elapsed；正常/cancel/异常/上游
    throw均原样传播且finally收尾，不改main stream；
  - 不记录text delta/detail/output/images/failed message/reason；observer _safe吞掉
    无效metadata记录以避免破坏模型流（错误计数/丢记录可观测性未做）。
- 无真实app composition wiring/自动enabled/capture gate/文件写/replay UI/新依赖/
  prompt/tool；format165→167（新2文件），架构85→86 0违规。

## 2. 测试

- 新4 adapters tests真实fake ModelGateway/AssembledPrompt：
  provider usage/tool生命周期/事件数组相同/countTokens转发/records kinds+indexes+
  无raw sentinels；failed tool+local usage+ModelFailed转发；cancelled会话sessionClosed；
  上游StateError原样传播且sessionClosed记录。
- 初版countTokens断言误用TokenCount=int，改.value后通过。
- adapters274→**278**，total422→**426**，format167/arch86。

## 3. 成本/限制/回滚

- 显式构造才观察；默认配置零额外包装/无I/O，pass-through delegate可能微小CPU；
  无新prompt tokens/依赖/存储。
- 未映射独立modelFailed/modelCancelled/压缩事件、sessionClosed也可能在异常中止时
  仅表生命周期非业务成功；无真实app/gateway wiring、drop计数、UI回放、真实模型
  压力/性能证据；不称完整trace/replay已交付。
- 回滚删除recorder/export/test/docs恢复LH-193。

## 4. 验证/提交

- 挂载temp真实servers、manifest/trace gates未设：domain`+82`/contracts`+2`/
  adapters`01:06 +278`/UI`00:04 +38`/app`00:02 +26`、format167/架构86 0违规/
  analyze/Windows Release成功；日志未入库。
- 本地提交（未push/tag）：`<LH194_FEAT_HASH>` —
  `feat: add metadata-only model gateway trace recorder`；随后docs收尾。
