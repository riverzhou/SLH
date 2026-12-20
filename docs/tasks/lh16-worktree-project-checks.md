# LH-16 编程助手长程任务卡：Worktree 内项目检查

> 状态：**已完成（2026-12-20）**。LH-15 的隔离 worktree 已能创建/列出/移除；
> 本批让 `project_checks` / `run_check` 可选 `workdir` 指向 worktree（或其它
> workspace 内子目录），使隔离工作树里的真实检查可被发现、执行、留证据。

## 1. 阶段目标

- `project_checks` 增加可选 `workdir`（workspace 相对目录；默认 workspace
  canonicalRoot；经 `_canonicalExisting` containment/symlink 校验且必须是目录）：
  从该目录发现 manifest 检查；输出可显示 `workdir: <relative>`，默认行为/文本
  保持兼容。
- `run_check` 增加可选 `workdir`：从该目录 `_discoverProjectChecks`，运行时的
  bash cwd 使用该目录；background handoff job 的 workdir 也是该目录；成功/失败/
  backgrounded evidence JSON 的 `cwd` 与命令发现来源一致地指向该目录。
- `git_status`/`git_diff` 不在此批改（可继续用 bash `git -C workdir`）；不改
  checkpoint/working_set 范围；不改 prompt/权限/预算。

## 2. 里程碑与验收

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-16.1 | `_resolveCheckWorkdir` + project_checks workdir | 默认不变；workdir 相对目录（如 `.slh-worktrees/probe`）可发现 worktree 的 pubspec/checks；显示 workdir；非字符串/空/非目录/不存在/越界/symlink 逃逸 error；read-only/project_checks 仍不执行命令 | **已完成** |
| LH-16.2 | run_check workdir | run_check 用 workdir 目录发现 + `_captureBash(workdir: workdir)`；normal/background evidence `cwd` 为 workdir；PASS/FAIL/retry/时间/hints/background handoff 行为保持；坏 workdir fail-closed；无 workdir 兼容旧行为 | **已完成** |
| LH-16.3 | 真实 worktree 回归 | 真实临时 git 仓库 + `worktree_create`；在 worktree 修改出 Dart 错误；`project_checks(workdir: .slh-worktrees/probe)` 发现 dart-analyze；`run_check(workdir: ...)` 实际 FAIL 证据 cwd 在 worktree；主 workspace 文件/status 不变；清理 worktree；坏 workdir/非目录/越界 error；全量门 ≥193 测试 | **已完成** |
| LH-16.4 | 收尾 | quality §4.43、README/AGENTS/roadmap、task card、本地 commits、工作树干净、无新依赖/许可变化、不 push/tag | **已完成** |

## 3. 安全与约束

- workdir 不得越出 canonicalRoot、不得 symlink 逃逸、必须是目录；空/非字符串 error；
  不接受绝对路径（相对路径语义与前缀 `_relative` 一致）；不写工作区外。
- run_check 仍只运行 manifest 发现的命令、不删除/改测试；证据写到系统临时目录；
  后台 job 仍按既有 handoff 策略；不改 prompt 资产；无新依赖；tool schema 成本
  如实记录（非零 token）。
- 需要决策/连续失败记录并停下；不 push/tag。

## 4. 后续候选（本批不自动开始）

- `git_status`/`git_diff` workdir，worktree 内 checkpoint/working_set，worktree
  自动清理/merge 策略等另行排期。

## 5. 交付结果（2026-12-20）

- 本地 commit（未 push/tag）：`27aac0b` — `feat: allow project checks in
  worktrees`。
- `project_checks` / `run_check` 新增可选 `workdir`：
  - `_resolveCheckWorkdir`：缺省 canonicalRoot；非 String/空白 error；经
    `_canonicalExisting` containment/symlink 校验；必须目录；
  - `project_checks(Map input)` 从 workdir 发现 manifest 检查；非默认时输出
    `workdir: <relative>`；空结果默认文本兼容，非默认注明目录；不运行命令；
  - `run_check` 从 workdir 发现 checks、`_captureBash(workdir: workdir)`；正常与
    backgrounded evidence JSON `cwd` 改为 workdir；其余 PASS/FAIL/attempts/
    hints/output_complete/background handoff 语义保持；不传 workdir 旧行为不变；
  - schema 新增 workdir string+description；源码块约 +241/+225=466 字符（非零
    token）；无新依赖/无 prompt 资产。
- 测试：新 `test/code/worktree_checks_test.dart` 2 个，真实临时 git 仓库 +
  `worktree_create` + 真实 bash/dart analyze（不 mock）：
  1. worktree 内 `project_checks(workdir: .slh-worktrees/probe)` 显示 workdir 头 +
     dart-analyze；默认 project_checks 无 workdir 头；worktree lib/good.dart 改为
     `int add( {` 后 `run_check(check_id: dart-analyze, workdir: .slh-worktrees/
     probe, timeout_ms:60000)` → FAIL、含 good.dart 诊断、输出 evidence 路径；
     evidence JSON `passed=false`、`cwd` 等于 worktree 规范路径；主仓 lib/good.dart
     未变、主仓 git status --porcelain 为空；默认 run_check 仍 PASS。
  2. 两工具分别 reject missing workdir / file workdir / `../outside` / workdir:42 /
     空白 → 对应 does not exist / not a directory / outside workspace /
     non-empty workspace-relative directory 错误。
  - 全量：**195 测试通过**（domain 38、contracts 2、adapters 111、UI 26、app 18；
    adapters 109→111，+2）、格式 110 文件 0 待改、架构 60 文件 0 违规、`flutter
    analyze` 无问题、`flutter build windows` Release 成功；无模型调用（0 tokens）。
- 限制/未验证：仅 project_checks/run_check 加 workdir；git_status/git_diff、
  working_set、checkpoint 仍以主 workspace 为准；worktree 内 background timeout
  handoff 的 evidence cwd 代码路径已改但未单独构造分支测试；非 Dart 检查在
  worktree 未实测；workdir 可传根内绝对路径（同 canonicalExisting）；仅 Windows
  11 实测。
