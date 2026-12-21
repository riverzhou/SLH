# LH-132 编程助手长程任务卡：工具返回的截图在 UI 工具结果中真实展示

> 状态：**已完成（2026-12-21）**。LH-119/128 已让 browser_interact screenshot
> 图像进入模型请求，但桌面 UI 的工具调用展开只显示文本。本轮通过 host-only
> `ToolOutput.structured` → `ModelToolCallFinished.images` → `ChatToolCall.images`
> 把已校验的工具图像显示在展开的工具结果中；不新增模型/提示/权限/存储。

## 1. 数据流/改动

1. **domain `ModelEvent`**（`slh_domain/lib/src/model/model_event.dart`）：
   `ModelToolCallFinished` 新增 `List<MessageImage> images = const []`（host-only
   validated raster images for UI display）；value equality/hashCode 包含图像
   mediaType/name/bytes content（`_sameImages`），toString 带 images 数量；
   const 默认空列表兼容旧构造/事件。
2. **gateway adapter**（`slh_adapters/lib/src/harness/harness_model_gateway.dart`）：
   `_SlhHarnessToolAdapter.call` 在 `SlhToolResult.images` 非空时设置
   `ToolOutput.structured = {'images':[{'media_type':image.mediaType,
   'bytes':image.bytes,'name':image.name}]}`；无图像时 null（保持旧）。
   vendor `ToolResultEvent.structured` host-facing、never sent to model/never
   truncated；model-facing `content` ImageBlock 原样继续（LH-128已验证）。
   `_toolResultImages(structured)` 防御读取：Map/images List≤maxImagesPerMessage、
   每项 media_type String/bytes List、`MessageImage.fromBytes` 校验/规范化，
   mediaType 不一致/畸形项忽略（best-effort host metadata，不影响模型流）。
   `ModelToolCallFinished.images` 由该 helper 填充。
3. **UI控制器**（`slh_ui/lib/src/chat/chat_controller.dart`）：
   `ChatToolCall` 新 `List<MessageImage> images=const[]`；copyWith 保持/可覆盖；
   `ModelToolCallFinished(:images)` 映射到对应 call.copyWith(images: images)。
4. **UI渲染**（`slh_ui/lib/src/workspace/conversation_message.dart`）：
   展开的 tool-content 在结果段后若有 images：显示「工具截图」、
   「工具实际返回 N 张图像」、Wrap `_EntryImage`（key
   `entry-image-tool-<entryId>-<callId>-<index>`；tooltip=image.name）；
   折叠时不可见；复用已有安全 Image.memory/errorBuilder/尺寸与主题 token。
   不把工具图像当作新的模型消息/不重新发送模型/不写盘（图像已在内存）。
5. R1+0：无 prompt/tool schema/依赖/权限/网络/存储变化；old events const/default
   兼容。

## 2. 测试

- domain `model_event_test.dart` 新
  `tool-call finished events compare host-only images by content`：相同字节/名
  事件 equal/hashCode 相同；不同字节 unequal；const 默认 images empty。domain
  新增1 test：48→49。
- adapters `harness_model_gateway_test.dart` 扩展：
  `_ImageReturningTool` 既有测试断言 ModelToolCallFinished.images 1、bytes同名；
  LH-128 真实 browser screenshot 测试断言 finished.images 1/bytes==artifact bytes/
  传 imageBytes。定向两项 passed。
- UI `chat_ui_test.dart` 新
  `renders validated tool-returned images in the expanded tool result`：
  ControllableGateway 发送→工具开始→展开→ModelToolCallFinished(images:[PNG])；
  key preview存在、文本「工具截图」「工具实际返回 1 张图像」、tooltip
  interact_test.png；折叠后 preview不存在；close/pumpAndSettle。新 UI test
  36→37。
- 定向 tests passed；新增2 tests：总数349→**351**（domain49/UI37）。
  format145、架构75不变。

## 3. 成本/风险/回滚

- R1+0；无额外 token/网络/存储/权限；structured 仅在内存中保留已验证图像引用
  bytes，不写盘；UI展开才构建 Image.memory；图像数量≤4（MessageImage限制）。
- structured host-facing 不经过模型/不截断；畸形/类型不符被忽略，不崩溃；
  policy truncated后续包装仍保留 structured（已有代码）。
- 回滚：移除 event images/ChatToolCall images/UI section/adapter structured/
  tests 恢复 LH-131；无迁移。

## 4. 交付结果/验证

- 生产：domain event images、gateway structured→event images、UI ChatToolCall/
  expanded preview。
- 测试：新 domain image equality、扩展 gateway generic+real screenshot assertions、
  新 UI widget preview/fold test。
- 全量：**351 测试**通过（domain49/contracts2/adapters238/UI37/app25）、
  format145、架构75文件0违规、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.163。
- 本地提交（未 push/tag）：`<LH132_FEAT_HASH>` —
  `feat: show tool-returned screenshots in expanded tool results`；随后
  `docs: close LH-132 screenshot UI display batch`。

## 5. 未验证与后续

- 无真实 Windows GUI 手工点验截图（widget test用真实PNG bytes）；不覆盖真实
  第三方工具图像、跨平台显示/DPI/滚动长列表视觉回归/图片悬浮放大/下载；
  未做真实模型视觉闭环/A/B；完整 CUA/工程深化待续。
