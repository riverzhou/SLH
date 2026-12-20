# LH-72 编程助手长程任务卡：git_show name_only / ignore_whitespace

> 状态：**已完成（2026-12-20）**。承接 LH-71 git_diff ignore_whitespace；用户
> 授权长程目标自动排期。本卡为只读 `git_show` 增可选 `name_only` 与
> `ignore_whitespace`，兼容 rev/workdir/path，`name_only` 与 `stat_only` 互斥。

## 1. 目标

1. `git_show` schema 增可选 `name_only`/`ignore_whitespace` bool；description
   更新为 563 字符说明 diffstat/changed paths/互斥/ignore-all-space；maxOutput
   24000 不变。
2. `gitShow` 解析两 bool；stat_only+name_only 同时 true → error
   `stat_only and name_only cannot be combined.`；args 模式按 name_only
   `--name-only` / stat_only `--stat` / 否则 `--patch`；ignore_whitespace=true
   追加 `--ignore-all-space`；header mode 显示 name/stat/patch 与 ignore 标记；
   rev/path 校验保持；未设旧行为不变；只读/无新依赖。
3. **证据/收尾**：真实临时 repo 提交 baseline `final a = 1;` 后提交空白变更
   `final  a  =  1;`：默认 git_show HEAD →spacing change + patch 两行；
   ignore_whitespace:true →header 标记/提交消息仍在、无 patch 两行；
   name_only:true →mode name/消息/lib/a.dart、无 diff --git/无 patch 行；
   stat_only+name_only →互斥 error；旧 git_show/其它测试保持；全量门禁/文档/
   commit。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-72.1 | schema + 模式/互斥/ignore args | name_only/ignore_whitespace 正确；旧行为不变 | **已完成** |
| LH-72.2 | 真实 git 回归 | default/ignore/name_only/conflict；旧测试保持 | **已完成** |
| LH-72.3 | 全量门禁/文档 | 258 测试、格式120、架构62、analyze/Windows Release；文档更新 | **已完成** |
| LH-72.4 | 提交收尾 | feature + close docs commit、干净树 | **已完成** |

## 3. 明确不做

- 不做 --ignore-space-change/--ignore-blank-lines 独立开关；不改变 rev 安全
  校验/workdir/path containment/stat_only 语义；不写文件/checkout/edit；
  不新增依赖/ADR/常驻 prompt。

## 4. 成本/风险/回滚

- R1：description 更新为 563 字符 + 2 个可选 bool；提交审查可只看路径或忽略
  空白噪声；无新依赖/常驻 prompt。
- 风险：参数模式互斥避免歧义；git show --ignore-all-space 对空白-only 提交
  仍保留 metadata、仅省略 diff；Windows git 实测；回滚 revert commit。

## 5. 交付结果

- **已落地**：`git_show` schema 增可选 `name_only`/`ignore_whitespace` bool；
  description 更新为 563 字符；`gitShow` 解析两 bool；stat_only+name_only 同时
  true → error `stat_only and name_only cannot be combined.`；args 模式按
  name_only `--name-only` / stat_only `--stat` / 否则 `--patch`；
  ignore_whitespace=true 追加 `--ignore-all-space`；header mode 显示
  name/stat/patch 与 ignore 标记；rev/path 校验保持；未设旧行为不变；只读/
  无新依赖。
- **证据**：`workspace_read_only_tools_test.dart` 新增1测试→**258 测试**
  （domain38/contracts2/adapters174/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实临时 repo
  提交 baseline `final a = 1;` 后提交空白变更 `final  a  =  1;`：默认 git_show
  HEAD →`spacing change` + `-final a = 1;`/`+final  a  =  1;`；
  ignore_whitespace:true →header 标记/提交消息仍在、无两行 patch；
  name_only:true →`mode: name`/消息/lib/a.dart、无 diff --git/无 patch 行；
  stat_only+name_only →`stat_only and name_only cannot be combined` error；
  旧 git_show/其它测试保持通过。
- **限制/未验证**：不新增 --ignore-space-change/--ignore-blank-lines 独立开关；
  不改变 rev 安全校验/workdir/path containment/stat_only 语义；ignoring 策略
  按 git --ignore-all-space 原义；仅 Windows git 实测。
- **本地提交（未 push/tag）**：`65deb2b` — `feat: add name-only and whitespace
  options to git show`；本卡收尾文档另见随后 `docs: close LH-72 ...` 提交。
