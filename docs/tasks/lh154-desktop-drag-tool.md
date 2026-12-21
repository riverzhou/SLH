# LH-154 编程助手长程任务卡：Windows desktop_drag 审批后客户端左键拖动

> 状态：**已完成（2026-12-21）**。gated desktopRawMouse 下新增 `desktop_drag(hwnd,from_x,from_y,to_x,to_y)`：
> 只向显式 allowlist 可见非最小化窗口 PostMessageW move→left-down→held move→left-up；
> 四坐标须在当前客户端矩形内，逐调用审批/窗口身份与客户区重验；无光标移动/全局钩子/焦点/激活。

## 1. 实现

- `win32_desktop_mouse.dart` 新 `postWin32ClientLeftDrag`：客户端起终点0..65535，
  PostMessageW WM_MOUSEMOVE0x0200(no button,start)→WM_LBUTTONDOWN0x0201 wParam1
  →WM_MOUSEMOVE0x0200 wParam MK_LBUTTON1 end→WM_LBUTTONUP0x0202；仅Windows/显式hwnd/
  无其它按钮/无全局/无光标；原click helper保持。
- observation_tools `desktopRawMouse=true` 时同时追加 `desktop_drag`（既有desktop_click
 不变）；schema hwnd min1 + from_x/from_y/to_x/to_y integer0..4095 required，
  additionalProperties false/readOnly=false/maxOutputChars4000；handler Windows/
  hwnd/四坐标/current visible nonminimized/allowlist/真实客户区两边界；逐调用审批
  toolName desktop_drag/target bounded hwnd/process/title/actions left drag from client
  (start) to (end) inside WxH + PostMessage sequence；denied零消息；批准后重验current/
  minimized/identity/client area；失败error delivery未确认；成功提示需read-only观察；
  无新依赖/文件/存储/网络/全局输入/app gate变化。

## 2. 测试

- fixture：WM_LBUTTONDOWN记录down/start，WM_MOUSEMOVE且wParam&MK_LBUTTON且_buttonDown
  记录dragging/move，WM_LBUTTONUP在dragging状态写真实
  `Dragged startX,startY->moveX,moveY N`；普通click不进入dragging保持Clicked状态。
- desktop_input_tools_test 新真实Windows test
  `desktop_drag sends approved held-button movement between client points`：
  desktopRawMouse:true找desktop_drag；from_x=-1 preapproval error/requests空；批准
  (100,100)->(160,140)→success/含left drag completed/client坐标；requests1
  toolName desktop_drag/actions含drag路径；真实UIA tree `Dragged 100,100->160,140 1`；
  定向passed。新增1 test：adapters253→**254**，总测试367→**368**；
  format151、架构80不变。

## 3. 成本/风险/回滚

- R1仅desktopInteract gate开时多一drag工具小schema；一次审批一个有限左键拖拽；
  无新依赖/存储/网络/全局输入/其它键/连续坐标流/滚轮。
- 风险：PostMessage可被目标忽略/不等同真实低层鼠标输入；不保证app行为；未测试
  延迟/速度/中间多采样/修饰键/真实光标；失败不重试。
- 回滚移除desktop_drag平台/工具/helper/fixture拖拽状态/新test/docs恢复LH-153。

## 4. 交付结果/验证

- 生产：有界Windows客户端左键拖动desktop_drag。
- 测试：真实probe WM_MOUSEMOVE(MK_LBUTTON)状态证据。
- 全量：**368 测试**通过（domain49/contracts2/adapters254/UI38/app25）、
  format151、架构80文件0违规、`flutter analyze`无问题、Windows Release成功。
- 文档：README/AGENTS/roadmap/quality §4.192/本卡。
- 本地提交（未 push/tag）：`<LH154_FEAT_HASH>` —
  `feat: add approved Windows desktop drag tool`；随后
  `docs: close LH-154 desktop drag batch`。

## 5. 未验证与后续

- 仅自建WndProc窗口；不验证真实第三方/现代app/多采样轨迹/速度/延迟/拖放OLE/
  修饰键/滚轮/其它按钮/真实光标/高DPI/其它平台/真实模型A/B；Windows-first CUA待续。
