# LH-17 编程助手长程任务卡：Worktree 内 Git 状态与差异

> 状态：**已完成（2026-12-20）**。LH-15/16 已支持 worktree 创建与 worktree 内检查；
> 本批把只读 `git_status` / `git_diff` 也支持可选 `workdir`，让隔离工作树里的
> 未提交改动可被真实观察。

## 1. 阶段目标

- `git_status` 新增可选 `workdir`（workspace 相对目录，默认 workspace 根）：
  在 workdir 中运行真实 `git status --short --branch`；
- `git_diff` 新增可选 `workdir`：在 workdir 中运行真实 `git diff`（含 staged）；
  提供 `path` 时按 workdir 解析（默认根时仍按 workspace 相对路径），越出
  workdir/workspace 或不存在错误；
- 共用 `_resolveCheckWorkdir` 的 containment/symlink/目录校验语义；默认不传
  `workdir` 时与旧行为完全兼容；不改 `git_status`/`git_diff` 的只读属性；
- 不新增依赖/不改 prompt 资产；schema 成本如实记录（非零 token）。

## 2. 里程碑与验收

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-17.1 | `_git` workdir 参数 + git_status workdir | `_git` 可指定 workingDirectory；git_status 解析可选 workdir、真实运行并输出 status；默认兼容；坏 workdir error | **已完成** |
| LH-17.2 | git_diff workdir + path 解析 | git_diff 的 workdir 下 diff/staged 可用；path 相对 workdir（默认根）、越界/不存在 error；默认行为兼容；坏 workdir error | **已完成** |
| LH-17.3 | 真实 git worktree 回归 | 真临时 git 仓库 + `worktree_create`：在 worktree 改 README 后 `git_status(workdir)` 显示改动、主仓 status 不显示；`git_diff(workdir)` 显示真实 diff，`path`/staged 可用；默认/坏 workdir/越界 path error；全量门 ≥195 测试 | **已完成** |
| LH-17.4 | 收尾 | quality §4.44、README/AGENTS/roadmap、task card、本地 commits、工作树干净、无新依赖/许可变化、不 push/tag | **已完成** |

## 3. 安全与约束

- 仍只读 git 命令（status/diff，无 --no-index 外部路径、无 pager/外部 diff）；
  workdir/path 经 containment+symlink 校验；无 shell；不改 tracked 文件。
- 不改 git_status/git_diff 以外的工具（project_checks/run_check 已支持 workdir），
  不改 checkpoint/working_set；无新依赖/无 prompt 资产；需要决策/连续失败记录
  并停下。

## 4. 后续候选（本批不自动开始）

- worktree 内 checkpoint/working_set、worktree 汇总/清理等工作另行排期。
