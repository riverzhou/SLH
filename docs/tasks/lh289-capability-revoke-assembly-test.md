# LH-289 编程助手长程任务卡：撤销后下一轮组装动态区移除能力贡献回归

> 状态：**已完成（2026-12-22，仅 test）**。扩展现有 loopback 成功用例：批准并
> 组装使用后调用公开 `context.service.gate.revoke(id)`，确认 context.render 空、
> 组合 provider 仅剩 working_set，再次 `HarnessPromptAssembler.assemble` 的动态区
> 不再含能力文本，stable prefix 不变。

## 1. 测试内容

- 扩 `apps/slh_app/test/cli_capability_activation_test.dart` 既有 loopback test
  （无新计数，仍app79/总534）：在禁用路径第二轮请求后，
  `context!.service.gate.revoke('cli.capability.alpha')`；`context.render()`→'';
  `combined()`→`WS_CONTEXT_SENTINEL`；`assembler.assemble(...)`
  stablePrefix仍sentinel、dynamicContext含WS_CONTEXT、不含RAW_PROMPT_SENTINEL/
  session-approved local declaration。证明租约撤销对下一次组装即时生效。
- 仅test，无生产/依赖/权限/存储/执行/网络变化。

## 2. 限制与验证

- 定向该文件5/5通过；format/analyze无问题；format207/arch107不变。
- 限制：组装层回归而非真实终端/模型HTTP全链路；无桌面走查；仍仅声明型prompt片段。
- 回滚：移除新增断言/本卡/quality记录即回LH-288；无迁移。
- 全量（默认env，未设SLH_* gates/server路径；单次完整通过）：architecture107
  文件0违规、`flutter analyze`无问题、format207文件0改；domain95、contracts2、
  adapters310、UI48、app79，总计 **534** 测试；Windows Release成功（4.3s）。
- 本地提交（未 push/tag）：`8971903` —
  `test: cover capability revocation in next assembled prompt`；随后 docs 收尾提交。

## 3. 提交

（待 docs commit 后填入 hash。）
