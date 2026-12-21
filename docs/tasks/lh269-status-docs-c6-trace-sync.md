# LH-269 编程助手长程任务卡：近期 C6/trace 状态文档同步

> 状态：**已完成（2026-12-22，仅 docs）**。同步 README/AGENTS/roadmap 的近期
> C6 声明管理、审批激活租约及 trace --kind 状态；未改已验证的生产/测试代码。

## 1. 审计发现与更新

- 发现 README 功能条目停在 LH-251，AGENTS C6 段停在 LH-257（且旧句仍说声明
  卸载/UI 未实现），roadmap 缺 LH-262/263/266/267/268 的状态汇总；README 基线
  日期仍写 12-21 的 LH-267。
- 更新 README 最近验证标签为 2026-12-22 LH-267（后改状态标签至 LH-268）、新增
  LH-253–268 简明功能条目：只读 catalog 与重复id拒绝、会话 staged manifest、
  持久声明安装/升级/卸载 store（显式 root/≤64KiB/规范路径/原子回滚/fail-closed）、
  `slh_capabilities` CLI（显式 --store，0/64/65/66，全命令 --json v1）、设置
  对话框只读声明查看器、纯 domain `CapabilityActivationGate` 审批租约（无真实
  wiring/执行/注入）、trace `--kind` CLI/UI FilterChip；明确 **C6 真实安装/启用/
  执行/隔离/审批宿主仍未实现**。
- AGENTS C6 段补充 LH-258–268 同上摘要，更新旧“卸载/UI未实现”句为真实宿主/
  来源签名/权限执行/沙箱未实现；阶段标签更新至 LH-268。roadmap 仅最小基线标签
  改 LH-267→LH-268（保持 CRLF/原有格式，exit whitespace check通过）。

## 2. 验证与回滚

- 仅文档，无生产/测试/依赖改动；沿用 LH-268 已通过的全量基线 **524 测试**
  （domain93/contracts2/adapters307/UI48/app74）、format203、arch105 与
  Windows Release 成功；未重跑全量门。
- 限制：文档仍不声称完整插件宿主、真实执行、全语言/全平台；真实桌面走查仍
  等待 Computer Use 访问许可或用户手动验证。
- 回滚：撤销 README/AGENTS/roadmap 本批编辑及本记录即回 LH-268；无迁移。

## 3. 提交

- 文档提交（未 push/tag）：`52b0ea5` —
  `docs: sync recent C6 and trace status summaries`；无生产/测试改动。
