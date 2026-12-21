# LH-250 编程助手长程任务卡：只读 TraceMetadataSummaryPanel 展示组件

> 状态：**已完成（2026-12-21）**。按 LH-249 设计实现 B 首切片：`slh_ui`
> 新增纯展示 `TraceMetadataSummaryPanel`，接收已校验 `TraceReplaySummary`
> 与可选 domain 已清洗 timeline 文本；无 IO/文件选择/自动写入。仅组件及
> widget tests，尚未接入 app 可见入口（下一片）。

## 1. 实现

- 新 `packages/slh_ui/lib/src/trace/trace_metadata_summary_panel.dart` 并从
  `slh_ui.dart` 导出：
  - 参数 required `TraceReplaySummary summary`，可选 `String? timelineText`；
  - 使用 `SlhColors`/主题 token：readonly/untrusted/partial 说明；
  - 显示 record/model_request/model_usage/tool_started/tool_finished ok/failed/
    compression_decision/session_closed 八项记录计数；provider_reported 与
    local_estimate tokens 分列；compression recorded before/after/retained/
    dropped；明确“仅已加载记录、非完整会话、非节省声明”；
  - timeline 非空时以等宽纯文本（Text，不解释 Markdown/HTML）放入有界高度
    可滚动容器；不可信标注。null/空不显示不伪造。
  - 无 `dart:io`、无路径/回调/网络/后台/存储/秘密；无新依赖。
- `slh_ui.dart` 导出该组件，作为可测试公共 presentation API；尚未在 app 或
  设置对话框挂载真实入口，下一片需 app composition-root 显式读文件并传数据。

## 2. 测试与限制

- 新 `packages/slh_ui/test/trace_metadata_summary_panel_test.dart` +2 widget
  tests：light+timeline 验证所有计数/token/压缩值、readonly 标签、timeline
  `<b>not markdown</b>` 作为纯文本；dark+无 timeline 验证不显示 timeline、
  有 readonly note、无异常。
- 定向 format/analyze无问题；两 widget tests 2/2通过。无新依赖/权限/存储/
  prompt/schema。仍无 app 可见入口/文件选择/rotation/加密/恢复；不支持在
  widget 内解析文件（由调用者传已校验数据）；仅 Windows。
- 回滚：移除新组件/导出/test/本卡即回 LH-249；无迁移。

## 3. 验证与提交

- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture96
  文件0违规、`flutter analyze` 无问题、format186 文件0改；domain89、contracts2、
  adapters303、UI40、app69，总计 **503** 测试；Windows Release 成功（40.2s）。
- 本地提交（未 push/tag）：`7263b5d` —
  `feat: add read-only trace metadata summary panel`；随后 docs 收尾提交。
