# LH-290 编程助手长程任务卡：声明型 prompt 路径完成后的 tool 模板决策门

> 状态：**等待用户决策（2026-12-22）**。用户确认的最小边界内，声明型
> prompt 片段路径已完成并验证；tool 模板的半边无法在“无插件代码/子进程/
> FFI/网络”的边界内安全落地（manifest 无工具模板 schema，也无真实工具执行桥）。
> 继续需要用户选择：停止 C6 于此，或另行授权受控 tool 模板/执行范围。

## 1. 已完成（用户确认边界内）

- 用户 2026-12-22 回复“按你的建议做”，确认仅声明型 prompt/tool 模板贡献、
  无插件代码/子进程/FFI/原生DLL/网络/后台常驻、逐次审批/预算/默认关闭/
  不自动执行；未新增签名门槛，持久化/隐私沿用现有显式 store。
- prompt 片段路径已闭环：LH-277 只读计划、LH-278 有界渲染、LH-279 动态上下文、
  LH-280 CLI 终端审批 helper、LH-281 `slh_chat --capability-store/--capability-id`
  接线、LH-282/283 真实 assembler+loopback 请求回归、LH-285 失效 fail-closed、
  LH-286/287 审批诚实文案与多 id 无部分 context、LH-288 禁用零残留、
  LH-289 撤销后下一轮移除。最新全量 **534 测试**（domain95/contracts2/
  adapters310/UI48/app79）、format207、arch107、Windows Release 成功。

## 2. 阻塞条件（本轮起持续记录）

- 当前 `CapabilityManifest` 只有 promptFragments，无 tool 模板 schema；直接
  向模型注入不可执行的 tool 声明会误导模型调用不存在工具，也不能算安全完成。
- 真正的 tool 执行/工具桥需要新的用户决定：允许哪些工具、执行权限如何逐次
  审批、是否允许子进程/工作区访问/FFI/网络、隔离与失败清理责任、审计留存；
  当前授权明确排除了插件代码/子进程/FFI/网络，故不能自行实现。
- 最近多个自动轮（LH-283–289）均记录“尚无 tool 模板 schema/工具执行/真实
  终端子进程 E2E/桌面走查”，阻塞条件持续存在；本轮不再以微测试替代决策。

## 3. 需要用户选择

1. **推荐：C6 声明型 prompt 片段路径至此收束**，不接受 tool 模板声明（避免
   假工具），后续转向其他已确认路线优先级；或
2. 另行书面授权 tool 模板声明+具体受控执行/审批/隔离/测试边界（新 ADR），
   并明确允许的能力与拒绝的权限；在此之前不实现 tool 执行/注入。

## 4. 提交

- 文档提交（未 push/tag）：`baf6a6d` —
  `docs: record tool template decision gate after prompt path completion`；随后 docs 收尾提交。
