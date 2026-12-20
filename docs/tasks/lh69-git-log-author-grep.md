# LH-69 编程助手长程任务卡：git_log author/grep 过滤

> 状态：**已完成（2026-12-20）**。承接 LH-51 git_log 与安全字符串参数；
> 用户授权长程目标自动排期。本卡为只读 `git_log` 增可选 `author`（git --author）
> 与 `grep`（git --grep）过滤；仍兼容 workdir/path/max_items。

## 1. 目标

1. `git_log` schema 增可选 `author`/`grep` string；description 更新为 566 字符
   说明 git --author/--grep 与单行≤200 无控制字符限制；maxOutput 16000 不变。
2. `gitLog` 校验两个过滤字符串（非空 trim、≤200、无 NUL/控制字符/NL）；合法时
   args 在 `--` path 之前追加 `--author=<author>`/`--grep=<grep>`；path 参数
   改为所有过滤选项之后添加；header 显示 `; author: ...`/`; grep: ...`；
   未设时旧行为不变；只读/无新依赖。
3. **证据/收尾**：真实临时 repo：first commit 作者 SLH Test，改 user.name
   Other Author 后提交 `fix: needle in message`；author SLH Test → 仅 first；
   author Other Author →仅 fix；grep needle →仅 fix；author Nobody→
   `(git log: no output)`；author SLH Test + grep needle→无输出；空 author/
   含换行 grep/201字符 author 均明确 error；旧 git 测试/全量门禁/文档/commit。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-69.1 | schema + author/grep 校验/args | 安全单行字符串；选项在 path 前；header 显示；默认兼容 | **已完成** |
| LH-69.2 | 真实 git 回归 | 作者过滤/grep/no-match/combined/invalid；旧测试保持 | **已完成** |
| LH-69.3 | 全量门禁/文档 | 255 测试、格式120、架构62、analyze/Windows Release；文档更新 | **已完成** |
| LH-69.4 | 提交收尾 | feature + close docs commit、干净树 | **已完成** |

## 3. 明确不做

- 不新增 `--fixed-strings`/大小写/日期范围/多作者 union/负向过滤；不改变
  workdir/path containment/max_items/输出格式；不写入/commit/edit；不新增依赖/
  ADR/常驻 prompt。

## 4. 成本/风险/回滚

- R1：description 更新为 566 字符 + 2 个可选字符串；可按作者/提交消息定位
  历史，在 path/max_items 基础上缩小范围；无新依赖/常驻 prompt。
- 风险：author/grep 按 git --author/--grep 原义（pattern）；通过选项参数传值
  避免 shell/选项注入；路径过滤参数顺序调整需保持旧断言；Windows git 实测；
  回滚 revert feature commit。

## 5. 交付结果

- **已落地**：`git_log` schema 增可选 `author`/`grep` string；description 更新为
  566 字符；`gitLog` 校验两过滤字符串（非空 trim、≤200、无 NUL/控制字符/NL）；
  合法时 args 在 `--` path 之前追加 `--author=<author>`/`--grep=<grep>`；path
  参数改为所有过滤选项之后添加；header 显示 `; author: ...`/`; grep: ...`；
  未设时旧行为不变；只读/无新依赖。
- **证据**：`workspace_read_only_tools_test.dart` 新增1测试→**255 测试**
  （domain38/contracts2/adapters171/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实临时 repo：
  first commit 作者 SLH Test，改 user.name Other Author 后提交
  `fix: needle in message`；author SLH Test → header author/仅 first；author
  Other Author →仅 fix；grep needle → header grep/仅 fix；author Nobody →
  `(git log: no output)`；author SLH Test + grep needle →无输出；空 author/
  含换行 grep/201字符 author 均明确 error；旧 git_log/path/max_items 与其它
  git 测试保持通过。
- **限制/未验证**：author/grep 按 git --author/--grep 原义（pattern）；只支持
  单字符串，不新增 fixed-strings/大小写/日期范围/多作者 union；保持
  workdir/path containment/max_items/输出格式；仅 Windows git 实测。
- **本地提交（未 push/tag）**：`20b7e1f` — `feat: add author and grep filters to
  git log`；本卡收尾文档另见随后 `docs: close LH-69 ...` 提交。
