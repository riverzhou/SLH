# slh_adapters

Super Light Harness 的适配层：把外部内核与两种标准模型 API 适配成 `slh_contracts`
的接口。当前 provider 只支持 **OpenAI Responses** 与 **Anthropic Messages**；
本地 Strata 通过它提供的 OpenAI Responses 兼容端点、使用 OpenAI gateway 接入，
不新增第三种 provider。代码里没有本机模型后端或旧本地后端客户端。

## 目录

```text
lib/src/harness/
  harness_model_gateway.dart          # Runner.run + AgentRun.events + ModelClient.stream（内部）
  harness_context_manager.dart        # 异步 ContextManager.compact + usage 校准（内部）
  harness_prompt_assembler.dart       # 稳定前缀、动态摘要、budget 检查（公共）
  slh_token_estimator.dart            # 本地 heuristic 估算（内部）
  providers/
    openai_responses_gateway.dart     # 公共：OpenAI 标准 Responses API
    anthropic_gateway.dart            # 公共：Anthropic 标准 Messages API
    gateway_validation.dart           # model/baseUrl/key 校验，不包含密钥输出
test/harness/                         # 24 个 harness adapter 用例
test/providers/                       # 9 个标准 API mock-HTTP 用例
```

## 公开 gateway（只有两种标准 API）

- **`OpenAiResponsesGateway`**
  - `POST {baseUrl}/responses`，默认 `https://api.openai.com/v1`。
  - `apiKey` 可省略：对 loopback 上无认证的 Strata 端点有用；OpenAI 官方端点仍需
    调用方提供真实 key。
  - `baseUrl` 是 API root，不是完整 endpoint；非 loopback 主机只接受 HTTPS；只有
    显式 `allowPrivateHttp: true` 才对 RFC1918/私有/链路本地字面 IP 放行 HTTP
    （可信 LAN 的 Strata；见 [ADR 0005](../../docs/decisions/0005-private-lan-http-opt-in.md)）。
  - 可选 `http.Client` 只是测试/代理注入；创建者拥有其生命周期，否则 gateway
    自己创建并在 `close()` 释放。
  - 内部构造 `agentic_harness` 的 `OpenAiResponsesClient`，不手写 HTTP/SSE。
- **`AnthropicGateway`**
  - `POST {baseUrl}/v1/messages`，默认 `https://api.anthropic.com`。
  - `apiKey` 必须非空；发送 `anthropic-version`（默认 `2023-06-01`）并流式读取
    Messages SSE。
  - 内部构造 `agentic_harness` 的 `AnthropicClient`。

两个 gateway 都实现 `ModelGateway`，并把 vendor `ModelClient` 注入第 3 步的
`HarnessModelGateway`。vendor 类型不会出现在公共入口、构造器参数或返回值中；只有
`http.Client` 这个通用 HTTP 抽象是可选的公开注入点，不 re-export `http` 或
`agentic_harness`。两者都提供 `Future<void> close()` 释放自己的 HTTP 客户端。

**本地 Strata** 不新增 provider kind：

```dart
final gateway = OpenAiResponsesGateway(
  model: '你的 Strata 模型 ID',
  baseUrl: 'http://127.0.0.1:8080/v1',
);
```

默认 API root 若不同，由调用方传入；loopback（`localhost` / `127.0.0.1` / `::1`）
默认允许明文 HTTP；可信私有 LAN 的 Strata 需显式 `allowPrivateHttp: true`
（app: `SLH_ALLOW_PRIVATE_HTTP=1`，缺省仍拒绝）。模型 ID、端口和可选的 Strata key
都由调用方配置；明文 HTTP 仅限可信 LAN，优先迁移 HTTPS/隧道。上游文档参考
<https://github.com/Niko1221/Strata/blob/main/docs/AI_REFERENCE.md>。

## Harness 内部适配（第 3 步）

- **ModelGateway**：`HarnessModelGateway` 调用 `Runner.run`，消费
  `AgentRun.events`（sealed `RunEvent`），并用私有包装观察 `ModelClient.stream` 的
  `MessageStop` 原因。单次请求只允许一个无工具的纯文本回合；Runner 自带 context
  policy 被禁用；`RunError` + `RunCompleted(error)` 合成一个终止 `ModelFailed`；
  取消 relay 到上游 token 并以 `ModelCancelled` 结束。usage 只在 client 的
  `capabilities.reportsUsage` 为真时映射，否则为 null；缓存计数为 0 视为未知。
  只接受 user/assistant 纯文本，tool 消息或非法末尾直接终止为 `ModelFailed`。
- **ContextManager**：`HarnessContextManager.maybeCompress` 异步调用上游
  `ContextManager.compact`；构造参数包括上游 `ContextPolicy`、SLH `Budget`、可选
  `systemPrompt` 和 vendor summarizer。前后计数标为 `localEstimate`；上游摘要作为
  user 消息留在 `messages`，`CompressionResult.summary` 为 null。校准只在已有上一次
  outgoing raw estimate 时接受 provider-reported prompt 数，属于近似桥接。该实现
  仍留在内部，等第 5 步用 SLH-only 策略配置公开。
- **PromptAssembler**：`HarnessPromptAssembler` 使用固定 `stableInstructions` 做
  字节稳定前缀，只把 `SessionState.rollingSummary` 放进动态区；超过
  `Budget.availablePromptTokens` 抛 `StateError`。`SlhTokenEstimator` 是确定性本地
  启发式，不是 tokenizer。

## 边界与验证

- 纯 Dart adapter 层，不依赖 Flutter、`material_ui`、Riverpod 或 `slh_ui`。
- `agentic_harness 2.2.0` 用 pub 精确版本、无 submodule；只有 `lib/src/harness/`
  下可以导入它，上游源码未修改。理由见
  [ADR 0001](../../docs/decisions/0001-agentic-harness-distribution.md)、
  [ADR 0002](../../docs/decisions/0002-async-compaction.md) 与
  [ADR 0003](../../docs/decisions/0003-provider-scope.md)。
- 标准自动测试全部离线：harness 用例使用 `FakeModelClient`，provider 用例使用
  `MockClient.streaming` 的标准 Responses / Anthropic SSE 与 401 JSON。真实调用只在
  CLI 的显式手动冒烟发生；具体结果与未验证项见
  [docs/quality.md](../../docs/quality.md)。

```bash
dart test
```

当前 5 个测试文件、33 个纯 Dart 用例（24 个 harness + 9 个 provider）通过。
