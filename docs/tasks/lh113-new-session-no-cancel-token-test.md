# LH-113 编程助手长程任务卡：新会话 pending approval 无 cancel-token 真实路径回归

> 状态：**已完成（2026-12-21）**。补强 LH-111：原 ApprovalGateway 把 cancel token
> 传给 broker.request，触发 approvalHandler 的 onCancel，可能让测试在 LH-111
> 修复前也通过；真实工具 broker.request 不传 cancel token，才是会挂起的路径。
> 增加 forwardCancel:false 的测试并确认旧代码会卡住/测试超时。

## 1. 背景/发现

- LH-111 UI 测试 `starting a new session while approval is pending denies input`
  使用 ApprovalGateway 默认把 gateway cancel 传给 broker.request；
  ChatController approvalHandler 注册 requestCancel listener，startNewSession
  的 activeCancel.cancel() 会触发 onCancel settle 成 cancelled，因此该测试
  可能在 LH-111 生产修复前也可通过，不能验证真实工具 pending 不传 cancel 时
  的挂起。
- 真实受控工具调用 `approvalBroker.request(approvalRequest)` 不传 cancel；
  startNewSession 若未主动 settle，completer 永不完成、旧 stream 挂起。

## 2. 改动（仅测试/文档）

1. `packages/slh_ui/test/support/chat_fakes.dart` ApprovalGateway 构造增加
   `{bool forwardCancel = true}` 与 final field；stream 中 broker.request 的
   cancel 为 `forwardCancel ? cancel : null`；原测试默认行为不变。
2. `chat_controller_test.dart` 新测试
   `starting a new session denies a pending approval that has no cancel token`：
   - ApprovalGateway(broker, forwardCancel:false)；send 后等待 pending；
   - startNewSession()；await turn；
   - 断言 decision approved=false、reason=`new_session`（无 cancel token 规范化为
     cancelled）、pendingInputApproval null、entries empty、isStreaming false、
     broker.hasHandler false。
3. 证据：临时移除 LH-111 生产 startNewSession settle 行后，新测试在 15s 外部
   timeout 下显示 did not complete/exit124；恢复生产修复后定向 15 tests通过。
   原 LH-111 cancel-forwarding 测试仍保留，共同覆盖 gateway 两种路径。
4. 全量门禁/文档/commit。

## 3. 明确不做

- 生产代码本轮不改变（LH-111 修复已存在）；不改工具/gateway/审批 schema；
  不新增依赖/prompt/权限。
- 不覆盖真实 Native UI 点击/CLI 端到端；仅 UI fake gateway 两路径。

## 4. 交付结果/验证

- `chat_fakes.dart` forwardCancel 开关；`chat_controller_test.dart` 新无
  cancel-token 回归；定向 chat_controller_test 15 tests全过。
- 全量：**334 测试**通过（domain47/contracts2/adapters225/UI35/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.139；LH-111 卡补记原测试
  默认 cancel token 路径限制。
- 本地提交（未 push/tag）：`<LH113_FEAT_HASH>` —
  `test: cover new-session approval without gateway cancel token`；随后
  `docs: close LH-113 no-cancel approval regression batch`。

## 5. 未验证与后续

- 未真实 UI/CLI 端到端；完整 CUA/工程深化待续。
