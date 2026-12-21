# LH-152 编程助手长程任务卡：Windows desktop_type_text 审批后 WM_CHAR 有界文本输入

> 状态：**已完成（2026-12-21）**。按用户 Windows-first / 其他方向确认，新增
> gated `desktop_type_text(hwnd,text)`：仅对显式允许的可见非最小化 top-level
> 窗口 PostMessageW WM_CHAR UTF-16 code-unit；文本1..200可打印非控制字符，
> 逐调用审批且从审批/证据/输出脱敏；无剪贴板/IME/修饰键/坐标/全局钩子/焦点。

## 1. 生产

- 新 platform/win32_desktop_text.dart（arch79→80/format150→151）：
  `postWin32TextChars(hwnd,text)`校验1..200 code units/非ASCII控制(<0x20或0x7F)，
  对每unit PostMessageW WM_CHAR0x0102 wParam=unit lParam1至显式hwnd；失败false；
  Windows-only；无依赖/网络/存储/剪贴板/IME/坐标/焦点/激活。
- observation_tools：createControlledInputTools新可选 desktopRawText=false；
  true才追加 desktop_type_text，schema hwnd min1 + text string min1 max200
  required/additionalProperties false，readOnly=false/maxOutputChars4000/description
  说明限制与delivery不保证app行为；handler：Windows/hwnd/非空≤200非ASCII控制/
  current visible nonminimized/allowlist；逐调用审批 request toolName
  desktop_type_text,target bounded hwnd/process/title,actions type text
  `<redacted: runes chars>` via WM_CHAR only/no clipboard...；denied零消息；批准后
  重验current/minimized/identity；postWin32TextChars；失败error未确认；成功输出
  text脱敏+长度、不泄露原文，提示需read-only观察；不新增其他动作。
- app chat_bootstrap/cli_code_session只在desktopInteract gate开时传
  desktopRawText:true；默认关闭不暴露/不改prompt资产与旧工具有关schema；
  无新依赖/网络/存储。

## 2. 测试

- fixture WndProc处理WM_CHAR0x0102累计_typed并写真实 `Typed <text> N` 状态。
- desktop_input_tools_test 新真实Windows test
  `desktop_type_text sends approved printable chars and redacts the payload`：
  broker approved计数；desktopRawText:true找desktop_type_text；空/换行/NUL文本
  pre-approval error/requests空；批准text 'Az9'→success、输出与审批actions都含
  `<redacted: 3 chars>`且不含 Az9；requests1 toolName desktop_type_text；
  轮询真实UIA tree状态 `Typed Az9 3`；定向passed。新增1 test：adapters252→**253**，
  总测试366→**367**；format151、架构80。

## 3. 成本/风险/回滚

- R1默认0；仅desktopInteract gate开时多desktop_type_text工具description~700+ chars
  /小型schema，文本payload脱敏不进入审批/输出；无依赖/存储/网络/剪贴板/IME。
- 风险：WM_CHAR可被目标忽略/非标准控件/Unicode代理对需app理解；不能保证app行为；
  文本可能包含敏感信息但只内存短暂Message queue/审批输出脱敏，未写日志/磁盘，
  不保证目标窗口自身历史/内存；不用于密码/剪贴板/IMEs。
- 回滚移除新platform文件/工具/factory参数/app两处传参/fixture WM_CHAR/test恢复LH-151。

## 4. 交付结果/验证

- 生产：有界Windows文本消息desktop_type_text + gate wiring + redaction。
- 测试：真实probe WM_CHAR状态+脱敏证据。
- 全量：**367 测试**通过（domain49/contracts2/adapters253/UI38/app25）、
  format151、架构80文件0违规、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.188。
- 本地提交（未 push/tag）：`<LH152_FEAT_HASH>` —
  `feat: add approved Windows desktop text message tool`；随后
  `docs: close LH-152 desktop text tool batch`。

## 5. 未验证与后续

- 仅在自建WndProc验证；未验证真实第三方/焦点子控件/键盘布局/IME/Unicode组合
  代理对/剪贴板/密码控件/模态窗口/高DPI/其它平台/真实模型A/B；Windows-first CUA/
  工程深化待续。
