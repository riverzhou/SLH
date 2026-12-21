# LH-202 编程助手长程任务卡：代码工具统一应用实时 R4 输出截断 + CLI 显式 opt-in

> 状态：**已完成（2026-12-21）**。审计发现 `toolOutputTruncationPolicyProvider`
> 只作用于 `delegate_task` 的返回，普通 `codeTools`（read/edit/bash/LSP 等）没有
> 经过 R4 清洗/头尾截断；CLI 也没有对应策略入口。本轮让 UI 已选策略真正覆盖
> 普通代码工具，并让 CLI 能显式开启（默认不变）。

## 1. 目标与范围

- `packages/slh_adapters/lib/src/harness/harness_model_gateway.dart`：
  - 构造 `_codeTools` 时把 `toolOutputPolicyProvider` 传入
    `_SlhHarnessToolAdapter`；
  - adapter 调用真实 `SlhAgentTool.call` 后，按 provider 当前返回的
    `ToolOutputTruncationPolicy` 决定是否用既有 `ToolOutputTruncator` 清洗/头尾
    截断 `result.text`；policy 为 null/disabled 时保持原文本逐字不变；
  - 保留图片 `ImageBlock`、现有 structured 图片元数据与 `isError`；截断后的文本
    同时用于 Runner 后续模型请求和 `ModelToolCallFinished.output`，与既有
    `_TruncatingSubagentTool` 语义一致；不修改 vendor 源码/不新增依赖/提示/工具；
  - 策略仍为 call-time 读取，UI 可在不重建 gateway 的情况下改变。
- `apps/slh_app/lib/src/cli_context_compactor.dart`：新增
  `cliToolTruncationPolicyFromEnvironment`，仅 truthy `SLH_TOOL_TRUNC` 返回策略
  （enabled=true）；`SLH_TOOL_MAX_CHARS` 必须是 256..24000 整数（默认8000），
  否则 FormatException；默认 falsey/缺失返回 null。
- `apps/slh_app/bin/slh_chat.dart`：创建 gateway 前解析工具截断配置，错误输出
  `工具截断配置错误` 并退出64；开启时把 provider（closure 返回该 policy）传给
  OpenAI Responses 与 Anthropic gateway；关闭时 provider=null，CLI 行为不变；
  `--help` 增加 `SLH_TOOL_TRUNC=1` / `SLH_TOOL_MAX_CHARS` 说明。
- 影响说明：UI/app 原本的 strategyConfig 默认已开启工具截断（用户既有批准），
  此前普通代码工具未应用，这是实现缺口；修复后 UI 选择会真实作用于代码工具输出。
  不更改默认值/阈值；CLI 因无专属 A/B 保持显式 opt-in 默认关。

## 2. 边界与成本

- R4 截断只在工具返回后对文本进行确定性清洗/头尾保留，不执行脚本/不调用模型；
  已由每工具 `maxOutputChars`（上游 Runner 上限）继续兜底；截断不清除图片，
  不改变图片 structured 元数据或错误分类。
- 仅启用时增加线性文本清洗/截断成本；默认 CLI 无 provider 零额外行为。无
  prompt/tool schema 变化，无新依赖/存储/权限/后台；未截断的完整工具输出仍存在
  于工具执行内存/既有 spill 机制，本轮不改变其产物策略。
- 回滚：移除 adapter 传入/截断分支、CLI helper/参数/帮助与测试/文档即可回 LH-201；
  无存储/schema 迁移。

## 3. 测试

- `packages/slh_adapters/test/harness/harness_model_gateway_test.dart` 增 2 tests：
  - 普通 fake code tool 返回长文本，live policy enabled(256) 时
    `ModelToolCallFinished.output` 与下一轮 `ToolResultBlock` 都是 ≤256、保留
    HEAD/TAIL、含 `已截断`；同一测试随后把 policy 切 disabled，输出与下一轮原始
    长文本逐字不变；
  - 真实 `createReadOnlyWorkspaceTools` 的 `read_file` 读取真实 temp 长文件，
    经真实 Runner/FakeModelClient + enabled(256) 后截断输出保留 `HEAD_LOCAL`/
    `E_TAIL=42`/标记且下一轮结果一致，证明不是只对 fake tool 生效。
- `apps/slh_app/test/cli_context_compactor_test.dart` 增 1 test：默认/`0` 返回
  null；`1` 默认 max 8000；自定义 `512`；非法 `0/255/24001/-1/1.5/abc` 抛
  FormatException。

## 4. 验证与提交

- 定向：两个新 gateway 测试分别以真实 Runner/FakeModelClient（含真实 `read_file`
  长文件）通过；`cli_context_compactor_test.dart` 5/5 通过；修改文件 `dart analyze`
  无问题。手动真实 CLI 非法上限探针退出64且错误发生在 gateway 前。
- 全量：architecture 91 文件0违规；`flutter analyze` 无问题；格式178 文件0改；
  domain87、contracts2、UI38、app49 单次通过；Windows Release 构建成功。adapters
  在默认并发下出现已知偶发时序失败（project_checks 30s timeout、gopls 14.7s
  timeout、并发浏览器截图20s timeout），分别逐项复跑通过；最终
  `dart test -j 2` 完整 04:22 +282 通过。全量总计 **458** 测试；失败原文/重试证据
  见 quality §4.293，未改测试或放宽断言。
- 本地提交（未 push/tag）：`5703a35` —
  `fix: apply live tool-output truncation to code tools`；随后 docs 收尾提交。
