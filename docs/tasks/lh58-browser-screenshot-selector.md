# LH-58 编程助手长程任务卡：browser_screenshot selector 元素截图

> 状态：**已完成（2026-12-20）**。承接 LH-54 的 CDP 截图；用户授权长程目标
> 自动排期。本卡为只读 `browser_screenshot` 增可选 `selector`，通过 CDP
> querySelector + bounding rect 捕获单个页面元素；不点击/不输入/不写 workspace。

## 1. 目标

1. `browser_screenshot` schema 增 `selector` string；description 更新（576 字符）
   说明 selector CDP bounding box 与 full_page 互斥；maxOutput 4000 不变。
2. `_browserScreenshot` 先校验 selector：非空 trim≤200、无 NUL；与 full_page
   同 true 时 error `cannot be combined`；否则走 `_browserElementScreenshot`：
   `_launchHeadlessBrowser` CDP、Page.loadEventFired 15s 超时、250ms settle、
   `Runtime.evaluate` 用 jsonEncode(selector) 做 querySelector + rect +
   scroll offset；无匹配/零面积 error；每轴 >16384px error；clip 捕获 PNG、
   base64 写 OS temp、PNG/16MiB 校验；输出 header/selector/path/bytes/实际宽高/
   sha256；失败清理 browser/profile/artifact；不输入/不改 workspace。
3. **证据/收尾**：扩展现有真实 screenshot 测试页加 `#box` 300x120；selector
   `#box` 输出 selector/宽300/高120、bytes/hash/PNG/workspace empty；缺失 selector
   error；selector+full_page error；旧 viewport/full_page 断言保持；全量门禁/
   文档/本地 commit。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-58.1 | schema + CDP element screenshot | selector 校验/互斥；rect/clip/上限/成功输出/失败清理 | **已完成** |
| LH-58.2 | 真实元素截图测试 | `#box` 300x120 PNG、selector/bytes/hash、missing/conflict error | **已完成** |
| LH-58.3 | 全量门禁/文档 | 245 测试不变、格式120、架构62、analyze/Windows Release；文档更新 | **已完成** |
| LH-58.4 | 提交收尾 | feature + close docs commit、干净树 | **已完成** |

## 3. 明确不做

- 不点击/不输入/不执行页面自定义脚本；只 querySelector 第一个匹配元素；
  不处理 shadow DOM iframe/伪元素；不做滚动/多元素/截图视觉回归/OCR；
  不新增依赖/ADR/常驻 prompt。

## 4. 成本/风险/回滚

- R1：description 477→576 字符（+99）并复用可选 selector 参数；为 UI 任务提供
  局部元素视觉证据；无新依赖/常驻 prompt。
- 风险：selector 由模型提供但仅 jsonEncoded 到只读 querySelector；无匹配/零面积/
  超大/超时均 error 且不保留 artifact；元素大图可能含敏感视觉内容（显式 URL+
  观察模式+OS temp）；依赖 Chrome/Edge CDP；Windows 实测；回滚 revert commit。

## 5. 交付结果

- **已落地**：`browser_screenshot` schema 增可选 `selector` string，description
  477→576 字符；`_browserScreenshot` 校验 selector 非空 trim≤200/无 NUL、与
  full_page 同时 true error `cannot be combined`；否则走
  `_browserElementScreenshot`：`_launchHeadlessBrowser` CDP、Page.loadEventFired
  15s、250ms settle、`Runtime.evaluate` 用 jsonEncode(selector) 做
  querySelector+getBoundingClientRect+scroll offset；无匹配/零面积 error；
  每轴>16384px error；clip 捕获 PNG/base64 写 OS temp、PNG signature/16MiB
  校验；输出 `Observed element screenshot ... (selector: "#box") via headless
  browser (read-only).` + path/bytes/实际宽高/sha256；失败清理 browser/profile/
  artifact；不输入/不改 workspace/无新依赖。
- **证据**：扩展现有 `observation_tools_test.dart` 截图测试（测试数仍**245**：
  domain38/contracts2/adapters161/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：本地 HTTP 页加
  `<div id="box" style="width:300px;height:120px;background:#dc2626">`；selector
  '#box' → isError=false、header `Observed element screenshot of`/`selector:
  "#box"`、`width: 300`、`height: 120`、bytes/sha256 与 PNG 文件一致、路径不在
  workspace、workspace empty；selector '#missing' → `No element matched selector`
  error；selector+full_page → `cannot be combined` error；旧 viewport/full_page
  640x480 & ≥1600 PNG 断言保持通过。
- **限制/未验证**：只取 querySelector 首个匹配元素；不处理 shadow DOM/iframe/
  伪元素/多元素；不点击/输入/页面自定义脚本；不做 OCR/视觉回归；每轴>16384px/
  产物>16MiB error；依赖 CDP 与 Chrome/Edge；只 Windows 实测。
- **本地提交（未 push/tag）**：`8816d12` — `feat: add selector screenshot
  capture`；本卡收尾文档另见随后 `docs: close LH-58 ...` 提交。
