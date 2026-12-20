# LH-67 编程助手长程任务卡：git_diff name_only

> 状态：**已完成（2026-12-20）**。承接 LH-63 rev/LH-56 stat_only；用户授权
> 长程目标自动排期。本卡为只读 `git_diff` 增可选 `name_only`（仅变更路径），
> 与 `stat_only` 互斥；兼容 rev/staged/workdir/path。

## 1. 目标

1. `git_diff` schema 增可选 `name_only` bool；description 472→558 字符说明
   name_only 只列变更路径、与 stat_only 不可组合；maxOutput 24000 不变。
2. `gitDiff` 解析 `stat_only`/`name_only`；两者同时 true → error
   `stat_only and name_only cannot be combined.`；name_only=true 时向 git args
   追加 `--name-only`；保留 `--no-ext-diff`/`--no-textconv`/`--cached`/rev/
   workdir/path 校验；false/未设旧行为不变；只读/无新依赖。
3. **证据/收尾**：真实临时 repo commit baseline、修改 lib/a.dart + docs.md：
   `git_diff name_only:true` 含 lib/a.dart/docs.md、不含 `diff --git`/
   `-final a = 1;`/`+changed`；加 rev:HEAD 同结果且不含未改 lib/b.dart；
   stat_only+name_only → 互斥 error；旧测试/全量门禁/文档/commit。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-67.1 | schema + name_only 分支/互斥 | 只列路径；stat_only 冲突 error；rev/staged/workdir/path 兼容 | **已完成** |
| LH-67.2 | 真实 git 回归 | name_only 路径/无 patch/rev/conflict；旧测试保持 | **已完成** |
| LH-67.3 | 全量门禁/文档 | 253 测试、格式120、架构62、analyze/Windows Release；文档更新 | **已完成** |
| LH-67.4 | 提交收尾 | feature + close docs commit、干净树 | **已完成** |

## 3. 明确不做

- 不解析/排序路径、不额外包含未跟踪文件、不做 `--name-status`/rename status
  自定义输出；不改变 rev/staged/stat_only 语义；不新增依赖/ADR/常驻 prompt。

## 4. 成本/风险/回滚

- R1：description 472→558 字符（+86）加一个可选 bool；读取大 diff 前可先看
  影响文件清单；无新依赖/常驻 prompt。
- 风险：输出路径由 git 默认 quoting/重命名语义决定；stat_only 互斥避免歧义；
  Windows git 实测；回滚 revert feature commit。

## 5. 交付结果

- **已落地**：`git_diff` schema 增可选 `name_only` bool；description 472→558
  字符；`gitDiff` 解析 stat_only/name_only，同时 true → error `stat_only and
  name_only cannot be combined.`；name_only=true 向 git args 追加 `--name-only`；
  保留 `--no-ext-diff`/`--no-textconv`/`--cached`/rev/workdir/path 校验；
  false/未设旧行为不变；只读/无新依赖。
- **证据**：`workspace_read_only_tools_test.dart` 新增1测试→**253 测试**
  （domain38/contracts2/adapters169/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实临时 repo
  commit baseline、修改 lib/a.dart + docs.md：`git_diff name_only:true` → 含
  lib/a.dart 与 docs.md、不含 `diff --git`/`-final a = 1;`/`+changed`；
  name_only+rev:HEAD 同结果且不含未改 lib/b.dart；stat_only+name_only → error
  `stat_only and name_only cannot be combined`；旧 git diff/rev/stat_only 与其它
  git 工具测试保持通过。
- **限制/未验证**：输出路径由 git 默认 quoting/重命名语义决定；不额外包含未跟踪
  文件、不做 name-status/自定义排序；与 stat_only 互斥；仅 Windows git 实测。
- **本地提交（未 push/tag）**：`f02363f` — `feat: add name-only option to git
  diff`；本卡收尾文档另见随后 `docs: close LH-67 ...` 提交。
