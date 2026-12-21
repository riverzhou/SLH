# LH-189 编程助手长程任务卡：ADR 0013 元数据 TraceRecord JSON-compatible Map codec

> 状态：**已完成（2026-12-21）**。纯 domain map↔record 编解码与严格 kind-specific
> schema；不是 JSONL 文件格式、capture sink 或回放。

## 1. 生产

- 新 `packages/slh_domain/lib/src/trace/trace_record_codec.dart` 并domain导出：
  - `traceRecordToJsonMap(TraceRecord)`：version条目标识、snake_case kind/token
    source、仅非null有界元数据字段、UTC timestamp ISO8601；无raw字段。
  - `decodeTraceRecordMap(Map<String,Object?>)`：拒绝未知字段/version/kind；按
    kind严格allowed字段，缺失必需profile/token source/success/压缩计数等拒绝；
    bool/int/string/timestamp类型检查、canonical Z UTC timestamp、重整/构造不变量
    校验；返回既有不可变TraceRecord factories；错误不回显原值。
- 无IO/JSON文本decode/capture/sink/replay/依赖/prompt/tool；format157→159（新增
  2文件）、架构82→83文件0违规。

## 2. 测试

- 新5 domain tests：六种kind JSON-compatible roundtrip；只编码doc字段；未知/
  错误version/kind/cross-kind字段拒绝；缺token_source/success/压缩字段/unknown
  source拒绝；bool index/non-UTC offset/bad timestamp/id/bool success类型拒绝。
- 初版success变量promotion编译类型修正；timestamp +08:00被指出是等instant但非
  规范Z，收紧raw必须endsWith Z后通过。domain67→**72**，total399→**404**。

## 3. 成本/限制/回滚

- 纯内存map对象/不可变record，无capture gate/文件/记录数或4KiB序列化上限执行器。
- 未实现JSONL字节/重复键解析（Map已丢重复信息）、文件sink/原子写/权限/清理、
  只读replay UI、真实event接线、加密/签名；不把map codec称JSONL trace/replay。
- 回滚删除codec/export/test/docs恢复LH-188。

## 4. 验证/提交

- 挂载temp真实servers、manifest/trace gates未设：domain`+72`、contracts`+2`、
  adapters`00:53 +266`、UI`00:04 +38`、app`00:02 +26`、format159、架构83 0违规、
  analyze/Windows Release成功；日志未入库。
- 本地提交（未push/tag）：`<LH189_FEAT_HASH>` —
  `feat: add trace record metadata map codec`；随后docs收尾。
