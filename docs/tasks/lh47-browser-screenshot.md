# LH-47 编程助手长程任务卡：C4 只读 browser_screenshot

> 状态：**已完成（2026-12-20）**。承接 C4 只读观察（DOM/诊断/无障碍树）与
> `resolveBrowserExecutable`；用户授权长程目标自动排期。本卡新增只读
> `browser_screenshot`，为显式 http(s) 页面保存隔离 headless 浏览器 PNG 产物；
> 不输入、不点击、不读本地文件、不修改工作区。

## 1. 目标

1. `createObservationTools` 增 `browser_screenshot`（只读、maxOutputChars 4000；
   schema url 必填 + 可选 width 320..3840 默认1280、height 200..2160 默认720；
   description 约373 字符）；仍只在显式观察模式下暴露。
2. `_browserScreenshot` 复用 http(s) URL 校验与浏览器解析；独立临时 profile；
   headless Chrome/Edge `--screenshot=<固定系统临时目录 PNG>`，same URL 不改
   workspace；20s 超时/失败/缺文件/非法 PNG/超过16MiB 均 error 且删失败产物。
3. 成功输出只含：显式 URL、只读说明、artifact 路径、bytes、PNG 头实际
   width/height、sha256（≤4000 字符）；解析 PNG signature+IHDR，不读取/返回
   DOM，artifact 留在 OS temp screenshot 目录（非 workspace）。
4. **证据/收尾**：观察测试新增2用例（非 http 拒绝；真实本地 HTTP 页 640x480
   截图：isError=false、PNG signature、bytes/sha256/尺寸、路径不在 workspace、
   workspace 无新增文件）；真实图检视；全量门禁与文档。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-47.1 | tool spec + implementation | 非 http 拒绝；临时 PNG 有界/校验/清理；只读、不改 workspace；输出 path/bytes/尺寸/sha | **已完成** |
| LH-47.2 | 真实自动测试 | 真实 headless PNG 640x480、PNG signature、bytes/sha256 一致、workspace empty | **已完成** |
| LH-47.3 | 真实视觉证据 | ignored 本地页面截图可打开并出现预期文本/颜色（不把图片/页面内容入库） | **已完成** |
| LH-47.4 | 收尾 | 任务卡/quality/README/AGENTS/roadmap/architecture、全量门禁、本地 commit、干净树 | **已完成** |

## 3. 明确不做

- 不做点击/键盘/输入/导航控制/多页浏览；不读本地文件/不接受 file/js/data URL；
  不修改工作区文件、不启动可见窗口、不修改其它观察工具；不新增依赖/ADR。
- 不把 PNG 字节直接塞进模型文本；不清扫/自动删除成功 artifact 目录（由 OS 临时
  目录管理，用户可自行清理）；不声称视觉回归/像素 diff 已完成。

## 4. 成本/风险/回滚

- R1：新增 tool description 373 字符 + 三个参数 schema（maxOutput 4000）；仅在
  observe 模式给出页面的真实像素证据，补上 C4 只读截图空白；无新依赖/常驻 prompt。
- 风险：页面可能有敏感视觉内容，仅显式 URL/观察模式/OS temp；截图留在系统临时
  目录而非仓库；headless 失败/超时返回 error 不保留产物；平台浏览器路径依赖
  既有 resolver（Windows 实测）。回滚 revert feature commit，旧观察工具不变。

## 5. 交付结果

- **已落地**：`createObservationTools` 增只读 `browser_screenshot`（仅 observe；
  maxOutputChars 4000；url 必填 + width 320..3840 默认1280 / height
  200..2160 默认720；description 373 字符）。`_browserScreenshot` 复用 URL/
  浏览器解析；独立 profile，headless Chrome/Edge 输出 PNG 到 OS temp
  `slh_browser_screenshots/screenshot_<utcstamp>_<pid>.png`；20s 超时/非0/缺文件/
  非 PNG header/超过16MiB 均 error 并清理产物/profile；只有成功保留 artifact 并
  输出路径/bytes/IHDR 实际 width,height/sha256（不返回图片字节/DOM，不输入/不读
  本地文件/不改 workspace）。
- **证据**：`observation_tools_test.dart` 新增2测试→**237 测试**
  （domain38/contracts2/adapters153/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可）：非 http URL 拒绝；真实本地 HTTP
  页面 640x480 → isError=false、Observed screenshot/read-only/width640/height480、
  PNG signature、bytes/sha256 与文件一致、路径不在 workspace、workspace.listSync
  为空；旧观察测试保持通过。ignored `.local/probe_browser_screenshot.dart` 对
  800x450 本地页产图（800x450、16774 bytes、sha256 adc618bb…fc894a2），经
  `read_image` 真实检视蓝底白字标题（大字号部分超出视口，仅证明真实渲染，不声称
  整页/像素回归）；PNG 未入库。
- **限制/未验证**：无视觉回归/像素 diff；不点击/输入/多页；成功 artifact 留在
  OS temp 需清理且可能包含敏感页面视觉内容（显式 URL+观察模式）；仅 Windows
  Chrome/Edge 实测，其它平台未验证；页内容 untrusted。
- **本地提交（未 push/tag）**：`a30ad4e` — `feat: add read-only browser
  screenshot observation`；本卡收尾文档另见随后 `docs: close LH-47 ...` 提交。
