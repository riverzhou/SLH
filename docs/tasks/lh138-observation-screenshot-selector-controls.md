# LH-138 编程助手长程任务卡：只读 browser_screenshot selector 统一拒绝全部 ASCII 控制字符

> 状态：**已完成（2026-12-21）**。LH-130/131 已统一 desktop 与 browser_interact
> selector；只读 browser_screenshot 的可选 selector 仍只拒 NUL 并 trim 首尾，
> tab/CR/LF 等可进入 selector。本轮改 `_hasAsciiControl` 并新增 pre-launch 负例。

## 1. 修复（`observation_tools.dart`，R1+0/无 schema/prompt/权限/依赖）

- 只读 `_browserScreenshot` 可选 selector 校验条件由
  `rawSelector.contains('\u0000')` 改为 `_hasAsciiControl(rawSelector)`；
  仍要求 String、trim非空、长度≤200；错误文案 `selector must be a non-empty CSS
  selector of at most 200 characters without ASCII control characters.`；
  trim 后保留普通 selector/#box/非法CSS交给CDP诊断等行为；full_page 互斥保持。
- 与 LH-130 desktop / LH-131 browser_interact selector 单行合同一致；fill text/
  set_value 内容语义不变；无新文件/导出/依赖。

## 2. 测试

- `observation_tools_test.dart` 新 test
  `browser_screenshot rejects ASCII control characters in selector before launch`：
  临时workspace→createObservationTools→browser_screenshot；call URL
  http://127.0.0.1:9/（不启动浏览器） with selector `#box\t`/`#box\n`/`#box\r`：
  isError、含 selector must be a non-empty CSS selector 与 without ASCII control
  characters；定向 passed。
- 新增1 test：adapters240→**241**，总测试354→**355**；format147、架构76不变。

## 3. 成本/风险/回滚

- R1+0；selector O(len≤200) codeUnits检查；无依赖/存储/权限。
- 行为：含ASCII控制字符的只读 selector 现在启动前拒绝；普通 selector/URL/输出/
  截图格式/大小/清理保持不变。回滚旧条件/文案/test/文档行恢复LH-137。

## 4. 交付结果/验证

- 生产：只读 browser_screenshot 可选 selector 全 ASCII control pre-launch拒绝。
- 测试：新 tab/newline/CR pre-launch test + 全量真实截图回归。
- 全量：**355 测试**通过（domain49/contracts2/adapters241/UI38/app25）、
  format147、架构76文件0违规、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.173。
- 本地提交（未 push/tag）：`<LH138_FEAT_HASH>` —
  `fix: reject control characters in read-only screenshot selectors`；随后
  `docs: close LH-138 observation screenshot selector controls batch`。

## 5. 未验证与后续

- 未改变普通 selector/异常CSS/其他观察工具输入；未做其他平台/真实模型 A/B；
  完整 CUA/工程深化待续。
