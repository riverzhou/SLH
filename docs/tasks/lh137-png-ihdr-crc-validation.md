# LH-137 编程助手长程任务卡：浏览器截图校验 IHDR chunk CRC32

> 状态：**已完成（2026-12-21）**。LH-136 已检查完整 signature/IHDR 类型与
> length13/33 bytes，但未验证 IHDR CRC；本轮在内部 helper 加 CRC32 校验，
> 更新确定性 fixture 与错误 CRC 负例；真实 Chrome/Edge 正常截图回归通过。

## 1. 修复（`screenshot_png_bounds.dart`，R1+0/无新文件/schema/依赖/权限）

- 新私有 `_pngCrcTable`（256项，标准多项式0xEDB88320）+ `_pngCrc32`。
- `hasValidPngIhdrHeader` 在 signature/length13/type IHDR 检查后：
  - expected=big-endian bytes29..32；
  - 计算 `_pngCrc32(bytes,12,29)`（覆盖 type4 bytes + IHDR data13 bytes）；
  - 相等才 true；CRC错误 false。
- 仍不验证像素 payload/完整 image decode（由 Image decoder/MessageImage 负责）；
  注释更新；四调用路径/错误文案/临时清理/尺寸边界不变；无新导出/依赖。

## 2. 测试

- `screenshot_png_bounds_test.dart` 已有 header test：
  - 完整33-byte fixture append [bitdepth8,color6,compression0,filter0,interlace0]
    + IHDR CRC bytes `1f 15 c4 89`（Python zlib.crc32校验值0x1F15C489）；
  - accepted；原24 truncation/chunk length12/IHDR typeX/signature0拒绝保持；
  - 新 wrongCrc 末字节 XOR1 → false。
- 定向三文件25 tests全过，含真实浏览器截图/interact（真实 PNG CRC通过）。
  无新增测试函数：总测试保持 **354**（adapters240/domain49/contracts2/UI38/
  app25）；format147、架构76不变。

## 3. 成本/风险/回滚

- 每次header检查额外CRC32 over17 bytes +256项表一次初始化；无依赖/权限。
- 行为：IHDR CRC错误/截断 header提前拒绝，不保留artifact；真实浏览器PNG测试
  通过；不改像素解码/真实CDP其他平台。
- 回滚移除 CRC 校验/table/test CRC/文档行恢复 LH-136。

## 4. 交付结果/验证

- 生产：4条浏览器截图路径统一完整 PNG signature/IHDR length/type/CRC32。
- 测试：header fixture真实CRC + wrongCRC负例 + 真实浏览器回归。
- 全量：**354 测试**通过（domain49/contracts2/adapters240/UI38/app25）、
  format147、架构76文件0违规、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.172。
- 本地提交（未 push/tag）：`<LH137_FEAT_HASH>` —
  `fix: validate PNG IHDR CRC for browser screenshots`；随后
  `docs: close LH-137 PNG IHDR CRC validation batch`。

## 5. 未验证与后续

- 不验证像素数据 CRC/完整解码/恶意浏览器/CDP；helper test不注入假浏览器；
  未做其他平台/真实模型 A/B；完整 CUA/工程深化待续。
