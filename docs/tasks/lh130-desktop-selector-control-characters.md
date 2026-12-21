# LH-130 编程助手长程任务卡：desktop_interact selector 拒绝全部 ASCII 控制字符

> 状态：**已完成（2026-12-21）**。desktop_interact 选择器原仅拒绝 NUL/CR/LF，
> tab 等其它 ASCII 控制字符可进入 selector/审批显示；与 URL 边界和 LH-129
> domain 单行合同统一，改用 `_hasAsciiControl(raw)`，新增 tab 负例。

## 1. 修复（`observation_tools.dart`，R1+0/无 schema/依赖/权限变化）

- `_desktopInteract.readSelector` 条件由
  `raw.contains('\u0000') || raw.contains(RegExp(r'[\r\n]'))`
  改为 `_hasAsciiControl(raw)`（helper 已在 LH-117 定义，检测 U+0000..001F/007F）。
- 错误文案保持前缀 `$field must be a non-empty single-line string of at most 200
  characters`，括号内由 `(no NUL).` 改为 `(no ASCII control characters).`；
  长度1..200/空拒绝/四选一 selector/审批前零动作不变。
- value 的 set_value 仍允许多数文本控制字符（仅 NUL拒绝）与≤2000；因为 value
  不在审批明文显示、redacted，且多行文本可能是合法输入；本轮不改 value 语义。

## 2. 测试

- `desktop_input_tools_test.dart` 既有
  `desktop_interact validates input before approval` cases 增加
  `{'hwnd':1,'action':'invoke','name':'a\tb'}` → isError/含
  `name must be a non-empty single-line`；原 newline case保持；approvals0。
- 定向测试 passed；无新增测试函数（测试数保持349）。

## 3. 成本/风险/回滚

- R1+0；每次 selector 检查 O(len≤200) codeUnits；无新依赖/存储/权限。
- 行为：tab/其它 ASCII 控制字符 selector 以前可能进入审批，现在审批前拒绝；
  普通名字/ID/class/type 不受影响。回滚：恢复旧条件/文案/移除 tab case。

## 4. 交付结果/验证

- 生产：desktop selector ASCII control 全拒绝 + 文案准确。
- 测试：原 validation cases 加 tab；定向 passed。
- 全量：**349 测试**通过（domain48/contracts2/adapters238/UI36/app25）、
  format145、架构75文件0违规、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.161。
- 本地提交（未 push/tag）：`<LH130_FEAT_HASH>` —
  `fix: reject all control characters in desktop selectors`；随后
  `docs: close LH-130 desktop selector control batch`。

## 5. 未验证与后续

- 未改 value 文本语义/其他平台/真实模型 A/B；完整 CUA/工程深化待续。
