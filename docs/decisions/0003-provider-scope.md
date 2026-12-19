# ADR 0003：远端只接 OpenAI Responses 与 Anthropic，本地推理用 Strata

- 状态：Accepted
- 日期：2026-12-19
- 决策者：项目用户
- 相关：[设计原则](../design-principles.md)、[架构](../architecture.md)、
  [路线图](../roadmap.md)、[ADR 0001](0001-agentic-harness-distribution.md)

## 背景

用户在第 3 步确认后明确：

- 模型接口只支持 **OpenAI**（首选 Responses API）和 **Anthropic** 的标准 API；
- 本地推理目前使用 **Strata**；
- 可以先用用户提供的云端开放兼容端点、模型 `deepseek-v4.1-flash` 做真实测试。

Strata 的官方技术参考（<https://github.com/Niko1221/Strata/blob/main/docs/AI_REFERENCE.md>）
给出的本地默认 API root 是 `http://127.0.0.1:8080/v1`，提供 OpenAI Chat Completions、
OpenAI Responses 与 Anthropic Messages 三种形状。实际端口、模型名和访问范围由用户的
Strata 启动参数决定，因此必须可配置，不能写死为 8080 或假定无认证。

## 决定

1. **远端 provider 收窄为两类标准 API**：
   - OpenAI：只用 Responses API (`POST {baseUrl}/responses`)，默认 API root
     `https://api.openai.com/v1`。不把 Chat Completions 作为 OpenAI 远端路径。
   - Anthropic：标准 Messages API (`POST {baseUrl}/v1/messages`)，默认 API root
     `https://api.anthropic.com`，使用 `anthropic-version` 请求头。
2. **本地推理后端为 Strata，但不新增第三种 provider/协议**。Strata 的本地 OpenAI
   Responses 兼容端点由 `OpenAiResponsesGateway` 通过 `baseUrl` 接入（文档示例为
   `http://127.0.0.1:8080/v1`）；模型 ID、API root 与可选 API key 都由调用方配置。
   明文 HTTP 只允许 loopback（`localhost` / `127.0.0.1` / `::1`），其他主机必须
   HTTPS；Anthropic 同理使用 `AnthropicGateway` 的标准 Messages 协议。Strata 只是
   本地推理运行时，不是新的 provider kind；CLI 的 `--provider` 只有 `openai` 与
   `anthropic`。
3. **不手写 HTTP/SSE 解析器**。两个公开 gateway 都构造并交给
   `agentic_harness 2.2.0` 的内置 `OpenAiResponsesClient` / `AnthropicClient`，
   再注入第 3 步的 `HarnessModelGateway` 使用真实 `Runner` / `RunEvent` 流。
   Strata 复用 `OpenAiResponsesClient` 的 base URL 配置；不修改或 fork 上游。
4. **vendor 类型继续止于 adapter**。`slh_adapters` 公开以下 SLH 类型（字段只用
   Dart/SLH 类型）：
   - `OpenAiResponsesGateway`
   - `AnthropicGateway`

   两者实现 `ModelGateway`，并各自提供 `close()` 释放 HTTP 客户端。
   `OpenAiResponsesGateway.apiKey` 可省略，用于 loopback 上无认证的 Strata；OpenAI
   官方远端需要调用方提供真实 key。`AnthropicGateway` 要求非空 key。可选的
   `http.Client` 仅用于测试/代理注入，不 re-export `http` 或 `agentic_harness`。
5. **第 4 步交付最小可对话 CLI**，位于 app 的 composition root：
   `apps/slh_app/bin/slh_chat.dart`。它的 `--provider` 只有 `openai`（默认）与
   `anthropic`；本地 Strata 使用 `--provider openai --base-url
   http://127.0.0.1:8080/v1`。它逐块输出文本，显示 provider-reported 或未知 usage，
   支持单条 prompt 与交互式多轮，Ctrl+C 通过 `CancelToken` 取消进行中的流。此决定
   落地时 UI 仍为壳；随后用户追加要求，已通过 ADR 0004 落地高密度真实 UI 对话与
   云端可选子代理。
6. **密钥不落盘**。CLI 只从环境变量读取 key（`SLH_API_KEY` 优先，另有
   `OPENAI_API_KEY` / `ANTHROPIC_API_KEY`），并支持 `--api-key-env NAME`。测试
   fixture 只用假 key；真实测试 key 只临时注入进程环境，不写进源码、文档、fixture、
   快照或 lockfile。持久化密钥仍属于后续安全存储步骤。

## 理由

- 用户明确指定了 provider 范围只有 OpenAI/Anthropic；本地 Strata 通过兼容端点接入，
  不新增另一套协议或 provider 分支。
- OpenAI 与 Anthropic 的 wire protocol 已有上游严格维护的客户端，复用它们比再写一套
  SSE/流解析器更可靠，且第 3 步的模型运行 event 适配可以原样复用。
- Strata 已提供 Responses 兼容端点，因此“本地 Strata”和“远端 OpenAI Responses”可以
  共享 `ModelGateway` 适配与 prompt/预算语义，不把 provider 分支扩散到 UI 或 domain。
- CLI 是最小可验证对话闭环，能在不做大改 UI 的情况下用真实流检验 gateway、取消、
  usage 与错误路径。

## 后果

- 本机真实冒烟使用用户提供的兼容端点，模型 `deepseek-v4.1-flash`；记录只写主机、
  模型与结果摘要，不写 key。该兼容端点不是 OpenAI 官方端点，不能据此声称对
  `api.openai.com` 的 live 验证已通过。
- 没有 Anthropic live key，因此 Anthropic 使用标准请求/SSE 的 mock HTTP 测试验证，
  真实官方端点留作未验证项。
- 本机既没有安装/运行 Strata，也没有本地模型服务，因此 Strata 的默认 URL、认证
  与本地推理只通过官方文档 + mock HTTP 验证，真实本地冒烟未执行；不安装大型引擎
  或下载模型。
- 第 4 步不改 `slh_domain` / `slh_contracts` 的公开字段，也不引入 drift、keychain、
  工具调用或 token 策略；这些仍按路线图后续确认。

## 重审条件

- 用户改变本地推理后端或要求 OpenAI Chat Completions 作为远端路径；
- Strata 的 Responses 兼容层不再可用，或其 API root/认证方式发生不兼容变化；
- 引入 OpenAI/Anthropic 官方 live 凭证或正式发布，需要重新核对模型限制、速率/重试
  与定价数据。
