# slh_domain

Super Light Harness 的领域层，承载稳定、可测试的业务语言。

## 边界

- 纯 Dart；零 Flutter、零 IO/网络、零数据库驱动、零推理厂商依赖。
- 不依赖任何其他工作区包。
- 不要在这里放 vendor SDK 类型、JSON/SQL 映射、UI 文案或生产 Fake。

## 已落地的类型

- `tokens/`：`TokenCount`（本地估算 / 后端回报两种来源）、`Budget`、`Usage`。
- `conversation/`：`Message`（`id` / `user`、`assistant`、`tool` 角色 / 原文）、
  `SessionState`（不可变历史与滚动摘要）。
- `prompt/`：`AssembledPrompt`（稳定前缀、动态区、消息、预算与本地 prompt 估算）。
- `context/`：`CompressionResult`（压缩前后本地计数、新历史与新摘要）。
- `model/`：sealed `ModelEvent`（文本增量与完成/失败/取消终止事件）。
- `cancellation/`：一次性、幂等的 `CancelToken`。

公共入口是 `lib/slh_domain.dart`；细节都在 `lib/src/`。领域模型用构造校验保证
非负 token、非空 id、唯一消息 id、预算可容纳 prompt 等不变量。它们不调用模型、
不读写时间或 IO，不携带 Flutter 或厂商类型。

## 验证

```bash
dart test
```

不要为了测试方便把 Fake 或具体 adapter 放进 `lib/`。修改前请读
[docs/design-principles.md](../../docs/design-principles.md) 与
[docs/architecture.md](../../docs/architecture.md)。
