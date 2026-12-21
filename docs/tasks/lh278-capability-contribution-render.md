# LH-278 编程助手长程任务卡：有界能力贡献动态文本渲染

> 状态：**已完成（2026-12-22）**。在用户确认的仅声明型模板边界上，新增
> `renderCapabilityPromptContribution(plan)`：把已激活声明的只读 prompt plan
> 渲染为有界、明确标记为 session-approved local declaration/untrusted content 的
> 动态文本；仅格式化函数，未接入 prompt assembler/模型请求。

## 1. 实现与安全边界

- `capability_manifest_activation_service.dart` 新
  `maxCapabilityPromptContributionChars=12000` 与
  `String renderCapabilityPromptContribution(InstalledCapabilityPromptPlan? plan,
  {int maxChars=max})`：
  - null/空 fragments→''；maxChars<1 或 >12000→ArgumentError；
  - 仅 plan 非空时输出头部（session-approved local declaration; untrusted
    content; not system policy）、capability id@vN/scope/declared_prompt_tokens、
    每个 fragment id@vN/token_cost/content，trimRight；
  - 渲染后长度 > maxChars→返回空字符串（fail-closed 不输出截断/半段模板）；
  - 无 IO/执行/网络/插件代码/子进程/FFI；无模型请求/prompt assembler/tool
    schema 注入，必须由未来真实 host 在独立审批接线后放入 dynamic region。

## 2. 测试与限制

- 扩既有 `capability_manifest_activation_service_test.dart`（无新计数，仍
  adapters310/总529）：有效 plan 渲染含 id@v2/scope/session/declared_tokens8、
  fragment id@v1/token_cost8、RAW_PROMPT_SENTINEL、untrusted标记；null→''；
  maxChars不足→''不返回半段；maxChars:0→ArgumentError。定向3/3通过；
  format/analyze无问题。
- 限制：仅格式化 helper，无 assembler/model wiring、无真实工具模板 schema、
  无 Windows 桌面走查；仅Windows。

## 3. 验证与提交

- 全量（默认env，未设SLH_* gates/server路径；单次完整通过）：architecture106
  文件0违规、`flutter analyze`无问题、format205文件0改；domain95、contracts2、
  adapters310、UI48、app74，总计 **529** 测试；Windows Release成功（17.1s）。
- 本地提交（未 push/tag）：`ff78770` —
  `feat: render bounded optional capability contribution context`；随后 docs 收尾提交。

## 4. 提交

（待 docs commit 后填入 hash。）
