# LH-136 编程助手长程任务卡：浏览器截图校验完整 PNG signature/IHDR chunk header

> 状态：**已完成（2026-12-21）**。LH-135 统一了截图尺寸边界，但
> `_hasPngSignatureAndHeader` 只要求24字节并检查 signature/IHDR type，未检查
> IHDR chunk length=13 与完整33字节 header；畸形/截断响应可先通过“valid PNG”
> 再记录维度。本轮提取可测 `hasValidPngIhdrHeader` 统一4条路径并加确界测试。

## 1. 修复（`screenshot_png_bounds.dart`+`observation_tools.dart`，R1+0/
   无 schema/prompt/权限/依赖/新文件）

- 新 `bool hasValidPngIhdrHeader(List<int> bytes)`：
  - length≥33（8 signature + 4 length + 4 type + 13 data + 4 CRC）；
  - 精确检查 PNG 8-byte signature；
  - 检查 bytes[8..11] big-endian length==13；
  - 检查 bytes[12..15]=='IHDR'；
  - 不校验 CRC/pixel payload/完整解码（由下游 Image decoder/MessageImage 负责）；
    注释明确。
- observation_tools 移除旧 `_hasPngSignatureAndHeader`；normal/element/full_page
  三条只读 + `_captureInteractScreenshot` 四处调用改 `hasValidPngIhdrHeader`；
  header 失败仍原错误文案/不保留 artifact；LH-135 正尺寸/≤16384 helper 保持。

## 2. 测试

- `screenshot_png_bounds_test.dart` 新 test
  `PNG header requires a complete signature and IHDR chunk`：
  - 33-byte完整 signature+IHDR(length13)+dims 接受；
  - 24-byte截断拒绝；
  - chunk length=12 改字节拒绝；
  - IHDR type首字节改X拒绝；
  - signature首字节改0拒绝。
  - 原维度正向/反向 cases保持（24-byte header 仅验证维度 helper，不当作完整PNG）。
- 定向 `screenshot_png_bounds_test.dart`+`observation_tools_test.dart`+
  `controlled_input_tools_test.dart` 共25 tests passed（含真实 Chrome/Edge 截图、
  并发、read-only观察/Windows UIA 等）；新增1 test：adapters239→**240**，
  总测试353→**354**；无新文件（format147、架构76不变）。

## 3. 成本/风险/回滚

- R1+0；每张图 header检查多4字节chunk length/33长度检查 O(33)；无依赖/权限/
  语义变化；畸形响应更早拒绝且临时文件不保留；真实 Chrome PNG 有完整33-byte
  header，测试已证实。
- 回滚恢复旧 `_hasPngSignatureAndHeader`/调用/test/文档行恢复 LH-135。

## 4. 交付结果/验证

- 生产：4条浏览器截图路径统一完整 signature/IHDR chunk header 基础校验。
- 测试：新 header test + 既有 PNG dims + 真实浏览器/controlled tests。
- 全量：**354 测试**通过（domain49/contracts2/adapters240/UI38/app25）、
  format147、架构76文件0违规、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.169。
- 本地提交（未 push/tag）：`<LH136_FEAT_HASH>` —
  `fix: require complete PNG IHDR header for browser screenshots`；随后
  `docs: close LH-136 PNG IHDR header validation batch`。

## 5. 未验证与后续

- 不验证 CRC/像素解码/恶意浏览器/CDP 进程；Helper test只检查 header shape；
  真实浏览器正常输出回归，不宣称其他平台/真实模型 A/B；完整 CUA/工程深化待续。
