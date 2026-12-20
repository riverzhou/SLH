# LH-114 编程助手长程任务卡：审批结算清理 pending 引用与旧 stream 所有权

> 状态：**已完成（2026-12-21）**。对 LH-111/113 的后续防御性加固：
> `_settlePendingApproval` 结算后立即清空 `_pendingApprovalDecision`，避免
> 完成但尚未 finalize 的旧 completer 存在；旧 send 的 finally 只在仍拥有活跃
> `_activeAssistantId` 时才结算 `stream_ended`，防止已取消旧 stream 误结算新
> 会话的审批。新增跨会话衔接 UI 测试。

## 1. 改动（生产 + 测试）

- `packages/slh_ui/lib/src/chat/chat_controller.dart`：
  - `_settlePendingApproval` 完成 pending 后立刻 `_pendingApprovalDecision=null`
    （旧 approvalHandler finally 仍用 identical 守护，不清新 completer）；
  - send 的 finally：
    `if (_activeAssistantId == assistantId) _settlePendingApproval(denied stream_ended);`
    旧/已取消 stream finalize 时不再结算新会话的 pending approval；
    `approvalBroker?.clearHandler(approvalHandler)` 仍按 identity 只清新 stream
    未替换的旧 handler。
- 新 UI 测试 `a new session can request approval immediately after settling one`：
  ApprovalGateway(forwardCancel:false)，旧 send pending → startNewSession →
  `await Future<void>.delayed(Duration.zero)`（让 broker pending request 返回、
  active 释放）→ 新 send 立即创建新 pending → respondInputApproval(true) →
  `await Future.wait([oldTurn,nextTurn])`；断言 gateway decisions 2 个：
  old approved=false reason new_session、new approved=true；state pending null/
  isStreaming false、entries.last complete、broker.hasHandler false。
- 原 LH-111/113 等其他 UI 15 tests 保持；无新依赖/schema/prompt。

## 2. 观察/边界

- 本轮不把新增测试宣称能稳定复现旧 stream 误结算；没有 `Duration.zero` 时
  新 send 在 domain broker `_active` 尚未释放会按既有合同返回
  approval_in_progress，这是预期的重叠审批拒绝，不是 bug；测试按正常事件循环
  让旧 broker request 完成后立即发新请求。
- 生产两项是生命周期防御：清除已完成引用/用 assistant identity 限制 finally
  结算所有权；正常单会话审批行为不变。

## 3. 成本/风险/回滚

- R1+0；两处常量时间赋值/条件；无外部 API/依赖/存储。
- 回滚：移除两项赋值/guard 与新测试恢复 LH-113；无迁移。

## 4. 交付结果/验证

- 生产：`chat_controller.dart` settle 清引用 + send finally owner guard。
- 测试：新跨会话衔接测试；`chat_controller_test.dart` 16 tests全过。
- 全量：**335 测试**通过（domain47/contracts2/adapters225/UI36/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.140。
- 本地提交（未 push/tag）：`<LH114_FEAT_HASH>` —
  `fix: scope pending approval settlement to the active stream`；随后
  `docs: close LH-114 approval settlement ownership batch`。

## 5. 未验证与后续

- 未做真实 UI 多会话高速点击/CLI 端到端；未覆盖进程退出；完整 CUA/工程深化待续。
