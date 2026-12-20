# LH-102 编程助手长程任务卡：desktop_interact 显式拒绝最小化窗口

> 状态：**已完成（2026-12-21）**。已获 C4 C/AB 全部授权。探索发现最小化窗口
> 的子控件 UIA `IsOffscreen` 仍为 false 且 Invoke 可成功，因此新增显式 Win32
> `IsIconic` guard，在审批前/批准后拒绝后台操作最小化窗口；不改变 UIA 语义
> 模式/schema/描述/依赖。

## 1. 问题/探索证据

- 先为 LH-98 的 offscreen 限制尝试最小化探针窗口（ShowWindow SW_MINIMIZE=6），
  期待 UIA 报告子节点 offscreen；真实测试却成功 Invoke（isError=false），说明
  最小化窗口的 UIA 元素 `CurrentIsOffscreen` 在本机仍为 false。仅依赖 UIA
  offscreen 不能保证用户可见的已授权窗口；模型可能对最小化窗口盲操作。
- 本轮撤掉“最小化=offscreen”的错误假设，改为显式 Win32 `IsIconic(hwnd)`：
  最小化窗口仍需用户手动恢复；工具不做 restore/激活/焦点，符合既有边界。

## 2. 修复

1. `win32_desktop.dart` 窄 FFI 层：
   - `_Win32DesktopApi` 新增 user32 `IsIconic` 绑定；
   - 公开 `bool isWin32WindowMinimized(int hwnd)`：无效/不存在 hwnd 返回 false
     （交由既有可见性/顶层/hwnd 校验拒绝），否则 `IsIconic !=0`。
2. `observation_tools.dart` `_desktopInteract`：
   - 审批前在 `isCurrentTopLevelWindow` 后检查 `isWin32WindowMinimized`，返回
     `Window <hwnd> is minimized; restore it before requesting desktop_interact;
     no action was performed.`，不请求审批/不查找 UIA/不动作；
   - 批准后重验窗口处再次检查，若批准期间被最小化返回
     `Approved window was minimized after approval; no action was performed.`
3. 测试 fixture `win32_input_probe_window.dart`：可选第二参数 `minimized`，
   ShowWindow 6 而非 5；`_startInputProbe({bool minimized=false})` 传参。
4. 新真实 Windows 测试 `desktop_interact refuses minimized windows before
   approval`：允许列表包含探针进程、broker 批准计数；对最小化探针窗口
   `invoke Probe invoke/Button` → isError、文本含 `is minimized` 及
   `no action was performed`、approvals==0。原真实 Invoke/SetValue/敏感/
   readOnly/disabled/拒绝/allowlist/预算测试保持。
5. 全量门禁/文档/commit。

## 3. 明确不做

- 不自动恢复/激活/不切换焦点；不新增 raw 键鼠/坐标；不新增工具/依赖/schema/
  描述/prompt（description 未增加“minimized”；行为 fail-closed 由工具错误说明）。
- 不宣称真实测试覆盖“批准后窗口才最小化”的竞态分支（代码有第二 guard，
  测试只覆盖审批前）；不覆盖其他平台/第三方应用/offscreen 真控件。

## 4. 成本、风险与回滚

- R1 +0；每次 desktop_interact 仅多一次 user32 `IsIconic` 查询（审批前+批准后）；
  无新权限/持久化/依赖。最小化窗口此前可能可盲操作，现在明确拒绝并让用户
  恢复；普通可见窗口行为不变。
- 回滚：移除 IsIconic 绑定/两处 guard/fixture参数/新测试，恢复 LH-101 行为；
  无数据迁移。

## 5. 交付结果/验证

- 生产：`win32_desktop.dart` IsIconic 绑定/isWin32WindowMinimized；
  `observation_tools.dart` 两处 guard。
- 测试：fixture minimized 参数/ShowWindow 6；新真实测试；定向 6 tests 全过。
- 全量（最终与 LH-103 同批）：**324 测试**通过（domain45/contracts2/adapters219/UI33/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 观察：compact 全量 adapters 首次暴露现有 bash 临时脚本碰撞串扰（详见 LH-103）；
  已在本轮修复并回归，不将其归为本功能逻辑失败或忽略。
- 文档：README/AGENTS/roadmap/architecture/quality §4.128。
- 本地提交（未 push/tag）：`<LH102_103_FEAT_HASH>`（与 LH-103 同批）—
  `fix: reject minimized desktop windows and isolate bash scripts`；随后
  `docs: close LH-102 and LH-103 robustness batches`。

## 6. 未验证与后续

- 未测试批准后最小化竞态/uia 阻塞超时/offscreen 真控件/自定义 provider/第三方
  应用/其他平台/真实模型质量 A/B；完整 CUA/工程深化待续。
