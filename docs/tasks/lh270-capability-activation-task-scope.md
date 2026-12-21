# LH-270 编程助手长程任务卡：能力激活租约 session/task scope

> 状态：**已完成（2026-12-22，纯 domain 小幅扩展）**。在 LH-266 会话启用租约
> 上补 ADR0014 的 session/task 两种作用域：`activate` 显式 `scope`（默认
> session），必须为该 manifest 的 allowedScopes 且仅限 session/task；scope 写入
> 不可伪造租约与审批动作；相同 id 不同 scope 不能复用租约；仍无执行/注入/IO。

## 1. 实现

- `CapabilityActivationLease` 新 `scope:CapabilityScope`；`CapabilityActivationGate.activate`
  新可选 `scope = CapabilityScope.session`；当前已 active id 同 version 且同 scope
  返回 existing，不同 version/scope 返回 null（需 revoke 后重新审批）；传入
  global/profile 或 manifest 未允许的 scope 时不调用审批 handler，返回 null。
- `SlhInputApprovalRequest.actions` 改按实际 scope 写 `for this session/task only`
  与 `in-memory session/task lease`，仍展示声明/permissions/allowed scopes/
  budget 并不执行/不授权/不注入；target 仍 `id@vN`（现有审批显示契约不变）。
  dispose/revoke/revokeAll/no handler/denied/cancel 仍 fail-closed。
- 仅 domain 状态 gate；无真实 host/执行/注入/存储/IO/新依赖/权限/UI wiring。

## 2. 测试与限制

- 扩 `capability_activation_test.dart` +1 test（domain93→**94**、总524→**525**）：
  manifest允许 session+task，global scope 返回 null 且 handler 调用0；task scope
  经审批返回 scope=task、actions含 `for this task only`/`in-memory task lease`；
  同id再用session返回null且不再审批（calls仍1）；revoke后session获批 scope=
  session（calls2）。原有4 tests（含默认session与无session scope拒绝）继续。
  定向该文件4/4通过；format/analyze无问题。
- 限制：纯domain；已存在租约互斥（同id不能同时task与session）；无真实过期
  时间/持久化/执行/注入/wiring/UI审批；仅Windows。

## 3. 验证与提交

- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture105
  文件0违规、`flutter analyze` 无问题、format203 文件0改；domain94、contracts2、
  adapters307、UI48、app74，总计 **525** 测试；Windows Release 成功（27.6s）。
- 本地提交（未 push/tag）：`04f98f5` —
  `feat: support task-scoped approval-gated capability leases`；随后 docs 收尾提交。

## 4. 提交

（待 docs commit 后填入 hash。）
