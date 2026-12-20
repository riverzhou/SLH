# LH-11 编程助手长程任务卡：受控应用 Dart LSP 重命名

> 状态：**已完成（2026-12-20）**。LH-10 已交付 `code_rename_preview`（只读预览）；
> 本批把它推进为真正可写、但受 read-before-edit/hash/原子写/回滚保护的
> `code_rename_apply`。不自动应用任意 WorkspaceEdit，仅执行由真实
> `textDocument/rename` 返回的 text edits。

## 1. 阶段目标

1. 新增 `code_rename_apply`（edit 工具面，**readOnly=false**；readonly 工具面不
   暴露）：输入 path + 1-based line/column + `new_name`（Dart 标识符校验）；
2. 用真实 Dart LSP `textDocument/rename` 取得所有 WorkspaceEdit text edits；
   **所有目标文件必须**：
   - 位于 workspace 内（`_canonicalExisting` containment+symlink 解析；外部/
     不存在/非普通文件拒绝，且不部分应用）；
   - 已在当前 session 用 `read_file` 观察，且 `_observedHashes` 等于当前字节
     SHA-256（并再次与 LSP 请求时源字节一致，防查询期间变更）；
   - 所有 range 按原始文本 UTF-16 偏移验证（行/列范围、非重叠、去重）；
3. 按每文件 edits 从后往前应用（UTF-8 文本，保持原始换行），`_atomicWrite` 逐文件
   写入；更新 `_observedHashes` 为新 hash，首次改前的字节记入 `_originals`
   以便 `restore_file` 回退；若多文件写入中途失败，尽量回滚已写文件并如实报错；
4. 无 edits / 无效/overlap/陈旧哈希/未读/越界等一律 fail-closed，不写任何文件；
   成功输出限定 ≤12000 字符，列出修改文件、edits 数、前后 hash 与 read-back 验证；
   无新依赖/无 prompt 资产变化；tool schema 成本如实记录（非零 token）。

## 2. 不在本批

- 应用任意 LSP code actions / completion 插入 / 自动生成文件重命名（resource
  operations 不支持时 fail-closed 或拒绝非 text edit）；后台文件监听；
- 改 prompt/审批/编辑权限政策；C4 输入自动化。

## 3. 里程碑与验收

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-11.1 | `code_rename_apply` 的 LSP→text-edit 计划 | `readDartRenamePreview` 的 text edits 转 canonical workspace 文件；拒绝 workspace 外/未读/陈旧 hash/无效 range/overlap/重复冲突；UTF-16 line/column 偏移、倒序 apply、UTF-8、换行不变 | **已完成** |
| LH-11.2 | 原子写/回滚/恢复元数据 + 工具 | `_atomicWrite`；更新 `_observedHashes`、`_originals`；写后 read-back sha 验证；写中途失败回滚已写文件；成功/失败文本 bounded ≤12000；readonly 不暴露；未 read 不改文件 | **已完成** |
| LH-11.3 | 真实 LSP 回归 | 真实临时 Dart 包：读后 apply greet→welcome 修改声明+调用，未 read 拒绝、陈旧 hash 拒绝、无 edits fail、非法 new_name/越界、多文件 class rename 改两文件且 restore_file 两者还原；全量门（≥177 测试） | **已完成** |
| LH-11.4 | 收尾 | quality §4.38、README/AGENTS/roadmap、task card、本地 commits、工作树干净、不 push/tag | **已完成** |

## 4. 安全与约束

- **read-before-edit 不绕过**：每个受影响文件都必须有 fresh read_file 的
  `_observedHashes`；rename_apply 不自己把未读文件标成可编辑。只读工具
  （code_symbols/definition/references/completion/rename_preview）仍不改 hash。
- 只应用 LSP `textDocument/rename` 返回的 text edits；不应用任意手工 WorkspaceEdit；
  workspace 外目标直接拒绝；不修改 `.git`/非普通文件/不创建新文件；不推 git。
- 写入 `_atomicWrite`；一个文件成功后其他文件失败则回滚之前写的原字节，失败报告
  如实（成功回滚/回滚不完整）。
- 不新增依赖/不改 prompt/不改权限；新工具 description/schema 的每请求字符
  成本如实记录（非零 token）；需决策或连续失败记录并停下。

## 5. 后续候选（本批不自动开始）

- code actions / completion resolve / 文件重命名等更强 WorkspaceEdit 支持；
  worktree、子代理等待确认。
