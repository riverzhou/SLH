# LH-245 编程助手长程任务卡：--model-profiles 等号/空值解析回归

> 状态：**已完成（2026-12-21，仅 test）**。扩展 `--model-profiles` 既有真实
> 子进程测试，覆盖 `--model-profiles=<path>` 写法与空值受控拒绝；无生产改动，
> 测试数量不变（仍500）。

## 1. 测试内容与结果

- 等号写法：`slh_chat --list-profiles --model-profiles=assets/model_profiles.json`，
  同时 env `SLH_MODEL_PROFILES` 指向缺失文件 + fake key；期望 exit0、
  stdout `profiles: 2`、stderr空（解析器通用 equals 分支生效且优先于 env）。
- 空值：`slh_chat --list-profiles --model-profiles ''`，env 指向有效资产 + fake
  key；期望 exit64、stdout空、stderr含 `--model-profiles 不能为空。` 且不含 fake key。
- 定向现有 test 1/1通过（约16s，含之前 list/normal selection/flag precedence
  的真实子进程断言）；format/analyze无问题；计数不变（domain89/contracts2/
  adapters303/UI38/app68，format184/arch95）。
- 无生产/依赖/存储/prompt改动；未新增测试文件。

## 2. 限制、验证与提交

- 仅 CLI 参数解析边界，不验证 profile registry 语义/实际网络；其它选项的等号
  形式不在本轮范围；仅 Windows。
- 回滚：移除新增等号/空值断言/本卡即回 LH-244。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture95
  文件0违规、`flutter analyze` 无问题、format184 文件0改；domain89、contracts2、
  adapters303、UI38、app68，总计 **500** 测试；Windows Release 成功（6.8s）。
- 本地提交（未 push/tag）：`d9a7ee3` —
  `test: cover model-profiles equals and empty argument boundaries`；随后 docs 收尾提交。

## 3. 验证与提交

（待 LH-245 全量门与 docs commit 后填入。）
