# LH-281 编程助手长程任务卡：slh_chat 能力声明 flags 与动态上下文接线

> 状态：**已完成（2026-12-22）**。`slh_chat` 新增显式 `--capability-store <dir>`/
> 可重复 `--capability-id <id>`；在 gateway/网络请求前要求交互终端逐 id 审批，
> 批准后将 `CapabilityPromptContext.render` 与 working_set 动态上下文组合传给
> `HarnessPromptAssembler.dynamicContextProvider`。默认未提供 flags 时零变化。

## 1. 实现与安全边界

- `slh_chat.dart` 新 flags 与帮助：`--capability-store` 必须与 1..8 个
  `--capability-id` 同用、空 store/id/超数量抛受控 FormatException；`_Options`
  保存 `capabilityStore`/capabilityIds。
- 在 codeSession 创建后、trace/summary/gateway 构造前调用 LH-280 的
  `activateCliCapabilityPromptContext`：`hasInteractiveApproval=options.prompt==null
  && stdin.hasTerminal`，readLine=stdin、write=stderr；FormatException/
  FileSystemException/返回null→stderr提示并退出64（不创建 gateway/网络请求）。
- `composeCliDynamicContextProviders`：workingSet+capability provider 都没有→
  null（保持旧无 provider）；有则 trim 后非空依次连接 `\n\n`；`_ChatSession`
  收到组合 provider→HarnessPromptAssembler.dynamicContextProvider；稳定前缀
  不变；只声明型 prompt 片段，无插件执行/工具注入/子进程/FFI/网络。

## 2. 测试与限制

- 扩 `cli_capability_activation_test.dart` +1（app76→**77**、总531→**532**）：
  bundled Dart真实子进程验证仅 `--capability-id`/仅 `--capability-store`/
  `--capability-store=` 均 exit64/stdout空；真实 workspace+store+loopback fake
  model 但无交互终端（带单条prompt）→exit64/stderr含“需要交互终端批准”（helper
  在gateway/网络前拒绝）。既有 helper 测试同时验证 compose 的workingSet+cap组合、
  空workingSet只留cap、两者都空→null。定向3/3通过；format/analyze无问题。
- 限制：未做真实交互终端模型请求/响应或 Windows 桌面截图走查；无 tool 模板 schema、
  无第三方 LLM 调用；仅Windows。

## 3. 验证与提交

- 全量（默认env，未设SLH_* gates/server路径；单次完整通过）：architecture107
  文件0违规、`flutter analyze`无问题、format207文件0改；domain95、contracts2、
  adapters310、UI48、app77，总计 **532** 测试；Windows Release成功（7.4s）。
- 本地提交（未 push/tag）：`bed904b` —
  `feat: wire approved capability context into CLI dynamic prompt`；随后 docs 收尾提交。

## 4. 提交

（待 docs commit 后填入 hash。）
