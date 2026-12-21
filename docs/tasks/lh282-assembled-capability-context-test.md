# LH-282 编程助手长程任务卡：审批能力动态上下文进入 prompt 组装回归

> 状态：**已完成（2026-12-22，仅 test）**。扩展 CLI 能力测试，用真实
> `HarnessPromptAssembler.assemble` 验证获批 capability 与 working_set 动态区
> 进入 `dynamicContext`/`systemPrompt`，同时 stablePrefix 逐字节不变。

## 1. 测试内容

- 扩 `apps/slh_app/test/cli_capability_activation_test.dart` 成功用例（无新计数，
  仍app77/总532）：在 helper 批准获批 context + compose 后创建
  `HarnessPromptAssembler(stableInstructions:'STABLE_PREFIX_SENTINEL',
  dynamicContextProvider: combined)`；`assemble(SessionState(history:[]),
  Budget(4096,512))` 后：
  stablePrefix exact sentinel；dynamicContext 包含 WS_CONTEXT/RAW_PROMPT_SENTINEL/
  session-approved local declaration；systemPrompt 以 sentinel+空行开始。
- 仅 test，无生产/依赖/权限/存储/执行/网络变化；仍只声明型prompt片段动态上下文。

## 2. 验证与限制

- 定向该文件3/3通过；format/analyze无问题；format207/arch107不变。
- 限制：真实 assembler 输入/动态区验证，不是实际模型 HTTP 请求/真实交互终端
  子进程；无桌面走查；仍无 tool 模板/执行/沙箱。
- 回滚：移除新增断言/本卡/quality记录即回LH-281；无迁移。
- 全量（默认env，未设SLH_* gates/server路径；单次完整通过）：architecture107
  文件0违规、`flutter analyze`无问题、format207文件0改；domain95、contracts2、
  adapters310、UI48、app77，总计 **532** 测试；Windows Release成功（7.2s）。
- 本地提交（未 push/tag）：`746fb49` —
  `test: verify approved capability context in assembled prompt`；随后 docs 收尾提交。

## 3. 提交

（待 docs commit 后填入 hash。）
