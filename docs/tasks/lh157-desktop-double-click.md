# LH-157 编程助手长程任务卡：desktop_click 可选 left double_click

> 状态：**已完成（2026-12-21）**。继续扩展 gated desktop_click：可选
> `double_click: true`（仅 left）发送一次左键 down/up/dblclk/up 消息到显式允许窗口；
> 仍逐调用审批/客户区边界/窗口身份重验，无真实光标/全局hook/焦点/激活/拖动/文本。

## 1. 改动

- `win32_desktop_mouse.dart` 新 `postWin32ClientDoubleClick(hwnd,x,y)`：
  PostMessageW WM_MOUSEMOVE0x0200→WM_LBUTTONDOWN0x0201 wParam1→WM_LBUTTONUP0x0202→
  WM_LBUTTONDBLCLK0x0203 wParam1→WM_LBUTTONUP0x0202到显式hwnd；0..65535/WinOnly；
  原click/drag/wheel helper保持。
- observation_tools desktop_click schema新增 optional boolean `double_click`默认false；
  handler runtime布尔校验/只允许left（right/middle+true preapproval error）；
  double时审批actions `left double-click at client...`，成功输出 double_click: true；
  single行为保持（输出新增double_click:false行）；无新工具/文件/factory参数/app gate/
  依赖/存储/网络；format151/arch80不变。

## 2. 测试

- fixture WM_LBUTTONDBLCLK0x0203解析坐标、_doubleClicks++并写真实
  `DoubleClicked x,y N`；driving down/up保留原Click状态。
- 既有真实test desktop_click扩展：right+double_click:true preapproval error且requests仍4；
  approved left double(170,160)→success double_click true；真实UIA tree状态
  DoubleClicked170,1601；requests5 actions含left double-click路径；原left/right/
  middle证据保持；定向passed。无新增test函数，总测试仍 **370**（adapters256）。

## 3. 成本/风险/回滚

- R1仅gated desktop_click schema多optional bool；一次审批一次left double；
  无新依赖/文件/全局输入/其它按钮double/拖动/三击。
- PostMessage可被忽略/应用无需CS_DBLCLKS也可能不识别；不保证真实app行为。
- 回滚移除平台double helper/schema/handler/fixture/测试扩展/文档恢复LH-156。

## 4. 交付结果/验证

- 生产：desktop_click可选left double-click。
- 测试：真实probe DoubleClicked状态与无效right double拒绝。
- 全量：**370 测试**通过（domain49/contracts2/adapters256/UI38/app25）、
  format151、架构80文件0违规、`flutter analyze`无问题、Windows Release成功。
- 文档：README/AGENTS/roadmap/quality §4.202/本卡。
- 本地提交（未 push/tag）：`<LH157_FEAT_HASH>` —
  `feat: add approved desktop double click option`；随后
  `docs: close LH-157 desktop double click batch`。

## 5. 未验证与后续

- 仅自建WndProc窗口；未验证真实第三方app/Windows双击时序/系统按键状态/三击/拖动/
  自定义class/高DPI/其它平台/真实模型A/B；Windows-first CUA/工程深化待续。
