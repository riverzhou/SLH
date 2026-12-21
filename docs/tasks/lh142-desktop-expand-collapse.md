# LH-142 编程助手长程任务卡：Windows desktop_interact 增加 ExpandCollapsePattern Expand/Collapse

> 状态：**已完成（2026-12-21）**。Windows-first 继续有限 UIA 语义动作：
> 新增 `expand`（ExpandCollapsePattern.Expand）与 `collapse`
> （ExpandCollapsePattern.Collapse），用于 combo box/tree item 等标准支持控件；
> 仍逐调用审批、无 value/无原始键鼠坐标/不 retry。

## 1. 生产改动（无新工具/依赖/存储/网络/公共导出）

- `win32_desktop.dart`：`performWin32UiaAction` 允许 action=`expand`/`collapse`；
  两者带value拒绝（`Desktop expand|collapse does not accept a value.`）；
  patternId `10005`（UIA_ExpandCollapsePatternId），
  `getPattern(element,10005,'ExpandCollapsePattern')`；expand 调用 `_comSlot(3)`
  → `IUIAutomationExpandCollapsePattern.Expand`；collapse 调用 `_comSlot(4)` →
  `IUIAutomationExpandCollapsePattern.Collapse`；`_checkHr`准确label；finally
  Release；原最小化/disabled/offscreen/唯一匹配/预算/20s isolate/审批保持；
  invoke/toggle/select/set_value分支不变。
- `observation_tools.dart`：desktop schema enum增加 `expand`,`collapse`；
  description当前 **1095 chars（约274 token本地粗估；仅gate+allowlist注入，
  默认关闭）**，写明expand or collapse (ExpandCollapsePattern.Expand/Collapse,
  no value)；参数校验允许两动作；带value审批前拒绝 `$action does not accept a
  value.`；审批 request actions含动作/selectors/matched，无value；输出action/
  UIA returned success；窗口身份/最小化重验/异常不重试保持。

## 2. 测试

- fixture `win32_input_probe_window.dart`：
  - 窗口高度390→460；新增真实 Win32 COMBOBOX `_combo`（automation_id112，
    CBS_DROPDOWNLIST=0x03，位置210,350,170,100）；用SendMessageW CB_ADDSTRING
    (0x0143，正确 lParam 字符串指针)加 'Probe one'/'Probe two'，CB_SETCURSEL0。
  - 新增 `_postMessage` PostMessageW lookup；WndProc处理id112 CBN_DROPDOWN7/
    CBN_CLOSEUP8时PostMessage(WmApp0x8001)延迟读取 CB_GETDROPPEDSTATE0x0157，并写
    `Dropdown open|closed`（避免在通知回调内读取尚早的 state）。
- `desktop_input_tools_test.dart` 新真实 Windows test
  `desktop_interact performs real approved UIA expand and collapse without value`：
  - expand/collapse 带value pre-approval error/requests空；
  - 在 fresh collapsed combo 上批准 collapse → success/action collapse/UIA returned
    success/无value=（此动作在已 collapsed 状态，不验证状态迁移）；
  - 再批准 expand → success；轮询真实 UIA tree 状态 `Dropdown open`（证明真实
    expanded 转换）；requests2；审批actions first collapse/second expand均含
    automation_id="112"/无value=；定向passed。
  - **限制/观察**：Win32 combo 展开后 UIA tree 暴露两个字段完全相同（type/name/
    id/class=ComboBox||112|ComboBox）的代理元素；现有“精确唯一selector”合同下
    无法再用同 selector 调用 collapse 完成打开→关闭转换。不改唯一性合同/不挑选
    任意匹配；因此真实证据为 expand打开 + collapse在collapsed控件调用成功，
    未证明对展开中的真实combo执行collapse转换。其它控件若唯一且支持pattern
    由调用者selector约束。
- 原validation cases action错误文案更新至6动作并加expand/collapse带value负例。
  新增1 test：adapters243→**244**，总测试357→**358**；format147、架构76不变。

## 3. 成本/风险/回滚

- R1+0 默认关闭；gate开 description 1027→1095 chars（+68，约17 token本地粗估），
  enum +2值；只多标准 UIA ExpandCollapse 语义；无存储/依赖/后台/坐标。
- 不支持pattern/歧义/预算截断仍 fail-closed；不 retry/不自动恢复窗口；新combo
  fixture仅测试用。
- 回滚移除 expand/collapse enum/description/platform分支/fixture combo/新test
  恢复LH-141。

## 4. 交付结果/验证

- 生产：Windows desktop_interact 新增 expand/collapse。
- 测试：真实 COMBOBOX expand打开状态+collapse调用成功+value拒绝+原invoke/set_value/
  toggle/select回归。
- 全量：**358 测试**通过（domain49/contracts2/adapters244/UI38/app25）、
  format147、架构76文件0违规、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.178。
- 本地提交（未 push/tag）：`<LH142_FEAT_HASH>` —
  `feat: add Windows UIA expand and collapse actions`；随后
  `docs: close LH-142 desktop expand collapse batch`。

## 5. 未验证与后续

- 未证明对展开中的真实 Win32 combo 执行collapse状态转换（重复UIA代理导致歧义，
  按唯一合同拒绝）；未在其它第三方控件上实测；未做桌面截图/Scroll/原始坐标/
  其它平台/真实模型A/B；Windows-first CUA/工程深化待续。
