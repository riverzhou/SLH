# LH-18 编程助手长程任务卡：原子批量精确编辑（apply_edits）

> 状态：**已完成（2026-12-20）**。在单次 `edit_file`、受控 rename/format 之后，
> 增加一次调用完成多文件多 hunk 的精确字符串替换：全部预检、全部写成功或回滚，
> 仍受 read-before-edit / hash / `_observedHashes` / `_originals`/`restore_file`
> 保护。

## 1. 阶段目标

新增 edit 工具面 `apply_edits`（readOnly=false；readonly 不暴露）：
- 输入 `edits`：非空数组 1–50 项；每项 `path`（workspace 相对）、`old_string`
  非空、`new_string`、可选 `replace_all` bool（默认 false）；`old_string` 与
  `new_string` 必须不同；每个 path 经 `_canonicalExisting` containment/symlink
  且必须是现存普通文件；
- 按输入顺序应用到内存中的文本；每个 hunk 要求出现且唯一（replace_all=false），
  或 replace_all 替换全部；任一错误/未读/陈旧 hash/坏参数 → 整批 fail-closed，
  不写任何文件；
- 全部预检成功后：`_originals.putIfAbsent` 保存首次原字节；逐文件 `_atomicWrite`；
  read-back SHA-256 必须一致；任一步失败逆序回滚已写文件并如实报告；
  成功后更新每个变更文件的 `_observedHashes` 为新 hash；
- 输出 bounded ≤12000：edits 数、每文件 N edit(s)、old→new sha256、read-back
  verified、restore_file 提示；无变更/错误不冒充成功；无新依赖/不改 prompt
  资产；tool schema 成本如实记录（非零 token）。

## 2. 不在本批

- 自动 merge/commit/push；unified diff 文本解析；二进制文件编辑；
- 与 worktree/checkpoint 的额外整合；不改 prompt/权限/预算。

## 3. 里程碑与验收

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-18.1 | 输入/预检/顺序 apply | edits 校验（数组/空/50/每项字段/old!=new/replace_all bool/path canonical 普通文件）；每个文件 read-before-edit hash 匹配；按输入顺序在内存文本上精确替换；old 不存在/多匹配未 allow/UTF-8 错误 fail-closed 不写 | **已完成** |
| LH-18.2 | 多文件原子写/回滚/恢复元数据/输出 | `_originals.putIfAbsent`、`_atomicWrite`、read-back hash、失败逆序回滚并报告、成功后 `_observedHashes` 更新；≤12000 输出；无新依赖/无 prompt | **已完成** |
| LH-18.3 | 真实回归 | 真实 workspace 文本/Dart 文件：多文件多 hunk、同文件顺序 hunk、replace_all、read-before-edit 未读/部分未读拒绝且不写、陈旧 hash 拒绝、0/多匹配错误、非法 edits/path、rollback 分支实现说明；全量门 ≥197 测试 | **已完成** |
| LH-18.4 | 收尾 | quality §4.45、README/AGENTS/roadmap、task card、本地 commits、工作树干净、无新依赖/许可变化、不 push/tag | **已完成** |

## 4. 安全与约束

- 复用 `_canonicalExisting`、`_observedHashes`、`_atomicWrite`、`_originals`；
  不在未读/陈旧文件上写入；不绕 read-before-edit；不写 workspace 外。
- 批量写不是数据库事务，但预检在写前全部完成、写失败逆序回滚；本批实现该
  回滚路径，故障注入测试未直接覆盖要如实写。
- 无新依赖/无 prompt；schema 成本如实记录（非零 token）；需要决策/连续失败
  记录并停下。

## 5. 后续候选（本批不自动开始）

- unified diff/apply_patch、与 worktree 的批量 edits 联动另行排期。
