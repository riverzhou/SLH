# LH-190 编程助手长程任务卡：TraceRecord 有界单行 JSON 元数据编解码

> 状态：**已完成（2026-12-21）**。纯 domain `encodeTraceRecordJsonLine`／
> `decodeTraceRecordJsonLine`，单行≤4KiB、重复顶层键拒绝、复用LH-189 Map codec；
> 仍无文件I/O、capture gate/sink、清理或回放。

## 1. 生产

- 同 `trace_record_codec.dart`：
  - `maxTraceRecordJsonBytes=4096`；
  - encode为无换行JSON文本；超过4KiB ArgumentError；
  - decode拒绝code units/UTF8 bytes>4096、实际CR/LF、非object/畸形/多值、
    unknown/raw字段；自定义顶层对象key扫描（处理转义/嵌套值）后对解码key去重，
    `\u`等价别名重复拒绝；通过后jsonDecode再复用严格Map decoder；错误不含原文；
  - 初版闭包返回Never流程分析/类型提升修正后通过。
- 无文件I/O/捕获/持久化/回放/新依赖/prompt/tool/UI；format159→160（新test
  文件），架构83不变。

## 2. 测试

- 新5 domain tests：六kind单行roundtrip；重复顶层key/转义别名；>4096/嵌入换行/
  多值/尾换行；空/数组/null/未知/raw prompt字段；大合法记录紧界+空白padding超界。
- domain72→**77**，总404→**409**，format160/arch83。

## 3. 成本/限制/回滚

- 纯内存小文本，无capture/文件/默认工具；不写workspace/日志，不宣称4KiB之外的
  多行JSONL文件或字节流解析、文件原子写/权限/清理、replay UI/实际事件接线。
- 回滚移除两API/扫描器/5 tests/docs恢复LH-189。

## 4. 验证/提交

- 挂载temp真实servers、manifest/trace gates未设：domain`+77`、contracts`+2`、
  adapters`01:34 +266`、UI`00:08 +38`、app`00:04 +26`、format160、架构83 0违规、
  analyze/Windows Release成功；日志未入库。
- 本地提交（未push/tag）：`<LH190_FEAT_HASH>` —
  `feat: add bounded trace metadata JSON line codec`；随后docs收尾。
