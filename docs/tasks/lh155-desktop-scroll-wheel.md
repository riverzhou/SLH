# LH-155 编程助手长程任务卡：Windows desktop_scroll 审批后单格 up/down 滚轮消息

> 状态：**已完成（2026-12-21）**。在 LH-148 ScrollPattern 不受 Win32 ListBox
> 代理支持后，以 raw mouse wheel 最小切片补滚动方向：gated desktopRawMouse 下
> `desktop_scroll(hwnd,x,y,direction up/down)` 经 PostMessageW 发送一个 ±120
> WM_MOUSEWHEEL 到显式允许窗口；逐调用审批/客户区边界/窗口身份重验；无光标移动/
> 全局hook/焦点/激活/文本/旧 ScrollPattern。

## 1. 实现

- `win32_desktop_mouse.dart`：新 `_ClientPoint`、`postWin32ClientWheel(hwnd,x,y,
  {required bool up})`；ClientToScreen找屏幕点、wheelParam=(delta&0xffff)<<16，
  delta up120/down-120，screenParam；PostMessageW WM_MOUSEWHEEL0x020A到显式hwnd；
  客户端范围0..0xFFFF/Windows-only；失败false；原 click/drag helper保持。
- observation_tools desktopRawMouse=true同时追加 `desktop_scroll`；schema hwnd
  min1/x,y int0..4095/direction enum up/down required/additionalProperties false/
  readOnly=false/maxOutputChars4000；handler Windows/hwnd/坐标/direction/current
  visible nonminimized/allowlist/client bounds；逐调用审批 toolName desktop_scroll/
  bounded target/actions mouse wheel direction delta at client coords+one
  WM_MOUSEWHEEL only；denied零消息；批准后current/minimized/identity/client area
  重验；失败error未确认；成功提示read-only观察app行为；无新文件/依赖/存储/网络/
  app gate变化；format151/arch80不变。

## 2. 测试

- fixture WndProc WM_MOUSEWHEEL0x020A解析高word有符号delta写真实
  `Wheel up|down N`；_wheels累计。
- desktop_input_tools_test新真实Windows test `desktop_scroll posts approved single
  up and down wheel notches`：desktopRawMouse true找desktop_scroll；direction
  'sideways' preapproval error/requests空；批准up(100,100)→success含direction up；
  真实UIA tree `Wheel up 1`；批准down→`Wheel down 2`；requests2 toolName
  desktop_scroll/actions含120与mouse wheel down (-120)；定向passed。新增1 test：
  adapters254→**255**，总测试368→**369**；format151、架构80不变。

## 3. 成本/风险/回滚

- R1仅desktopInteract gate开时多一optional滚轮工具；一次审批一个±120 notch；
  无新依赖/存储/网络/光标/全局hook/旧ScrollPattern；不宣称通用滚动/定位。
- 真实目标app可能忽略或按自身滚动语义处理；不保证行为，仅消息/回调证据。
- 回滚移除wheel平台/工具/helper/fixture handler/new test/docs恢复LH-154。

## 4. 交付结果/验证

- 生产：有界Windows客户端单格滚轮desktop_scroll。
- 测试：真实probe WM_MOUSEWHEEL up/down状态证据。
- 全量：**369 测试**通过（domain49/contracts2/adapters255/UI38/app25）、
  format151、架构80文件0违规、`flutter analyze`无问题、Windows Release成功。
- 文档：README/AGENTS/roadmap/quality §4.193/本卡。
- 本地提交（未 push/tag）：`<LH155_FEAT_HASH>` —
  `feat: add approved Windows desktop scroll wheel tool`；随后
  `docs: close LH-155 desktop scroll wheel batch`。

## 5. 未验证与后续

- 仅自建WndProc窗口；未验证真实第三方/现代app/滚轮方向映射/滚动条/横向/多次/
  速度/高DPI/多显示器/其它平台/真实模型A/B；不恢复未实现ScrollPattern；
  Windows-first CUA/工程深化待续。
