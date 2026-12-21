# LH-220 编程助手长程任务卡：真实 UIA 测试异步树等待预算

> 状态：**已完成（2026-12-21）**。仅测试侧：`desktop_input_tools_test.dart` 的
> 13 个 UIA 最终状态轮询把固定 5s（100×50ms）预算提高到 10s
> （`_uiaTreeConvergenceAttempts=200`）；不修改生产逻辑、批准/重验/动作/断言。

## 1. 证据与设计

- LH-214 全量门首次 adapters 运行：真实 Windows UIA
  `desktop_interact performs real approved UIA expand and collapse without value`
  在 Expand 返回 success 后，5s 轮询内未读到 `Dropdown open`；隔离复跑1s通过，
  随后默认完整套件通过。
- LH-219 全量门首次 adapters 运行：真实
  `desktop_send_key supports approved editing and navigation keys` 在 PageDown
  返回 success 后，5s 轮询内未读到 `Key PageDown 7`；隔离复跑1s通过，随后默认
  完整复跑02:36 +294 passed。
- 既有测试用 `win32.readWin32UiaTree(hwnd,maxDepth:8,maxNodes:100)` 反复读树，
  100次每次间隔50ms；这是跨进程 UIA 最终状态传播等待，不是业务认证/批准逻辑。
  并发真实工具套件下短暂超过5s属于已观测现象；测试仍需最终严格包含预期节点。
- 变更（test-only）：新增文件级注释/常量
  `_uiaTreeConvergenceAttempts=200`，把所有 `attempt < 100` 的 UIA 收敛轮询替换
  为常量（13处）；未改那个10次/300ms等无关 probe 初始化等待。每轮仍50ms、
  最多10s；超时仍失败，不skip、不重试整个业务调用、不弱化断言/权限/输出检查。

## 2. 验证

- 定向：`dart format`/`dart analyze` test 文件无问题；此前偶发的两个真实 UIA
  用例分别1s通过。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture93
  文件0违规、`flutter analyze` 无问题、format181 文件0改；domain87、contracts2、
  adapters294、UI38、app59，总计 **480** 测试；Windows Release 成功（33.4s）。
  本轮全量运行未复现 UIA 偶发。

## 3. 限制、成本、回滚

- 成本：仅代码测试常量/替换，无生产/依赖/schema/存储/prompt 变化；最坏等待由
  每循环5s到10s，但仅在 UIA 未到达预期状态时才发生，不改变通过路径耗时。
- 限制：更高预算减轻并发/慢机下的短暂传播延迟，不保证任何主机永不偶发；若
  真实 UIA 状态持续不更新，仍会在10s后真实失败。未改 LH-208 LSP timeout 或
  browser 重试逻辑；仅 Windows 实测。
- 回滚：移除常量注释并把13处改回 `attempt < 100` 即回 LH-219；无其他改动。

## 4. 验证与提交

- 本地提交（未 push/tag）：`a52a8d2` —
  `test: extend bounded UIA state polling on loaded hosts`；随后 docs 收尾提交。
