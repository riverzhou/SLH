# LH-20 编程助手长程任务卡：apply_patch 兼容性增强（no-newline / CRLF / 新建 / 删除）

> 状态：**已完成（2026-12-20）**。LH-19 的 `apply_patch` 只支持已有 LF 文件；
> 本批补齐常见 diff 场景：`\ No newline at end of file`、CRLF 源文件、
> `--- /dev/null` 新建与 `+++ /dev/null` 删除，同时保留 read-before-edit /
> hash / 原子写 / 回滚 / `_originals` / restore_file。

## 1. 阶段目标

- parser 支持 marker：hunk 行后的 `\ No newline at end of file` 附着到上一行
  （old/new 侧语义按行处理）；支持 CRLF 源文件（仅当全部换行为 CRLF；混合/裸
  CR 拒绝），默认保持原文件 EOL；支持空文件/无尾 newline 源文本；
- 支持新建：`--- /dev/null` + `+++ b/path`，hunk 只能对空原文件应用，目标路径
  必须不存在（`_canonicalTargetForWrite` containment），写后 `_originals` 记录
  `null`（restore_file 会删除新建文件），`_observedHashes` 更新为其 hash；
- 支持删除：`--- a/path` + `+++ /dev/null`，需 fresh read_file/hash，apply 后
  新文本必须为空；先 `_originals` 保存原字节，再删除文件并移除 observed hash
  （restore_file 可恢复原字节）；所有变更（含新建/删除）逆序回滚且如实报告；
- 仍拒绝 rename/copy、二进制、quoted path、无效/不支持 synthetic 头、路径越界、
  重复 section；输出≤12000，含 new/deleted 标记、hunk 数、+/-、hash、read-back。

## 2. 里程碑与验收

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-20.1 | parser 兼容性 | marker 附着与 old/new newline 语义；CRLF/混合换行处理；empty/no-trailing-newline 源；/dev/null new/delete 解析与 flags；旧格式/非法输入仍拒绝 | **已完成** |
| LH-20.2 | apply 新建/删除/回滚/restore | new target 必须不存在；delete 需 read+hash 且新文本为空；原字节/observed/`_originals` 语义正确；原子写/删除/read-back/失败逆序回滚；输出≤12000；readonly 不暴露；无新依赖/无 prompt | **已完成** |
| LH-20.3 | 回归 | 真实 workspace：no-newline old→new、CRLF 保持 CRLF、空文件新增行、新建文件+restore_file 删除、有 hash 的删除+restore_file 恢复、未读/陈旧拒绝、marker 不一致/混合换行/目标已存在/非法头部拒绝、多文件成功/失败不写；全量门 ≥203 测试 | **已完成** |
| LH-20.4 | 收尾 | quality §4.47、README/AGENTS/roadmap、task card、本地 commits、工作树干净、无新依赖/许可变化、不 push/tag | **已完成** |

## 3. 安全与约束

- 新建/删除是真实写操作：新建仅目标不存在，删除需 fresh read_file+hash；不改
  文件权限；不跟随 symlink 逃逸；不覆盖已存在文件；所有操作成功或逆序回滚。
- 保持拒绝 rename/copy/二进制/quoted path。无新依赖/无 prompt；schema 变化
  如实记录（非零 token）；需要决策/连续失败记录并停下。

## 4. 后续候选（本批不自动开始）

- binary/rename/copy patch、跨文件写故障注入等另行排期。
