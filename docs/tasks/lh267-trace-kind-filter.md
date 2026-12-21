# LH-267 编程助手长程任务卡：slh_trace 只读时间线 --kind 筛选

> 状态：**已完成（2026-12-22）**。为 B 的只读 trace 回放补 `--kind` 时间线筛选：
> 只过滤显示的事件行，记录/摘要/边界覆盖全部加载记录，不改变文件、不重演、
> 不调用模型/网络。

## 1. 实现

- domain `renderTraceMetadataReplay(records,{summaryOnly,onlyKinds})`：
  - `onlyKinds` 非空 Set<TraceEventKind>；空 set/与 summaryOnly 组合抛
    ArgumentError；默认 null 输出/原有截断常量行为不变（旧回归）。
  - 摘要 counts/tokens/compression 继续覆盖所有全部加载记录（严格序列/边界
    校验不变）；写 `timeline_filter: kinds=... (summary counts still cover all N
    loaded records)`，按 enum index 排序；仅匹配事件进入原时间线循环与截断计数；
    无匹配写 `timeline_empty_filtered: true (0 matching of N loaded metadata
    records)`，不伪造空时间线。
  - 新增公开 `traceEventKindFromName`（六种 kind）。
- `slh_trace` CLI 解析 `--kind <k1,k2,...>`（仅一次、非空逗号项、未知kind报错64），
  与 `--summary-only`/`--json` 同用返回64；case-sensitive names；不读额外文件/
  不写文件；usage说明筛选只影响时间线显示。JSON/summary-only/默认输出未筛时保持。

## 2. 测试与限制

- domain `trace_replay_test.dart` +1：_sample8中筛选 modelUsage+toolFinished→
  records8摘要完整、timeline_filter、仅 indexes1,2,4,5、无modelRequest profile；
  sample.take(6)筛sessionClosed→timeline_empty_filtered 0 matching of6且摘要
  计数/tool_finished失败存在；summaryOnly+onlyKinds/empty set抛ArgumentError。
- app `trace_replay_cli_test.dart` +1：`--kind model_usage,tool_finished` CLI输出
  摘要records4、filter line、仅index1,3、无0/2/profile；zero match
  session_closed显示empty filtered且无事件行；unknown/empty/与summary-only/json
  同用/缺value均64 stdout空；源trace字节不变。
- 定向 domain8/8、app7/7通过；format/analyze无问题。限制：只有回放文本时间线
  筛选，不筛摘要/JSON、不提供GUI/非kind字段过滤/重演；仅Windows。

## 3. 验证与提交

- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture105
  文件0违规、`flutter analyze` 无问题、format203 文件0改；domain93、contracts2、
  adapters307、UI48、app74，总计 **524** 测试；Windows Release 成功（28.1s）。
- 本地提交（未 push/tag）：`464bdaa` —
  `feat: filter trace replay timeline by recorded event kind`；随后 docs 收尾提交。

## 4. 提交

（待 docs commit 后填入 hash。）
