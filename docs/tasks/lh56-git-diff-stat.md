# LH-56 编程助手长程任务卡：git_diff stat_only

> 状态：**已完成（2026-12-20）**。承接 git_status/git_diff；用户授权长程目标
> 自动排期。本卡为只读 `git_diff` 增加可选 `stat_only`，只返回 diffstat，便于
> 在读取大 patch 前快速了解改动范围。

## 1. 目标

1. `git_diff` schema 增 `stat_only` bool；description 更新（313 字符）说明只
   返回 diffstat；maxOutput 24000 不变。
2. `gitDiff` 在 `stat_only==true` 时向 git args 追加 `--stat`；保持现有
   `--no-ext-diff`/`--no-textconv`/`--cached`/workdir/path containment 校验；
   未设/ false 旧行为不变；不写文件/不运行项目代码/无新依赖。
3. **证据/收尾**：扩展现有真实 git `git status and diff` 测试：在 staged+
   modified lib/a.dart 后 `git_diff stat_only:true` → `lib/a.dart |`、
   `1 file changed`、无 `-final a = 1;`/`+changed`；旧 full diff 断言保持；
   全量门禁/文档/commit。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-56.1 | schema + --stat 分支 | stat_only true 只 diffstat；false 旧行为不变；仍只读 | **已完成** |
| LH-56.2 | 真实 git 回归 | stat_only 输出/无 patch/旧 diff 断言；测试数不变 | **已完成** |
| LH-56.3 | 全量门禁/文档 | 244 测试不变、格式120、架构62、analyze/Windows Release；文档更新 | **已完成** |
| LH-56.4 | 提交收尾 | feature + close docs commit、干净树 | **已完成** |

## 3. 明确不做

- 不改变 git_diff 的路径/越界/symlink/staged semantics；不新增 git 写操作；
  不做自定义颜色/numstat/name-only/word-diff；不新增依赖/ADR/常驻 prompt。

## 4. 成本/风险/回滚

- R1：description 现 313 字符，新增 stat_only bool 不增加常驻 prompt 资产；
  只读 diffstat 可在读大 patch 前快速定位；无新依赖。
- 风险：stat_only 输出仍由 `_git`/git 决定，长路径/重命名格式随 git 版本；
  Windows git 实测；回滚 revert feature commit。

## 5. 交付结果

- **已落地**：`git_diff` schema 增可选 `stat_only` bool，description 更新为 313
  字符；`gitDiff` 在 true 时追加 `--stat`，保留
  `--no-ext-diff`/`--no-textconv`/`--cached`/workdir/path containment 校验；
  false/未设旧完整 patch 行为不变；不写文件/无新依赖。
- **证据**：扩展 `workspace_read_only_tools_test.dart` 既有真实 git 测试（测试数
  仍**244**：domain38/contracts2/adapters160/UI26/app18；格式120、架构62、
  analyze/Windows Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：
  临时 repo 已 staged+modified lib/a.dart；`git_diff path:lib/a.dart
  stat_only:true` → isError=false、`lib/a.dart |`、`1 file changed`、不含
  `-final a = 1;`/`+changed`；旧 full diff 仍含 `-final a = 1;`/`+changed`/
  无 external diff；旧 git_status/git_log/git_show/git_blame/worktree 测试保持
  通过。
- **限制/未验证**：只输出 git 默认 diffstat（格式/重命名显示随 git 版本）；
  不新增 numstat/name-only/word-diff/自定义颜色；path/workdir/staged 语义不变；
  仅 Windows git 实测，其它平台未验证。
- **本地提交（未 push/tag）**：`f757c46` — `feat: add stat-only git diff option`；
  本卡收尾文档另见随后 `docs: close LH-56 ...` 提交。
