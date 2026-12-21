# LH-277 编程助手长程任务卡：已激活声明的只读 prompt 贡献计划

> 状态：**已完成（2026-12-22）**。用户回复“按你的建议做”，确认只做声明型
> prompt/tool 模板贡献、不允许插件代码/子进程/FFI/网络、逐次审批/预算/默认关/
> 不自动执行的最小边界。本轮实现只读 prompt 贡献计划，不注入模型请求。

## 1. 用户确认后的边界

- 允许的下一阶段仅声明型 prompt/tool 模板贡献；没有插件代码、子进程、FFI、
  原生 DLL、网络或后台常驻。未新增签名/来源认证门槛（保持本地未验证声明标记）；
  不改变现有持久化/备份/隐私边界。
- 激活/贡献必须遵守现有逐次审批 `SlhInputApprovalBroker`、manifest scope/budget、
  默认关闭；本轮只产出 plan 数据，尚未接入真实 host/模型请求/tool 注入；该接线
  仍需单独审批和后续切片验收。

## 2. 实现与安全边界

- adapters `capability_manifest_activation_service.dart` 新公开
  `InstalledCapabilityPromptPlan`（id/version/scope/promptFragments/
  declaredTokenCost）与 `InstalledCapabilityActivationService.
  planPromptContributionForLease(id, lease)`。
- 方法先要求 `gate.isActive(lease)` 且 lease.id==id；重新用 store
  `readInstalledManifest(id)` 取已校验声明（不信任调用方内存 manifest）；
  manifest id/version 必须等于 lease 且 allowedScopes 包含 lease.scope；返回
  unmodifiable promptFragments 与累计声明 token cost（声明成本非精确 tokenizer），
  总成本不得超过 manifest.maxPromptTokens；否则 null。篡改/格式错误由 store
  传播 FormatException。没有执行/网络/IO写/prompt或tool注入/UI/CLI/model请求。

## 3. 测试与限制

- 扩 `capability_manifest_activation_service_test.dart` +1（adapters309→**310**、
  总528→**529**）：激活成功后返回 id/version/scope/fragment id/content/
  declaredTokenCost8 的计划；错误 id/撤销后返回 null；安装了 v3 后旧 v2 租约
  计划返回 null，revoke 后重新审批 v3 返回版本3计划；篡改记录抛
  FormatException。定向该文件3/3通过；format/analyze无问题。
- 限制：仅声明型 prompt fragment 计划（manifest 尚无 tool template schema），
  无实际 prompt/tool 注入/模型请求变更/真实 host/Windows 桌面走查；仅Windows。

## 4. 验证与提交

- 全量（默认env，未设SLH_* gates/server路径；单次完整通过）：architecture106
  文件0违规、`flutter analyze`无问题、format205文件0改；domain95、contracts2、
  adapters310、UI48、app74，总计 **529** 测试；Windows Release成功（17.7s）。
- 本地提交（未 push/tag）：`f17ce1c` —
  `feat: plan bounded prompt contributions for active declarations`；随后 docs 收尾提交。

## 5. 提交

（待 docs commit 后填入 hash。）
