# slh_contracts

Super Light Harness 的防火墙层，只声明三个由领域稳定的接口：

- `PromptAssembler`：组装什么给模型；
- `ContextManager`：预算内如何压缩与保留上下文；
- `ModelGateway`：如何与推理后端流式对话及计数 token。

## 边界

- 只依赖 `slh_domain` 和 Dart 语言库；不得依赖 Flutter、`slh_adapters` 或任何
  模型厂商包。
- 接口使用 `abstract interface class`，保持角色名，不加 `I` 前缀或通用基类。
- 这里不放具体实现、网络客户端、数据库或 UI 逻辑。

## 当前定义

```dart
abstract interface class PromptAssembler {
  AssembledPrompt assemble(SessionState session, Budget budget);
}
abstract interface class ContextManager {
  Future<CompressionResult> maybeCompress(List<Message> history, Usage usage);
}
abstract interface class ModelGateway {
  Stream<ModelEvent> stream(AssembledPrompt prompt, CancelToken? cancel);
  TokenCount countTokens(String text);
}
```

每个接口的文件含完整契约注释：`PromptAssembler` 保持 system 稳定前缀与本地 token
估算；`ContextManager` 的开关/阈值是构造时策略、关闭时不得改动输入、压缩用本地计数；
`ModelGateway` 的流必须以 `ModelCompleted` / `ModelFailed` / `ModelCancelled` 之一
终止，取消要停止后端工作，`countTokens` 只返回本地估算，后端 usage 缺失时为 null。
本包不包含具体实现；第 3 步已在 `slh_adapters` 的 `src/harness/` 内落地真实
`agentic_harness 2.2.0` 适配器（当前公共入口只导出其中不涉及 vendor 类型的
`HarnessPromptAssembler`）。

## 验证

```bash
dart test
```

`test/contracts_test.dart` 只用临时 Fake 验证三个接口与领域类型可以组合，没有任何
生产 adapter 或厂商导入。

修改公共接口属于架构变化：同步更新领域模型、文档、契约测试与
[docs/architecture.md](../../docs/architecture.md)，并确认不会引入厂商类型。
