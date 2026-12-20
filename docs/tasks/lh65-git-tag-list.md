# LH-65 编程助手长程任务卡：只读 git_tag_list

> 状态：**已完成（2026-12-20）**。承接 LH-64 git_branch_list；用户授权长程目标
> 自动排期。本卡新增只读 `git_tag_list`，返回本地标签名、目标短 hash、对象类型、
> 创建日期与主题；支持 workdir 与 max_items。

## 1. 目标

1. 只读工具面增 `git_tag_list`（maxOutputChars 12000；workdir 可选、
   max_items 1..200 默认50；R1 description 317 字符）。
2. `gitTagList`：复用 `_resolveCheckWorkdir`/`_intArg`/`_git`；
   `git for-each-ref --format=%(refname:short)%09%(objectname:short)%09%
   (*objectname:short)%09%(objecttype)%09%(creatordate:short)%09%(subject)
   refs/tags`；解析出 tag 名/target short hash（annotated 优先 peeled
   `*objectname`，lightweight 用 objectname）/objecttype/date/subject；输出头
   `Read-only git tags (workdir: .; N shown of M, max_items X).`；每行
   `- <tag>  hash=<target>  type=<type>  date=<YYYY-MM-DD>  subject=<...>`；
   无 tag → `No tags found.`；max_items 截断 + Truncated；≤12000；不写文件/不
   fetch/不创建或移动 tag/无新依赖。
3. **证据/收尾**：真实临时 repo：lightweight `v1.0.0`（type=commit，目标 hash
   为 commit short，subject `first: add a`）+ annotated `v2.0.0 -m Release two`
   （type=tag，peeled hash 同 commit short，subject Release two）；date 正则；
   max_items1 → 仅 v1 + Truncated 2 total tags；worktree bad workdir 循环与
   read-only 列表含 git_tag_list；全量门禁/文档/commit。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-65.1 | tool spec + gitTagList | for-each-ref 解析/annotated peeled/空列表/max_items/只读 | **已完成** |
| LH-65.2 | 真实 git 回归 | lightweight/annotated target hash/type/date/subject/max_items1/Truncated | **已完成** |
| LH-65.3 | 全量门禁/文档 | 251 测试、格式120、架构62、analyze/Windows Release；文档更新 | **已完成** |
| LH-65.4 | 提交收尾 | feature + close docs commit、干净树 | **已完成** |

## 3. 明确不做

- 不 fetch 远端 tags、不创建/删除/移动 tag；不做语义版本排序/签名验证/
  release 内容；不新增依赖/ADR/常驻 prompt。

## 4. 成本/风险/回滚

- R1：description 317 字符 + 两参数；为 release 检查提供本地 tag/目标信息；
  无新依赖/常驻 prompt。
- 风险：for-each-ref 空 subject/trailing 字段、annotated vs lightweight
  objecttype/peeled hash 差异；真实测试已覆盖；只读 `_git`；Windows git 实测；
  回滚 revert feature commit。

## 5. 交付结果

- **已落地**：只读工具面新增 `git_tag_list`（maxOutputChars 12000；workdir 可选、
  max_items 1..200 默认50；description 317 字符）。`gitTagList` 复用
  `_resolveCheckWorkdir`/`_intArg`/`_git`；`git for-each-ref --format=%
  (refname:short)%09%(objectname:short)%09%(*objectname:short)%09%
  (objecttype)%09%(creatordate:short)%09%(subject) refs/tags`；解析 tag 名/
  target short hash（annotated 优先 peeled `*objectname`，lightweight 用
  objectname）/objecttype/date/subject；输出头 `Read-only git tags (workdir: .;
  N shown of M, max_items X).`；每行 `- <tag>  hash=<target>  type=<type>
  date=<YYYY-MM-DD>  subject=<...>`；无 tag → `No tags found.`；截断 +
  Truncated；≤12000；不写文件/不 fetch/不创建或移动 tag/无新依赖。
- **证据**：`workspace_read_only_tools_test.dart` 新增1测试→**251 测试**
  （domain38/contracts2/adapters167/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实临时 repo
  commit baseline 后 lightweight `v1.0.0` + annotated `v2.0.0 -m Release two`：
  `2 shown of 2`、`v1.0.0 hash=<short> type=commit date=YYYY-MM-DD
  subject=first: add a`、`v2.0.0 hash=<same short> type=tag`、
  subject=Release two；max_items1 →1 shown of2/仅 v1 + Truncated item budget1/
  2 total tags；无绝对路径；worktree_git_test bad workdir 循环与 read-only
  工具列表含 git_tag_list；旧 git 工具测试保持通过。
- **限制/未验证**：只本地 refs/tags，不 fetch/远端 tag/签名验证/语义版本排序/
  release 内容；subject/date 为 git for-each-ref creatordate/subject 原义；
  仅 Windows git 实测。
- **本地提交（未 push/tag）**：`f771772` — `feat: add read-only git tag list
  tool`；本卡收尾文档另见随后 `docs: close LH-65 ...` 提交。
