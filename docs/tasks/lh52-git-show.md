# LH-52 编程助手长程任务卡：只读 git_show

> 状态：**已完成（2026-12-20）**。承接 git_log/git_diff 的 workdir 与参数安全
> 约定；用户授权长程目标自动排期。本卡新增只读 `git_show`，按显式 revision
> 返回 commit 元数据 + 有界 patch，或 `stat_only` 的 commit/diffstat。

## 1. 目标

1. 只读工具面增 `git_show`（maxOutputChars 24000；rev 必填、workdir/path 可选、
   stat_only bool 可选；R1 description 约434 字符）。
2. `gitShow`：复用 `_resolveCheckWorkdir`/`_git`；rev trim 非空、≤200、不得以
   `-` 开头、无空白/控制字符；`git show --no-color --no-ext-diff --no-textconv
   --date=short --format=fuller [--stat|--patch] <rev> [-- <path>]`；path 做
   workspace/workdir containment + symlink + 存在检查；输出只读头 + 真实结果，
   `_clipBashOutput`≤24000；isError 原样；不写文件/不 checkout。
3. **证据/收尾**：真实临时 git repo 2 commits：patch 含 subject/Author/diff/
   -/+ lines，stat_only 只含 stat/1 file changed 无 diff --git，HEAD~1 + path
   过滤 docs.md；`-p`/缺失/未知 rev/越界 path 错误；worktree bad workdir 循环
   含 git_show；read-only 工具列表含；全量门禁/文档/本地 commit。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-52.1 | tool spec + gitShow | rev/路径参数安全；patch/stat 模式；bounded 输出；无写操作 | **已完成** |
| LH-52.2 | 真实 git 回归 | patch/stat/path filter/option-like/缺 rev/unknown rev/escape | **已完成** |
| LH-52.3 | 全量门禁/文档 | 243 测试、格式120、架构62、analyze/Windows Release；文档更新 | **已完成** |
| LH-52.4 | 提交收尾 | feature + close docs commit、干净树 | **已完成** |

## 3. 明确不做

- 不实现 checkout/reset/commit 等写操作；不读工作区外文件/不写文件；
  不支持多 revision/范围表达式/--all/--merges 等高级过滤；不新增依赖/ADR/
  常驻 prompt；不拼接 shell 字符串。
- 不做 binary patch/文本转换；不绕过 symlink/containment 检查。

## 4. 成本/风险/回滚

- R1：新增 tool description 434 字符 + 四个参数 schema；在 git_status/diff/log
  旁边增加单 commit 的只读元数据/补丁查看；无新依赖/常驻 prompt。
- 风险：大 patch 会被 24000 裁剪（明确 notice）；rev 是模型可控字符串但
  拒绝 option-like/空白/控制字符，git 负责验证 revision；path 要求当前存在；
  只读通过 `_git` env 隔离；Windows git 实测；回滚 revert feature commit。

## 5. 交付结果

- **已落地**：只读工具面新增 `git_show`（maxOutputChars 24000；rev 必填、
  workdir/path 可选、stat_only bool；tool description 434 字符）。`gitShow`
  复用 `_resolveCheckWorkdir`/`_git`；rev trim 非空、≤200、不以 `-` 开头、
  无空白/控制字符；`git show --no-color --no-ext-diff --no-textconv
  --date=short --format=fuller [--stat|--patch] <rev> [-- <path>]`；path 做
  workspace/workdir containment + symlink + 存在检查；输出头 + 真实结果，
  `_clipBashOutput`≤24000；isError 原样；不写文件/不 checkout/无新依赖。
- **证据**：`workspace_read_only_tools_test.dart` 新增1测试→**243 测试**
  （domain38/contracts2/adapters159/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实临时 git repo
  author SLH Test、2 commits（first: add files / second: change a）：
  `git_show {'rev':'HEAD'}` → 头 `Read-only git show (rev: HEAD; mode: patch).`、
  subject、Author SLH Test、`diff --git a/lib/a.dart b/lib/a.dart`、`-final a = 1;`、
  `+changed`、`[exit code:0]`；`stat_only:true` → 头 mode stat、`lib/a.dart |`、
  `1 file changed`、无 `diff --git`；`HEAD~1`+`path:docs.md` → 头带 path、first
  subject、docs diff、无 lib/a.dart diff；`-p` → `rev must be one revision`；
  缺 rev → `rev is required`；`no-such-rev` → `git show failed`；`../outside`
  → outside workspace error。worktree bad workdir 循环加入 git_show；read-only
  工具列表包含；旧 git_status/git_diff/git_log/worktree 测试保持通过。
- **限制/未验证**：只用 Windows git；不支持多 revision/范围/--all/--merges 等；
  path 要求当前存在；大 patch 受 24000 裁剪；不处理 binary patch/文本转换；
  rev 合法性最终由 git 判定；其它平台/旧 git 未测。
- **本地提交（未 push/tag）**：`160bbed` — `feat: add read-only git_show tool`；
  本卡收尾文档另见随后 `docs: close LH-52 ...` 提交。
