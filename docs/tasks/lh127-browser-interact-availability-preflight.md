# LH-127 编程助手长程任务卡：browser_interact 审批前检查浏览器可用性

> 状态：**已完成（2026-12-21）**。此前无 Chrome/Edge 时 browser_interact 仍先
> 展示审批请求，用户批准后才在 `_launchHeadlessBrowser` 报缺浏览器；新预检在
> 审批前失败，零审批/零请求/零浏览器，给出明确安装或 `SLH_BROWSER_PATH` 提示。

## 1. 修复（`observation_tools.dart`，R1+0/无 schema/prompt/依赖变化）

- `_browserInteract` 在 URL/actions/screenshot/timeout 参数校验通过后、构造
  SlhInputApprovalRequest / approvalBroker.request 前新增：
  `resolveBrowserExecutable(override: browserPath) == null` →
  `SlhToolResult.error('No Chrome/Edge executable was found for controlled browser
  input. Install one or set SLH_BROWSER_PATH; no approval or input was requested.')`。
- 复用只读观察工具同一 resolver（override→SLH_BROWSER_PATH→平台已知路径）；
  不接受工作区提供的命令/路径；无 schema/权限变化。
- 动作/敏感字段/URL/screenshot 校验顺序保持在这些参数校验之后；有浏览器时
  原审批与执行行为不变；拒绝/取消/无审批面仍零启动；不改变 `browser_snapshot`
  等只读工具行为。

## 2. 测试

- `controlled_input_tools_test.dart` 新
  `browser_interact checks browser availability before approval`：
  `browserPath: <workspace>/missing-browser.exe`（不存在）；broker 计数 handler；
  call URL + press Tab → isError、含 `No Chrome/Edge executable was found for
  controlled browser input` 与 `no approval or input was requested`、approvals=0。
  不依赖本机浏览器安装；定向 passed。
- 原首次真实通过审批 click/fill/press/save 测试重跑 passed（有浏览器时不变）。
- 新增1 test：adapters236→237，总数346→**347**。

## 3. 成本/风险/回滚

- R1+0；每次调用一次已有 executable resolve（参数校验后、审批前）；无新依赖/
  存储/权限/审批文本变化。
- 行为变化：无浏览器时不再浪费审批；有浏览器无变化。回滚：移除预检/新测试。

## 4. 交付结果/验证

- 生产：browser_interact availability preflight。
- 测试：新无浏览器 pre-approval 测试 + 原真实审批动作测试。
- 全量：**347 测试**通过（domain47/contracts2/adapters237/UI36/app25）、
  format145、架构75文件0违规、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.154。
- 本地提交（未 push/tag）：`<LH127_FEAT_HASH>` —
  `fix: check browser availability before approval`；随后
  `docs: close LH-127 browser availability preflight batch`。

## 5. 未验证与后续

- 仅以不存在 browserPath 测试无浏览器路径；未做真实 OS 缺失浏览器/权限拒绝/
  其他平台/真实模型 A/B；完整 CUA/工程深化待续。
