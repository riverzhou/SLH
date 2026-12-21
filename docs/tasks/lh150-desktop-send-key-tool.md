# LH-150 编程助手长程任务卡：Windows desktop_send_key 审批后 Enter/Tab/Escape 单键输入

> 状态：**已完成（2026-12-21）**。用户已确认 Windows-first 其他方向推进；
> 新增有界 raw-key 最小切片：只向显式允许的可见非最小化 top-level 窗口 PostMessage
> WM_KEYDOWN/UP 一个 Enter/Tab/Escape；逐调用审批、无文本/修饰键/坐标/全局钩子/焦点。

## 1. 生产

- 新 platform/win32_desktop_key.dart（arch77→78）：`postWin32VirtualKey(hwnd,key)`，
  仅 Enter13/Tab9/Escape27；user32 PostMessageW WM_KEYDOWN0x0100(lParam1) 再
  WM_KEYUP0x0101(lParam0xC0000001)；只发到显式 hwnd；失败false；
  Windows-only/无坐标/全局hook/焦点/激活/文本。
- observation_tools：createControlledInputTools新可选 `desktopRawKeys=false`，
  仅true时追加 `desktop_send_key`（既有 `.single` 调用不变）；description
  **489 chars≈123 token本地粗估**；schema hwnd integer min1 + key enum
  Enter/Tab/Escape required，additionalProperties false，maxOutputChars4000；
  readOnly=false；`_desktopSendKey`：Windows/hwnd/key/currentTopLevel/nonminimized/
  allowlist校验；逐调用 SlhInputApprovalRequest toolName desktop_send_key target
  bounded hwnd/process/title actions press key + PostMessage only/one approval；
  denied/no surface零消息；批准后重验window title/process/minimized/current；
  postWin32VirtualKey；失败error delivery未确认；成功明确“Delivery of posted
  message is not confirmation of app behavior; verify with read-only observation”。
  不新增文本/组合键/其它键/鼠标坐标/全局hook/焦点/激活/无新依赖/存储/网络。
- app composition：chat_bootstrap与cli_code_session只在既有 desktopInteract gate
  （Windows+SLH_DESKTOP_INTERACT=1+有效SLH_DESKTOP_ALLOWLIST）下传
  desktopRawKeys: true；默认关闭不暴露；不改prompt资产/schema其他工具。

## 2. 测试

- fixture input probe WndProc处理WM_KEYDOWN0x0100：`_keyPresses++`、按VK写
  `Key Enter N`/`Key Tab N`/`Key Escape N`状态（真实窗口消息证据）。
- desktop_input_tools_test 新真实 Windows test
  `desktop_send_key sends approved Enter and Tab to the allowlisted window only`：
  broker approved requests记录；factory desktopRawKeys:true得到
  desktop_interact+desktop_send_key两工具；F5无效key pre-approval error/requests空；
  real Enter→UIA tree `Key Enter 1`；real Tab→`Key Tab 2`（累计按键计数）；
  requests2 toolName desktop_send_key/actions含press key Enter/Tab/target含hwnd+
  process；定向passed。新增1 test：adapters250→**251**，总测试364→**365**；
  新源码format148→149、架构77→78。

## 3. 成本/风险/回滚

- R1默认0；仅desktopInteract gate开时多工具description489 chars≈123 token本地
  粗估+小schema；仍无文本/修饰键/坐标/全局注入，单键一次审批单次post；
  不可确认应用行为，只证明消息投递到窗口；无新依赖/存储/网络。
- 风险：PostMessage可被目标窗口忽略/不改变现代控件；不替代真实键盘输入；已
  在文案/输出明确不确认应用行为并提示read-only观察。
- 回滚移除新platform文件/工具/factory参数/app两处传参/fixture key handling/test
  恢复LH-149。

## 4. 交付结果/验证

- 生产：有界Windows单键desktop_send_key + gated app wiring。
- 测试：真实probe Enter/Tab post消息+状态证据。
- 全量：**365 测试**通过（domain49/contracts2/adapters251/UI38/app25）、
  format149、架构78文件0违规、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.186。
- 本地提交（未 push/tag）：`<LH150_FEAT_HASH>` —
  `feat: add approved Windows raw key message tool`；随后
  `docs: close LH-150 desktop send key batch`。

## 5. 未验证与后续

- 只在自建WndProc窗口验证；未验证真实第三方应用/焦点子控件/键盘布局/Enter默认
  按钮行为/Tab导航/IME/模态窗口；不支持文本/组合键/鼠标坐标/全局输入；未做
  Linux/macOS/真实模型A/B；Windows-first CUA/工程深化待续。
