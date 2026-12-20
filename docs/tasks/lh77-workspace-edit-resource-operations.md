# LH-77 编程助手长程任务卡：WorkspaceEdit resource operations 明确化与写前拒绝

> 状态：**已完成（2026-12-21）**。本轮沿用编程助手长程目标授权；这是既有只读
> LSP 预览与受控 rename apply 的安全加固/可观测性补全，不扩大写权限。

## 1. 目标

修复既有 `_parseWorkspaceEdit` 对 `documentChanges` 中 create/rename/delete
资源操作**静默忽略**的问题，避免：

1. `code_rename_preview`/`code_actions` 预览只展示文本编辑而漏报结构性操作，误导模型；
2. 最严重的：`code_rename_apply` 在 server 同时返回文本编辑和资源操作时，可能只
   应用文本编辑、忽略文件改名/创建/删除，造成部分应用。必须**在任何写入前拒绝**。

具体交付：

1. 新内部类型 `LspResourceOperation` + `LspWorkspaceEdit`（text edits + resource
   operations）；支持 LSP create/rename/delete 的 uri/oldUri/newUri/options 严格解析。
2. 既有 preview 工具只读报告资源操作（有界、URI 单行裁剪）；apply 遇任意资源操作
   整体拒绝且不写文件、不改 hash。
3. capability/畸形/未知 kind 保持 fail-closed；不实现文件 create/rename/delete 应用。
4. 真实 fake LSP 回归、全量门禁、文档/本地提交。

## 2. 明确不做

- 不应用 create/rename/delete、不实现 `workspace/willRenameFiles`/`didRenameFiles` 或
  resource operations 的权限/回滚模型；不自动重命名文件、不自动创建/删除目录。
- 不改变信任边界、LSP server 来源、依赖、prompt 资产或只读工具集合；readonly 集合
  零暴露。
- 不尝试读取/访问资源操作的外部 URI 目标；只作为不可信文本显示。

## 3. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-77.1 | WorkspaceEdit 结构化解析 | `LspWorkspaceEdit` 分开 text edits/资源操作；create/rename/delete 必填 URI、options 布尔、未知 kind/畸形 fail-closed | **已完成** |
| LH-77.2 | preview/apply 行为 | rename preview 与 code_actions 报告资源操作；rename apply 遇任意资源操作先拒绝、无写入；原文本路径兼容 | **已完成** |
| LH-77.3 | 回归/门禁/文档 | fake LSP 覆盖 preview、apply 拒绝且零写入、code action 资源操作、畸形 op；全量 289 测试/build；docs+commit | **已完成** |

## 4. 风险、成本与回滚

- R1：三处工具 description 更新（`code_rename_preview` +63、`code_rename_apply` +94、
  `code_actions` +65 ASCII 字符，共 +222；约 55 token 本地粗估、非 provider
  tokenizer）。说明资源操作被报告/被拒绝，避免模型误以为已完整应用或预览。无 schema
  属性/prompt 资产/依赖变化。
- 安全：apply 在任何文件写入前检查 `resourceOperations.isNotEmpty` → error；失败不会
  留下部分文本修改；原有无资源操作的文本 rename 流程/哈希/回滚/restore 保持不变。
  preview/code action 仅解析并展示，不访问 URI 目标。资源操作 options/URI 畸形时
  fail-closed，不静默降级。
- 回滚：本提交可整体 revert；关闭/修复前行为不理想（静默忽略），不建议保留旧行为。

## 5. 验证与交付结果

- `language_server_client.dart`：新增 `LspResourceOperation`（create/rename/delete，
  URI/oldUri/newUri、enabledOptions 布尔；畸形/未知 kind 抛 `LspException`）与
  `LspWorkspaceEdit`；`_parseWorkspaceEdit` 现在同时收集 text edits 与资源操作，
  对 `changes`/`documentChanges` 错误类型、缺失 URI 等 fail-closed。
  `readRenamePreview` 返回 `LspWorkspaceEdit`；`LspCodeAction` 保存
  `resourceOperations`。
- `workspace_read_only_tools.dart`：`code_rename_preview` 在文本编辑后最多
  `max_items` 条展示资源操作（`- resource[n]: create|rename|delete ... options=...`），
  明确 NOT applied；`code_actions` 动作行显示 `resource_ops=N` 并最多列 3 条详情；
  `code_rename_apply` 在读到任意资源操作时立即失败（错误包含数量与 kind 集合、
  “no files were changed”），不进入写入/哈希更新/restore_file 路径。
- 回归（同一 `multi_language_lsp_test.dart` 新增 1 个测试，覆盖 4 个场景）：
  可信 fake LSP 返回 documentChanges 内 text edit + create/rename/delete 三项：
  - `code_rename_preview` 成功且显示三项 URI/options；源文件字节不变、仅编辑模式暴露；
  - `code_rename_apply` 在读过后返回 error（3 resource operations create,rename,
    delete），工作区仍只有原文件、内容未变；不提交任何部分文本 rename；
  - `code_actions` 预览一个带 create/rename 的 action：显示
    `resource_ops=2` 与详情，不改文件、不执行 command；
  - `malformed_resource_op`（create 缺 uri）时 `code_rename_preview` fail-closed；
  真实 gopls/Dart 既有测试保持通过（未观察到其返回 resource ops）。
- **289 测试通过**（domain43/contracts2/adapters192/UI29/app23）；格式 130 文件 0
  待改、架构 67 文件 0 违规、`flutter analyze` 无问题、Windows Release 构建通过；
  无新依赖、未 push/tag。
- 文档：ADR 0008 补记、README/AGENTS/roadmap/architecture/quality §4.104 同步。
- 本地提交（未 push/tag）：`<LH77_FEAT_HASH>` —
  `fix: refuse LSP resource operations before apply`；本卡收尾文档见随后
  `docs: close LH-77 resource operations batch`。

## 6. 未验证与后续

- 仅在 scripted fake LSP 上验证资源操作（真实 gopls/Dart rename 未返回该类结果）；
  未实现或授权资源操作应用、文件系统事务或跨语言 willRenameFiles；未来若要做
  resource ops，需独立 ADR/任务卡，覆盖 read-before-edit、路径 containment、
  原子回滚/恢复与真实 server 验证。
- 现有只读 LSP/项目检查/编辑/checkpoint 能力不回退；C4 受控输入、更多长任务等
  仍按路线图确认门等待。
