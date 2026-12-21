# LH-271 编程助手长程任务卡：能力激活重叠审批/revokeAll 回归

> 状态：**已完成（2026-12-22，仅 test）**。为 LH-266/270 的
> `CapabilityActivationGate` 补单活动审批与全量撤销的 domain 回归，不改生产。

## 1. 测试内容

- 扩 `packages/slh_domain/test/capabilities/capability_activation_test.dart`
  +1 test（domain94→**95**、总525→**526**）：fake approval handler 挂起返回
  Completer；首个 activation.sample 发起审批后，第二个不同 id
  activation.other 的 `gate.activate` 在首审批完成前立即返回 null（现有
  `SlhInputApprovalBroker` 单活动返回 approval_in_progress，未调用 handler），
  targets 只含 `activation.sample@v1`；完成首个审批后仅首个租约 active；
  `gate.revokeAll()` 后该租约 `isActive=false`。测试 helper 增可选 id 参数。
- 无生产代码/依赖/权限/存储/执行/注入变化；仍纯 domain 状态 gate。

## 2. 限制与验证

- 限制：仅验证单 gate 单 broker 的顺序重叠边界；无真实 UI/CLI 审批 surface
  接线、宿主/执行/注入、过期时间、持久化；仅 Windows 测试。
- 回滚：移除新增 test/本卡/quality 记录即回 LH-270；无迁移。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture105
  文件0违规、`flutter analyze` 无问题、format203 文件0改；domain95、contracts2、
  adapters307、UI48、app74，总计 **526** 测试；Windows Release 成功（6.8s）。
- 本地提交（未 push/tag）：`3be7fe2` —
  `test: cover overlapping capability approvals and revokeAll`；随后 docs 收尾提交。

## 3. 提交

（待 docs commit 后填入 hash。）
