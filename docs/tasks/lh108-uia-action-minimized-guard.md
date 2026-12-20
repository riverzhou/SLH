# LH-108 编程助手长程任务卡：performWin32UiaAction 平台边界最小化保护

> 状态：**已完成（2026-12-21）**。在 LH-102 外层审批前/批准后 IsIconic guard
> 基础上，把最小化拒绝下沉到 UIA action 平台入口，覆盖 lookup 期间最小化的
> TOCTOU 窗口；真实最小化探针直接调用平台函数测试。不改工具/审批/描述。

## 1. 改动

1. `win32_desktop.dart` `performWin32UiaAction`：
   - 参数校验后、创建 UIA session 前检查 `isWin32WindowMinimized(hwnd)` →
     `Win32ObservationException('Window is minimized; no desktop action was performed.')`；
   - lookup 得到唯一 target 后、读取 enabled/pattern/调用 Invoke/SetValue 前
     再检查一次 `isWin32WindowMinimized(hwnd)` → `Window was minimized during
     lookup; no desktop action was performed.`；
   - 不恢复/激活/焦点，不改变 pattern/value/password/readOnly/disabled/
     bounds 逻辑。
2. 新真实测试 `desktop_input_tools_test.dart`：
   `performWin32UiaAction refuses a minimized window at the platform boundary`：
   启动 `minimized` 探针 → 直接调用平台 `performWin32UiaAction(hwnd,
   name:'Probe invoke',controlType:'Button',action:'invoke')` → 断言抛
   `Win32ObservationException` 且 message 含 minimized；读回 UIA tree 无节点
   含 Invoked（状态未变）。
3. 全量门禁/文档/commit。

## 2. 明确不做

- 不改 `findWin32UiaTargets` 只读 lookup（最小化窗口仍可只读观察，方便用户/
  模型看到窗口存在）；只保护写动作入口。
- 不改工具层 `_desktopInteract` 已有 pre/post guard；不新增工具/schema/描述/
  依赖/prompt/平台；不覆盖其他平台。
- 不宣称 lookup 与 pattern 调用之间的纳秒级 race 数学完全消除；平台入口
  pre-session + post-lookup 双 guard 缩小到仅剩极小调用窗口。

## 3. 成本/风险/回滚

- R1+0；每次 perform 增加两次 user32 IsIconic 调用（固定小开销）；无新依赖/
  存储/权限。最小化窗口此前可由平台直接调用（绕过工具层 guard）动作，现在
  明确拒绝；可见窗口行为不变。
- 回滚：移除两处 IsIconic guard/测试恢复 LH-107；无数据迁移。

## 4. 交付结果/验证

- 生产：`win32_desktop.dart` performWin32UiaAction 两处最小化 guard。
- 测试：新真实平台边界最小化测试；定向 desktop_input_tools_test 8 tests全过
  （原真实 Invoke/ValuePattern、password/readOnly/disabled、pre/post最小化、
  platform guard 均通过）。
- 全量：**329 测试**通过（domain45/contracts2/adapters224/UI33/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 文档：README/AGENTS/roadmap/architecture/quality §4.134。
- 本地提交（未 push/tag）：`<LH108_FEAT_HASH>` —
  `fix: guard minimized windows inside UIA action boundary`；随后
  `docs: close LH-108 UIA action guard batch`。

## 5. 未验证与后续

- 未做 lookup 后最小化的纳秒级真实竞态/其他窗口关闭/title变化；仍无 offscreen
  真控件/自定义 provider/第三方应用/UIA 阻塞超时/其他平台/真实模型质量 A/B；
  完整 CUA/工程深化待续。
