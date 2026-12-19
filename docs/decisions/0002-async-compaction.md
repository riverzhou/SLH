# ADR 0002：压缩契约改为异步，并补充拒绝终止原因

- 状态：Accepted
- 日期：2026-12-19
- 决策者：项目用户批准异步签名调整；结对开发提出
- 相关：[设计原则](../design-principles.md)、[架构](../architecture.md)、
  [路线图](../roadmap.md)、[ADR 0001](0001-agentic-harness-distribution.md)

## 背景

第 2 步冻结的 `ContextManager.maybeCompress` 返回同步的 `CompressionResult`：

```dart
CompressionResult maybeCompress(List<Message> history, Usage usage);
```

第 3 步核对实际安装的 `agentic_harness 2.2.0` 后发现，上游
`ContextManager.compact` 是异步 API：

```dart
Future<CompactionResult?> compact({
  required String? system,
  required List<AgentMessage> messages,
  required List<ToolDefinition> tools,
  required int? contextWindow,
  required int outputReserve,
  ModelClient? summarizer,
  CancelToken? cancel,
  void Function(Usage usage)? onUsage,
});
```

异步的原因不是接口随意设计：`policy.summarize` 开启时，压缩的摘要阶段会
`await` 一次模型调用。同步签名无法直接调用并等待上游 `compact`；若用阻塞、复制
上游算法或在同步调用里偷偷发起后台工作，都会违背“直接使用上游能力、不重写核心
循环”的约束。项目用户在了解冲突后明确批准修改该签名。

同时，上游把模型拒绝作为正常的 `ModelStopReason.refusal` / `StopReason.refusal`
暴露；第 2 步的 `FinishReason` 只有 `stop` 和 `length`，无法无损表达拒绝。增加
枚举值属于源码级扩展：已有枚举值不变，但做穷尽 `switch` 的调用方需要补上新分支。

## 决定

1. 将 `ContextManager.maybeCompress` 改为：

   ```dart
   Future<CompressionResult> maybeCompress(List<Message> history, Usage usage);
   ```

   其余两个防火墙接口、所有领域模型字段与 `AssembledPrompt` 的构造保持第 2 步
   已确认的形状。调用方必须 `await`。`CompressionResult` 的
   `beforeTokens` / `afterTokens` 仍是本地估算，不改成 provider-reported。
2. `FinishReason` 增加 `refusal`，用于 `ModelCompleted` 正常结束但模型拒绝的
   情况。`length` 表示输出达到长度上限；`stop` 表示普通完成。
3. `CompressionResult.summary` 是“另行返回的滚动摘要”而不是唯一的摘要载体。
   上游 `ContextManager` 生成的摘要以一条普通 user 消息放在 `messages` 开头，适配
   器保持 `summary == null`，不把上游消息拆成另一套语义。调用方必须查看
   `messages`，不能因为 `summary == null` 就认为没有摘要。
4. 适配器使用真实上游 `ContextManager.compact`，调用方通过构造参数注入 vendor
   `ContextPolicy`、SLH `Budget`、可选的 `summarizer`。上游 usage 校准由适配器
   桥接：每次决定后记下发出历史的 raw estimate，下一次调用中只用
   provider-reported prompt 数调用 `noteUsage`；本地估算永不参与校准。由于
   `maybeCompress` 不接收“上一次实际发送的 raw estimate”，该校准锚点是近似值，
   需要调用方在拿到带真实 usage 的响应后再次调用 `maybeCompress`。

## 理由

- 真实使用上游异步 `compact` 及其三阶段（清旧工具结果、可选摘要、保序截断），
  比为了守住同步签名而复制算法或牺牲摘要更符合“直接使用、不 fork、不重写核心
  循环”的原则。
- 摘要可能花费一次模型请求，不能在同步方法中阻塞 UI isolate 或伪造结果。
- 拒绝与截断是不同的完成语义，显式枚举比映射成普通 `stop` 更诚实，UI 才能显示
  正确原因。

## 后果

- `slh_contracts` 的契约组合测试和文档改为 `await`；没有生产调用方被破坏（第 2
  步尚无实现）。第 2 步其余确认范围不回退。
- 第 5 步的策略实现必须接受异步接口，并在必要时把该异步边界传进 UI 状态。
- 无网络测试只能用 `FakeModelClient` 或等价替身；第 3 步不声称做过真实模型端点的
  压缩调用。
- `FinishReason.refusal` 给未来 UI 一个显式分支；在 UI 尚未消费前，不改变现有界面。
- 该决定只解决真实 API 冲突，不授权启用上游的 handoff、多 agent、后台任务、
  MCP、沙箱或工具搜索。

## 重审条件

- 若上游未来提供同步且不调用模型的压缩算法，且产品仍只需要该子集，可重新评估
  是否需要异步契约；在此之前不退回同步。
- 若 `FinishReason` 与上游 `ModelStopReason` 再有无法无损映射的新语义，按同一
  原则先说明冲突、通过用户确认后再扩展契约。
