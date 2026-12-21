# LH-147 编程助手长程任务卡：desktop_screenshot RECT 使用有符号坐标支持负位置窗口

> 状态：**已完成（2026-12-21）**。原 GDI RECT 四个字段 FFI 声明为 Uint32；
> 多显示器布局或窗口位于主屏左侧时 GetWindowRect 可返回负 left/top，导致
> 宽高计算/边界异常。改为 Int32，并用真实 SetWindowPos 移至 x=-120 的
> Win32 probe截图成功回归。

## 1. 修复（`win32_desktop_screenshot.dart`，R1+0/无接口/依赖/权限变化）

- `_Rect` 字段 left/top/right/bottom 由 `@Uint32()` 改为 `@Int32()`（与 Win32
  RECT 的 LONG/32-bit signed 一致）；`right-left`/`bottom-top` 支持负坐标正常
  得到正宽高；其它捕获/PNG/限制/释放/错误语义不变；无新增字段/公开类型。

## 2. 测试

- `desktop_input_tools_test.dart` 新 helper `_moveWindow(hwnd,x,y)` 通过 user32
  SetWindowPos(hwnd,nullptr,x,y,0,0,SWP_NOSIZE|SWP_NOZORDER=0x0005)。
- 新真实 Windows test
  `desktop_screenshot handles a window positioned at negative coordinates`：
  启动真实probe；移到(-120,120)；desktop_screenshot call→isError false/
  width480/height460；artifact存在/len>100；tearDown删artifact/停止probe；
  定向passed。原happens positive probe像素/拒绝测试保持。
- 新增1 test：adapters248→**249**，总测试362→**363**；format148、架构77不变。

## 3. 成本/风险/回滚

- 无新依赖/存储/权限/接口；RECT字段位宽不变仅signedness修正。
- 行为：负屏幕坐标窗口不再误算宽高/误拒绝；普通非负窗口结果相同。
- 回滚恢复Uint32/移除helper/new test/second doc lines恢复LH-146。

## 4. 交付结果/验证

- 生产：GDI RECT signed coordinates。
- 测试：真实负x坐标Win32 probe截图成功。
- 全量：**363 测试**通过（domain49/contracts2/adapters249/UI38/app25）、
  format148、架构77文件0违规、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.183。
- 本地提交（未 push/tag）：`<LH147_FEAT_HASH>` —
  `fix: capture desktop screenshots at negative coordinates`；随后
  `docs: close LH-147 signed RECT screenshot batch`。

## 5. 未验证与后续

- 仅单机Windows真实窗口移负x，不验证物理多显示器/跨屏/DPI/高DPI/负top/
  受保护/硬件加速窗口；其它平台/真实模型A/B未做；Windows-first CUA待续。
