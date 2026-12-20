# LH-109 编程助手长程任务卡：desktop_interact 批准后窗口标题变化真实测试

> 状态：**已完成（2026-12-21）**。仅测试/文档；补上 desktop_interact 批准后
> 重验的窗口 identity/title 变化 guard 的真实证据（与 LH-104 最小化竞态并列）。

## 1. 改动

- `desktop_input_tools_test.dart` 测试 helper `_setWindowText(hwnd, text)`：
  `package:ffi/ffi.dart` 的 `toNativeUtf16` + user32 `SetWindowTextW`，finally
  `calloc.free`；仅操作临时探针窗口，不进入生产 FFI 边界。
- 新真实 Windows 测试
  `desktop_interact refuses a window whose title changes after approval`：
  - 正常启动可见探针；allowlist 包含探针进程；
  - broker handler 在返回 approved 前 `approvals++`，调用
    `_setWindowText(hwnd, 'Changed title after approval')`；
  - 调用 desktop_interact invoke `Probe invoke`/Button；
  - 断言 isError=true、输出含 `changed identity after approval` 与
    `no action was performed`、approvals=1；
  - 读回 UIA tree 无节点 name 含 `Invoked`（状态未变）。
- 原 8 个 desktop tests 保持；全量门禁/文档/commit。

## 2. 明确不做

- 不改生产代码/schema/描述/prompt/依赖；不新增原键鼠/坐标；测试 FFI 只改
  临时窗口标题，无其他输入动作。
- 不覆盖进程替换/关闭 hwnd/其他窗口 identity 竞态真实路径；无其他平台。

## 3. 成本/风险/回滚

- R1 +0；新增真实测试约1s；teardown kill 探针。无持久化/外网/生产影响。
- 回滚：移除 helper/测试恢复 LH-108。

## 4. 交付结果/验证

- 测试：`desktop_input_tools_test.dart` 新 FFI SetWindowText helper 与标题变化测试；
  定向 9 tests 全过。
- 全量：**330 测试**通过（domain45/contracts2/adapters225/UI33/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.135。
- 本地提交（未 push/tag）：`<LH109_FEAT_HASH>` —
  `test: cover post-approval window title change race`；随后
  `docs: close LH-109 title mutation batch`。

## 5. 未验证与后续

- 仅真实标题变化的重验 guard；仍无进程替换/关闭 hwnd 真实竞态/offscreen 真控件/
  自定义 provider/第三方应用/UIA 阻塞超时/其他平台/真实模型质量 A/B；完整
  CUA/工程深化待续。
