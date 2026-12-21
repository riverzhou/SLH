# LH-198 编程助手长程任务卡：只读 trace 元数据回放摘要与 CLI

> 状态：**已完成（2026-12-21）**。把 ADR 0013 的只读回放第一切片做成可运行入口：
> 纯 domain 元数据摘要/时间线渲染 + 独立 `slh_trace.dart` 只读 CLI。不是会话恢复、
> 工具重演、模型调用或 UI 回放。

## 1. 目标与范围

- 新 `packages/slh_domain/lib/src/trace/trace_replay.dart`（domain export）：
  - `TraceReplaySummary` / `summarizeTraceMetadata` 只统计实际加载的元数据：
    kind 计数、工具成功/失败计数、按 `providerReported`/`localEstimate` 分开的
    recorded token sums、compression before/after/message counts；
  - `renderTraceMetadataReplay` 输出受控 ASCII 明文摘要与逐条时间线。空 trace 明确
    显示 `timeline_empty`；“partial traces are not complete sessions”常驻提示；
    缺失时间/时长显示 `unknown`，不伪造零或推理；
  - 输入仍守 ≤2000 条与严格递增 index 边界；输出 ≤200000 字符，超限仅在记录边界
    截断并显示 `timeline_truncated: true shown=… total=… omitted=…`，摘要计数仍覆盖
    全部已加载记录。
- 新 `apps/slh_app/lib/src/trace_replay_cli.dart` + `bin/slh_trace.dart`：
  - `dart run apps/slh_app/bin/slh_trace.dart <local-trace-file>`；
  - 只调用显式路径的 `readTraceMetadataFile`，然后 domain renderer；不创建模型
    gateway、工具、workspace、连接或任何写文件路径；
  - 退出码 0 成功/帮助、64 用法、65 文件内容/边界拒绝、66 不可读或不存在；
  - 错误文本只用固定前缀 + 解码错误，不回显 trace 原文；`--help` 不触碰文件。
- 非目标：不执行 trace 中任何名称/路径/URL，不展示 reasoning、prompt、工具参数/
  结果、图片或错误原文，不生成隐藏推理，不做 UI、加密、签名、rotation、会话恢复
  或默认采集；不新增依赖/prompt/tool schema。

## 2. 成本、安全与回滚

- 默认 app/agent 行为零改动：不经 CLI 显式调用就没有读取/渲染；不默认写入或上传。
- 阅读上限复用 reader（普通本地文件、≤1 MiB、≤2000 记录）；输出与内存有界；不写
  workspace/temp、不改变输入文件；trace 始终按 untrusted 数据呈现。
- 回滚删除 `trace_replay.dart`/CLI 两文件与测试/文档 export 即可恢复 LH-197；无
  依赖/存储/权限迁移。

## 3. 测试

- 新 domain `test/trace/trace_replay_test.dart` 5 tests：跨 kind 摘要与来源分桶；
  受控明文时间线/unknown 字段；空 trace 诚实提示；超 2000/非递增拒绝；2000 条
  大输出截断且摘要仍覆盖全部记录。
- 新 app `test/trace_replay_cli_test.dart` 4 tests：真实临时 trace 导出→CLI 读取
  输出且文件字节/mtime/目录条目不变；坏 trace 退出 65 且不回显 sentinel/HTML；
  帮助与非法参数退出码无 I/O；缺失/目录分别 66/65 且无残留。

## 4. 验证与提交

- 定向：新 domain 5/5、新 app 4/4；修改文件 `dart analyze` 无问题。真实 CLI 以
  临时 5 条 metadata trace 运行，退出 0 并输出 summary/provider_reported 11+4/
  时间线；运行前后 sha256 相同。坏输入临时文件退出 65，输出无 sentinel/`<script>`，
  文件未改。
- 全量（默认 env，未设 SLH_* gates/server 路径）：`dart run tool/check_architecture.dart`
  89 文件 0 违规；`flutter analyze` 无问题；格式 174 文件 0 改；domain 87、contracts 2、
  adapters 280、UI 38、app 36，总计 **443** 测试通过；Windows Release 构建成功。
- 首次整批 adapters 出现 2 个真实工具测试偶发时序失败（30s test timeout 后 Windows
  临时目录占用、gopls 20s timeout）；逐项复跑约 3s/8s 通过，随后 adapters 单独完整
  复跑 02:35 全部 280 通过。没有改/跳过/放宽测试；失败原文与限制见 quality §4.289。
- 本地提交（未 push/tag）：`fd69475` —
  `feat: add read-only trace metadata replay CLI`；随后 docs 收尾提交。
