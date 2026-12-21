# LH-288 编程助手长程任务卡：关闭能力路径的 loopback 请求零残留回归

> 状态：**已完成（2026-12-22，仅 test）**。扩展现有真实 loopback Responses
> 测试：在已批准能力请求之后，再发送仅 working_set、无 capability context 的
> 请求，断言 instructions 无 capability 标记/RAW sentinel，默认关闭零注入。

## 1. 测试内容

- 扩 `apps/slh_app/test/cli_capability_activation_test.dart` 既有loopback成功test
  （无新计数，仍app79/总534）：同一真实OpenAiResponsesGateway+loopback server
  再发一轮 `composeCliDynamicContextProviders(workingSet:'WS_ONLY_SENTINEL')`
  + HarnessPromptAssembler(stable STABLE_PREFIX_SENTINEL) 的请求；gateway解析
  SSE再次得到capability-ok，bodies长度2；第二个instructions startsWith stable
  sentinel、含WS_ONLY_SENTINEL、不含 `Optional capability declaration
  contribution`/`RAW_PROMPT_SENTINEL`/`session-approved local declaration`。
- 仅test，无生产/依赖/权限/存储/执行/网络变化；本机loopback。

## 2. 限制与验证

- 定向该文件5/5通过；format/analyze无问题；format207/arch107不变。
- 限制：真实loopback gateway请求，但仍是测试内fake终端/assembler，不是实际
  交互终端子进程；尝试现有winpty无可用伪终端控制，不声称真实终端E2E；无桌面
  走查。
- 回滚：移除新增断言/本卡/quality记录即回LH-287；无迁移。
- 全量（默认env，未设SLH_* gates/server路径；单次完整通过）：architecture107
  文件0违规、`flutter analyze`无问题、format207文件0改；domain95、contracts2、
  adapters310、UI48、app79，总计 **534** 测试；Windows Release成功（4.5s）。
- 本地提交（未 push/tag）：`c22d349` —
  `test: verify disabled capability path leaves no contribution in request`；随后 docs 收尾提交。

## 3. 提交

（待 docs commit 后填入 hash。）
