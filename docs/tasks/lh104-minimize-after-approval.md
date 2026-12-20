# LH-104 编程助手长程任务卡：desktop_interact 批准后最小化竞态真实测试

> 状态：**已完成（2026-12-21）**。仅测试/文档；补上 LH-102 明确列为未验证的
> “批准后窗口才最小化”第二 guard 真实竞态路径。不改生产实现/schema/prompt/R1/
> 依赖。

## 1. 目标与改动

1. `desktop_input_tools_test.dart` 导入 `dart:ffi`，新增测试用 helper
   `_showWindow(hwnd, command)`（user32 `ShowWindow`）仅用于真实探针窗口状态；
   不进入生产依赖边界。
2. 新真实 Windows 测试
   `desktop_interact refuses a window minimized after approval`：
   - 正常启动可见探针；allowlist 包含探针进程；
   - broker handler 在返回 approved 前对探针调用 `_showWindow(hwnd, 6)`
     （SW_MINIMIZE），approvals++；模拟用户批准同时窗口被最小化；
   - 调用 `desktop_interact` invoke `Probe invoke`/Button；
   - 断言 isError=true、输出含 `minimized after approval` 与
     `no action was performed`、approvals==1；
   - 读回 `readWin32UiaTree(hwnd)`，断言没有节点 name 包含 `Invoked`（状态未变）。
3. 原有6 tests保持：参数、真实 Invoke/SetValue、拒绝/allowlist、审批前最小化、
   password/readOnly/disabled；全量门禁/文档/commit。

## 2. 明确不做

- 不改生产代码：LH-102 的第二 guard 已有；不新增描述/工具/依赖/prompt。
- 不覆盖所有窗口竞态（关闭/销毁/换标题/进程变化已有独立 revalidation 代码与
  测试）；不测试 UIA 阻塞超时/offscreen 真控件/第三方应用/其他平台。
- 测试 FFI 仅 `user32 ShowWindow` 操作临时探针窗口；不发送 raw 键鼠/坐标/输入。

## 3. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-104.1 | broker 批准时真实最小化探针窗口 | 输出 minimized after approval/no action，approvals1，UIA tree 无 Invoked | **已完成** |
| LH-104.2 | 全量门禁/文档 | 325 测试（adapters220）、format143、arch74、analyze/Windows Release；quality §4.130 | **已完成** |

## 4. 成本、风险与回滚

- R1 +0；仅测试/文档；新增测试约1s，使用已有临时探针进程并 tearDown kill；
  无真实文件/密钥/外网/生产代码改变。
- 回滚：删除 helper/new test 即恢复 LH-103；无迁移/生产影响。

## 5. 交付结果/验证

- `desktop_input_tools_test.dart`：dart:ffi+user32 ShowWindow helper 与新测试。
- 定向：`desktop_input_tools_test.dart -r expanded` 7 tests 全过。
- 全量：**325 测试**通过（domain45/contracts2/adapters220/UI33/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.130。
- 本地提交（未 push/tag）：`<LH104_FEAT_HASH>` —
  `test: cover minimize-after-approval desktop input race`；随后
  `docs: close LH-104 minimize race batch`。

## 6. 未验证与后续

- 仅审批后最小化真实竞态；仍无 offscreen 真控件/自定义 provider/第三方应用/
  UIA 阻塞超时/其他平台/真实模型质量 A/B；完整 CUA/工程深化待续。
