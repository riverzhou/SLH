# LH-19 编程助手长程任务卡：Unified Diff 补丁应用（apply_patch）

> 状态：**已完成（2026-12-20）**。`apply_edits` 已是结构化 exact 编辑；本批补上
> 常见 unified diff 文本输入（`git diff` 风格），让模型可直接应用检查后的补丁，
> 仍遵循 read-before-edit/hash/原子写/回滚/`restore_file`。

## 1. 阶段目标

新增 edit 工具面 `apply_patch`（readOnly=false；readonly 不暴露）：
- 输入 `patch` 非空字符串；支持标准 unified diff（可多文件、多 hunk，Git 风格
  `diff --git`/`index` 头可跳过；`--- a/path` + `+++ b/path`、`@@ -l,s +l,s @@`）；
- 拒绝：新文件/删除（`/dev/null`）、rename（old path != new path）、二进制补丁、
  `\ No newline at end of file`、CRLF 源文件、非法 hunk 头/计数、无 hunk、重复
  同一文件、路径越界/不存在/目录；所有文件必须 fresh read_file 且 hash 匹配；
- 按原始行号在内存验证 context/old 行（逐行精确匹配；不符报错不写）；生成新文
  本后逐文件 `_originals.putIfAbsent`、`_atomicWrite`、read-back SHA-256；
  任一失败逆序回滚并如实报告；成功后更新 `_observedHashes`；
- 输出 ≤12000：Applied patch 到 N 文件，每文件 hunk 数、+added/-removed、
  old→new sha256、read-back verified、restore_file 提示；无新依赖/无 prompt。

## 2. 里程碑与验收

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-19.1 | 统一 diff parser | 支持多文件/多 hunk、`---`/`+++` 路径（剥离 a/b 前缀）、context/-/+ 行、旧行号与 context 校验、新/旧计数校验；拒绝 `/dev/null`/rename/binary/no-newline/CRLF/非法格式/重复文件/空 patch | **已完成** |
| LH-19.2 | apply_patch 工具与安全写入 | 每个目标文件 read-before-edit + hash；预检后内存 apply；全部成功才写；`_originals`/`_atomicWrite`/read-back/失败逆序回滚/成功后更新 hashes；输出≤12000；readonly 不暴露；无新依赖/无 prompt | **已完成** |
| LH-19.3 | 真实回归 | 真实 workspace 文本/Dart 文件：单/多文件多 hunk apply（git diff 风格 a/ b/ 头、context/add/remove）、hash 更新后 edit_file 可用、restore_file 回到 patch 前、未读/stale 拒绝、context 不符拒绝、非法/多文件原子失败不写；全量门 ≥200 测试 | **已完成** |
| LH-19.4 | 收尾 | quality §4.46、README/AGENTS/roadmap、task card、本地 commits、工作树干净、无新依赖/许可变化、不 push/tag | **已完成** |

## 3. 安全与约束

- 复用 `_canonicalExisting`/`_observedHashes`/`_atomicWrite`/`_originals`；
  严格只改已有文件，不创建/删除/重命名；不改文件权限/模式；不绕 read-before-edit。
- 本批不支持 `\ No newline at end of file` 与 CRLF（明确 error，不静默改换行）；
  不做模糊匹配/fuzz/行号偏移搜索（context 必须精确匹配）。
- 无新依赖/无 prompt；schema 成本如实记录（非零 token）；需要决策/连续失败
  记录并停下。

## 4. 后续候选（本批不自动开始）

- 支持 no-newline/CRLF 补丁、二进制/新文件补丁、rename 等另行排期。

## 5. 交付结果（2026-12-20）

- 本地 commit（未 push/tag）：`833a267` — `feat: add unified diff apply_patch
  tool`。
- edit 工具面新增 `apply_patch`（readOnly=false；readonly 不暴露）：
  - `patch` 非空 unified diff；parser 支持多文件/多 hunk、Git diff/index 头跳
    过、`--- a/`/`+++ b/` 剥前缀且 old/new path 必须相同、`@@ -l,s +l,s @@`
    （count 缺省1）、context/空行/-/+ 行、新旧计数校验；
  - 明确拒绝空/无 section/无 hunks、`/dev/null` 新建删除、rename/copy、
    Binary files/GIT binary patch、new/deleted/mode/rename/copy 头、quoted
    path、CR、`\ No newline at end of file`、非法 hunk 头/计数/前缀、重复
    canonical file section、路径越界/不存在/目录；
  - 每个目标文件 fresh read_file + hash；源非空 LF 且末尾 newline（拒 CRLF/
    无尾 newline）；`_applyUnifiedHunks` 按 oldStart 逐行精确匹配 context/
    removed 行（无 fuzzy/偏移），不符 `context mismatch at file line N`；
  - 全部预检成功后 `_originals.putIfAbsent`、逐文件 `_atomicWrite`、read-back
    SHA-256；失败逆序回滚并如实报告、不更新 hash；成功更新所有变更文件
    `_observedHashes`；restore_file 可回 patch 前；无 effective change 不写；
  - 输出 `Applied unified patch to N file(s) atomically (H hunk(s)):`、每文件
    `- rel: K hunk(s), +added/-removed line(s) · sha256 old → new · read-back
    verified`、restore_file 提示，≤12000 字符；schema/description 约 1439
    源码字符（非零 token）；无新依赖/无 prompt 资产。
- 测试：新 `test/code/apply_patch_test.dart` 3 个真实 workspace 文件：
  1. `diff --git` a/b 头 a.dart 1 hunk + b.md 2 hunk → 2 files / 3 hunk(s)、
     +1/-1 与 +2/-2、read-back verified、内容正确、hash 更新后 edit_file 无重读
     成功、restore_file 两文件回 patch 前。
  2. 全未读 / 只读 a 后 b 未读整批拒绝不写；外部改 a 后 stale 拒绝、外部内容
     保留、b 不变；context WRONG → context mismatch，b 不变。
  3. readonly 无/edit 有/readOnly=false；invalid 空、无 diff、/dev/null 新建、
     /dev/null 删除、rename、Binary files、计数不足、no-newline marker、
     ../outside、重复 section 全 error 且 a/b 不变；读过后 CRLF 源 apply 报
     `CRLF source files are not supported` 且原字节未变。
  - 全量：**203 测试通过**（domain 38、contracts 2、adapters 119、UI 26、app 18；
    adapters 116→119，+3）、格式 113 文件 0 待改、架构 60 文件 0 违规、`flutter
    analyze` 无问题、`flutter build windows` Release 成功；无模型调用（0 tokens）。
- 限制/未验证：不支持 new/delete/rename/copy/二进制/权限 mode/no-newline/CRLF/
  quoted paths/fuzzy/行号偏移/空文件 patch；跨文件写失败回滚未做确定性 IO 故障
  注入；仅 Windows 11 实测。
