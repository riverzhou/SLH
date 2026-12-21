# LH-266 编程助手长程任务卡：经现有审批 broker 的能力会话启用租约

> 状态：**已完成（2026-12-22）**。为 ADR0014 的 session/task 启用安全边界补
> 纯 domain `CapabilityActivationGate`：必须经既有真实 `SlhInputApprovalBroker`
> 的单次 request/decision 批准，才产生不可伪造的 `CapabilityActivationLease`；
> 仅内存状态，无插件执行/提示注入/工具注入/IO/存储。

## 1. 实现与安全边界

- 新 `packages/slh_domain/lib/src/capabilities/capability_activation.dart`
  并在 `slh_domain.dart` 导出：
  - `CapabilityActivationLease` 私有构造，只暴露 id/version；不可由公开构造伪造；
  - `CapabilityActivationGate({required approvalBroker})`：内存 `_active` Map/
    disposed 标志；`isActive(lease)` 必须 identical 当前活动租约且 gate未dispose；
  - `activate(manifest,{cancel})`：gate disposed/无 session scope→null；已同 id
    同 version 返回原租约不再提示；同 id 不同 version 拒绝（需先 revoke）；否则
    构造 `SlhInputApprovalRequest(toolName:'capability_activate',target:'id@vN',
    actions:[...])` 展示声明名/权限（注明不等同授予）/scopes/声明budget/明确只
    创建内存会话租约且不执行代码/不授权/不注入prompt/tool；调用现有 broker.request；
    只有 approved 且 gate 未 dispose 才创建租约；denied/cancel/no surface/异常
    由 broker fail-closed 返回 null；`revoke(id)`/`revokeAll()`/`dispose()` 清空
    并使旧租约失效。
  - 无 UI/CLI wiring、无 prompt/tool 注入、无执行/加载/读取/写入/新依赖/权限。

## 2. 测试与限制

- 新 domain `capability_activation_test.dart` +3 tests（domain89→**92**、
  总519→**522**）：批准后租约 active、审批请求字段/权限/scopes/不执行说明、
  同版复用不重复审批、不同版拒绝、revoke 后旧租约失效并可重新获批；无 surface/
  denied/cancel/无 session scope fail-closed且不调用 handler；pending 审批期间
  gate.dispose 时迟到批准返回 null/租约无效。
- 定向该文件3/3通过；format/analyze无问题。限制：纯 domain 状态门，尚未接
  install store/manifest 校验、UI/CLI 审批 surface、持久化、真实 prompt/tool
  注入/插件执行/沙箱/过期时间；params不能替代声明校验；仅Windows。

## 3. 验证与提交

- 定向该文件3/3通过；format/analyze无问题。
- 全量尝试（默认env，清除SLH_* gates/server路径）：architecture105文件0违规、
  `flutter analyze`无问题、format203文件0改；domain92、contracts2、UI48、app73
  通过，Windows Release成功（19.4s）；**adapters未全通过**：4个既有真实浏览器
  观察测试超时/失败，`Headless browser screenshot timed out after 20s` 等；
  隔离重跑该文件后 concurrent screenshot test仍重复超时；无残留测试自有Chrome
  进程。未弱化断言。**文档已通过基线仍保留LH-265的519**，待环境恢复后重跑
  全量门；本轮新增domain tests 3项均已单独通过。
- 本地提交（未 push/tag）：`aba1fc7` —
  `feat: add approval-gated in-memory capability activation leases`；随后 docs 收尾提交。
- 复测：round73 隔离 concurrent headless screenshot test 1s 1/1通过，随后默认 env
  完整全量门单次通过：architecture105 文件0违规、`flutter analyze` 无问题、
  format203 文件0改；domain92、contracts2、adapters307、UI48、app73，总计
  **522** 测试；Windows Release 成功（17.4s）。先前失败为环境/时序问题，未弱化
  断言；基线更新为522。

## 4. 提交

（待 docs commit 后填入 hash。）
