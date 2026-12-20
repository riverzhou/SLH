# LH-70 编程助手长程任务卡：git_log since/until 日期过滤

> 状态：**已完成（2026-12-20）**。承接 LH-69 git_log author/grep；用户授权
> 长程目标自动排期。本卡为只读 `git_log` 增可选 `since`/`until`（git --since/
> --until 日期字符串）；单行≤200、无控制字符；仍兼容 workdir/path/author/grep/
> max_items。

## 1. 目标

1. `git_log` schema 增可选 `since`/`until` string；description 566→709 字符
   说明 git --since/--until 示例与单行≤200/无控制字符限制；maxOutput 16000 不变。
2. `gitLog` 校验两个日期字符串（非空 trim、≤200、无 NUL/控制字符/NL）；合法时
   args 在 `--` path 前追加 `--since=<since>`/`--until=<until>`；header 显示
   `; since: ...`/`; until: ...`；未设/其它过滤组合旧行为不变；只读/无新依赖。
3. **证据/收尾**：真实临时 repo commit：since 2000-01-01 → 含提交；until
   2000-01-01 → `(git log: no output)`；since 2030-01-01 → 无输出；since 2000 +
   until 2030 → 含提交；空 since/含换行 until/201字符 since → 明确 error；
   新测试、旧测试/全量门禁/文档/commit。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-70.1 | schema + since/until 校验/args | 单行字符串安全；在 path 前；header 显示；默认兼容 | **已完成** |
| LH-70.2 | 真实 git 回归 | since/until/no-match/both/invalid；旧测试保持 | **已完成** |
| LH-70.3 | 全量门禁/文档 | 256 测试、格式120、架构62、analyze/Windows Release；文档更新 | **已完成** |
| LH-70.4 | 提交收尾 | feature + close docs commit、干净树 | **已完成** |

## 3. 明确不做

- 不新增日期格式校验/时区转换/本地化解析/相对时间确定性保证（交给 git
  --since/--until 原义）；不做 range/--all/custom format；不写入/commit/edit；
  不新增依赖/ADR/常驻 prompt。

## 4. 成本/风险/回滚

- R1：description 566→709 字符（+143）+ 2 可选字符串；支持按日期缩小历史；
  无新依赖/常驻 prompt。
- 风险：日期解析交给 git；实测 Windows git `--since=2999-01-01`（远未来年份）
  意外仍返回提交（解析溢出），测试改用 git 可正确处理的前沿日期 2030-01-01；
  在文档记录该限制，不声称校验所有日期。回滚 revert commit。

## 5. 交付结果

- **已落地**：`git_log` schema 增可选 `since`/`until` string；description
  566→709 字符；`gitLog` 校验两日期字符串（非空 trim、≤200、无 NUL/控制字符/
  NL）；合法时 args 在 `--` path 前追加 `--since=<since>`/`--until=<until>`；
  header 显示 `; since: ...`/`; until: ...`；未设/其它过滤组合旧行为不变；
  只读/无新依赖。
- **证据**：`workspace_read_only_tools_test.dart` 新增1测试→**256 测试**
  （domain38/contracts2/adapters172/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：真实临时 repo
  commit（当前日期2026-12-21）：since 2000-01-01 → header since/含提交；
  until 2000-01-01 → header until/`(git log: no output)`；since 2030-01-01 →
  `(git log: no output)`；since 2000-01-01+until 2030-01-01 → 两 header/含提交；
  空 since → `since must be a non-empty single-line string`；含换行 until →
  `until must be...`；201 字符 since → at most 200 characters；旧 git_log 与
  其它 git 测试保持通过。
- **限制/未验证**：日期解析完全交给 git --since/--until；实测 Windows git
  `--since=2999-01-01`（远未来年份）意外仍返回提交（日期解析溢出），测试用 git
  可正确处理的 2030-01-01；不做日期格式/时区/相对时间校验；不新增 range/--all/
  自定义 format；仅 Windows git 实测。
- **本地提交（未 push/tag）**：`2fe87ca` — `feat: add date filters to git log`；
  本卡收尾文档另见随后 `docs: close LH-70 ...` 提交。
