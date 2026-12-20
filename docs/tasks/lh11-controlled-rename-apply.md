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

## 6. 交付结果（2026-12-20）

- 本地 commit（未 push/tag）：`441f9e9` — `feat: add controlled Dart LSP rename
  apply`。
- edit 工具面新增可写 `code_rename_apply`（readOnly=false；readonly 不暴露）：
  path + 1-based line/column + `new_name`（Dart 标识符正则）+ timeout_ms
  1000–60000（默认 20000）。调用真实 `textDocument/rename` 的 text edits；
  URI 必须 file scheme → `_canonicalExisting` containment/symlink → 普通文件；
  按 canonical path/range/newText 去重、按文件分组；workspace 外/坏 URI 拒绝。
- 安全/写路径：源文件及每个受影响文件必须有 fresh read_file 的
  `_observedHashes` 且等于当前字节 hash；source 还要等于 LSP 请求时 hash。
  先全部预检再写，未读/只读部分/外部改动 stale 都是一个字节不写。`_lspOffsetForPosition`
  以 UTF-16 line/character（CRLF 排除 \r）验证 range，按 start 排序验证 end≥start
  且无 overlap，倒序应用到原始文本；UTF-8 编解码/其余换行保持；no-op skip；
  没有有效改动 error。`_originals.putIfAbsent` 保存 pre-edit bytes 供
  `restore_file`；`_atomicWrite` 每文件、写后 read-back SHA-256 必须一致；任一
  写入/校验失败逆序回滚已写文件并如实报告，不更新 observed hash；全部成功才
  更新 `_observedHashes` 为新 hash。成功输出≤12000字符摘要（每文件 edit 数、
  old→new sha256、read-back verified、restore 提示）。
- 测试：新 `test/code/code_rename_apply_test.dart` 4 个真实 LSP（不 mock）：
  1. read nav 后 greet→welcome：声明+调用 2 处被改、无 `.dart_tool`；更新后的
     observed hash 允许免再次 read 的 edit_file（replace_all welcome→salute）成功。
  2. read lib/a.dart + lib/b.dart 后 class WidgetModel→RenamedWidget：两文件都
     更新（class RenamedWidget / RenamedWidget()），无旧名；restore_file 两文件
     均恢复为原始字节。
  3. 未读 source、只读 a.dart 但还有 b.dart、read 后外部改文件 stale → 都拒绝
     且不改任何文件（a/b 均保持）。
  4. readonly 不暴露/edit 有、spec.readOnly=false；非法 new_name、缺 new_name、
     line 越界、空白位置无 edits error 且文件不变。
  - 全量：**181 测试通过**（domain 38、contracts 2、adapters 97、UI 26、app 18；
    adapters 93→97，+4）、格式 105 文件 0 待改、架构 60 文件 0 违规、`flutter
    analyze` 无问题、`flutter build windows` Release 成功；无模型调用（0 tokens）。
- 成本：无新依赖/无 prompt 资产；`code_rename_apply` schema/source 块约 1409
  字符进入 edit 工具面每请求（非零 token，未精确 tokenizer）。
- 限制/未直接测试：只应用 textDocument/rename 的 text edits，不支持/不应用
  文件重命名等 resource operations；写失败回滚/read-back mismatch 分支已实现但
  没有确定性 IO 故障注入测试；仅单个 `.dart` source、每调用新起 server；
  workspace 外目标拒绝；仅 Windows 11 实测。
