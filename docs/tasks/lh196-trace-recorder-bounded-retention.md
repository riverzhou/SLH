# LH-196 编程助手长程任务卡：trace recorder 内存保留受 exporter 上限约束

> 状态：**已完成（2026-12-21）**。`TraceMetadataRecorder` 不再无限保留metadata：
> 最多2000记录且编码累计≤1MiB；超限跳到`droppedRecords`而不影响模型流。仍无
> rotation/分片/UI回放/新依赖。

## 1. 生产

- `strategies/trace_metadata_recorder.dart`：
  - `_safe`创建并严格验证候选record后，以`encodeTraceRecordJsonLine`测bytes；
  - `_records.length >= maxTraceRecordCount`或`_storedBytes + encodedBytes >
    maxTraceRecordTotalBytes`时`_dropped++`并不递增nextIndex/不入列表，避免
    index空洞；
  - 接受时才递增index、累计_storedBytes、add；捕获异常仍计dropped，不破坏流；
  - 保障当前records可被Windows writer在记录/字节边界内导出；默认仍显式opt-in。

## 2. 测试

- recorder tests新增 `bounds retained metadata at exporter record cap...`：
  2000 ModelCompleted usage事件→2000已转发；records长度=2000；
  last index=1999；无sessionClosed记录（溢出计drop）；
  droppedRecords=2（第2000条usage+sessionClosed）；lines bytes+newline计数≤1MiB。
- recorder测试5→**6**；adapters279→**280**，total430→**431**。

## 3. 成本/限制/回滚

- 每次记录多一次有界JSON编码CPU；默认无capture不运行。没有rotation/继续写后续
  硬盘文件/持久化dropped总数；超限后只保留前缀metadata，导出不能称完整会话。
- 回滚删除容量检查/新test/docs恢复LH-195。

## 4. 验证/提交

- 全量（temp真实servers env，trace/manifest gates未设）：domain`+82`/
  contracts`+2`/adapters`00:54 +280`/UI`00:04 +38`/app`00:02 +29`、format169/
  arch87 0违规/analyze/Windows Release成功；日志未入库。
- 本地提交（未push/tag）：`<LH196_FEAT_HASH>` —
  `fix: bound trace recorder retained metadata`；随后docs收尾。
