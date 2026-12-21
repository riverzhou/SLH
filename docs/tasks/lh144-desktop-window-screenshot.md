# LH-144 编程助手长程任务卡：Windows 只读 desktop_screenshot 窗口截图

> 状态：**已完成（2026-12-21）**。按用户 Windows-first / 其他全部确认授权，
> 新增只读 `desktop_screenshot`：对显式 hwnd 的可见、非最小化 top-level 窗口
> 用真实 Win32 GDI PrintWindow（失败时 BitBlt）捕获，编码为有界 PNG 临时
> artifact + MessageImage；无点击/键盘/焦点/激活/workspace 文件改动。

## 1. 新内部平台实现（platform 窄 FFI 例外，无新依赖/网络/存储）

新 `packages/slh_adapters/lib/src/platform/win32_desktop_screenshot.dart`：
- 常量 `maxDesktopScreenshotDimension=4096`、`maxDesktopScreenshotPixels=16M`。
- `captureWin32WindowPng(int hwnd)`：
  - user32 GetWindowRect/GetWindowDC/PrintWindow(PW_RENDERFULLCONTENT=2)/ReleaseDC；
  - gdi32 CreateCompatibleDC/CreateCompatibleBitmap/SelectObject/BitBlt（fallback
    SRCCOPY0x00CC0020）/GetDIBits（32bpp BI_RGB top-down）/DeleteObject/DeleteDC；
  - RECT 取宽高，要求 positive/≤4096/像素≤16M；任何失败/尺寸越界 throw；
  - GetDIBits读取BGRA，转opaque RGBA(alpha255)；
  - `_encodeRgbPng`：PNG signature、IHDR(8bit RGBA/color6)、每行filter0、IDAT
    ZLibEncoder(level6)、IEND、标准CRC32；返回后检查artifact≤16MiB（超限throw）；
  - 全部 native对象 finally释放；不写盘/不启动/不激活/无输入；仅 Windows。
- 新文件使架构扫描76→**77**；format仍147（非测试）；无新公共依赖/类型导出。

## 2. 新只读工具

`observation_tools.dart` import 新平台 helper；`createObservationTools` 新增
`desktop_screenshot`（与 desktop_list_windows/accessibility_tree 同列，其他平台
调用返回 Windows only 错误），description **374 chars（约94 token本地粗估）**，
readOnly默认true，inputSchema仅 `hwnd` integer min1 required，additionalProperties
false，maxOutputChars4000。
`_desktopScreenshotTool(root,input)`：
- 校验 Platform.isWindows / hwnd positive / `isCurrentTopLevelWindow` /
  `isWin32WindowMinimized`；最小化明确拒绝不自动恢复；无 hwnd allowlist/审批
  （只读，用户已确认桌面截图方向；显式窗口、observe gate才暴露）。
- 调用 capture；异常统一 error无artifact残留；检查 PNG header/尺寸 helper；
- 写唯一临时文件 `Directory.systemTemp/slh_desktop_screenshots/
  window_<stamp>_<pid>_<Random.secure32bit>.png`（flush）；失败删自身返回error；
  成功保留temp artifact（系统/用户清理；不写workspace）。
- 输出边界：Observed Windows window screenshot via PrintWindow/BitBlt read-only、
  screenshot path/bytes/width/height/sha256、无输入/焦点/激活/workspace改动的
  说明、pixels untrusted；≤4000 chars；images=[MessageImage PNG basename]。
  UI 已复用 LH-132 工具截图预览，模型接收图像块。

## 3. 测试

`desktop_input_tools_test.dart` 新真实 Windows test
`desktop_screenshot captures a real bounded Windows window PNG artifact`：
- 启动真实 Win32 probe（480x460 top-level）；createObservationTools找
  desktop_screenshot；hwnd0报positive integer；
- 真实 call hwnd → isError false、Observed Windows window screenshot/read-only、
  width480/height460、images1 image/png、PNG signature；
- 从输出解析 artifact path存在、不在workspace、bytes==MessageImage.bytes、
  bytes/sha256输出一致、text≤4000；addTearDown删除artifact。
- 定向 passed；新增1 test：adapters245→**246**，总测试359→**360**。

## 4. 成本/风险/回滚

- R1：新增工具仅在 observe 工具列表（readOnly），Windows-only；description374
  chars≈94 token本地粗估+简单hwnd schema，默认 code edit+observe 才暴露；未改
  prompt资产/子代理/依赖/网络/存储后端。只读但仍属敏感像素读取，已按用户明确
  确认推进；不OCR/不上传/只system temp；错误不保留artifact。
- 内存捕获最多64MiB RGBA +压缩，尺寸/16MiB artifact边界；PrintWindow失败才
  BitBlt；仅显式可见非最小化top-level；无激活/输入。
- 回滚：移除新工具/描述/平台文件/测试/文档（新内部文件 arch77→76）恢复LH-143。

## 5. 交付结果/验证

- 生产：platform GDI capture + PNG编码 + 只读 desktop_screenshot。
- 测试：真实Windows probe窗口截图PNG/尺寸/artifact/sha/image断言。
- 全量：**360 测试**通过（domain49/contracts2/adapters246/UI38/app25）、
  format148、架构77文件0违规、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.180；ADR 0010补记用户确认
  的 Windows-first 范围。
- 本地提交（未 push/tag）：`<LH144_FEAT_HASH>` —
  `feat: add read-only Windows desktop screenshot tool`；随后
  `docs: close LH-144 desktop screenshot batch`。

## 6. 未验证与后续

- 只在自建Win32 probe窗口验证捕捉；未验证真实第三方应用/硬件加速/DirectX/
  受保护窗口/多显示器/DPI缩放/高DPI/透明分层/UAC提升窗口/BitBlt遮挡差异；
  可见窗口像素可能含敏感信息（沿用显式请求/只读非激活，不自动上传/不OCR）；
  未做其他平台/真实模型视觉闭环/A-B；Windows-first CUA/工程深化待续。
