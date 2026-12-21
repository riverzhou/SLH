# LH-139 编程助手长程任务卡：Windows desktop_interact 增加审批后 UIA TogglePattern.Toggle

> 状态：**已完成（2026-12-21）**。用户恢复目标并确认：macOS/Linux 验收暂缓，
> Windows 版先做好，其他待确认方向全部确认推进。按 Windows-first 先扩展
> desktop_interact 的有限 UIA 语义动作：新增 `toggle`（仅 TogglePattern.Toggle，
> 无 value/无原始键鼠坐标），保留逐调用审批及全部 fail-closed 边界。

## 1. 生产改动（R1 有界、无新依赖/存储/网络/新工具）

- `slh_adapters/lib/src/platform/win32_desktop.dart`：
  - `performWin32UiaAction` 允许 `action` = `invoke`/`set_value`/`toggle`；
    `toggle` 带 value 拒绝；新错误 `Desktop input action must be invoke,
    set_value or toggle.`；
  - toggle 分支：patternId `10015`（UIA_TogglePatternId），
    `getPattern(element,10015,'TogglePattern')`，调用 `_comSlot(pattern,3)`
    （IUIAutomationTogglePattern.Toggle，无参数，IUnknown后首方法），
    `_checkHr(hr,'IUIAutomationTogglePattern.Toggle')`，finally Release；
  - 保留最小化/disabled/offscreen/password(set_value)/只读(set_value)/
    unsupported pattern/唯一匹配/预算截断 fail-closed；不 retry/不激活/
    不恢复窗口/无原始键鼠坐标；toggle 不读/不接受 value。
- `observation_tools.dart`：
  - desktop_interact action schema enum `['invoke','set_value','toggle']`；
    value 描述标明仅 set_value；description 增加 `toggle (TogglePattern.Toggle,
    no value)`（当前979 chars，约245 token本地粗估；仅桌面 gate+有效 allowlist
    时注入，默认关闭零新增注入）；
  - `_desktopInteract` 参数校验允许 toggle；invoke/toggle 带 value 返回
    `$action does not accept a value.`；set_value 仍要求≤2000无NUL；
  - 审批 request 精确列 action `toggle`/selector/匹配元素，不列 value；
    toggle 不走密码/只读字段校验（密码控件若支持其它模式仍由平台 pattern缺失
    fail-closed）；批准后重验窗口身份/最小化；approval timeout/异常返回不确定
    提示不重试；原 invoke/set_value 语义不变。
- 无新工具/权限/依赖/存储/网络；不扩大 raw keyboard/mouse、桌面截图、
  Linux/macOS 行为；无新公共类型/导出。

## 2. 测试

- fixture `test/fixtures/win32_input_probe_window.dart`：新增真实 Win32
  `BUTTON 'Probe toggle'`，id110，style `BS_AUTOCHECKBOX (0x03)`，位置
  (210,310,170,32)；WM_COMMAND id110 → `_toggles++` 并 `_writeStatus('Toggled N')`。
- `desktop_input_tools_test.dart` 新真实 Windows test
  `desktop_interact performs real approved UIA toggle without value`：
  - 启动真实探针/allowlist/broker计数approved；
  - toggle+value pre-approval error、requests空；
  - 两次真实批准 toggle → isError false/action: toggle/UIA returned success/
    输出无 value=；轮询真实 UIA tree 分别看到 `Toggled 1`/`Toggled 2`；
    requests==2，最后审批 actions 含 toggle/automation_id="110"/无 value=；
    定向 passed。
  - 原 validation cases 更新 action click 错误文案 + 新 toggle带value负例。
- 新增1 test：adapters241→**242**，总测试355→**356**；format147、架构76不变。

## 3. 成本/风险/回滚

- R1+0 默认（gate关或allowlist空不注入）；gate开时 +toggle约34 chars/
  tuple枚举1值，约8 token本地粗估；只多一个已在用户确认范围内的语义动作；
  无存储/依赖/后台。
- TogglePattern 是标准 Windows checkbox/button 语义，真实探针验证两次切换；
  其它控件可能不暴露该 pattern → platform getPattern 失败 fail-closed，
  不做替代/回退。
- 回滚：移除 toggle enum/description/branch/fixture checkbox/test 恢复 LH-138。

## 4. 交付结果/验证

- 生产：Windows desktop_interact 新增 toggle，schema/审批/平台三处一致。
- 测试：真实 Win32 checkbox 两次 toggle证据 + value拒绝 +原invoke/set_value回归。
- 全量：**356 测试**通过（domain49/contracts2/adapters242/UI38/app25）、
  format147、架构76文件0违规、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.175；
  c4-controlled-input-acceptance-status 记录用户确认：macOS/Linux暂缓、
  Windows-first/其他方向confirmed。
- 本地提交（未 push/tag）：`<LH139_FEAT_HASH>` —
  `feat: add Windows UIA toggle action to desktop_interact`；随后
  `docs: close LH-139 desktop toggle pattern batch`。

## 5. 未验证与后续

- 未在真实第三方应用/其它 Windows 控件类型验证 TogglePattern 普遍可用性；
  未做桌面截图/Selection/Scroll/Expand/原始坐标/其他平台；无真实模型 A/B；
  完整 Windows-first CUA/工程深化待续。
