# LH-283 编程助手长程任务卡：已批准能力动态上下文进入真实 loopback 请求回归

> 状态：**已完成（2026-12-22，仅 test）**。新增端到端测试：helper 经终端 y
> 批准→真实 store 校验→HarnessPromptAssembler→`OpenAiResponsesGateway.stream`
> →本机HttpServer，断言出站请求 `instructions` 含已批准能力动态区与 stable prefix。

## 1. 测试内容

- 扩 `apps/slh_app/test/cli_capability_activation_test.dart` +1（app77→**78**、
  总532→**533**）：真实temp workspace/manifest安装store→
  `activateCliCapabilityPromptContext(readLine:'yes')`；
  `composeCliDynamicContextProviders(workingSet:'WS_CONTEXT_SENTINEL',capability)`
  →HarnessPromptAssembler(stableInstructions:'STABLE_PREFIX_SENTINEL')→
  `assemble(SessionState含user hello,Budget4096/512)`→真实
  `OpenAiResponsesGateway(baseUrl:loopbackHttpServer)` `.stream`；
  HttpServer捕获1个请求体，SSE返回capability-ok。
- 断言收到ModelTextDelta=capability-ok；请求`instructions` startsWith
  STABLE_PREFIX_SENTINEL且含WS_CONTEXT_SENTINEL/RAW_PROMPT_SENTINEL/
  session-approved local declaration；input JSON含hello capability且不含
  enabled=true。无外网；无真实交互终端（readLine fake）/无桌面走查。

## 2. 限制与验证

- 仅 test，无生产/依赖/权限/存储改变；仍声明型prompt片段，无插件代码/子进程/
  FFI/网络工具/模板 schema/真实执行；format207/arch107不变。
- 回滚：移除新增test/本卡/quality记录即回LH-282；无迁移。
- 全量（默认env，未设SLH_* gates/server路径；单次完整通过）：architecture107
  文件0违规、`flutter analyze`无问题、format207文件0改；domain95、contracts2、
  adapters310、UI48、app78，总计 **533** 测试；Windows Release成功（7.8s）。
- 本地提交（未 push/tag）：`d750182` —
  `test: verify approved capability context in loopback model request`；随后 docs 收尾提交。

## 3. 提交

（待 docs commit 后填入 hash。）
