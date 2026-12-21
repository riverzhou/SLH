# LH-227 编程助手长程任务卡：slh_trace --summary-only 只读摘要

> 状态：**已完成（2026-12-21）**。`slh_trace` 新增 `--summary-only`：省略
> 事件时间线但仍读取/校验全部 trace 与边界，并输出覆盖所有已加载记录的同一份
> records/counts/tokens/compression 摘要；纯 domain 渲染与 CLI 均由真实测试覆盖。

## 1. 目标与设计

- `packages/slh_domain/lib/src/trace/trace_replay.dart`：
  `renderTraceMetadataReplay(records, {bool summaryOnly = false})`。默认
  summaryOnly=false 时文本/时间线/截断行为逐字不变；true 时仍走同一
  `_checkedTraceSequence`（≤2000/strictly increasing）与
  `summarizeTraceMetadata`（全部记录 counts/按 tokenSource 分列 sums/compression），
  在原有 header/records/counts/tokens/compression 行后输出
  `timeline_omitted: true (summary-only output; summary counts cover all loaded records)`，
  不输出 `timeline:`/timeline 记录/`timeline_empty`/截断行；不重放/不执行/不联网。
- `apps/slh_app/lib/src/trace_replay_cli.dart`：usage 改为
  `[--summary-only] <local-trace-file>` 并说明仍校验全部输入/摘要覆盖全部记录。
  parser 可接受 `--summary-only` 在路径前/后（重复出现幂等 true）；非 flag 路径
  必须恰好1个、不能为空/以 `-` 开头，否则退出64；`--help`/`-h` 仍只在单独参数
  时退出0。正常调用读取显式文件（原 ≤1MiB/≤2000/UTF8 校验）后传递
  summaryOnly；坏格式65、不可读66、stdout/stderr/不泄露原文不变。无模型/网络/
  工具/写入/会话恢复。
- 原非 summaryOnly 回放/退出码/帮助语义兼容；无新依赖/权限/存储/schema/prompt。

## 2. 测试与证据

- domain `trace_replay_test.dart` +1：`_sample()` 8 records summaryOnly=true →
  `records: 8`、counts model_request1/model_usage2/tool_started1/tool_ok1/
  tool_failed1/compression1/session_closed1、provider11/4、local7/3、
  compression before100/after60/retained3/dropped2、`timeline_omitted: true`、
  无 `timeline:`/`[0] `、长度<200000。domain87→**88**。
- app `trace_replay_cli_test.dart` +1：真实临时 trace 文件（4 records）经
  `--summary-only` 在路径前/后两种参数顺序都退出0/err空；输出含 records4/
  model_usage1/tool_ok1/tokens provider11/4/timeline_omitted、无 timeline: 或
  `[1] timestamp=`；源文件 bytes/mtime 与目录条目不变；另写坏 trace 带
  RAW_SECRET_SENTINEL 时 `--summary-only` exit65、stdout空、stderr rejected 且
  不含 sentinel。app61→**62**。
- format182/arch94 不变；总488→**490**。

## 3. 成本、限制、回滚

- 成本：纯可选渲染参数/CLI flag，无 I/O 增量（summaryOnly 仍完整读取并校验
  原文件），无新依赖/网络/工具/权限/后台/文件写入；时间线省去只是输出差异，
  不宣称降低读取/校验成本。
- 限制：不是 JSON/API、不能筛选/重演/恢复；重复 flag 幂等接受；路径必须以
  普通位置参数提供；仅 Windows 实测。
- 回滚：移除 summaryOnly 分支/flag/parser 接线/测试/文档即回 LH-226；无迁移。

## 4. 验证与提交

- 定向：修改文件 `dart format`/`dart analyze` 无问题；domain trace replay 6/6、
  app trace replay CLI 5/5 通过。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture94
  文件0违规、`flutter analyze` 无问题、format182 文件0改；domain88、contracts2、
  adapters300、UI38、app62，总计 **490** 测试；Windows Release 成功（25.8s）。
- 本地提交（未 push/tag）：`3dffcf0` —
  `feat: add summary-only read-only trace replay option`；随后 docs 收尾提交。
