# LH-135 编程助手长程任务卡：浏览器只读/受控截图统一正尺寸与≤16384px 边界

> 状态：**已完成（2026-12-21）**。browser_interact `_captureInteractScreenshot`
> 已检查 width/height>0 且≤16384，但 browser_screenshot normal/element/full_page
> 三条只读路径仅检查 PNG signature/IHDR 类型和16MiB，未显式拒绝 0/超16384维度
> （依赖浏览器输出与 MessageImage）。本轮提取可测 helper 并统一4条路径。

## 1. 生产改动（R1+0/无 schema/prompt/权限/依赖）

- 新内部文件 `packages/slh_adapters/lib/src/code/screenshot_png_bounds.dart`：
  `const maxScreenshotDimension=16384`；
  `bool hasBoundedPngDimensions(List<int> bytes)`：len<24 false；大端读取
  IHDR width(bytes16..19)/height(bytes20..23)；width/height >0 且≤16384。
  不检查 signature/IHDR type，caller 原有 `_hasPngSignatureAndHeader` 仍先做；
  无公共导出。
- `observation_tools.dart` import helper；normal/element/full_page 三个只读
  screenshot 路径在 signature/bytes 检查后、输出/sha/保留 artifact 前新增
  `hasBoundedPngDimensions(bytes)`；失败返回 SlhToolResult.error
  `Headless browser screenshot dimensions must be positive and at most 16384px
  per axis; no artifact was retained.`（keepArtifact 尚未 true，finally 删除临时）。
- `_captureInteractScreenshot` 将 `width<=0||height<=0||width>16384||height>16384`
  改为 `!hasBoundedPngDimensions(bytes)`；错误文案 `screenshot dimensions must
  be positive and at most 16384px per axis; no artifact was retained`；
  返回的 width/height tuple 仍由 `_pngUint32` 读取；artifact 清理/审批不变。

## 2. 测试

- 新 `packages/slh_adapters/test/code/screenshot_png_bounds_test.dart` 1 test
  `PNG screenshot dimensions are positive and bounded`：
  - 1x1 / 16384x16384 accepted；
  - 0x1 / 1x0 / 16385x1 / 1x16385 / 0x7FFFFFFFx1 rejected；
  - <24 bytes rejected。构造24-byte signature+IHDR+大端尺寸 header。
  - 定向 passed。
- 既有真实 browser screenshots/interact 测试在全量套件中重跑（无 fake CDP）。
- 新源码文件：架构75→**76**；新测试文件：format145→**147**；新增1 test：
  adapters238→**239**，总测试352→**353**（domain49/contracts2/UI38/app25）。

## 3. 成本/风险/回滚

- R1+0；每张 screenshot 读取4字节尺寸两次比较；临时 artifact 仍不留失败文件；
  signature/bytes 上限/MessageImage API 不变；无新依赖/导出/权限。
- 回滚：删除 helper/test/import，恢复旧 interact condition 与三处只读检查缺失；
  或若只回滚新增只读检查需明确不再声称只读≤16384，故本任务不拆分回滚。

## 4. 交付结果/验证

- 生产：4条浏览器截图路径统一正尺寸/≤16384px；共享内部 helper 可确定性测试。
- 测试：1 新 PNG bounds test + 既有真实截图/interact 全量回归。
- 全量：**353 测试**通过（domain49/contracts2/adapters239/UI38/app25）、
  format147、架构76文件0违规、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.168。
- 本地提交（未 push/tag）：`<LH135_FEAT_HASH>` —
  `fix: bound screenshot dimensions in all browser capture paths`；随后
  `docs: close LH-135 screenshot dimension bounds batch`。

## 5. 未验证与后续

- helper test 是确定性边界测试，不注入假浏览器；真实浏览器正常截图重跑只证明
  常规尺寸路径；未做恶意/异常 CDP 进程、其他平台/真实模型 A/B；完整 CUA/工程
  深化待续。
