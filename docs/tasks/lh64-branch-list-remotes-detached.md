# LH-64 编程助手长程任务卡：git_branch_list remotes/detached HEAD

> 状态：**已完成（2026-12-20）**。承接 LH-59 git_branch_list；用户授权长程
> 目标自动排期。本卡为只读 `git_branch_list` 增可选 `include_remotes` 与
> detached HEAD 状态提示（短 hash），仍不 fetch/checkout/commit。

## 1. 目标

1. `git_branch_list` schema 增 `include_remotes` bool（默认 false）；description
   306→466 字符说明 remote-tracking refs prefixed remote/排除 symbolic HEAD/
   detached HEAD 提示。
2. `gitBranchList`：for-each-ref format 加 `%(refname)` 完整 ref；默认仍只
   `refs/heads`，include_remotes=true 时加 `refs/remotes`；过滤 symbolic
   `.../HEAD` ref；默认本地行输出兼容（current `*`、缩进、hash、upstream），
   remote 行 `  remote <short-name>  hash=<short>`；header 默认保持
   `Read-only local git branches ...`，include_remotes 为
   `Read-only git branches including remote-tracking refs ...`；Truncated 标签
   相应；detached 检测 `rev-parse --abbrev-ref HEAD == HEAD` 后
   `rev-parse --short HEAD`，输出 `HEAD: detached at <short>`；不写文件/无新依赖。
3. **证据/收尾**：真实临时 repo：本地默认 2 shown of2 无 remote；创建
   refs/remotes/origin/main 与 symbolic origin/HEAD 后 include_remotes → 3 shown
   of3、remote origin/main hash、不含 origin/HEAD；`git checkout --detach -q` 后
   `HEAD: detached at <short>`、无 `* ` 当前行；include_remotes+detached 同时
   工作；旧 LH-59 测试/全量门禁/文档/commit。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-64.1 | schema + remotes/detached 实现 | 可选 refs/remotes；symbolic HEAD 过滤；默认输出兼容；detached 提示 | **已完成** |
| LH-64.2 | 真实 git 测试 | remote-tracking/symbolic/HEAD detached/include_remotes 组合；旧测试保持 | **已完成** |
| LH-64.3 | 全量门禁/文档 | 250 测试、格式120、架构62、analyze/Windows Release；文档更新 | **已完成** |
| LH-64.4 | 提交收尾 | feature + close docs commit、干净树 | **已完成** |

## 3. 明确不做

- 不访问网络/不 fetch/不 checkout/不改分支；不展示 ahead/behind/提交图；
  不删除/修改任何 ref；不新增依赖/ADR/常驻 prompt。

## 4. 成本/风险/回滚

- R1：description 306→466 字符（+160）+ 一个 bool 参数；支持查看已有
  remote-tracking refs 与 detached HEAD 状态；无新依赖/常驻 prompt。
- 风险：解析 for-each-ref 完整 ref/空 upstream；symbolic remote HEAD 去重；
  detached HEAD 无当前分支标记属预期；只读 `_git`；Windows git 实测；回滚
  revert feature commit。

## 5. 交付结果

- **已落地**：`git_branch_list` schema 增 `include_remotes` bool（默认 false），
  description 306→466 字符；`gitBranchList` for-each-ref format 加
  `%(refname)` 完整 ref；默认仍只 `refs/heads`，include_remotes=true 加
  `refs/remotes`；过滤 symbolic `.../HEAD` ref；默认本地行输出兼容，remote 行
  `  remote <short-name>  hash=<short>`；header 默认保持
  `Read-only local git branches ...`，include_remotes 为
  `Read-only git branches including remote-tracking refs ...`；Truncated 标签
  相应；detached 检测 `rev-parse --abbrev-ref HEAD == HEAD` 后
  `rev-parse --short HEAD`，输出 `HEAD: detached at <short>`；不写文件/无新依赖。
- **证据**：`workspace_read_only_tools_test.dart` 新增1测试→**250 测试**
  （domain38/contracts2/adapters166/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实临时 repo
  commit baseline，branch zz-feature/lh64，update-ref refs/remotes/origin/main
  HEAD，symbolic-ref refs/remotes/origin/HEAD→origin/main：默认 2 shown of2、
  无 remote origin/main/detached；include_remotes →3 shown of3、`  remote
  origin/main  hash=<short>`、不含 origin/HEAD；`git checkout --detach -q` 后
  默认 2 shown of2、`HEAD: detached at <short>`、无 `* ` 当前行；
  include_remotes+detached →3 shown of3、detached 提示与 remote origin/main
  同时存在；旧 LH-59 本地分支/max_items/Truncated 测试保持通过。
- **限制/未验证**：只列已有 remote-tracking refs，不访问网络/fetch/checkout/改 ref；
  symbolic remote HEAD 被跳过；不展示 ahead/behind/提交图；detached 仅显示短
  hash；仅 Windows git 实测。
- **本地提交（未 push/tag）**：`4cb2013` — `feat: enhance git branch list with
  remotes and detached HEAD`；本卡收尾文档另见随后 `docs: close LH-64 ...` 提交。
