# LH-133 编程助手长程任务卡：host-only 工具截图不进入后续出站提示历史的回归测试

> 状态：**已完成（2026-12-21）**。仅新增测试（生产/R1/schema/依赖不变）：
> LH-132 声明工具返回图像是 host-only，只供 UI 显示，不重发模型/不写盘。本轮
> 用真实 ChatController 两轮发送证明：tool call 的图像显示保留在 UI entry，
> 后续 prompt 不包含任何 tool-role 消息或图像。

## 1. 新 UI 控制器测试

`packages/slh_ui/test/chat_controller_test.dart` 新增
`keeps host-only tool images out of later outgoing prompt history`：
- PNG bytes `MessageImage.fromBytes` name tool-shot.png；
- `ScriptedGateway` 两轮：
  1. `ModelToolCallStarted('call-shot','browser_interact',...)` +
     `ModelToolCallFinished(output:'screenshot returned', images:[image])` +
     text delta + ModelCompleted；
  2. text delta 'Second answer.' + ModelCompleted；
- `testConnection(gateway, assembler: FakePromptAssembler(), visionEnabled:true)`；
- `await notifier.send('show the tool screenshot')`：
  - assistant entry toolCalls.single.images == [image]；
  - 第一出站 prompt 的所有 messages.images 为空（tool image 未被当成 user 图像）；
- `await notifier.send('follow up without resending it')`：
  - gateway.prompts ==2；第二 prompt messages ==3（user/assistant/user），
    每 message.images empty、isTool false；
  - assembler.histories.last 所有 message.images empty；
  - 历史 assistant entry 的 toolCalls.single.images 仍 [image]（UI host-only保留）；
- 定向 passed。新增1 UI test：UI37→38，总测试351→**352**；
  format145、架构75不变；无生产/依赖变化。

## 2. 成本/风险/回滚

- 仅测试/文档；R1+0/无权限/存储/网络变化；明确保护 privacy/token 不因 UI 显示
  重新发送图像。回滚：删除新测试/taskcard/文档行恢复 LH-132。

## 3. 交付结果/验证

- 新回归：host-only UI tool image 不进入后续出站 prompt/tool 消息历史；UI entry 保留。
- 全量：**352 测试**通过（domain49/contracts2/adapters238/UI38/app25）、
  format145、架构75文件0违规、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.166。
- 本地提交（未 push/tag）：`<LH133_FEAT_HASH>` —
  `test: keep host-only tool images out of later prompt history`；随后
  `docs: close LH-133 host-only tool image history regression batch`。

## 4. 未验证与后续

- 仅 UI controller fake gateway 历史断言；不验证 vendor gateway 跨实际 HTTP 请求
  的网络包/真实模型视觉闭环/其他平台；完整 CUA/工程深化待续。
