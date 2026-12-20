# LH-51 编程助手长程任务卡：只读 git_log

> 状态：**已完成（2026-12-20）**。承接 git_status / git_diff 的 workdir 约定；
> 用户授权长程目标自动排期。本卡新增只读 `git_log`，按 newest-first 返回有界
> 提交历史（短 hash/日期/作者/主题），支持 workdir 与现有路径过滤。

## 1. 目标

1. 只读工具面增 `git_log`（maxOutputChars 16000；workdir 可选、path 可选、
   max_items 1..100 默认20；R1 description 约379 字符）。
2. `gitLog`：复用 `_resolveCheckWorkdir`/`_intArg`/`_git`（无 pager、无外部
   helper、GIT_OPTIONAL_LOCKS=0）；`git log --no-color --date=short
   --format=%h<TAB>%ad<TAB>%an<TAB>%s --max-count=N`；path 校验 workspace/workdir
   containment + symlink resolve + 必须存在，参数用 `--` 前缀；输出只读头/格式
   说明 + 真实输出，≤16000；错误原样 isError。
3. **证据/收尾**：真实临时 git repo 3 commits（含中文 subject/author）：验证
   newest-first、3 tab 行、`[exit code:0]`、max_items=2 排除最旧、path 过滤只含
   relevant commits、缺失/越界 path error；worktree_git_test 的坏 workdir 循环
   包含 git_log；read-only 工具列表包含 git_log；全量门禁/文档/本地 commit。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-51.1 | tool spec + gitLog | workdir/path/max_items 校验；bounded 输出；不改文件/不 commit | **已完成** |
| LH-51.2 | 真实 git 回归 | 3 commits 顺序/格式/max_items/path filter/缺失越界；worktree bad workdir | **已完成** |
| LH-51.3 | 全量门禁/文档 | 242 测试、格式120、架构62、analyze/Windows Release；文档更新 | **已完成** |
| LH-51.4 | 提交收尾 | feature + close docs commit、干净树 | **已完成** |

## 3. 明确不做

- 不实现 commit/checkout/reset/fetch 等写操作；不读取文件内容/不改文件；
  不做 `--all` 多分支图、自定义 revision/range、stat/diff、author/date 过滤；
  不新增依赖/ADR/常驻 prompt。
- 不弱化路径 containment/symlink 检查；不通过 shell 字符串拼接 git 参数。

## 4. 成本/风险/回滚

- R1：新增 tool description 379 字符 + 三个参数 schema；在已有 git_status/diff
  旁边增加有界历史读取，帮助理解变更背景；无新依赖/常驻 prompt。
- 风险：path 过滤要求当前存在（已删除路径历史不可过滤）；subject 可含 tab/
  newline 影响行格式；只读通过 `_git` 的 pager/env 隔离；测试临时 repo 清理；
  Windows git 实测；回滚 revert feature commit，旧 git 工具不变。

## 5. 交付结果

- **已落地**：只读工具面新增 `git_log`（maxOutputChars 16000；workdir、path、
  max_items 1..100 默认20；tool description 379 字符）。`gitLog` 复用
  `_resolveCheckWorkdir`/`_intArg`/`_git`（无 pager、GIT_OPTIONAL_LOCKS=0）；
  `git log --no-color --date=short --format=%h<TAB>%ad<TAB>%an<TAB>%s
  --max-count=N`；path 做 workspace/workdir containment + symlink + 存在检查 +
  `--` 参数边界；输出只读头/格式说明 + 真实日志，`_clipBashOutput`≤16000；
  isError 原样；不写文件/不 commit/无新依赖。
- **证据**：`workspace_read_only_tools_test.dart` 新增1测试→**242 测试**
  （domain38/contracts2/adapters158/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可）：真实临时 git repo 三次提交
  （first: add files / second: change a / third: update docs 中文，author SLH Test）
  → `git_log` newest-first 顺序、3 个 hash<TAB> 行、中文 subject、`[exit code:0]`；
  max_items=2 排除最旧；path lib/a.dart 只含 second/first；missing path →
  `does not exist`；escape → `outside the workspace`。worktree_git_test bad
  workdir 循环加入 git_log；read-only 工具列表包含；旧 git_status/git_diff/
  worktree 测试保持通过。
- **测试备注**：第一次全量运行遇既有 Node test_filter 偶发失败（实际 executed_command
  缺 filter）；单跑与随后 adapters 全量/全量套件重跑均通过（158/158）；已记录在
  quality §4.78，未定位原因，本次改动不涉及 Node/run_check。
- **限制/未验证**：path 必须当前存在，不能过滤已删除路径历史；不支持 --all/
  多分支图、自定义 revision/stat/diff/author/date 过滤；subject tab/newline 可能
  影响行格式；仅 Windows git 实测。
- **本地提交（未 push/tag）**：`38cd1e2` — `feat: add read-only git_log tool`；
  本卡收尾文档另见随后 `docs: close LH-51 ...` 提交。
