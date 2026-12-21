# LH-246 编程助手长程任务卡：--model-profiles 真实 loopback profile 请求端到端

> 状态：**已完成（2026-12-21，仅 test）**。新增真实 HTTP loopback mock 的 CLI
> 子进程测试：显式 `--model-profiles <temp>` 改写本地 profile 的 model 为
> sentinel，`--profile local-qwen4-35b-a3b-strata` 真实走 `/v1/responses` 请求，
> 服务端收到 sentinel，CLI 输出 mock 文本且不泄露 fake key。无生产代码改动。

## 1. 测试内容与证据

- 使用真实 `apps/slh_app/assets/model_profiles.json` 读取 profile 结构，复制到
  系统 temp custom `model_profiles.json`，仅将 `local-qwen4-35b-a3b-strata` 的
  `model` 改为 `explicit-profile-model`（displayName/prompt等其余不变）。
- Flutter test 内 `HttpServer.bind(loopbackIPv4, 0)` 提供 Responses SSE mock
  （response.created/output_text.delta "Hello model profiles e2e"/output_item.done/
  response.completed usage11/4）；capture 请求 JSON body。
- 子进程参数：`slh_chat.dart --profile local-qwen4-35b-a3b-strata
  --model-profiles <temp-profile> --prompt-assets assets/prompts/prompt_profiles.json
  --context-window 4096 --max-output-tokens 32 'hello from loopback test'`；
  env：`SLH_MODEL_PROFILES=missing-env-model-profiles.json`（证明显式flag覆盖缺失env）、
  `SLH_STRATA_BASE_URL=http://127.0.0.1:<port>/v1`、
  `SLH_STRATA_API_KEY=fake-loopback-profile-key`、SLH_SUMMARY=0。
- 断言：CLI exit0；stdout包含 `Hello model profiles e2e`；stdout/stderr不含
  fake-loopback-profile-key；requests恰好1个且 JSON `model == explicit-profile-model`。
  这证明正常 `--profile` 分支确实加载显式 `--model-profiles` 文件并用其中的
  model 发起真实请求，而非仅通过前面的选项错误探针。
- 定向 test 1/1通过（约2s）；无新依赖/生产改动/临时文件残留（HttpServer与temp
  dir由 test teardown 清理）。app68→**69**、总500→**501**；format184/arch95不变。

## 2. 限制、验证与提交

- 仅本地 loopback HTTP Responses mock、一个改写后的本地 profile、单轮请求；
  未连真实 Qwen/云端；不验证真实模型质量/视觉/思考流；不验证完整对话多轮；
  仅 Windows。测试仅用 Dart HttpServer 与 Dart CLI，无 Python/网络外连。
- 回滚：移除新增 real-loopback test/本卡即回 LH-245；无依赖/schema/存储迁移。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture95
  文件0违规、`flutter analyze` 无问题、format184 文件0改；domain89、contracts2、
  adapters303、UI38、app69，总计 **501** 测试；Windows Release 成功（5.5s）。
- 本地提交（未 push/tag）：`db3c379` —
  `test: verify model-profiles flag with a real loopback request`；随后 docs 收尾提交。

## 3. 验证与提交

（待 LH-246 全量门与 docs commit 后填入。）
