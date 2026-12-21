# LH-268 编程助手长程任务卡：只读 trace UI 接入 --kind 等价筛选

> 状态：**已完成（2026-12-22，仅 UI 接线）**。把 LH-267 的 `onlyKinds` domain
> 筛选接到只读 Trace 查看器：loader typedef 增加可选 `onlyKinds`，对话框提供
> 六个事件类型 FilterChip，app 组合根 loader 传给 `renderTraceMetadataReplay`；
> 仍无 IO in UI/写盘/重演/执行，摘要仍覆盖全部加载记录。

## 1. 实现

- `trace_metadata_loader.dart`：`TraceMetadataLoader(String path,{Set<TraceEventKind>?
  onlyKinds})`；`trace_viewer_dialog.dart` State `_onlyKinds` Set，读取时传 unmodifiable
  非空集合或 null；在路径字段下显示六种 FilterChip（key
  `trace-filter-model_request` 等；`trace-filter-model_usage`…），可多选/取消，
  改变筛选清空旧结果等待再次只读加载；描述明确筛选只影响时间线，摘要始终覆盖
  全部加载记录。无默认筛选=原行为。
- `apps/slh_app/lib/src/trace_viewer_loader.dart` 新可选 onlyKinds，原样传
  `renderTraceMetadataReplay`；仍 bounded reader 校验全部记录；无新依赖/权限/
  存储/执行。

## 2. 测试与限制

- 扩 `trace_viewer_dialog_test.dart` 成功用例（无新计数）：fake loader 捕获
  onlyKinds，点击 `trace-filter-model_usage`后加载收到 `{modelUsage}`，窄屏仍无
  异常；error 用例签名适配。
- 扩 `settings_ui_test` trace loader 签名；扩 `trace_viewer_loader_test` 真 trace
  `onlyKinds:{modelUsage}`：summary recordCount仍2、timeline含filter line和
  model_usage事件，timeline不含model_request的`profile=profile-for-test`行（摘要
  counts的model_request仍保留）。
- 定向 UI相关6/6、app loader+smoke2/2通过；format/analyze无问题。限制：只筛选
  当前只读视图时间线，不筛JSON/摘要/GUI之外；无真实桌面截图/TTY；仅Windows。

## 3. 验证与提交

- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture105
  文件0违规、`flutter analyze` 无问题、format203 文件0改；domain93、contracts2、
  adapters307、UI48、app74，总计 **524** 测试；Windows Release 成功（29.5s）。
- 本地提交（未 push/tag）：`7d4c281` —
  `feat: filter trace viewer timeline by event kind`；随后 docs 收尾提交。

## 4. 提交

（待 docs commit 后填入 hash。）
