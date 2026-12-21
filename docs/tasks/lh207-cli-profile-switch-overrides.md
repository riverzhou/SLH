# LH-207 编程助手长程任务卡：CLI profile 开关的显式 env/flag 覆盖

> 状态：**已完成（2026-12-21）**。补齐 LH-206 的显式覆盖缺口：选定 `SLH_PROFILE`
> 后，`SLH_THINKING`/`SLH_SUBAGENTS`/`SLH_ALLOW_PRIVATE_HTTP` 可显式 `0/1` 覆盖
> profile 默认，`SLH_REASONING_EFFORT` 可按 app 相同规则归一覆盖；显式命令行
> `--thinking`/`--subagents`/`--allow-private-http`/`--reasoning-effort` 仍优先。

## 1. 目标与范围

- `apps/slh_app/lib/src/cli_context_compactor.dart` 新增纯函数：
  - `cliEffectiveSwitch({explicitFlag, environmentValue, profileDefault})`：
    显式 flag 开启优先；否则环境值 truthy/0-false 映射；未设才使用 profile 默认；
  - `cliEffectiveReasoningEffort`：优先级显式 flag > 非空
    `SLH_REASONING_EFFORT` > profile 默认；trim+lower，`off/none -> none`、
    `max/xhigh -> xhigh` 与 app `_reasoningEffort` 一致。
- `slh_chat.dart` 使用这 4 个 helper 计算实际 gateway 参数（原为 options OR
  profile）；即：
  - `enableSubagents` = flag > `SLH_SUBAGENTS` > profile.subagentsEnabled；
    最终仍受既有 loopback/private-http 强制关闭；
  - `allowPrivateHttp` = flag > `SLH_ALLOW_PRIVATE_HTTP` > profile.allowPrivateHttp；
  - `enableThinking` = flag > `SLH_THINKING` > profile.thinkingEnabled；
  - `reasoningEffort` = flag > `SLH_REASONING_EFFORT` > profile.reasoningEffort。
  `--help` 增加对应 env 覆盖说明。
- 无 profile 时 legacy CLI 默认不变（原 bool flags 默认 false；仅当用户显式设置
  这些 env 才生效）；非目标：不新增 `--no-thinking` 等 negative flags，不改
  profile 资产/schema/prompt/依赖/权限/持久化或 UI。

## 2. 测试与真实证据

- `cli_context_compactor_test.dart` 7→8：`cliEffectiveSwitch` 的 profile 默认/
  env0 关闭 profile true/env truthy 开 profile false/显式 flag 获胜；reasoning
  默认 xhigh、env `MAX`→xhigh、env `off`→none 覆盖 xhigh、显式 flag `Low` 获胜、
  空白 env 不覆盖/null 默认。app55→56，总466→**467**；format180/arch92 不变。
- 真实 loopback CLI（清理 legacy env，`SLH_PROFILE=cloud-deepseek-v4.1-flash` +
  `SLH_CLOUD_BASE_URL=127.0.0.1:<port>/v1`，同一 server 四次）：
  - 默认：请求体 `reasoning={'summary':'auto'}`（profile thinking true）；
  - `SLH_THINKING=0`：请求体 `reasoning` 缺失；
  - `SLH_THINKING=0 --thinking`：`reasoning={'summary':'auto'}`（flag 覆盖 env）；
  - `SLH_REASONING_EFFORT=max`：`reasoning={'effort':'xhigh','summary':'auto'}`
    （与 app 的 max→xhigh 归一一致）。
  四次 model 均为 `deepseek-v4.1-flash`；stdout ANSWER 及 usage9/3。首次小脚本
  把 `--thinking` 作为 env 参数前缀误用导致 `env: '--thinking'` 失败，调整命令
  结构后通过，未改生产代码/断言。

## 3. 成本、限制、回滚

- 纯函数运算/已存在 env 读取，无新 I/O/依赖/prompt/tool/存储/权限；关闭或未设
  profile 时保持既有默认与行为。
- 限制：`SLH_SUBAGENTS`/`SLH_ALLOW_PRIVATE_HTTP` 仅纯函数校验覆盖矩阵，未用真实
  公网/私网 endpoint 验证其组合路由（loopback 下 subagents 按既有安全规则强制
  关闭）；`SLH_THINKING`/`SLH_REASONING_EFFORT` 由真实请求体验证。无 negative
  flags；其他 app env（如 SLH_CONTEXT_WINDOW）仍未接入 CLI。
- 回滚：移除两个 helper/调用/测试/帮助文档即可回 LH-206；无 schema/存储/依赖迁移。

## 4. 验证与提交

- 定向：`cli_context_compactor_test.dart` 8/8 通过；修改文件 `dart analyze`
  无问题；真实四次 loopback 请求体覆盖矩阵（默认/env0/flag/env max）见上，全部
  通过。
- 全量（默认 env，未设 SLH_* gates/server 路径）：architecture92 文件0违规、
  `flutter analyze` 无问题、format180 文件0改；domain87、contracts2、UI38、app56、
  Windows Release 通过；adapters 第一次默认完整运行出现一个 gopls 20s 内部超时，
  隔离复跑通过（49s），随后默认完整复跑 03:17 **+284 passed**。总计 **467**。
- 本地提交（未 push/tag）：`6c8f4c0` —
  `feat: honor CLI env overrides for profile switches`；随后 docs 收尾提交。
