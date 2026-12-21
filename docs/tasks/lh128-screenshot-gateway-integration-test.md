# LH-128 编程助手长程任务卡：真实审批截图到下一模型轮 ImageBlock 的 gateway 集成测试

> 状态：**已完成（2026-12-21）**。仅新增测试（生产/R1/schema/依赖不变）：补上
> LH-119 `screenshot:true` 与 HarnessModelGateway 的端到端接缝——真实授权
> browser_interact 的 PNG 临时 artifact 确实进入下一次请求的 ToolResultBlock
> 的 `harness.ImageBlock`，不只是工具层 result.images。

## 1. 新集成测试

`packages/slh_adapters/test/harness/harness_model_gateway_test.dart`（新 import
`dart:io`）新增
`forwards a real approved browser screenshot image to the next model turn`：
- 本机 Chrome/Edge 不存在则 return（不伪报运行）；
- 创建临时 workspace 目录/本地 HTTP 服务，页面有按钮 #inc click 后更新 #out；
- 创建 `SlhInputApprovalBroker` + 计数 handler 返回 approved；
- `createControlledInputTools(workspace.path, approvalBroker: broker)` 注入
  `HarnessModelGateway(codeTools: tools)`；
- `FakeModelClient` 两轮：
  1. `FakeTurn.tools([FakeToolCall('call-browser-shot','browser_interact',
     {'url':..., 'actions':[click #inc], 'screenshot':true})])`
  2. `FakeTurn.text('I received the screenshot.')`
- 收集 gateway.stream；断言：
  - 最终 ModelCompleted；approvals==1（逐调用一次）；
  - client.requests 2 次；第二次消息中 ToolResultBlock 1 个；
  - ToolResultBlock.text 含 `screenshot sha256:`；
  - ToolResultBlock.content 的 `harness.ImageBlock` 1 个、mediaType=image/png、
    bytes 前8字节 PNG signature；
  - 从结果文本解析唯一临时 artifact path，文件实际字节 == ImageBlock.bytes；
    addTearDown 删除该 artifact/临时目录/关闭 server；
  - ModelToolCallFinished.failed=false。
  定向测试 passed（约1秒）。
- 说明：FakeModelClient 只验证 gateway 将图像块送入下一请求，不宣称真实云端/
  本地视觉模型理解或 UI 展示；真实模型视觉闭环仍未验证。

## 2. 成本/风险/回滚

- 仅测试/文档；未改生产代码/schema/prompt/依赖；新增1 test：
  adapters237→238，总测试347→**348**；format145、架构75文件不变。
- 未改既有通用 `_ImageReturningTool` 测试/截图工具测试；不声称生产者之外新增
  持久化/上传。
- 回滚：删除新测试/import/taskcard 与文档行恢复 LH-127。

## 3. 交付结果/验证

- 新真实浏览器 screenshot→fake model ImageBlock gateway 集成测试 passed。
- 全量：**348 测试**通过（domain47/contracts2/adapters238/UI36/app25）、
  format145、架构75文件0违规、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.158。
- 本地提交（未 push/tag）：`<LH128_FEAT_HASH>` —
  `test: verify approved screenshot reaches next model turn`；随后
  `docs: close LH-128 screenshot gateway integration batch`。

## 4. 未验证与后续

- 未做真实视觉模型消费图像的质量测试/UI 展示/跨平台；仅 fake model 请求记录；
  完整 CUA/工程深化待续。
