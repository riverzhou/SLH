# LH-59 编程助手长程任务卡：只读 git_branch_list

> 状态：**已完成（2026-12-20）**。承接 worktree/git 只读工具；用户授权长程目标
> 自动排期。本卡新增只读 `git_branch_list`，返回本地分支、当前标记、短 hash 与
> upstream（如有），支持 workdir 与 max_items。

## 1. 目标

1. 只读工具面增 `git_branch_list`（maxOutputChars 12000；workdir 可选、
   max_items 1..200 默认50；R1 description 306 字符）。
2. `gitBranchList`：复用 `_resolveCheckWorkdir`/`_intArg`/`_git`；
   `git for-each-ref --format=%(HEAD)%09%(refname:short)%09%(objectname:short)%09%(upstream:short) refs/heads`；
   忽略 `[exit code: 0]`、处理 no output；按行解析 marker/name/hash/可选 upstream
   （git 对空 upstream 会省略末尾字段，需接受≥3 parts 并补空 upstream）；
   current 用 `* `，非 current 用空格；输出头/format/最多 max_items 行 + Truncated；
   ≤12000；不写文件/不 checkout/不 commit/不新增依赖。
3. **证据/收尾**：真实临时 repo 当前分支（rev-parse 获取）+ `zz-feature/lh59`：
   2 shown of2、当前 `* <current> hash=`、feature 行 `  zz-feature/lh59 hash=`；
   max_items1 → 1 shown of2/仅 current/Truncated；worktree bad workdir 循环与
   read-only 工具列表含 git_branch_list；全量门禁/文档/commit。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-59.1 | tool spec + gitBranchList | for-each-ref 解析/empty upstream/current marker；max_items；只读 | **已完成** |
| LH-59.2 | 真实 git 回归 | 当前/新建分支/current marker/max_items1/Truncated | **已完成** |
| LH-59.3 | 全量门禁/文档 | 246 测试、格式120、架构62、analyze/Windows Release；文档更新 | **已完成** |
| LH-59.4 | 提交收尾 | feature + close docs commit、干净树 | **已完成** |

## 3. 明确不做

- 不列出 remote-tracking 分支（只 refs/heads）、不改分支/不 checkout/不 fetch；
  不实现提交图/落后领先计数；不新增依赖/ADR/常驻 prompt。

## 4. 成本/风险/回滚

- R1：description 306 字符 + 两个参数；在 worktree 场景快速确认当前/本地分支
  与 upstream；无新依赖/常驻 prompt。
- 风险：解析 git for-each-ref 输出，需处理空 upstream 省略字段（真实测试发现并
  修复）；只读 `_git` 禁用 pager；Windows git 实测；回滚 revert feature commit。

## 5. 交付结果

- **已落地**：只读工具面新增 `git_branch_list`（maxOutputChars 12000；workdir
  可选、max_items 1..200 默认50；description 306 字符）。`gitBranchList` 复用
  `_resolveCheckWorkdir`/`_intArg`/`_git`；`git for-each-ref --format=%(HEAD)%09%
  (refname:short)%09%(objectname:short)%09%(upstream:short) refs/heads`；忽略
  exit marker/no output；解析 marker/name/hash/可选 upstream；真实测试发现 git
  对空 upstream 省略末字段，初版需 4 parts 导致非当前分支原样输出，已修为接受
  ≥3 parts 并补空 upstream；current `* <name>  hash=...`、非 current 两个空格
  缩进；Truncated 预算；不写文件/不 checkout/无新依赖。
- **证据**：`workspace_read_only_tools_test.dart` 新增1测试→**246 测试**
  （domain38/contracts2/adapters162/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实临时 repo
  current 由 `git rev-parse --abbrev-ref HEAD` 获取，创建 `zz-feature/lh59`：
  头 `Read-only local git branches (workdir: .; 2 shown of 2, max_items 50).`、
  格式说明、`* <current>  hash=`、`  zz-feature/lh59  hash=`；max_items1 → 头1
  shown of2、仅 current、Truncated item budget1；无 upstream 时字段省略；
  worktree_git_test bad workdir 循环与 read-only 工具列表含 git_branch_list；
  旧 git_status/diff/log/show/blame/worktree 测试保持通过。
- **限制/未验证**：仅本地 refs/heads（不含 remote-tracking）、不 fetch/不 checkout/
  不做 ahead/behind；upstream 仅显示已配置名；仅 Windows git 实测，其它平台
  未验证。
- **本地提交（未 push/tag）**：`09020fe` — `feat: add read-only git branch list
  tool`；本卡收尾文档另见随后 `docs: close LH-59 ...` 提交。
