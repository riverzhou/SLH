# LH-279 编程助手长程任务卡：可注入的已批准能力动态上下文读取器

> 状态：**已完成（2026-12-22）**。新增 `CapabilityPromptContext`，将已激活
> 声明的 (id, lease) 映射组合为每次重新验证的 dynamic-context `String render()`；
> 可作为 `HarnessPromptAssembler.dynamicContextProvider` 的 callable，仍不接
> 模型请求、不改稳定前缀、无执行/注入以外的行为。

## 1. 实现与安全边界

- `capability_manifest_activation_service.dart` 新 `CapabilityPromptContext({
  required service, required Map<String,CapabilityActivationLease> leases})`：
  leases 构造时 Map.unmodifiable；`render()` 空→''，按 id 排序逐个调用
  `planPromptContributionForLease(id, lease)`，null（撤销/缺失/版本scope不匹配）
  跳过；`renderCapabilityPromptContribution` 返回空（超单个上限）跳过；合并后
  总长度 >12000 → ''（不返回部分合并）；无 active block→''；store tamper
  FormatException 仍传播。
- 只是 `String render()` provider；没有修改 HarnessPromptAssembler/模型请求/
  CLI/app wiring、无执行/网络/IO写/工具模板 schema。

## 2. 测试与限制

- 扩既有 `capability_manifest_activation_service_test.dart`（无新计数，仍
  adapters310/总529）：有效 lease 的 context.render() 等于单 plan 渲染文本；
  空 leases 返回''；`gate.revoke` 后同一 context.render() 为空。
- 定向该文件3/3通过；format/analyze无问题。限制：仅动态上下文读取器，尚未由
  app 构造/传入 assembler 或 CLI/UI 激活路径；无真实模型请求证据/桌面走查。

## 3. 验证与提交

- 全量（默认env，未设SLH_* gates/server路径；单次完整通过）：architecture106
  文件0违规、`flutter analyze`无问题、format205文件0改；domain95、contracts2、
  adapters310、UI48、app74，总计 **529** 测试；Windows Release成功（16.7s）。
- 本地提交（未 push/tag）：`8434cd8` —
  `feat: compose validated capability dynamic context provider`；随后 docs 收尾提交。

## 4. 提交

（待 docs commit 后填入 hash。）
