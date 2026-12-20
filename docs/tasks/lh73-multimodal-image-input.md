# LH-73 编程助手长程任务卡：多模态截图输入与本地视觉实测

> 状态：**已完成（2026-12-21）**。用户直接要求 Harness 支持多模态，特别是编程
> 调试时查看程序截图，并用本地 Strata Qwen4-35 全面测试图像识别。本卡在 LH-72
> 干净基线上增加用户图片输入、CLI `--image`、`read_image` 与
> `browser_screenshot` 图像工具结果。

## 1. 目标与安全边界

1. **领域与网关**：`MessageImage`（PNG/JPEG/WebP/GIF 魔数识别、不可变 bytes、
   ≤16 MiB、每消息≤4、仅 user 消息）；`Message.images` 纳入值相等；本地 token
   估计每图固定 1200（显式粗估，不是 provider 精确计费）。
2. **真实传输**：`HarnessModelGateway` 把用户图片转成 provider-neutral
   `ImageBlock`；工具结果的图片也进入下一轮 tool-result（vendor 原生支持）；
   `HarnessContextManager` 转换/压实时保留图片；OpenAI Responses `input_image`
   data URL、Anthropic `image` base64 block 用 HTTP 级 wire 测试锁定。
3. **调试入口**：只读 `read_image`（workspace containment/symlink 防护、≤16 MiB、
   无 OCR、不写）；`browser_screenshot` 成功结果自动附带 PNG 作为模型图像内容；
   CLI `--image <path>` 可重复（仅单 prompt 模式，最多4、PNG/JPEG/WebP/GIF、每张
   ≤16 MiB）。
4. **全面实测**：用真实本地 Strata `qwen4-35b-a3b-ud-iq4_xs` 跑 15 个确定性
   截图用例：OCR、形状/颜色/位置、计数、英文/中文 UI 错误、代码 bug、终端错误、
   柱状图、双图 before/after、PNG/JPEG/WebP/GIF、空白、小字与旋转边界；另测
   `read_image` 与 `browser_screenshot` 的真实模型工具循环。
5. 只读/写文件边界不变；不提交真实 endpoint/key、不新增 provider/依赖/ADR/
   常驻 prompt；UI composer 图片选择不在本切片。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-73.1 | MessageImage/Message/estimator | 值对象/限制/魔数/1200 粗估；domain+estimator 测试 | **已完成** |
| LH-73.2 | Gateway/context/provider 图片传导 | 用户图与工具图进入请求；OpenAI/Anthropic wire 测试；压缩保留 | **已完成** |
| LH-73.3 | read_image/browser_screenshot/CLI | 只读工具、图片工具结果、重复 --image、错误输入 | **已完成** |
| LH-73.4 | 真实 Qwen 图像识别与工具循环 | 13/13 strict 通过；工具循环真实成功；边界与限制记录 | **已完成** |
| LH-73.5 | 全量门禁/文档/提交 | 274 测试、格式125、架构64、analyze/Windows Release；文档/报告/close | **已完成** |

## 3. 成本/风险/回滚

- R1：用户图片/工具图给模型真正的视觉输入；本地估算每图 1200 tokens，供应商
  实际计费未知，不声称精确；`browser_screenshot` 自动附一张图会增加每次截图
  后续请求的 image tokens；`read_image` 增加一个只读工具描述。
- 安全：图片仅由操作者显式 `--image` 或 workspace 内只读文件/浏览器截图提供；
  路径 containment、16 MiB/4 张边界；不把 key/真实 endpoint 写入报告/日志；
  provider 拿到的图片是原始用户/截图数据，工具文本仍标明截图是 untrusted。
- 回滚：revert 本功能 commit；旧文本消息、无图工具结果、无 `--image` 的 CLI 和
  provider 默认行为保持兼容。

## 4. 明确不做 / 未验证

- 不做桌面聊天 composer 的图片选择/预览、剪贴板图像、云端模型视觉质量评估、
  多图以外视频/音频、PDF/文档视觉、OCR 文字提取工具、动画 GIF 多帧、旋转/超小
  低对比图的专用预处理；不改 provider 路由、不新增依赖/存储。
- 只实测 Windows + 本地 Strata Qwen；OpenAI/Anthropic 仅 mock HTTP wire 测试，
  未真实付费调用或验证其服务端视觉质量。

## 5. 交付结果

- **已落地**：domain `MessageImage`（PNG/JPEG/WebP/GIF 魔数、Uint8List 不可变
  view、≤16 MiB、每消息≤4）与 `Message.images` 值相等；token 估计每图 +1200
  粗估；`HarnessModelGateway` user 图→ImageBlock、工具结果图→ToolResultBlock；
  `HarnessContextManager` 转换/压缩保留图片；OpenAI Responses `input_image`
  data URL、Anthropic base64 image block wire 测试；只读 `read_image` 工具；
  三处 `browser_screenshot` 成功结果自动附 PNG；`cli_image_loader.dart` +
  CLI `--image`（可重复、仅单 prompt、错误路径清晰）。
- **自动化证据**：**274 测试通过**（domain43/contracts2/adapters183/UI26/app20；
  此前基线258）；格式125、架构64、analyze 无问题、Windows Release 构建成功。
  新增测试覆盖 Magic/immutability/limits、Message 值相等与非 user 拒绝、1200
  token 粗估、用户图/工具图 ImageBlock、compaction 图片保留、OpenAI/Anthropic
  wire、read_image 成功/错误/越界、CLI loader 成功/缺失/非图/超过4张/超16 MiB。
  首轮全量出现既有 `test_failure_parser_test` flaky-retry 单测瞬时失败；隔离重跑
  通过，随后全量274测试通过（如实记录，不掩盖）。
- **真实本地认证模型**：本地 Strata `qwen4-35b-a3b-ud-iq4_xs`（endpoint/key
  脱敏，未写入报告）。15个确定性截图用例：严格13/13通过（约7.57–16.47s/例，
  合计137.22s）；探索性小字通过、90°旋转失败（384-token无最终文本；放宽到1200
  返回错误的 `Roshan Hashemi`）。`read_image` 真实工具循环26.7s成功读出
  `Save failed`/`database is locked`/`Retry`；`browser_screenshot` 真实本地
  HTTP页工具循环39.5s成功读出 `SLH Debug Demo`/`payment declined (code 402)`/
  `Retry payment`。脱敏报告
  `tool/quality_reports/2026-12-21-multimodal-local-qwen.json`。
- **限制/未验证**：仅 Windows + 本地 Qwen 实测；云端 DeepSeek/真实 Anthropic
  视觉只做 mock wire 未付费实测；旋转/极低对比/小字非通用 OCR 保证；动画 GIF
  多帧未测；桌面 composer 图片选择/预览未实现（CLI 与工具链已实现）；1200
  token/图只是粗估；不导出 OCR 文本、不改 workspace/权限边界。
- **本地提交（未 push/tag）**：`43b2412` — `feat: add multimodal image input for
  screenshots`；本卡/报告收尾文档另见随后 `docs: close LH-73 ...` 提交。
