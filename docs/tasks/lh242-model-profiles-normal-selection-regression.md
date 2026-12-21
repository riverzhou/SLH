# LH-242 编程助手长程任务卡：--model-profiles 正常 profile 选择分支回归

> 状态：**已完成（2026-12-21，仅 test）**。扩展既有 CLI 测试，覆盖
> `--model-profiles` 在正常 `--profile` 选择（不是 `--list-profiles`）分支的
> 显式有效覆盖环境与显式缺失 fail-closed；无生产代码改动/计数变化。

## 1. 目标与验收方式

- LH-241 已实现模型 profile 资产路径 flag 并测试了 `--list-profiles`；正常
  `--profile <id>` 分支也改用了同一 `options.modelProfilesPath ?? env`，但
  此前只覆盖 list 分支。本轮在既有真实子进程测试追加两个离线断言（无需网络/key）：
  1) `--profile cloud-deepseek-v4.1-flash --model-profiles assets/model_profiles.json
     --prompt-assets assets/prompts/prompt_profiles.json`，同时 env 的
     SLH_MODEL_PROFILES 指向缺失文件、fake key。若显式路径被正确读取，流程应
     越过 profile 加载并到达后续 provider 解析；用 `SLH_PROVIDER=definitely-not-a-provider`
     触发受控 exit64、stderr `provider 配置错误:`、不含 `profile 配置错误:`/
     fake key，证明显式 flag 覆盖了缺失 env（且没创建网络连接）。
  2) 同正常 profile 选择但 `--model-profiles missing-explicit-model-profiles.json`，
     env SLH_MODEL_PROFILES 指向有效 assets + unreachable localhost:1 + fake key；
     必须在 profile 资产读取阶段 exit64、stdout空、stderr `profile 配置错误:` 与
     `Model profile registry file does not exist.`、无 fake key（显式缺失不能被
     有效 env 静默拯救）。
- 过程：最初版本用 `--provider definitely-not-a-provider` 做后置探针，真实运行
  显示其被 `_Options.parse` 在 profile 读取前拒绝（未知 provider），未到达目标
  分支；改为 **env** `SLH_PROVIDER`（在 profile 读取后才解析）后通过。是测试
  探针时序修正，无生产代码/行为错误。

## 2. 限制、成本、验证与提交

- 仅扩展既有 test，不新增测试文件/数量（仍499/domain89/contracts2/adapters302/
  UI38/app68）、format184/arch95；无依赖/权限/存储/prompt变更。该探针不实际
  发起模型请求，只证明分支路径解析；真实 loopback 行为仍由既有模型 profile
  端到端测试覆盖。
- 回滚：移除新增正常profile分支断言/本卡即回 LH-241。

## 3. 验证与提交

- 定向本 test 1/1通过；`dart format`/`dart analyze` 无问题。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture95
  文件0违规、`flutter analyze` 无问题、format184 文件0改；domain89、contracts2、
  adapters302、UI38、app68，总计 **499** 测试；Windows Release 成功（5.9s）。
- 本地提交（未 push/tag）：`a93458d` —
  `test: cover model-profiles flag in normal profile selection`；随后 docs 收尾提交。
