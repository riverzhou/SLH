# LH-71 编程助手长程任务卡：git_diff ignore_whitespace

> 状态：**已完成（2026-12-20）**。承接 LH-67 name_only/LH-63 rev；用户授权
> 长程目标自动排期。本卡为只读 `git_diff` 增可选 `ignore_whitespace`，使用
> git `--ignore-all-space` 忽略纯空白差异；旧默认行为不变。

## 1. 目标

1. `git_diff` schema 增可选 `ignore_whitespace` bool；description 558→606 字符
   说明 true 时追加 `--ignore-all-space`；maxOutput 24000 不变。
2. `gitDiff` 在 args 追加 `if (input['ignore_whitespace'] == true)
   '--ignore-all-space'`；兼容 rev/staged/stat_only/name_only/workdir/path；
   未设/false 旧行为不变；只读/无新依赖。
3. **证据/收尾**：真实临时 repo commit `final a = 1;` 后仅改空白为
   `final  a  =  1;`：普通 diff 显示 `-final a = 1;`/+空白改动；
   ignore_whitespace:true → `(git diff: no output)`；再改为
   `final changed = 2;` 时 ignore_whitespace:true 仍显示语义改动
   `-final a = 1;`/`+final changed = 2;`；新测试、旧测试/全量门禁/文档/commit。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-71.1 | schema + ignore_whitespace args | true 只忽略空白；false 旧行为不变；兼容其它参数 | **已完成** |
| LH-71.2 | 真实 git 回归 | 纯空白隐藏/普通 diff 可见/语义改动仍显示；旧测试保持 | **已完成** |
| LH-71.3 | 全量门禁/文档 | 257 测试、格式120、架构62、analyze/Windows Release；文档更新 | **已完成** |
| LH-71.4 | 提交收尾 | feature + close docs commit、干净树 | **已完成** |

## 3. 明确不做

- 不做 `--ignore-space-change`/`--ignore-blank-lines` 独立开关；不改变 name_only/
  stat_only/rev/staged/path/workdir 语义；不写文件/commit/edit；不新增依赖/ADR/
  常驻 prompt。

## 4. 成本/风险/回滚

- R1：description 558→606 字符（+48）+ 一个可选 bool；纯格式/缩进噪声不淹没
  语义 diff；无新依赖/常驻 prompt。
- 风险：忽略策略完全按 git `--ignore-all-space` 原义；测试含纯空白隐藏和语义
  改动仍显示两条；Windows git 实测；回滚 revert feature commit。

## 5. 交付结果

- **已落地**：`git_diff` schema 增可选 `ignore_whitespace` bool；description
  558→606 字符；`gitDiff` args 追加 `if (input['ignore_whitespace'] == true)
  '--ignore-all-space'`；兼容 rev/staged/stat_only/name_only/workdir/path；
  未设/false 旧行为不变；只读/无新依赖。
- **证据**：`workspace_read_only_tools_test.dart` 新增1测试→**257 测试**
  （domain38/contracts2/adapters173/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实临时 repo
  commit `final a = 1;` 后仅改空白为 `final  a  =  1;`：普通 diff 含
  `-final a = 1;`/`+final  a  =  1;`；ignore_whitespace:true →
  `(git diff: no output)`；再改为 `final changed = 2;` 后
  ignore_whitespace:true 仍返回 `-final a = 1;`/`+final changed = 2;`；旧
  git diff/rev/stat_only/name_only 与其它测试保持通过。
- **限制/未验证**：忽略策略完全按 git `--ignore-all-space` 原义；不新增
  --ignore-space-change/--ignore-blank-lines 独立开关；不改变其它 diff 参数
  语义；仅 Windows git 实测。
- **本地提交（未 push/tag）**：`ff1c790` — `feat: add ignore-whitespace option
  to git diff`；本卡收尾文档另见随后 `docs: close LH-71 ...` 提交。
