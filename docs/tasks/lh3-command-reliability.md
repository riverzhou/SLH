# LH-3 编程助手长程任务卡：长命令可靠性

> 状态：**已完成（2026-12-20）**。接在 LH-2 完成之后。本卡是
> [roadmap.md](../roadmap.md) 的 C2 已记录缺口「进程树 kill / 取消清理」的窄批次；
> 用户第三次要求以完善编程助手为阶段性目标排计划并自动执行。

## 1. 可验收目标

让统一 `bash` 与 `run_check` 在超时时**真的停下来**，并且有界地返回：

- 当前问题（实测）：`timeoutMs=1000` 的 `sleep 8; echo late-after-child` 实际
  8059ms 才返回，超时之后还读到了 `late-after-child`（bash 已被 kill，但子进程
  继承 stdout 管道，`.join()` 等到子进程结束）。
- **LH-3.1 公共执行与有界收尾**：`bash` 与 `run_check` 共用同一执行路径；增量
  收集 stdout/stderr；Windows 上通过一次性 PowerShell Job Object helper 启动
  bash（helper 建 KILL_ON_JOB_CLOSE job 并把自身加入，bash 及所有后代继承），
  helper 用 ready 文件报告就绪后 timeoutMs 才开始计时；超时 kill helper 即关闭
  job handle → OS 终止全部后代；正常 helper 退出也会清理遗留后代。等待退出与
  等待管道关闭各有明确有界上限；结果如实标注超时、进程树是否确认终止、输出是否
  完整。正常退出路径的 stdout/stderr/exit code/spill 语义不变，无新依赖。
  （原设想的 taskkill /T 与 MSYS 进程组 kill 均实测漏掉孙进程或 Windows 原生
  node/cmd，故改用 Job Object；这是本卡实现中记录的设计修正。）
- **LH-3.2 回归与 run_check 证据**：真实子进程超时测试（含超时后延迟写文件的
  子进程，必须不再写入）；`run_check` 超时返回有界、`timed_out`、树终止与输出
  完整性写入 attempts/evidence 文本；错误/泄漏清理可验证。
- **LH-3.3 批次收尾**：R1/R2 说明（本批不改 prompt/tool schema → 零常驻 token）、
  README/AGENTS/roadmap/quality、全量质量门、逐项本地 commit。

## 2. 边界与停下条件

- 仅修改 bash/check 的执行收尾与测试；不改命令语义、权限政策、审批、输出预算
  默认值，不新增依赖/协议/存储。
- 不做后台 job/会话恢复/完整进程管理；POSIX 仍用直接 signal（不声称已验证三 PC
  同等的树终止）；不做 C4 受控输入/截图、子代理、插件、LSP/worktree。
- 超时后总返回时间必须有界；不把清理耗时当作命令运行耗时；晚到输出不得被当作
  超时命令的有效输出；无法确认时必须写清楚。
- 不 push/tag/改历史；沿用本地 commit 授权。需要用户决策/连续失败/基线失败时
  记录事实与恢复点并停下。

## 3. 里程碑与验收门

| ID | 交付 | 验收（真实测试/证据） | 状态 |
| --- | --- | --- | --- |
| LH-3.1 | 公共 bash 执行器 + Windows Job Object 进程树终止 + 有界输出收尾 | 超时 1s 的 `sleep` 子进程在约 1–5s 内返回（不是等子进程）；不再出现 `late-after-child`；延迟写标记文件不会出现；正常成功/失败/cwd/spill 回归通过；状态文本区分 tree terminated / not confirmed / output incomplete；PowerShell helper 启动不占 timeoutMs（ready marker 后计时）；无新依赖 | **已完成**（quality §4.30，160 测试） |
| LH-3.2 | run_check 复用并记录 | `run_check` 超时证据 JSON/attempts 含 `timed_out`、`tree_terminated`、`output_complete`，文本含对应说明；真实 Node/npm 挂起脚本（可用时）在 timeout 内返回且不等待 15s；回归现有 run_check PASS/FAIL | **已完成**（quality §4.30） |
| LH-3.3 | 收尾 | 全量 format/analyze/architecture/tests/Windows Release；文档与 quality §4.30；本地独立 commit；工作树干净 | **已完成** |

## 4. 回滚

每个里程碑一个本地 commit；回滚该 commit 即恢复旧超时路径（会有已知长等待
缺陷）。无持久状态迁移、无 prompt 资产/工具 schema 改动。

## 5. 本批次之后（仅登记，不在本 goal 内）

后台 job 执行层、受控输入 ADR/确认、LSP/worktree/子代理、C6 插件。每项按
roadmap 阶段门单独确认。
