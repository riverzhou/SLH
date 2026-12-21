# LH-140 编程助手长程任务卡：Windows desktop_interact 增加审批后 SelectionItemPattern.Select

> 状态：**已完成（2026-12-21）**。用户确认 Windows-first、其他方向推进；
> LH-139 TogglePattern 后继续新增有限 UIA 语义动作 `select`
> （IUIAutomationSelectionItemPattern.Select，单选按钮/列表项/标签等标准控件）。
> 仍逐调用审批、无 value、无原始键鼠/不 retry/窗口重验。

## 1. 生产改动（R1 有界、无新工具/依赖/存储/网络/公共导出）

- `win32_desktop.dart`：`performWin32UiaAction` 允许 action=`select`（与 invoke/
  set_value/toggle）；select带value拒绝（`Desktop select does not accept a
  value.`）；patternId `10010`（UIA_SelectionItemPatternId），
  `getPattern(element,10010,'SelectionItemPattern')`，`_comSlot(pattern,3)` 调用
  `IUIAutomationSelectionItemPattern.Select`（IUnknown后首方法，无参），
  `_checkHr(hr,'IUIAutomationSelectionItemPattern.Select')`，finally Release；
  原 disabled/offscreen/最小化/唯一匹配/预算截断/审批/20s isolate 保持；
  invoke/toggle/set_value 分支不变。
- `observation_tools.dart`：desktop schema enum 增加 `select`；description 当前
  **1027 chars（约257 token本地粗估；仅 gate+allowlist 时注入，默认关闭）**，
  写明 `select (SelectionItemPattern.Select, no value)`；参数校验允许 select；
  select带value审批前返回 `select does not accept a value.`；审批 request actions
  含 action select/selectors/matched；输出 `action: select`/无value；审批后窗口
  身份/最小化重验与异常不重试保持；不增加原始键鼠/坐标/任意动作用途。

## 2. 测试

- fixture `win32_input_probe_window.dart`：新增真实 Win32 radio button
  `BUTTON 'Probe select'`, id111, style `BS_AUTORADIOBUTTON(0x09)|WS_GROUP
  (0x00020000)`, 位置(20,350,160,32)；WndProc WM_COMMAND id111 用 SendMessageW
  BM_GETCHECK=0x00F0 读取真实 checked状态，并写状态 `Selected yes|no N`；
  `_select` 指针保存，新增 `_sendMessage` lookup。
- `desktop_input_tools_test.dart` 新真实 Windows test
  `desktop_interact performs real approved UIA selection item select`：
  - select+value pre-approval error、requests空；
  - 批准一次真实 select → isError false/含 action: select/UIA returned success/
    输出无value=；轮询真实 UIA tree 看到 status 以 `Selected yes` 开头
    （BM_GETCHECK 确认其真实 checked）；requests==1，审批 actions含select/
    automation_id="111"/无value=；定向 passed。
  - 原 validation cases action错误文案更新至4动作并加select带value负例。
- 新增1 test：adapters242→**243**，总测试356→**357**；format147、架构76不变。

## 3. 成本/风险/回滚

- R1+0 默认关闭；gate开 +select约48 chars/1 enum值，约12 token本地粗估；只多
  标准 UIA SelectionItem 语义；无存储/依赖/后台。
- 仅选中唯一匹配元素，不取消其他/不改变 owner；控件不支持 pattern → getPattern
  失败 fail-closed，不替代/不重试；真实 radio探针验证。
- 回滚移除 select enum/description/platform branch/fixture radio/test 恢复LH-139。

## 4. 交付结果/验证

- 生产：Windows desktop_interact 新增 select（SelectionItemPattern.Select）。
- 测试：真实 Win32 radio BM_GETCHECK checked状态 + value拒绝 + 原有 invoke/set_value/
  toggle回归。
- 全量：**357 测试**通过（domain49/contracts2/adapters243/UI38/app25）、
  format147、架构76文件0违规、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.176。
- 本地提交（未 push/tag）：`<LH140_FEAT_HASH>` —
  `feat: add Windows UIA selection item action`；随后
  `docs: close LH-140 desktop selection item action batch`。

## 5. 未验证与后续

- 只在标准Win32 radio探针验证 SelectionItem.Select；不保证所有第三方控件/列表项
  支持（缺失即fail-closed）；未做桌面截图/ExpandCollapse/Scroll/原始坐标/
  其他平台/真实模型 A/B；Windows-first CUA/工程深化待续。
