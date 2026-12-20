# LH-53 编程助手长程任务卡：只读 git_blame

> 状态：**已完成（2026-12-20）**。承接 git_log/git_show 的 workdir 与参数安全；
> 用户授权长程目标自动排期。本卡新增只读 `git_blame`，对现有文件的行范围返回
> 有界 commit/author/date/line/text 注解。

## 1. 目标

1. 只读工具面增 `git_blame`（maxOutputChars 16000；path 必填、workdir 可选、
   start_line 1..1000000 默认1、max_items 1..100 默认20；R1 description 约378
   字符）。
2. `gitBlame`：复用 `_resolveCheckWorkdir`/`_git`；path workspace/workdir
   containment + symlink + 必须现有文件；读取文件按 LineSplitter 计数，
   start_line 越界 error；end_line 限定在 lineCount；`git blame --date=short
   --abbrev=12 -L start,end -- path`（避免 git blame 不支持的 `--no-color`）；
   空文件明确消息；头带 path/lines/max_items；`_clipBashOutput`≤16000；不写文件。
3. **证据/收尾**：真实临时 git repo 2 commits 3行文件：max_items2 头 lines1-2、
   author/日期/行1 changed/行2 TODO、不含行3；start_line2 max_items1；
   start_line100 越界；missing/directory/escape 错误；worktree bad workdir 循环
   含 git_blame；read-only 工具列表含；全量门禁/文档/本地 commit。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-53.1 | tool spec + gitBlame | path/行范围校验；行数 clamp；有界输出；无写操作 | **已完成** |
| LH-53.2 | 真实 git 回归 | blame 范围/作者/文本/max_items/越界/缺失/目录/escape | **已完成** |
| LH-53.3 | 全量门禁/文档 | 244 测试、格式120、架构62、analyze/Windows Release；文档更新 | **已完成** |
| LH-53.4 | 提交收尾 | feature + close docs commit、干净树 | **已完成** |

## 3. 明确不做

- 不实现 porcelain/incremental 结构化解析、不返回完整 commit 信息/重命名跟踪/
  ignore-revs；不做写操作/不编辑文件；不新增依赖/ADR/常驻 prompt。
- 不绕过 containment/symlink 检查；不对不存在的路径猜测历史；不拼接 shell。

## 4. 成本/风险/回滚

- R1：新增 tool description 378 字符 + 四个参数 schema；在 git_status/diff/log/
  show 旁补行级作者/时间证据；无新依赖/常驻 prompt。
- 风险：git blame 的行号/日期/短 hash 依赖 git 版本，测试断言语义片段；
  空文件/非 UTF-8 文件按本地行计数 allowMalformed；path 必须当前存在的文件；
  Windows git 实测；回滚 revert feature commit。

## 5. 交付结果

- **已落地**：只读工具面新增 `git_blame`（maxOutputChars 16000；path 必填、
  workdir 可选、start_line 1..1000000 默认1、max_items 1..100 默认20；
  tool description 378 字符）。`gitBlame` 复用 `_resolveCheckWorkdir`/`_git`；
  path workspace/workdir containment + symlink + 必须现有文件；本地读取按
  LineSplitter 计数；start_line 越界 error、endLine clamp 到 lineCount；
  `git blame --date=short --abbrev=12 -L start,end -- path`；空文件明确消息；
  头带 path/lines/max_items；`_clipBashOutput`≤16000；不写文件/无新依赖。
- **证据**：`workspace_read_only_tools_test.dart` 新增1测试→**244 测试**
  （domain38/contracts2/adapters160/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实临时 git repo
  2 commits、lib/a.dart 3行（changed / // TODO: search me / final b = 2;）：
  `git_blame path:lib/a.dart max_items:2` → 头 `Read-only git blame (path:
  lib/a.dart; lines 1-2; max_items 2).`、SLH Test、日期+`1) changed`、`2)
  // TODO: search me`、不含行3、`[exit code:0]`；start_line2 max_items1 → 头
  lines 2-2、只含行2；start_line100 → outside lib/a.dart (3 lines) error；
  missing → does not exist；directory → not a file；escape → outside workspace
  error。worktree bad workdir 循环、read-only 工具列表均含 git_blame；旧测试
  保持通过。首实现带 `--no-color` 被真实 git 报 ambiguous option，已移除并验证
  （见 quality §4.80）。
- **限制/未验证**：不解析 porcelain/incremental、不返回完整 commit/重命名跟踪/
  ignore-revs；path 必须现有文件；行数/文本按 UTF-8 allowMalformed 本地读取；
  日期/短 hash 依赖 git 版本；仅 Windows git 实测；其它平台未测。
- **本地提交（未 push/tag）**：`b74b2e2` — `feat: add read-only git_blame tool`；
  本卡收尾文档另见随后 `docs: close LH-53 ...` 提交。
