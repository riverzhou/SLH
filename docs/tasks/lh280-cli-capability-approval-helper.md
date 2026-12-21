# LH-280 编程助手长程任务卡：CLI 能力声明终端审批 helper

> 状态：**已完成（2026-12-22）**。新增 app 层
> `activateCliCapabilityPromptContext`：显式 store path + 1..8 个唯一声明 id，
> 要求交互终端，逐个复用现有 `promptCliInputApproval` 终端审批；全获批才返回
> `CapabilityPromptContext`；尚未接 `slh_chat` flag/真实运行路径。

## 1. 实现与安全边界

- 新 `apps/slh_app/lib/src/cli_capability_activation.dart`：
  `activateCliCapabilityPromptContext({storePath,ids,hasInteractiveApproval,
  readLine,write})`：
  - 无交互终端/空store/ids非1..8/空id/重复id→FormatException；
  - 创建独立 `SlhInputApprovalBroker`+`CapabilityActivationGate`+
    `InstalledCapabilityActivationService`（显式 `Directory(storePath)`）；
  - 安装 handler→`promptCliInputApproval`（真实终端 readLine/write，y/yes/批准/
    同意才批准），逐id `activateInstalled`；任一返回null（denied/EOF/缺失/
    未允许scope）即写拒绝提示并返回null（不返回部分context）；成功返回
    `CapabilityPromptContext`；finally clearHandler/dispose broker；
  - 无插件代码/子进程/FFI/网络/工具/模型请求/存储写入；仍只声明型prompt片段。

## 2. 测试与限制

- 新 `apps/slh_app/test/cli_capability_activation_test.dart` +2（app74→**76**、
  总529→**531**）：真实temp store安装→readLine y→返回context.render()含
  cli.capability.alpha@v2/RAW_PROMPT_SENTINEL，write显示capability_activate/
  id@v2/in-memory session lease，源store bytes不变；readLine n→null+未获批准
  提示；缺失id不读终端→null；无终端/空ids/重复ids→FormatException。
  定向2/2通过；format/analyze无问题。
- 限制：仅helper，尚未接 slh_chat 的 --capability-store/--capability-id 或
  dynamicContextProvider；无实际模型请求/prompt接线/桌面走查；仅Windows。

## 3. 验证与提交

- 全量（默认env，未设SLH_* gates/server路径；单次完整通过）：architecture107
  文件0违规、`flutter analyze`无问题、format207文件0改；domain95、contracts2、
  adapters310、UI48、app76，总计 **531** 测试；Windows Release成功（4.4s）。
- 本地提交（未 push/tag）：`6d61b54` —
  `feat: add CLI terminal approval helper for capability declarations`；随后 docs 收尾提交。

## 4. 提交

（待 docs commit 后填入 hash。）
