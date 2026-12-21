# LH-131 编程助手长程任务卡：browser_interact selector 拒绝全部 ASCII 控制字符

> 状态：**已完成（2026-12-21）**。LH-130 统一 desktop selector 后，browser
> selector 仍仅拒 NUL/CR/LF（tab 等可进入 selector）；改 `_hasAsciiControl`，
> 同步 browser_interact URL 检查复用 helper，新增 tab/newline selector 负例。

## 1. 修复（`observation_tools.dart`，R1+0/无 schema/依赖/权限变化）

- `_parseBrowserActions` click/fill selector 条件从
  `rawSelector.contains('\u0000') || rawSelector.contains(RegExp(r'[\r\n]'))`
  改为 `_hasAsciiControl(rawSelector)`（U+0000..001F/007F）；错误保持前缀
  `selector must be a non-empty single-line string of at most 200 characters`，
  括号改为 `(no ASCII control characters).`；空/长度≤200/敏感 selector 拒绝/
  click/fill/press 其它语义不变。
- `_browserInteract` URL 边界从内联 `RegExp(r'[\u0000-\u001F\u007F]')`
  改用同一 `_hasAsciiControl(trimmedUrl)`；错误文案/2048上限不变（消除重复正则）。
- fill text 与 desktop set_value 值语义不改：仅 NUL拒绝，多行/制表文本可能是
  合法输入且审批中 redacted；不把单行 selector 限制错误扩展到内容文本。

## 2. 测试

- `browser_interact validates plan and refuses sensitive actions before approval`
  cases 新增：
  - click selector `'#inc\t'` → isError/single-line，approvals0；
  - fill selector `'#inc\n'` → isError/single-line，approvals0；
  原 URL 超长/换行、file URL、敏感 selector、bool screenshot/fill组合等 cases保持。
- 定向 validation test passed；测试函数数量不变，总测试保持 **349**。

## 3. 成本/风险/回滚

- R1+0；每 selector/URL 检查 O(len≤2048) codeUnits；无新依赖/存储/权限。
- 行为：tab/其它 ASCII 控制 selector 以前可能进入审批，现在 pre-approval拒绝；
  普通 selector 文本、fill text 语义不变。回滚恢复旧条件/文案/cases。

## 4. 交付结果/验证

- 生产：browser selector 全 ASCII control 拒绝；URL 检查复用 helper。
- 测试：validation cases 加 tab/newline selector；定向 passed。
- 全量：**349 测试**通过（domain48/contracts2/adapters238/UI36/app25）、
  format145、架构75文件0违规、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.162。
- 本地提交（未 push/tag）：`<LH131_FEAT_HASH>` —
  `fix: reject control characters in browser selectors`；随后
  `docs: close LH-131 browser selector control batch`。

## 5. 未验证与后续

- 未改 fill text/value 内容语义/其他平台/真实模型 A/B；完整 CUA/工程深化待续。
