# LH-74 编程助手长程任务卡：多模态 UI、能力边界与交互补齐

> 状态：**已完成（2026-12-21）**。用户要求“彻底完善多模态的工作”。在 LH-73
> 已落地的图片领域/网关/CLI/工具链上，补齐桌面 composer 图片选择与预览、发送与
> 历史复用、用户气泡图像显示、模型视觉能力声明、跨平台选择器 fallback、交互式
> CLI 图片命令，并重新做全量验证。

## 1. 目标

1. **桌面 UI 完整闭环**：composer `composer-attach-image` 按钮调用 composition-root
   注入的 `chatImagePickerProvider`；待发图片缩略图与逐张移除；错误可见；
   图片可单独发送；发送后图片显示在用户气泡；下一轮请求仍携带此前 user 图片；
   图片-only 消息有合理的会话标题；图片 token 计入 UI prompt composition。
2. **能力边界**：`ModelProfile.supportsImages`（本地 Strata Qwen=true，云端默认
   false 不臆测）；`ChatConnection.visionEnabled` 由 profile/`SLH_VISION` 显式
   覆盖；只有 vision-enabled 连接才显示 attach 按钮；不存在按模型品牌猜测。
3. **原生与跨平台选择器**：app composition root 注入平台 picker；Windows 用
   win32 `GetOpenFileNameW`（多选、过滤器、`OFN_FILEMUSTEXIST` 等），多选目录+
   文件名解析；Linux `zenity`、macOS `osascript` 有界 fallback（本机未实测）；
   非支持平台明确错误；所有选中文件仍经 `loadMessageImages` 校验（≤4、≤16MiB、
   PNG/JPEG/WebP/GIF）。
4. **CLI 交互补齐**：`/image <path>` 附加给下一条消息（合计最多4），`/images`
   查看数量、`/clear-images` 清空；成功发送后清空待发图片；单 prompt `--image`
   不变。
5. **证据/收尾**：新增 UI/controller/picker 测试；全量门禁、真实 `/image`
   交互命令实测、文档/任务卡/commit；保留原有真实视觉13/13与工具循环证据。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-74.1 | UI composer/pending/发送/气泡/历史 | 图片-only发送、预览/移除/错误、下轮携带和显示 | **已完成** |
| LH-74.2 | vision 能力/模型档案/选择器注入 | profile/support flag/`SLH_VISION`；Win32 picker 解析测试 | **已完成** |
| LH-74.3 | CLI 交互 `/image` 等 | 真实本地 Qwen `/image` 命令成功；文档/用法 | **已完成** |
| LH-74.4 | 全量门禁/文档/提交 | 280测试、格式128、架构66；报告/quality/close | **已完成** |

## 3. 成本/风险/回滚

- R1：只在 vision-enabled 连接暴露 attach 按钮；图片 token 使用共享 1200/图粗估；
  UI 仅在内存保留图片（不写盘）；不新增依赖/provider；原生对话框仅在用户点击
  附件按钮时阻塞打开。
- 安全：picker 只返回校验后的 `MessageImage`；选择路径不发送给模型；图片内容
  仅作为多模态内容进入显式请求；错误/日志不回显凭据；Linux/macOS 调用系统已装
  工具且失败可见，不假装成功。
- 回滚：本功能提交可整体 revert；无图流程、默认无 picker/vision=false 的旧测试
  和旧 profile JSON（缺失 supportsImages 默认 false）兼容。

## 4. 明确不做 / 未验证

- 不做图片编辑/裁剪/旋转/压缩、剪贴板粘贴、拖放、历史持久化、图片选择历史或
  缩略图缓存；不改模型侧旋转 OCR 能力（仍为已知模型边界）。
- 未真实点击验证 Win32 原生文件对话框（仅编译、解析单元测试、widget 测试用
  fake picker）；macOS/Linux 选择器 fallback 未在本机实测；云端视觉未付费实测。

## 5. 交付结果

- **已落地**：`ConversationPane` composer 附件按钮（`composer-attach-image`）
  仅在 `connection.visionEnabled && picker != null` 时显示；待发图片缩略图
  （`composer-image-*`）、逐张移除（`composer-remove-image-*`）、错误提示
  `composer-image-error`、图片-only 发送与发送后清空；用户气泡
  `entry-image-*` 用 `Image.memory` 显示；`ChatController.send(text,{images})`
  把 `Message.images`/`ChatEntry.images` 保留进下一轮 prompt；图片-only 标题
  `图片消息（N）`；`ChatPromptComposition` 计入图片 1200 tokens（共享
  `MessageImage.estimatedTokens`）。
- **能力与入口**：`ModelProfile.supportsImages`（JSON 缺失默认 false；本地
  `qwen4-35b-a3b-ud-iq4_xs` 为 true；云端 profile 为 false 不臆测）；
  `ChatConnection.visionEnabled`；`SLH_VISION=1/0` 显式覆盖 profile 默认。
  `chatImagePickerProvider` 由 app `main.dart` 注入
  `pickChatImagesWithPlatformDialog`：Windows `GetOpenFileNameW` 多选+图片
  过滤+`OFN_FILEMUSTEXIST/OFN_EXPLORER` 等；Linux `zenity`/macOS `osascript`
  fallback；结果统一走 `loadMessageImages`。CLI 交互模式新增
  `/image <path>`/`/images`/`/clear-images`，成功发送后清空待发图片。
- **自动化门禁**：**280 测试通过**（domain43/contracts2/adapters183/UI29/
  app23）；格式 128、架构 66、analyze 无问题、Windows Release 构建成功。
  新增测试覆盖 controller 图片-only/历史复用/图片 token composition；widget
  fake picker attach→preview→send→bubble→followup、移除、非 vision 隐藏；
  profile `supportsImages`、`SLH_VISION` 覆盖、Win32 buffer 解析。
- **真实证据**：交互 CLI `stdin` 执行 `/images` → `/image
  .local/multimodal/ocr.png` → `/images` → prompt → `:quit`，本地 Qwen
  8.4s 正确返回 `SLH VISION 42`/`ERROR CODE: E_AUTH_409`/`port: 8080`；
  LH-73 的真实视觉严格13/13、`read_image`/`browser_screenshot` 工具循环保持
  有效，报告 `tool/quality_reports/2026-12-21-multimodal-local-qwen.json`。
- **限制/未验证**：Win32 原生文件对话框未人工点击（编译、buffer 解析单测、
  fake picker widget 测试已做）；macOS/Linux picker fallback 未在本机实测；
  云端视觉未付费实测；图片仍只存内存会话（不写盘）、无裁剪/压缩/旋转/剪贴板/
  拖放；旋转/极小文字边界仍为模型限制。
- **本地提交（未 push/tag）**：`6e3014e` — `feat: complete multimodal UI and
  capability gating`；本卡收尾文档另见随后 `docs: close LH-74 ...` 提交。
