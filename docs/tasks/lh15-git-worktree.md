# LH-15 编程助手长程任务卡：工作区隔离 Git Worktree

> 状态：**已完成（2026-12-20）**。C5「Worktree/checkpoint/revert」候选里补上
> 隔离工作树的一小步：只创建/列出/删除受控的 workspace 内 worktree，不做
> merge/commit/push，不强制删除有未提交改动的 worktree。

## 1. 阶段目标

新增 edit 工具面（readonly 不暴露）`worktree_list` / `worktree_create` /
`worktree_remove`：
- 路径固定在 workspace 根下 `.slh-worktrees/<name>`，name 用安全 slug
  `^[A-Za-z0-9][A-Za-z0-9_-]{0,30}$`；分支固定 `slh/<name>`（新建 branch）；
- `worktree_create(name, base?)`：要求 workspace 就是 git top-level；用真实
  `git worktree add -b slh/<name> .slh-worktrees/<name> <base-commit>`；base 默认
  HEAD，先 `git rev-parse --verify <base>^{commit}` 校验；必要时仅往
  `.git/info/exclude` 追加 `.slh-worktrees/`（不修改 tracked .gitignore），并
  把 `.slh-worktrees` 加入搜索忽略集合；返回 path/branch/base commit；不自动
  切分支、不 commit/merge/push；
- `worktree_list`：真实 `git worktree list --porcelain`（只读），有界输出；
- `worktree_remove(name)`：只允许删除 `.slh-worktrees/<name>` 且必须已注册的
  worktree；真正调用 `git worktree remove <path>` **不带 --force**，有未提交
  改动时 git 会拒绝；成功后保留 branch 并提示（不自动删 branch）；
- 所有 git 子进程用参数数组/固定 cwd，不拼 shell；超时/坏参数/非 git/路径越界/
  不存在/已存在工作树明确 error；不新增依赖/不改 prompt 资产；tool schema 成本
  如实记录（非零 token）。

## 2. 不在本批

- merge/rebase/commit/push、自动删除 branch、force 删除 dirty worktree、跨仓库
  worktree、worktree 内自动运行检查/子代理并行；
- 修改 `.gitignore` 等 tracked 文件；C4 输入自动化；子代理。

## 3. 里程碑与验收

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-15.1 | 安全 git worktree 操作 | workspace==git top-level 校验；name/base 校验；`.slh-worktrees/<name>` 路径/分支 `slh/<name>`；`.git/info/exclude` 仅追加 ignore；真实 git worktree add/list/remove（remove 无 force）；错误/超时清楚 | **已完成** |
| LH-15.2 | 三个工具（edit 工具面） | `worktree_list` readOnly；`worktree_create` / `worktree_remove` 写操作 readOnly=false；输出 path/branch/commit、不改主工作区 tracked 文件；readonly 工具面不暴露；失败不冒充成功 | **已完成** |
| LH-15.3 | 真实 git 回归 | 临时真实 git 仓库（无 remote）：create 后 `.slh-worktrees/<name>` 存在/分支正确/主仓 git status 不脏/.git/info/exclude 含 ignore，worktree 内可改文件（独立）；list 显示；remove 成功但 branch 保留；dirty worktree remove 拒绝且文件仍在；非法 name/base、非 git 目录、不存在/重复 create 等 error；全量门（≥190 测试） | **已完成** |
| LH-15.4 | 收尾 | quality §4.42、README/AGENTS/roadmap、task card、本地 commits、工作树干净、无新依赖/许可变化、不 push/tag | **已完成** |

## 4. 安全与约束

- 不自动 merge/commit/push；不自动删 branch；remove 不带 --force；不修改
  tracked 文件；只对 workspace root 的 git repo 操作（拒绝 subdirectory/非 git）。
- name 是安全 slug（无路径分隔/..），worktree 路径固定 `.slh-worktrees/name`；
  base 走 git 参数数组并先 verify；所有子进程使用固定 cwd、无 shell。
- `.git/info/exclude` 只追加一次 `.slh-worktrees/`（不覆盖用户内容）；忽略目录
  加入搜索忽略集合（仅 list/glob/grep/search 自动跳过，明确 read_file 仍在
  containment 内）；worktree 文件不自动纳入 checkpoint/working_set。
- 无新依赖/不改 prompt；schema 成本如实记录（非零 token）；需决策或连续失败
  记录并停下。

## 5. 后续候选（本批不自动开始）

- worktree 内项目检查/子代理并行；checkpoint 与 worktree 联动；merge/cleanup
  策略需单独确认。

## 6. 交付结果（2026-12-20）

- 本地 commit（未 push/tag）：`8d4d04b` — `feat: add isolated git worktree
  tools`。
- edit 工具面新增（readonly 不暴露）：
  - `worktree_list`（readOnly=true，真实 `git worktree list --porcelain`，≤12000）；
  - `worktree_create`（readOnly=false，name slug + base，`git worktree add -b
    slh/<name> .slh-worktrees/<name> <commit>`）；
  - `worktree_remove`（readOnly=false，仅已注册的 `.slh-worktrees/<name>`，
    `git worktree remove` 无 `--force`，成功保留 branch）。
- 安全/隔离：`_requireGitRepositoryTopLevel` 要求 workspace canonicalRoot ==
  `git rev-parse --show-toplevel`（非 git/subdirectory error）；name 1–31 字符
  `[A-Za-z0-9][A-Za-z0-9_-]*`；base 默认 HEAD、拒绝 leading -/whitespace 并
  `rev-parse --verify <base>^{commit}`；路径固定 `.slh-worktrees/<name>`；所有
  git 子进程 `_gitCapture` 参数数组/固定 cwd/无 shell/GIT_PAGER/PAGER/30s
  timeout；`.slh-worktrees` 加入 `ignoredDirectories`；`.git/info/exclude`
  仅缺 `.slh-worktrees/` 时追加（不覆盖、不改 tracked .gitignore）；不自动
  merge/commit/push/切主分支/删 branch。无新依赖/无 prompt 资产；三 schema
  源码块约 637+984+709=2330 字符（非零 token）。
- 测试：新 `test/code/worktree_test.dart` 3 个，真实临时 git 仓库：
  1. create `probe` → 返回 path/branch/base/no merge-commit-push；worktree
     存在/README 存在/`.git/info/exclude` 含 `.slh-worktrees/`/主仓
     `git status --porcelain` 为空；worktree 改 README + 新建文件，主仓 README
     不变且不出现新文件（隔离）；worktree_list 含 path 与 branch；清理 worktree
     改动后 remove 成功、目录消失、branch 仍存在、主仓 status 仍空。
  2. worktree 有未提交改动 → remove error 含 “git worktree remove refused”，
     目录/文件/分支仍存在（无 --force）。
  3. non-git workspace error；readonly 无三工具/edit 有、spec.readOnly list
     true/create false/remove false；空/../outside/a/b/-dash/_under/40 字符
     name error；坏 base 和 `--orphan` error 且目录未建；重复 create
     already exists；未注册目录 remove → not a registered git worktree 且保留；
     不存在 remove → Worktree not found；subdirectory workspace → top-level error。
  - 全量：**193 测试通过**（domain 38、contracts 2、adapters 109、UI 26、app 18；
    adapters 106→109，+3）、格式 109 文件 0 待改、架构 60 文件 0 违规、`flutter
    analyze` 无问题、`flutter build windows` Release 成功；无模型调用（0 tokens）。
- 限制/未验证：仅 workspace 根 == git top-level；只管理 `.slh-worktrees/name` +
  `slh/name` 新分支，不支持已有分支/自定义路径/submodule/稀疏检出/LFS 等特殊
  情况（未验证）；不自动清理/合并 branch、不 force remove；`.git/info/exclude`
  本地元数据有写入；git timeout 固定 30s；`project_checks`/`run_check` 仍只对
  canonicalRoot，worktree 内项目检查需后续支持或用 bash workdir；仅 Windows 11
  实测。
