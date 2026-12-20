# LH-63 编程助手长程任务卡：git_diff 可选 rev 比较

> 状态：**已完成（2026-12-20）**。承接 LH-56 git_diff stat_only；用户授权
> 长程目标自动排期。本卡为只读 `git_diff` 增可选 `rev`（commit/branch/tag），
> 比较工作区或暂存 index 到指定 revision；复用安全 rev 校验并兼容 staged/
> stat_only/workdir/path。

## 1. 目标

1. `git_diff` schema 增可选 `rev` string；description 313→472 字符说明
   commit/branch/tag、禁止 leading "-"/空白/控制字符、staged 时将 index 与
   rev 比较；maxOutput 24000 不变。
2. `gitDiff` 在 workdir 校验后解析 rev：非 null 时必须为非空 string（trim
   后非空）→ 单 revision 长度≤200、不以 "-" 开头、无空白（含内部）与控制
   字符；通过则加入 git args（options 后），path containment/存在校验保持；
   staged=true 即 `git diff --cached <rev>`；stat_only=true 仍只 diffstat；
   未设 rev 旧语义不变；只读/无新依赖。
3. **证据/收尾**：真实临时 repo commit baseline、修改 lib/a.dart：
   rev HEAD → `-final a = 1;` + `+changed`；rev HEAD + stat_only → `lib/a.dart |`/
   `1 file changed`/无 patch；git add 后 staged:true + rev HEAD → index 对
   HEAD patch；invalid rev（--no-index/HEAD main/含换行）与 empty 均 error；
   新测试、旧 git 测试/全量门禁/文档/commit。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-63.1 | schema + rev 校验/args | 安全拒绝 option-like/空白/控制；旧行为不变；staged/stat_only 兼容 | **已完成** |
| LH-63.2 | 真实 git 证据 | rev HEAD patch/stat_only/staged/invalid/empty；旧测试保持 | **已完成** |
| LH-63.3 | 全量门禁/文档 | 249 测试、格式120、架构62、analyze/Windows Release；文档更新 | **已完成** |
| LH-63.4 | 提交收尾 | feature + close docs commit、干净树 | **已完成** |

## 3. 明确不做

- 不支持 rev..rev/多 revision/区间/路径外的 refspec；不自动 fetch/checkout；
  不做提交/写操作；不修改 git_status/git_show/git_blame 语义；不新增依赖/ADR/
  常驻 prompt。

## 4. 成本/风险/回滚

- R1：description 313→472 字符（+159）加一个可选 rev 参数；可对比本地分支/
  历史审查变更；无新依赖/常驻 prompt。
- 风险：rev 由 git 解析，安全校验拒绝 option-like/空白/控制/超长，仍只读 diff；
  初始 lint info `if (rev != null) rev` 改为 `?rev`；Windows git 实测；回滚
  revert feature commit。

## 5. 交付结果

- **已落地**：`git_diff` schema 增可选 `rev` string，description 313→472
  字符；`gitDiff` 在 workdir 校验后解析 rev：非 null 时必须为非空 string（trim
  后非空）→ 单 revision 长度≤200、不以 "-" 开头、无空白（含内部）与控制字符；
  通过则加入 git args（options 后，使用 `?rev` null-aware element），path
  containment/存在校验保持；staged=true 即 `git diff --cached <rev>`；
  stat_only=true 仍只 diffstat；未设 rev 旧语义不变；只读/无新依赖。
- **证据**：`workspace_read_only_tools_test.dart` 新增1测试→**249 测试**
  （domain38/contracts2/adapters165/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实临时 repo
  配置 user、commit baseline、修改 lib/a.dart 为 changed：`git_diff path
  lib/a.dart rev HEAD` → `-final a = 1;` + `+changed`；rev HEAD + stat_only →
  `lib/a.dart |`/`1 file changed`/无 patch；`git add` 后 staged:true + rev HEAD
  → `-final a = 1;`/`+changed`；invalid rev `--no-index`/'HEAD main'/'HEAD\nmain'
  → `rev must be one revision without leading...`；empty '   ' → `rev must be a
  non-empty string`；旧 git_status/diff/log/show/blame/branch/worktree 测试
  保持通过。初始 lint info `if (rev != null) rev` 已改为 `?rev`。
- **限制/未验证**：只支持单个 revision，不支持 rev..rev/多 revision/区间/refspec；
  不自动 fetch/checkout/commit；rev 交给本地 git 解析；仅 Windows git 实测。
- **本地提交（未 push/tag）**：`8623fb9` — `feat: add revision comparison to git
  diff`；本卡收尾文档另见随后 `docs: close LH-63 ...` 提交。
