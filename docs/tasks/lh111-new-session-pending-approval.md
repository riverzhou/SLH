# LH-111 编程助手长程任务卡：startNewSession 等待审批时清理 pending approval

> 状态：**已完成（2026-12-21）**。修复 UI `ChatController.startNewSession` 在
> 受控输入审批 pending 时未 settle approval 的挂起/旧面板生命周期漏洞；不改
> 工具/审批语义/CLI/依赖。

## 1. 漏洞与修复

- `startNewSession` 原直接 `_activeCancel?.cancel(); _activeActive...=null;
  _completedHistory=[]; state=ChatState(...)`，未调用 `_settlePendingApproval`。
  当 gateway/tool 等待 broker.request（ApprovalGateway 传 cancel token），
  startNewSession 取消 `_activeCancel` 会触发 ApprovalHandler 的 onCancel（若
  requestCancel 由工具传入）或仅挂起；若 requestCancel 为 null（真实工具当前
  `broker.request` 不传 cancel），pending completer 永不完成，旧 stream stuck，
  handler 仍占 broker直到 finally，且新 session state 可能丢失旧面板。
- 修复：`startNewSession` 首先 `_settlePendingApproval(denied('new_session'))`，
  再取消 activeCancel/重置状态。若 gateway 同时传 cancel token，domain LH-110
  await 后检查会把最终决定规范为 `cancelled`；无论如何 approved=false。
- 不改其它 cancelActive/respondInputApproval/stream finally 逻辑；
  `ChatController` 仅 UI 状态管理，R1+0/无依赖/无协议变更。

## 2. 新 UI 测试

`packages/slh_ui/test/chat_controller_test.dart` 新
`starting a new session while approval is pending denies input`：
- ApprovalGateway + SlhInputApprovalBroker；notifier.send 后等待 pendingInputApproval；
- 调 `startNewSession()`；`await turn`（修复前会挂起，测试会超时）；
- 断言 gateway.decisions.single approved=false、reason='cancelled'（new_session
  settle 后 activeCancel.cancel 触发的 domain 规范化）、state.pendingInputApproval
  null、entries empty、isStreaming false、broker.hasHandler false。
- 原审批等待批准/拒绝/取消三个 UI 测试保持。

## 3. 成本/风险/回滚

- R1+0；每次 startNewSession 多一次已 pending 时 complete denied，无 pending 时
  仅检查 null；不新增依赖/存储/权限。
- 回滚：移除 startNewSession 首行 settle 与 test 恢复 LH-110；不建议。

## 4. 交付结果/验证

- 生产：`packages/slh_ui/lib/src/chat/chat_controller.dart` startNewSession 先
  settle pending approval denied new_session。
- 测试：新 UI 测试；`chat_controller_test.dart` 14 tests通过。
- 全量：**332 测试**通过（domain46/contracts2/adapters225/UI34/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 文档：README/AGENTS/roadmap/architecture/quality §4.137。
- 本地提交（未 push/tag）：`<LH111_FEAT_HASH>` —
  `fix: settle pending approval when starting a new chat`；随后
  `docs: close LH-111 new-session approval cleanup batch`。

## 5. 未验证与后续

- 仅 test fake gateway UI 状态；未真实 CLI/Windows UI 点新会话+真实 browser/desktop
  tool 端到端；完整 CUA/工程深化待续。
