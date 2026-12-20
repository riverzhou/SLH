# LH-2 编程助手长程任务卡：长任务状态闭环

> 状态：进行中（2026-12-20 建立，接在 [LH-1](long-horizon-coding-assistant.md)
> 完成之后）。本卡是 [roadmap.md](../roadmap.md) 的 C5 已登记候选
> 「Working set/结构化压缩」与 checkpoint 工程深化的一个窄批次；不是新路线，
> 不放宽硬边界。

## 1. 可验收目标

把 C5 长任务已有的两块本机状态真正接到工作循环里：

1. **LH-2.1 `working_set` 动态上下文**：在请求组装时把该工作区已有的
   `working_set`（goal/decisions/next_steps/files/constraints）以有界、可识别、
   非指令的**动态上下文**交给模型；不改稳定前缀（R3）。默认关闭，只有显式
   `SLH_WORKING_SET_CONTEXT=1` 才装配；关闭时零 prompt、零文件读取。app
   composition root 与纯 Dart CLI 都接线。
2. **LH-2.2 checkpoint 显式删除**：新增 `checkpoint_delete`（显式 id，只删除该
   工作区自己的 checkpoint 目录；只读状态默认不变；不自动/批量删除、不触碰
   workspace/git、不跟随 id 之外路径）。关闭 edit 模式时不暴露。
3. **LH-2.3 批次收尾**：测试、R1/R2/R3 说明、README/AGENTS/roadmap/quality
   同步、全量质量门、每项独立本地 commit。

成功是上述行为有真实测试与可回滚 commit；不是默认开启新策略。

## 2. 边界与停下条件

- 授权：用户 2026-12-20 再次要求以完善编程助手为阶段性目标排计划并自动执行；
  沿用已批准的编程助手长程目标与本地 commit 授权。**不 push、不打/移 tag、不改历史。**
- 只在已确认范围内：不新增依赖、协议、存储/权限策略；不改 provider/模型；
  不做 C4 受控输入/截图（输入仍需独立 ADR + 用户明确确认）、子代理、插件、
  LSP、worktree、长期记忆。
- `working_set` 上下文是**模型/会话自写笔记**，可能是陈旧的不可信数据：只放入
  `dynamicContext` 动态区并明确标为非新用户指令；不得进入 stablePrefix、不得
  替换用户/系统/权限指令、不得引入新执行权。默认关闭，未做同任务 A/B 前不
  默认开启。
- 若实现需要改权限/存储政策、需要用户预算、出现既有基线失败或连续失败：
  记录事实与恢复点并停下等待确认。

## 3. 里程碑与验收门

| ID | 交付 | 验收（必须有真实测试/证据） | 状态 |
| --- | --- | --- | --- |
| LH-2.1 | `working_set` 动态上下文注入 | 有界（默认 3000 字符、可配置上限）、空状态零输出；只进 `dynamicContext`，stablePrefix 逐字节不变；provider 每次 assemble 读取最新状态；`SLH_WORKING_SET_CONTEXT=1` 显式开启，默认/关闭零读取；app bootstrap 与 CLI 接线有测试；R1/R2/R3 说明 | **已完成**（quality §4.28，156 测试） |
| LH-2.2 | `checkpoint_delete` 显式删除 | 仅 edit 模式工具面；id 白名单正则、缺失/非法 id 明确 error；只删本工作区 checkpoint 根下该 id，目录不存在时 error；不删/不改 workspace、git 或其他路径；删除后 list 不再显示且 restore 失败；不自动 GC | **已完成**（quality §4.29，158 测试） |
| LH-2.3 | 批次收尾 | 测试、文档、quality §4.28/§4.29；format/analyze/architecture/全量测试/必要时 Windows Release；本地独立 commit；工作树干净 | 待做 |

每项详细 schema、错误/预算/成本与证据在实现时写进 [quality.md](../quality.md)。

## 4. 固定流程与回滚

1. 读当前实现/测试/基线，确认只做本里程碑；
2. 写清输入、错误语义、上限、权限/开关、R1/R2/R3；
3. 最小实现于 adapter / 必要 composition root；不新增依赖；
4. 测试：默认关闭零影响 → 边界/截断 → 失败路径 → 真实行为；
5. format / analyze / architecture / 全量测试 / 必要构建；文档同改；本地 commit；
6. 自动进入下一个未完成里程碑；完成后 `update_goal complete`。

回滚：每个里程碑一个本地 commit；`SLH_WORKING_SET_CONTEXT` 未设即回到原
prompt 行为（仅既有 rolling summary 动态区）；`checkpoint_delete` 只删自己
创建的持久快照，不影响 workspace 文件。

## 5. 本批次之后（仅登记，不在本 goal 内）

C4 受控输入（需 ADR 与明确确认）、C5 LSP/worktree/working_set A/B 默认开启、
子代理、C6 插件。每项按 roadmap 的阶段门单独确认，不因本卡自动开始。
