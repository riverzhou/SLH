# LH-275 编程助手长程任务卡：已安装激活服务租约复用/撤销生命周期回归

> 状态：**已完成（2026-12-22，仅 test）**。扩 LH-273 的
> `InstalledCapabilityActivationService` 测试，验证服务协作下 gate 的租约复用、
> revoke 失效与再次审批；不改生产代码。

## 1. 测试内容

- 扩 `packages/slh_adapters/test/code/capability_manifest_activation_service_test.dart`
  既有成功用例（无新计数，仍adapters309/总528）：首次获批后再次
  `service.activateInstalled('vendor.plugin.alpha')` 返回 identical 原租约且审批
  requests仍1；`gate.revoke('vendor.plugin.alpha')` 后 `isActive(lease)` false；
  再次activate产生新租约（非 identical）且 `isActive` true、requests2。
- 仍仅实际store读取→验证→gate审批→内存租约；无执行/注入/IO写/真实宿主wiring。

## 2. 验证与回滚

- 定向该文件2/2通过；format/analyze无问题；仅test，无生产/依赖/权限/存储变更；
  format205/arch106不变。
- 回滚：移除新增断言/本卡/quality记录即回LH-274；无迁移。
- 全量（默认env，未设SLH_* gates/server路径；单次完整通过）：architecture106
  文件0违规、`flutter analyze`无问题、format205文件0改；domain95、contracts2、
  adapters309、UI48、app74，总计 **528** 测试；Windows Release成功（24.0s）。
- 本地提交（未 push/tag）：`797f4dd` —
  `test: cover installed activation lease reuse and revocation`；随后 docs 收尾提交。

## 3. 提交

（待 docs commit 后填入 hash。）
