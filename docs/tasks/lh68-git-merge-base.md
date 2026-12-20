# LH-68 编程助手长程任务卡：只读 git_merge_base

> 状态：**已完成（2026-12-20）**。承接 git_diff rev/name_only 与安全 rev 校验；
> 用户授权长程目标自动排期。本卡新增只读 `git_merge_base`，用
> `git merge-base --all left right` 查找两个 revision 的共同祖先（full hash）。

## 1. 目标

1. 只读工具面增 `git_merge_base`（maxOutputChars 12000；workdir 可选、left/right
   必填、max_items 1..20 默认10；R1 description 382 字符）。
2. `gitMergeBase`：复用 `_resolveCheckWorkdir`/`_intArg`/`_git`；left/right 各自
   安全校验（非空 trim、≤200、不以 "-" 开头、无空白/控制字符），分别有明确
   `left/right is required`/`must be one revision without leading...` 错误；
   `_git(['merge-base','--all',left,right], workdir)`；解析 stdout 忽略 exit
   marker；输出头 `Read-only git merge-base --all (workdir: .; N shown of M,
   max_items X).`；每行 `- base[i]: <full hash>`；无共同祖先明确消息；
   max_items/Truncated；≤12000；不写文件/不 checkout/不 merge/无新依赖。
3. **证据/收尾**：真实临时 repo：root commit → feature 提交修改 lib/a.dart →
   回当前分支 main 提交修改 docs.md；`git_merge_base left:feature right:HEAD`
   → header 1 shown of1/max_items10 + `- base[0]: <root full hash>`；缺失 left、
   bad left `--octopus`、bad right `HEAD main`、未知 revision 均 error；
   worktree bad workdir 循环与 read-only 工具列表含新工具；全量门禁/文档/commit。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-68.1 | tool spec + gitMergeBase | left/right 安全校验；--all；空/多结果/Truncated；只读 | **已完成** |
| LH-68.2 | 真实 git 回归 | feature/main merge-base root full hash；invalid/unknown error；旧测试保持 | **已完成** |
| LH-68.3 | 全量门禁/文档 | 254 测试、格式120、架构62、analyze/Windows Release；文档更新 | **已完成** |
| LH-68.4 | 提交收尾 | feature + close docs commit、干净树 | **已完成** |

## 3. 明确不做

- 不做 merge/rebase/cherry-pick、不改 index/ref/文件；不做 fork-point/--octopus/
  多 pair/octopus merge；不计算 ahead/behind；不新增依赖/ADR/常驻 prompt。

## 4. 成本/风险/回滚

- R1：description 382 字符 + 4 参数（2 rev/可选 workdir/max_items）；帮助从
  feature/main 找到共同基点再配合 git_diff rev；无新依赖/常驻 prompt。
- 风险：git merge-base 成功但无共同祖先时 no output→明确消息；--all 多结果
  按 max_items 限制；invalid revision 由 git stderr 返回 error；Windows git
  实测；回滚 revert feature commit。

## 5. 交付结果

- **已落地**：只读工具面新增 `git_merge_base`（maxOutputChars 12000；workdir
  可选、left/right 必填、max_items 1..20 默认10；description 382 字符）。
  `gitMergeBase` 复用 `_resolveCheckWorkdir`/`_intArg`/`_git`；left/right 安全
  校验（非空 trim、≤200、不以 "-" 开头、无空白/控制字符），分别有明确
  `left/right is required`/`must be one revision without leading...`；执行
  `git merge-base --all left right`；解析 stdout 忽略 exit marker；输出头
  `Read-only git merge-base --all (workdir: .; N shown of M, max_items X).`；
  每行 `- base[i]: <full hash>`；无共同祖先明确消息；max_items/Truncated；
  ≤12000；不写文件/不 checkout/不 merge/无新依赖。
- **证据**：`workspace_read_only_tools_test.dart` 新增1测试→**254 测试**
  （domain38/contracts2/adapters170/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实临时 repo
  root commit → feature 分支提交修改 lib/a.dart → 回当前分支 main 提交修改
  docs.md；`git_merge_base left:feature right:HEAD` → header `1 shown of 1,
  max_items 10` + `- base[0]: <root full hash>`；missing left → left is
  required；bad left `--octopus` → left must be one revision without leading；
  bad right `HEAD main` → right must be one revision without leading；unknown
  `does-not-exist` → `git merge-base failed` error；worktree bad workdir 循环与
  read-only 工具列表含 git_merge_base；旧 git/LSP 测试保持通过。
- **限制/未验证**：只支持一对 revision；`--all` 多结果按 max_items 限制/full hash
  输出；不做 fork-point/--octopus/多 pair/octopus merge/ahead-behind；
  不改变文件或 refs；仅 Windows git 实测。
- **本地提交（未 push/tag）**：`922b340` — `feat: add read-only git merge-base
  tool`；本卡收尾文档另见随后 `docs: close LH-68 ...` 提交。
