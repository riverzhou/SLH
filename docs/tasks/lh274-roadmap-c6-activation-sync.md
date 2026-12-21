# LH-274 编程助手长程任务卡：roadmap 同步 C6 声明读取→审批租约链

> 状态：**已完成（2026-12-22，仅 docs）**。将 LH-266–273 的 C6 里程碑补入
> `docs/roadmap.md` 的 C6 段；不改变已验证代码/测试/基线。

## 1. 更新内容

- 在 LH-264 只读 UI 摘录后追加 LH-266–273 摘要：纯 domain
  `CapabilityActivationGate`/`CapabilityActivationLease` 经现有
  `SlhInputApprovalBroker` 审批；session/task scope、异 scope 需 revoke；
  重叠审批/revokeAll 回归；store `readInstalledManifest` 的可信读取边界；
  `InstalledCapabilityActivationService` 仅激活经校验的已安装声明；adapters
  测试307→309、总526→528、format205、arch106；明确仍无真实 host wiring/
  prompt/tool 注入/权限授予/插件执行/隔离沙箱。
- 仅 roadmap 文档；保持其 CRLF 与最小 diff，不改生产/测试/基线数字。

## 2. 验证与回滚

- 仅 docs，无生产/测试/依赖改动；沿用 LH-273 已通过全量基线 **528测试**
  （domain95/contracts2/adapters309/UI48/app74）、format205、arch106、
  Windows Release 成功；未重跑全量门。
- 回滚：移除本段/本卡即回 LH-273；无迁移。

## 3. 提交

- 文档提交（未 push/tag）：`4576514` —
  `docs: sync C6 approval and verified read milestone in roadmap`；无生产/测试改动。
