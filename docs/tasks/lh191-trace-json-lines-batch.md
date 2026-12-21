# LH-191 编程助手长程任务卡：有界单调 Trace JSON 行批次解码

> 状态：**已完成（2026-12-21）**。纯 domain `decodeTraceRecordJsonLines`，最多
> 2000记录/1MiB/每条≤4KiB，index严格递增，错误带行号不回显输入；仍无文件I/O、
> capture gate/sink/replay/UI。

## 1. 生产

- 同 trace_record_codec.dart：
  - `maxTraceRecordCount=2000`、`maxTraceRecordTotalBytes=1048576`；
  - `decodeTraceRecordJsonLines(Iterable<String>)`：逐行检查计数/UTF8累计字节，
    复用严格单行decoder；index必须严格递增；返回不可变List；坏行FormatException
    仅含行号与安全reason，不含原文/原record内容；空batch合法；提前超限拒绝。
- 纯内存、无IO/文件sink/replay/新依赖/提示/工具；format160→161（新test文件），
  架构83不变。

## 2. 测试

- 新5 domain tests：empty+4记录monotonic roundtrip；重复/倒退index拒绝；2001条
  超count而2000接受；260条各padding至4090 bytes总>1MiB拒绝；畸形/空/raw字段
  错误行号且不回显sentinel。
- domain77→**82**，总409→**414**，format161/arch83。

## 3. 成本/限制/回滚

- 纯domain batch校验，无默认模型/工具/prompt；未实现从流式文件按行读取而不全加载、
  文件原子写/权限/清理、capture门、replayed UI或真实模型event接线；不能把batch
  decoder称持久化trace/replay。
- 回滚删除两const/API/5 tests/docs恢复LH-190。

## 4. 验证/提交

- 挂载temp真实servers、manifest/trace gates未设：domain`+82`、contracts`+2`、
  adapters`01:35 +266`、UI`00:06 +38`、app`00:07 +26`、format161、架构83 0违规、
  analyze/Windows Release成功；日志未入库。
- 本地提交（未push/tag）：`<LH191_FEAT_HASH>` —
  `feat: add bounded monotonic trace JSON lines decoder`；随后docs收尾。
