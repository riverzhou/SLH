# LH-151 编程助手长程任务卡：Windows desktop_click 审批后客户端左键单次点击

> 状态：**已完成（2026-12-21）**。用户已确认 Windows-first raw mouse 方向；
> 新增有界最小切片 `desktop_click(hwnd,x,y)`：只向显式允许窗口 PostMessage
> 客户端坐标的 WM_MOUSEMOVE/WM_LBUTTONDOWN/WM_LBUTTONUP 一次左键点击；
> 无光标移动/全局钩子/焦点/激活/右键中键/双击/拖动/文本。

## 1. 生产

- 新 platform/win32_desktop_mouse.dart（arch78→79/format149→150）：
  `win32ClientSize(hwnd)` GetClientRect 返回正宽高；
  `postWin32ClientLeftClick(hwnd,x,y)`消息点 `(y<<16)|x`，WM_MOUSEMOVE0x0200
  wParam0/WM_LBUTTONDOWN0x0201 wParam1/WM_LBUTTONUP0x0202 wParam0 PostMessageW
  到显式 hwnd；坐标0..0xFFFF/WinOnly；无光标/钩子/焦点/激活。
- observation_tools：createControlledInputTools新可选 `desktopRawMouse=false`，
  true时追加 `desktop_click`（既有 factory调用不变）；schema hwnd integer min1+
  x/y integer 0..4095 required/additionalProperties false，readOnly=false，
  maxOutputChars4000；handler：Windows/hwnd/x/y/current visible nonminimized/
  allowlist/GetClientRect bounds；逐调用审批 request toolName desktop_click,
  bounded target/actions left click at client(x,y) inside WxH+PostMessage only；
  denied零消息；批准后重验current/minimized/identity/client area再次检查；post
  失败error delivery未确认；成功不确认应用行为并提示read-only验证。
- app chat_bootstrap/cli_code_session只在既有 desktopInteract gate开时传
  desktopRawMouse:true；不默认暴露/不改其它工具schema/prompt资产；无新依赖/网络/
  存储/坐标注入外部。

## 2. 测试

- fixture WndProc处理 WM_LBUTTONDOWN0x0201：x=lParam低16/y高16，累计click并写
  `Clicked x,y N` 真实状态。
- desktop_input_tools_test 新真实 Windows test
  `desktop_click posts approved client clicks only inside the window bounds`：
  broker approved计数；desktopRawMouse:true找到desktop_click；x=-1/y=5000/实际
  窗口client外(400,459)均pre-approval error/requests空；真实批准(100,100)→UIA
  tree `Clicked 100,100 1`；真实批准(120,130)→`Clicked 120,130 2`；requests2
  toolName desktop_click/actions含客户端坐标/target含hwnd；定向passed。
  新增1 test：adapters251→**252**，总测试365→**366**；format150、架构79。

## 3. 成本/风险/回滚

- R1默认0；仅desktopInteract gate开时多desktop_click工具description/schema，
  约数百字符/小整数参数；单次左键消息/单次审批；无依赖/存储/网络/真实光标移动。
- 风险：PostMessage可被目标窗口忽略/不触发真实输入路径；不保证应用行为，只证明
  消息投递/窗口回调；输出明确需read-only观察。不支持右键/中键/双击/拖动/修饰键。
- 回滚移除新平台文件/工具/factory参数/两处app传参/fixture click handler/test
  恢复LH-150。

## 4. 交付结果/验证

- 生产：有界Windows客户端左键desktop_click + app gate wiring。
- 测试：真实probe坐标/状态证据。
- 全量：**366 测试**通过（domain49/contracts2/adapters252/UI38/app25）、
  format150、架构79文件0违规、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.187。
- 本地提交（未 push/tag）：`<LH151_FEAT_HASH>` —
  `feat: add approved Windows desktop click message tool`；随后
  `docs: close LH-151 desktop click batch`。

## 5. 未验证与后续

- 仅在自建WndProc窗口验证，未验证真实第三方/现代应用/焦点子控件/右键中键/拖动/
  双击/全局输入/真实光标；无文本/键盘组合/其它平台/真实模型A/B；Windows-first
  CUA/工程深化待续。
