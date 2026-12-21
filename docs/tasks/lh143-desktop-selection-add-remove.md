# LH-143 编程助手长程任务卡：Windows desktop_interact 增加多选 AddToSelection／RemoveFromSelection

> 状态：**已完成（2026-12-21）**。Windows-first 继续有限 UIA 语义：
> 在 select 基础上新增 `add_to_selection`（SelectionItemPattern slot4
> AddToSelection）与 `remove_from_selection`（slot5 RemoveFromSelection），
> 支持多选列表等标准控件；逐调用审批、无 value、无原始键鼠/坐标/不 retry。

## 1. 生产改动（无新工具/依赖/存储/网络/公共导出）

- `win32_desktop.dart`：performWin32UiaAction 允许 add_to_selection/
  remove_from_selection；带value拒绝 `Desktop $action does not accept a value.`；
  select/add/remove 共用 patternId10010 `SelectionItemPattern`；
  slot switch select3/add4/remove5；label准确
  `IUIAutomationSelectionItemPattern.AddToSelection`/
  `...RemoveFromSelection`；`_checkHr` + finally Release；其它 flex
  最小化/disabled/offscreen/唯一匹配/预算/审批保持；旧动作不变。
- `observation_tools.dart`：desktop schema enum增加2动作；description当前
  **1135 chars（约284 token本地粗估；仅 gate+有效 allowlist 时注入，默认关闭）**
  （1095→1135，+40 chars≈10 token）；参数校验允许2动作，带value审批前拒绝；
  审批 actions/输出显示实际 action、无value；窗口重验/异常不重试保持。

## 2. 测试

- fixture：新增真实 Win32 multiselect LISTBOX `_list`（automation_id113，
  `LBS_MULTIPLESEL(0x0008)|WS_VSCROLL(0x00200000)|WS_TABSTOP`，位置
  (350,310,95,140)）；用 SendMessageW LB_ADDSTRING(0x0180) 正确 lParam字符串指针
  插入 `Probe Alpha/Probe Beta/Probe Gamma`；WM_COMMAND id113 LBN_SELCHANGE 用
  LB_GETSELCOUNT(0x0190，期间核对修正了曾误用0x0192 LB_SETTABSTOPS) 写状态
  `List selected N`。
- `desktop_input_tools_test.dart`：
  - 新增 helper `_listSelectedCount(hwnd)` 用 user32 FindWindowExWW查找LISTBOX
    子hwnd + SendMessageW LB_GETSELCOUNT 读取真实选择数（不受父状态通知异步影响）。
  - 新真实 Windows test
    `desktop_interact performs real approved UIA multiselect add and remove`：
    两动作带value pre-approval error/requests空；审批
    add Probe Beta → 真实GETSELCOUNT==1；
    add Probe Gamma → count==2；
    remove Probe Beta → count==1；
    每次 result success/action正确/UIA returned success/无value=；轮询读取真实
    Win32 selection状态；requests3；first/last actions含add/remove及名称、全部
    无value=。定向passed。
  - 原validation cases action错误文案更新至8动作+add_to_selection/
    remove_from_selection带value负例。
- 新增1 test：adapters244→**245**，总测试358→**359**；format147、架构76不变。

## 3. 成本/风险/回滚

- R1+0默认关闭；gate开 description +40 chars≈10 token本地粗估、enum +2值；
  仅标准UIA SelectionItem语义，无存储/依赖/后台/坐标。
- 不支持pattern/不支持多选/歧义/预算截断 fail-closed；不 retry；真实LISTBOX
  选择数验证通过。
- 回滚移除2动作enum/description/platform slot分支/fixture LISTBOX/helper/test
  恢复LH-142。

## 4. 交付结果/验证

- 生产：Windows desktop_interact新增 add_to_selection/remove_from_selection。
- 测试：真实Win32 multiselect listbox GETSELCOUNT 1→2→1 + value拒绝 +旧动作回归。
- 全量：**359 测试**通过（domain49/contracts2/adapters245/UI38/app25）、
  format147、架构76文件0违规、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.179。
- 本地提交（未 push/tag）：`<LH143_FEAT_HASH>` —
  `feat: add Windows UIA multiselect item actions`；随后
  `docs: close LH-143 desktop multiselect actions batch`。

## 5. 未验证与后续

- 只在标准Win32 multiselect ListBox探针验证；不保证所有第三方控件暴露多选
  pattern（缺失/不支持即fail-closed）；未做桌面截图/Scroll/原始坐标/其它平台/
  真实模型A/B；Windows-first CUA/工程深化待续。
