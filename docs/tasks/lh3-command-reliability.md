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

## 6. 交付结果（2026-12-20）

- 本地 commit（未 push/tag）：`5f77714` — `fix: terminate timed-out bash
  process trees with job objects`；本收尾文档见所在提交。
- 最终方案：`bash`/`run_check` 共用 `_runBash`；Windows 经一次性 PowerShell
  Job Object helper（`KILL_ON_JOB_CLOSE`）运行 bash；helper ready 文件就绪后
  才开始 `timeoutMs`；超时 kill helper → job 关闭 → 整个后代树终止；等待 helper
  退出 ≤2s、等待 stdout/stderr 关闭 ≤3s；`bash` 状态行明确
  `process tree terminated` / `termination not confirmed` / `output streams did
  not close within 3s (partial output shown)`；`run_check` 的 attempts 与 evidence
  JSON 新增 `tree_terminated`（顶层+attempts）与 `output_complete`（顶层+attempts），文本
  `last:` 行同步附注。命令文本用临时 `.sh` 文件传入（避免 PowerShell 5.1 对带
  引号 command 的参数拆分）；ready/命令临时文件在 finally 清理；失败真实 error。
- 问题实测：修复前 `timeoutMs=1000` 的 `sleep 8; echo late-after-child` 8059ms
  才返回且读到晚到输出；修复后探针返回 1202ms、`process tree terminated`、无晚到
  输出。中间尝试 `taskkill /T /F` 与 MSYS `ps -W` 进程组 kill 分别漏掉 `sleep`
  或 Windows 原生 `cmd.exe/node.exe`，因此采用 Job Object（证据见 quality §4.30）。
- 回归测试：adapters +2（bash 超时真实子进程 + 延迟写标记不出现；Node/npm 挂起
  run_check 超时证据字段），总 **160 测试通过**（domain 38、contracts 2、
  adapters 76、UI 26、app 18）；格式 95 文件、架构 57 文件、analyze 无问题、
  Windows Release 成功。跑后检查无 hang 残留、无 ready/cmd 临时文件残留。
- 成本：不改 prompt/工具 schema/预算 → 零新增常驻 token；无新依赖；Windows
  每次 bash/check 多一次性 PowerShell helper 启动（本机 echo 探针 185–210ms）。
- 未验证/限制：仅 Windows 11 + Git Bash 实测；macOS/Linux 仍是直接 signal（无树
  保证）；helper 依赖 Windows PowerShell 5.1/.NET；超时 kill 后 exit code -1；
  无后台 job；命令正常退出也会清掉后台遗留后代（只支持前台）；Node 超时测试在
  缺 npm/node 时跳过。下一步确认门仍是 C4 受控输入 ADR 与其余 C5/C6 候选。
