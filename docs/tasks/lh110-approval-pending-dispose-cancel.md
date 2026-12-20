# LH-110 编程助手长程任务卡：审批等待期间 dispose/cancel 后拒绝迟到批准

> 状态：**已完成（2026-12-21）**。修复 domain `SlhInputApprovalBroker.request`
> 在 handler pending 时 broker.dispose()/CancelToken.cancel() 后迟到 approved
> 仍被接受的真实 fail-closed 漏洞；不改工具/审批 UI/CLI/schema/prompt。

## 1. 漏洞与修复

- 原 request：`_active=true; decision=await handler(request,cancel); if !approved...
  return decision; finally _active=false`。若等待期间 broker.dispose() 或
  cancel token 被 cancel，而 handler 之后返回 approved，request 仍返回 approved，
  工具可能继续执行输入，违反“取消/dispose 后不执行、approval 仅当前请求有效”。
- 修复：await handler 之后增加：
  - `if (_disposed) return denied('broker_disposed');`
  - `if (cancel?.isCancelled ?? false) return denied('cancelled');`
  - 然后才做 approved/deny 原因标准化；finally 仍 `_active=false`。
- 无新 API/依赖；保持单活动请求/不缓存审批；R1+0。

## 2. 新真实单元测试

`packages/slh_domain/test/input/input_approval_test.dart` 新
`broker fails closed when disposed or cancelled while approval is pending`：
- disposedBroker: handler 返回 pending future；request 开始后 active=true；
  broker.dispose()；pending.complete(approved()) → 结果 approved=false、
  reason=`broker_disposed`、isActive=false；再次 request 仍 broker_disposed。
- cancelledBroker: request 带 CancelToken；handler pending；cancel.cancel()；
  pending.complete(approved()) → approved=false、reason=`cancelled`、
  isActive=false。
- 原有 no surface/single-use/overlap/throw/pre-cancelled/disposed 测试保持。

## 3. 明确不做

- 不改 UI ChatController/CLI handler 的 cancel 逻辑、工具层审批后执行/重验；
  不新增 timeout/持久化审批记录/工具/schema/描述/prompt/依赖。
- 不声称覆盖所有原生进程退出/电源中断，仅 domain broker pending fail-closed。

## 4. 成本/风险/回滚

- R1+0；每次审批完成后多两个布尔检查（disposed/cancelled），开销可忽略。
- 行为改变：pending 时 dispose 后即使 handler 迟到批准也拒绝（安全期望）。
- 回滚：移除两处检查/新测试恢复 LH-109；不建议。

## 5. 交付结果/验证

- 生产：`packages/slh_domain/lib/src/input/input_approval.dart` await 后 dispose/
  cancelled 检查。
- 测试：新 domain 单测；定向 input_approval_test 3 tests全过。
- 全量：**331 测试**通过（domain46/contracts2/adapters225/UI33/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 文档：README/AGENTS/roadmap/architecture/quality §4.136。
- 本地提交（未 push/tag）：`<LH110_FEAT_HASH>` —
  `fix: reject late approval after dispose or cancellation`；随后
  `docs: close LH-110 pending approval fail-closed batch`。

## 6. 未验证与后续

- 仅 domain broker 单测；未做真实 UI 取消与迟到 handler 的端到端集成、进程退出/
  电源中断；完整 CUA/工程深化待续。
