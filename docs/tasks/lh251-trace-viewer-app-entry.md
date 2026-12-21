# LH-251 编程助手长程任务卡：只读 Trace 查看器 app 接线

> 状态：**已完成（2026-12-21）**。按 LH-249/250 接入真实 app 组合根：UI 新增
> 可选 `traceMetadataLoaderProvider`（默认 null 时入口隐藏），app main 在两条
> 启动路径注入受限 loader；设置对话框显示“查看 Trace 元数据”按钮，显式输入
> 本地路径后只读加载摘要/已清洗时间线。无自动扫描、上传、写入、执行或恢复。

## 1. 实现

- `packages/slh_ui/lib/src/trace/trace_metadata_loader.dart`：定义
  `TraceMetadataViewData(summary, timelineText)`、`TraceMetadataLoader`
  typedef 与 `traceMetadataLoaderProvider`（默认 null，UI 不直接 IO）。
- `trace_viewer_dialog.dart` + public export：
  `SlhTraceViewerButton`（无 loader 时 SizedBox.shrink，有 loader 时 OutlinedButton
  key trace-viewer-button → SlhTraceViewerDialog）；
  Dialog 含本地路径 TextField（trace-viewer-path-field）、只读加载按钮、
  关闭按钮；空白路径本地报错不调用 loader；loader 异常只显示通用错误不回显
  异常文本/原文；成功显示 `TraceMetadataSummaryPanel` + timeline。
- `settings_dialog.dart`：仅在 loader provider 非 null 时显示 trace viewer
  入口（在标题/说明之后）；默认测试/嵌入无入口、现有设置交互不变。
- `apps/slh_app/lib/src/trace_viewer_loader.dart`：`loadLocalTraceMetadataView`
  使用 `readTraceMetadataFile`（bounded≤1MiB/≤2000条/严格 schema）→
  `summarizeTraceMetadata` + `renderTraceMetadataReplay`，只返回摘要/已清洗文本。
- `apps/slh_app/lib/main.dart`：两个 runApp ProviderScope 分支均 override
  `traceMetadataLoaderProvider` 为真实 loader；失败路径保持原 app 启动逻辑。
  无新依赖/权限/存储/prompt/schema/网络。

## 2. 测试与限制

- 新 UI `trace_viewer_dialog_test.dart` +3 widget tests：无 loader 隐藏；显式
  路径→loader→summary panel+纯文本时间线；空路径不调用 loader、loader
  FormatException 只显示通用错误且不回显 raw sentinel。
- 新 app `trace_viewer_loader_test.dart` +1 test：真实临时 trace JSONL 两条
  records（modelRequest+modelUsage providerReported11/4）经 app loader →
  recordCount2/modelRequest1/modelUsage1/tokens11/4/timeline含两kind；缺失文件
  throws FileSystemException。
- 定向 UI 文件5/5（含 LH-250 两 tests）、app loader+smoke 2/2；无新依赖/权限/
  存储；仅 widget tests，未做真实桌面交互式打开/截图走查（实际运行门只编过
  Windows Release）；路径需手动输入，未做 OS 文件选择器/拖放/最近文件；不写盘、
  不 rotation/加密/恢复；仅 Windows。

## 3. 验证与提交

- 定向：UI相关文件5/5通过，app loader+smoke 2/2通过；format/analyze修改文件
  无问题。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture99
  文件0违规、`flutter analyze` 无问题、format191 文件0改；domain89、contracts2、
  adapters303、UI43、app70，总计 **507** 测试；Windows Release 成功（32.6s）。
- 本地提交（未 push/tag）：`0155b48` —
  `feat: wire read-only trace viewer through the app loader`；随后 docs 收尾提交。
