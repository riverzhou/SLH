# LH-54 编程助手长程任务卡：browser_screenshot full_page

> 状态：**已完成（2026-12-20）**。承接 LH-47 的只读浏览器 PNG artifact；
> 用户授权长程目标自动排期。本卡为 `browser_screenshot` 增加可选
> `full_page:true`，通过 CDP 捕获完整可滚动页面高度（在所选宽度内），仍只读。

## 1. 目标

1. `browser_screenshot` schema 增 `full_page` bool；description 更新（约477
   字符）说明 full_page 语义/16384px 上限；maxOutput/16000 安全设置不变。
2. `_browserScreenshot` 在 `full_page==true` 时走
   `_browserFullPageScreenshot`：`_launchHeadlessBrowser` + CDP
   `Page.enable`/`Emulation.setDeviceMetricsOverride`/`Page.navigate`（load 事件
   15s 超时）/短暂 settle/`Page.getLayoutMetrics` 取 cssContentSize.height/
   `Page.captureScreenshot`（PNG、fromSurface、captureBeyondViewport、clip
   width x height，height≥viewport）；>16384px error；base64 解码写
   OS temp full PNG；校验 PNG/16MiB；成功返回 path/bytes/width/height/
   sha256/`full_page: true`；失败清理 artifact/browser/profile。
3. **证据/收尾**：扩展现有真实 browser_screenshot 测试页面为
   min-height:1600px；验证 viewport 仍 640x480、full_page 真实 PNG >=1600px、
   width/bytes/hash/路径/workspace empty；旧观察测试保持；全量门禁/文档/commit。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-54.1 | full_page schema + CDP 实现 | 高度读取/clip/上限/成功输出/失败清理；无输入/不改 workspace | **已完成** |
| LH-54.2 | 真实全页截图测试 | 本地长页 full_page PNG height≥1600、width640、hash/bytes/PNG signature | **已完成** |
| LH-54.3 | 全量门禁/文档 | 244 测试不变、格式120、架构62、analyze/Windows Release；文档更新 | **已完成** |
| LH-54.4 | 提交收尾 | feature + close docs commit、干净树 | **已完成** |

## 3. 明确不做

- 不横向扩展宽度/不处理横向 overflow；不支持 >16384px 高度/超过16MiB 的产物；
  不做视觉回归/pixel diff/OCR/元素选择/点击输入；不新增依赖/ADR/常驻 prompt。
- 不改变 viewport 路径（Chrome CLI）行为；不改变 URL/权限/只读边界。

## 4. 成本/风险/回滚

- R1：description 从 373 到 477 字符（+104）并复用可选 full_page bool；为长页
  任务提供完整视觉证据，避免只看到首屏；无新依赖/常驻 prompt。
- 风险：CDP 截图依赖 Chrome/Edge 版本；高度上限/16MiB/15s load 超时失败时
  不保留无效 artifact；长页大图可能含敏感页面视觉内容（OS temp/显式 URL）；
  Windows 实测；回滚 revert feature commit，viewport 截图不变。

## 5. 交付结果

- **已落地**：`browser_screenshot` schema 增可选 `full_page` bool，description
  从 373 增至 477 字符；`_browserScreenshot` 在 `full_page==true` 时调用
  `_browserFullPageScreenshot`：`_launchHeadlessBrowser` CDP、`Page.enable`、
  `Emulation.setDeviceMetricsOverride`、`Page.navigate`+loadEventFired 15s、
  250ms settle、`Page.getLayoutMetrics` cssContentSize.height（ceil，>16384px
  error）、`Page.captureScreenshot` PNG/captureBeyondViewport/clip、base64 写
  OS temp full PNG、PNG signature/16MiB 校验；成功输出 header/path/bytes/
  实际宽高/sha256；失败清理 browser/profile/artifact；不输入/不改 workspace。
  viewport 路径（Chrome CLI）保持不变；无新依赖。
- **证据**：扩展现有真实 `observation_tools_test.dart` 截图测试（测试数仍
  **244**：domain38/contracts2/adapters160/UI26/app18；格式120、架构62、
  analyze/Windows Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：
  本地 HTTP 测试页 `html,body{min-height:1600px;margin:0}`；viewport 仍
  640x480；随后 `full_page:true` width640/height480 → isError=false、header
  `Observed full-page screenshot of`/`full_page: true`、`width: 640`、输出 PNG
  实际 height>=1600、bytes/sha256 与 full PNG 文件一致、路径不在 workspace、
  workspace empty、PNG signature；测试 teardown 删除两张 PNG；旧观察测试保持。
- **限制/未验证**：full_page 只扩展垂直高度（固定所选宽度，不横向 overflow）；
  >16384px 直接 error；不做 crop/元素定位/点击/OCR/像素回归；依赖 CDP 和已
  安装 Chrome/Edge；长页大图可能含敏感内容（显式 URL+观察模式+OS temp）；仅
  Windows 实测，其它平台未验证。
- **本地提交（未 push/tag）**：`91cc53a` — `feat: add full-page browser
  screenshot capture`；本卡收尾文档另见随后 `docs: close LH-54 ...` 提交。
