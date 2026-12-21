# LH-229 编程助手长程任务卡：slh_trace --json 聚合摘要

> 状态：**已完成（2026-12-21）**。只读 `slh_trace` 新增 `--json`：输出固定
> `slh.trace.metadata_summary.v1`、`scope=loaded_records` 的聚合 JSON（records/
> counts/按 tokenSource 分列的 sums/compression），不输出时间线或任何记录字段；
> 沿用完整读取、校验与退出码，不执行/不写/不联网。

## 1. 目标与设计

- domain `TraceReplaySummary.toJson()`（纯 Dart，无I/O）：
  ```
  schema: slh.trace.metadata_summary.v1
  scope: loaded_records
  record_count: int
  counts: model_request/model_usage/tool_started/tool_finished_ok/
          tool_finished_failed/compression_decision/session_closed
  tokens: provider_reported{input,output}, local_estimate{input,output}
  compression: before_tokens/after_tokens/retained_messages/dropped_messages
  ```
  仅整数/固定字符串/嵌套字段；不包含 timestamp、profileId、promptProfileId、
  toolName、文本、error、原始记录。缺失的 recorded 值不编造，token sources 分开。
  `renderTraceMetadataSummaryJson(records)` 走 `summarizeTraceMetadata` 同一
  `_checkedTraceSequence`（≤2000/strictly increasing）并输出单行 `jsonEncode`+`\n`。
  文档声明 partial traces 不是完整会话，scope 固定 loaded_records。
- `apps/slh_app/lib/src/trace_replay_cli.dart`：usage 增加 `--json`；parser 将
  `--json` 独立 flag；与 `--summary-only` 同用时 JSON 优先（两者仍幂等）；恰好
  1 个非 flag 路径否则64；正常先 `readTraceMetadataFile` 完整原校验后输出 JSON；
  坏格式65、缺失66、错误不回显原文；`--version` 单参数仍0；不读模型/密钥/
  网络/不写文件/不执行回放/不恢复会话。
- 无新依赖/权限/存储/schema 迁移/prompt；原文本回放与 `--summary-only` 默认
  输出不变。

## 2. 测试与证据

- domain `trace_replay_test.dart` +1（domain88→**89**）：
  `renderTraceMetadataSummaryJson(_sample())` 解码后 strict map：
  schema/scope/record_count8、counts model_request1/model_usage2/tool_started1/
  ok1/failed1/compression1/session_closed1、tokens provider11/4 local7/3、
  compression100/60/3/2；输出不含 cloud-profile/read_file/timestamp/timeline，
  末尾换行。
- app `trace_replay_cli_test.dart` +1（app65→**66**）：真实临时4记录 trace，
  `--json <path>` 与 `--summary-only <path> --json` 两顺序都 exit0/err空、
  endsWith换行、无 timeline/loopback-profile/code_workspace.v11/read_file；
  jsonDecode schema/scope/record_count4/counts/tokens provider11/4 local0/0；
  源文件 bytes/mtime 不变；另坏 trace 带 RAW_SECRET_SENTINEL `--json` exit65、
  stdout空、stderr rejected 且不含 sentinel。
- 定向：修改文件 `dart format`/`dart analyze` 无问题；domain测试7/7、app测试
  6/6 通过。总493→**495**；format184/arch95 不变。

## 3. 成本、限制、回滚

- 成本：纯聚合 map/序列化，无额外 I/O/网络/依赖/后台；只读固定文件，无写入。
- 限制：JSON仅摘要（非逐记录/非 full replay/无 filter/无历史恢复）；scope
  loaded_records 不代表完整会话；重复 flag 幂等；错误仍为文本stderr而非JSON；
  仅 Windows 实测。
- 回滚：移除 toJson/json renderer/--json接线/测试/文档即回 LH-228；无依赖/
  schema/存储迁移。

## 4. 验证与提交

- 定向：修改文件 `dart format`/`dart analyze` 无问题；domain trace replay 7/7、
  app trace replay CLI 6/6 通过。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture95
  文件0违规、`flutter analyze` 无问题、format184 文件0改；domain89、contracts2、
  adapters300、UI38、app66，总计 **495** 测试；Windows Release 成功（29.8s）。
- 本地提交（未 push/tag）：`12afbf6` —
  `feat: add aggregate JSON trace summary output`；随后 docs 收尾提交。
