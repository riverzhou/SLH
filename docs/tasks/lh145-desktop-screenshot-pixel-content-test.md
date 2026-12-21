# LH-145 编程助手长程任务卡：desktop_screenshot 真实窗口像素内容解码回归

> 状态：**已完成（2026-12-21）**。仅测试/文档（生产/R1/schema/依赖不变）：
> LH-144 只断言 PNG signature/尺寸/bytes/sha；本轮对真实捕获PNG用dart:io
> ZLibDecoder解码IDAT/扫描行，确认输出确实包含真实窗口的多种不透明像素而非
> 只有合法header的空白/全黑artifact，并断言 tool readOnly/schema。

## 1. 新测试

`packages/slh_adapters/test/code/desktop_input_tools_test.dart` 新真实 Windows
test `desktop_screenshot PNG carries varied opaque pixels from the real window`：
- 启动真实 Win32 probe（480x460）；createObservationTools找desktop_screenshot；
- `spec.readOnly == true`；inputSchema properties keys仅 `['hwnd']`；
- 实际 call hwnd截图success；解析artifact path并读bytes；
- 手工解析PNG chunks（offset8：length大端/type/数据；收集IDAT），
  `ZLibDecoder().convert(idat)`解压；期望原始扫描行长度 `(480*4+1)*460`；
- 每4行检查filter字节==0；每4列像素检查alpha==255；收集RGB颜色set；
- 断言不同颜色数 **>5**（真实probe白底/灰色按钮/黑字/控件边框等；不是空白图）；
- tearDown删除artifact/停止probe；定向passed。
- 新增1 test：adapters246→**247**，总测试360→**361**；format148、架构77不变。

## 2. 成本/风险/回滚

- 仅测试/文档；无生产/依赖/权限/存储变化；不把像素内容发给外部/不保存基准图；
  测试只校验多样不透明像素，不声称视觉质量/OCR语义/OCR正确性。
- 回滚删除新test/taskcard/文档恢复LH-144。

## 3. 交付结果/验证

- 新像素解码回归通过：真实Windows窗口PNG含多种不透明颜色。
- 全量：**361 测试**通过（domain49/contracts2/adapters247/UI38/app25）、
  format148、架构77文件0违规、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.181。
- 本地提交（未 push/tag）：`<LH145_FEAT_HASH>` —
  `test: verify desktop screenshot decodes real varied pixels`；随后
  `docs: close LH-145 desktop screenshot pixel regression batch`。

## 4. 未验证与后续

- 仅自建Win32 probe窗口；不验证真实第三方应用/硬件加速/受保护窗口/高DPI/多屏
  视觉质量；其它平台/真实模型A/B未做；Windows-first CUA/工程深化待续。
