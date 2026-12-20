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

## 5. 交付结果（2026-12-20）

- 本地 commit（未 push/tag）：`73a92d6` — `feat: enhance apply_patch newline and
  file lifecycle support`。
- 新支持：
  - `\ No newline at end of file` marker 附着到上一 hunk 行（`_UnifiedPatchLine.
    noNewline`）；old 侧 marker 与源文件 EOF newline 标志不一致 → error
    `no-newline marker does not match source EOF`；added 行带 marker 可生成无
    trailing newline；非末行无换行 → error；
  - CRLF 源文件（仅纯 CRLF 支持；裸 CR / 混合 CRLF+LF error）输出保持 CRLF；
    LF 源保持 LF；空文件/无尾 newline 源可用（行 + newline flag 重建）；hunk
    仍按 oldStart 精确匹配 context/removed 行；
  - 新建：`--- /dev/null` + `+++ b/path`（new file mode 头允许）；目标经
    `_canonicalTargetForWrite` 且必须不存在；无需 read_file；对空原文本 apply
    hunks；`_originals.putIfAbsent(path, () => null)`（restore_file 删除新建）；
    写后 read-back hash；更新 `_observedHashes`；输出 new file/hunk/+/-/hash/
    read-back verified；
  - 删除：`--- a/path` + `+++ /dev/null`（deleted file mode 头允许）；需 fresh
    read_file+hash；apply 结果必须为空文本；保存原字节后 file.deleteSync()，
    确认不存在，成功移除 `_observedHashes[path]`；输出 deleted/hash→deleted；
    restore_file 可恢复原字节；
  - 全部预检后执行；写入/删除/read-back 失败逆序回滚（新建删除文件并移除
    `_originals`；更新/删除恢复 oldBytes）并如实报告；失败不更新 observed；
  - 仍拒绝 rename/copy、binary、quoted path、重复 canonical section、非法
    synthetic 头、路径越界/目录/不存在、hunk 计数/前缀；输出≤12000；schema/
    description 1439→1595 源码字符（+156 非零 token）；无新依赖/无 prompt 资产。
- 测试：`test/code/apply_patch_test.dart` 改为 5 个（原 3 个扩展，+2）：
  - 原多文件多 hunk、hash 更新后 edit_file、restore_file、未读/部分未读/
    stale/context mismatch 回归保持；
  - no-newline a→b 无尾保持无尾；c（no-newline）→d 得 `d\n`；CRLF
    `one\r\ntwo\r\n`→`one\r\nchanged\r\n` 保持 CRLF；空文件 hunk `-0,0 +1,2`
    → `first\nsecond\n`、+2/-0；
  - new file lib/new.txt `hello\nworld\n` → new file/+2/-0/read-back verified；
    hash 更新 → edit_file 无需重读成功；restore_file 删除新建；新建到已存在
    lib/a.dart → already exists 且 a 不变；未读 b 删除拒绝、读后删除成功、
    文件消失、restore_file 恢复原字节；
  - invalid 空/无 diff/rename/Binary/双侧 /dev/null/计数不足/../outside/重复
    section error 且文件不变；LF 源 marker 不匹配 error 且不变；混合换行
    lib/mixed.txt → Mixed CRLF/LF error 且原字节不变；readonly 不暴露。
  - 全量：**205 测试通过**（domain 38、contracts 2、adapters 121、UI 26、app 18；
    adapters 119→121，+2）、格式 113 文件 0 待改、架构 60 文件 0 违规、`flutter
    analyze` 无问题、`flutter build windows` Release 成功；无模型调用（0 tokens）。
- 限制/未验证：仍不支持 rename/copy/binary/quoted/fuzzy；跨文件写/删失败回滚
  未做确定性 IO 故障注入；仅 Windows 11 实测。
