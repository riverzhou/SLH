# LH-159 编程助手长程任务卡：desktop_scroll 扩展横向 left/right 滚轮

> 状态：**已完成（2026-12-21）**。gated desktop_scroll 原 up/down 垂直轮
> 扩展 direction enum left/right；left/right 使用单独 WM_MOUSEHWHEEL0x020E ±120
> 单格 PostMessage；仍逐调用审批/客户区/窗口重验，无光标/全局hook/焦点/激活。

## 1. 改动

- `win32_desktop_mouse.dart` postWin32ClientWheel签名改为 required String
  direction；up/down→WM_MOUSEWHEEL0x020A（+120/-120），right/left→
  WM_MOUSEHWHEEL0x020E（+120/-120）；非法direction throw；ClientToScreen屏幕点/
  PostMessageW显式hwnd/范围/WinOnly不变。
- observation_tools desktop_scroll schema direction enum加left/right；handler验证
  error `direction must be up, down, left or right.`；delta映射±120；horizontal
  标记决定消息/审批与成功文案中的WM_MOUSEHWHEEL/WM_MOUSEWHEEL；其它审批/边界/
  重验保持；无新工具/文件/factory/app gate/依赖/网络/存储；format151/arch80不变。

## 2. 测试

- fixture WndProc处理WM_MOUSEHWHEEL0x020E：解析signed高word delta，_hwheels++，
  真实状态Hwheel right|left N。
- 既有真实test desktop_scroll扩展：invalid sideways期望更新为up/down/left/right；
  顺序批准up/down/left/right→真实状态Wheel up1/Wheel down2/Hwheel left1/
  Hwheel right2；requests4，last actions含mouse wheel right (120)与WM_MOUSEHWHEEL；
  原up/down证据保持；定向passed。无新增测试函数，总测试仍**370**（adapters256）。

## 3. 成本/风险/回滚

- R1仅gated desktop_scroll direction多个值/小幅description；一次审批一个±120
  horizontal notch；无新文件/依赖/存储/网络/全局输入/连续滚动。
- 真实app可忽略/按其横向滚动语义；不保证行为；仅post消息/回调证据。
- 回滚恢复垂直-only helper/schema/test/fixture/docs即可。

## 4. 交付结果/验证

- 生产：desktop_scroll四方向有界单格滚轮。
- 测试：真实probe WM_MOUSEWHEEL/WM_MOUSEHWHEEL四方向状态。
- 全量：**370测试**通过（domain49/contracts2/adapters256/UI38/app25）、format151、
  架构80文件0违规、`flutter analyze`无问题、Windows Release成功。
- 文档：README/AGENTS/roadmap/quality §4.204/本卡。
- 本地提交（未push/tag）：`<LH159_FEAT_HASH>` —
  `feat: support horizontal desktop scroll wheel`；随后
  `docs: close LH-159 desktop horizontal wheel batch`。

## 5. 未验证与后续

- 仅自建WndProc窗口；未验证真实第三方app/横向滚动条/Shift滚轮/多次/速度/高DPI/
  多显示器/其它平台/真实模型A/B；Windows-first CUA/工程深化待续。
