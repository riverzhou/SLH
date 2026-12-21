# LH-153 编程助手长程任务卡：desktop_click 支持 left/right/middle 单次点击

> 状态：**已完成（2026-12-21）**。扩展现有 gated desktop_click：新增可选
> `button enum left/right/middle` 默认left；仍只向显式允许窗口客户端坐标
> PostMessage 一次对应按钮 down/up；逐调用审批/窗口重验/无光标/无钩子/无拖动。

## 1. 改动

- `win32_desktop_mouse.dart`：新 `postWin32ClientButtonClick(hwnd,x,y,button)`；
  left→WM_LBUTTONDOWN0x0201 MK_LBUTTON1/UP0x0202；right→0x0204 wParam2/0x0205；
  middle→0x0207 wParam0x10/0x0208；先WM_MOUSEMOVE0x0200；无效button throw；
  旧`postWin32ClientLeftClick`委托保持。
- `observation_tools.dart` desktop_click schema新增可选button enum left/right/
  middle（默认left）；invalid button pre-approval error `left, right or middle`；
  审批actions与成功率输出标button；平台调用新helper；其他边界/审批/脱敏/
  allowlist/client bounds/窗口重验保持；无新工具/参数到factory/app（同一gate）。
- 无新文件/依赖/存储/网络/坐标移动/全局hook；format151/arch80不变。

## 2. 测试

- 既有真实测试 `desktop_click posts approved client clicks only inside the
  window bounds`扩展：额外invalid button `back` pre-approval error且requests仍2；
  approved right(150,140)→真实WndProc WM_RBUTTONDOWN状态`RightClicked 150,140 3`；
  approved middle(160,150)→`MiddleClicked 160,150 4`；requests4且对应actions含
  right/middle click/坐标；原两次left证据保持。定向passed；无新测试函数，
  总测试仍 **367**（adapters253）。
- fixture新增WM_RBUTTONDOWN0x0204/WM_MBUTTONDOWN0x0207状态及累计click计数。

## 3. 成本/风险/回滚

- R1+0（仅desktopInteract gate开时的desktop_click schema多一个optional enum，
  小成本）；一次审批一个按钮一次消息；不实现double-click/drag/修饰键/全局输入。
- 不保证目标app行为，仅消息/窗口回调证据；不支持其它坐标/真实光标。
- 回滚恢复旧平台left-only/schema/审批文案/test扩展/fixture handler即可。

## 4. 交付结果/验证

- 生产：desktop_click left/right/middle 单次点击。
- 测试：真实probe left/right/middle状态+invalid button/审批。
- 全量：**367 测试**通过（domain49/contracts2/adapters253/UI38/app25）、
  format151、架构80文件0违规、`flutter analyze` 无问题、Windows Release 成功。
- 文档：quality §4.190/本卡；README简注。
- 本地提交（未 push/tag）：`<LH153_FEAT_HASH>` —
  `feat: support right and middle desktop clicks`；随后
  `docs: close LH-153 desktop click buttons batch`。

## 5. 未验证与后续

- 仅自建WndProc窗口验证；未验证真实第三方/现代app/双击拖动/键盘修饰/真实光标/
  高DPI/其它平台/真实模型A/B；Windows-first CUA/工程深化待续。
