# LH-25 编程助手长程任务卡：多语言格式化与受控重命名

> 状态：**已完成（2026-12-20）**。承接 LH-22–LH-24 的可信多语言 LSP；用户已授权
> 按长程目标持续排期并自动执行。本卡把最后三个 Dart-only LSP 工具中的 format/
> rename 纳入同一注册表，重点仍是显式写入同意、read-before-edit、hash 校验、
> 原子写/回滚与可恢复性，不因多语言而放宽安全边界。

## 1. 目标

1. **`code_format` 多语言**：按 path 扩展名选择可信 LSP server；真实
   `textDocument/formatting`；`dry_run=true` 只读预览、不写文件/不改
   `_observedHashes`；apply 必须 fresh read_file+匹配 hash，写入前再复核，
   `_originals` 保存首份原字节、`_atomicWrite`、read-back、失败恢复并如实报告；
   成功后更新 observed hash；server 标签/字节数/hash 输出清晰；Dart 旧文本/语义
   兼容；UTF-16 TextEdit range 校验与重叠拒绝沿用。
2. **`code_rename_preview` 多语言**：只读预览真实 `textDocument/rename`
   WorkspaceEdit（changes/documentChanges text edits），按扩展名选择 server；
   输出每文件 1-based range/newText/查询时 SHA-256；**不写文件**/不改 hash。
   `.dart` 保留 Dart 标识符严格校验；其他语言用非空、≤200、无空白/控制字符的
   保守校验，最终由 server 语义决定。
3. **`code_rename_apply` 多语言**：与 preview 使用同一真实 LSP rename 结果；
   所有受影响文件必须先 read_file 且 hash 观察仍匹配，source 查询时 hash 一致；
   只接受 workspace 内普通 file URI、canonical/symlink containment；按 UTF-16
   range 从后往前应用，拒绝重叠/越界；先全部预检再用 `_atomicWrite` 逐文件写、
   read-back、失败逆序回滚（不更新 hash）；成功更新 observed hash 并保存
   `_originals` 供 restore_file；不支持 resource ops/任意 WorkspaceEdit；输出
   ≤12000。
4. **证据**：真实 gopls Go（格式化、跨文件重命名预览/应用/restore）、clangd C
   （格式化、重命名预览/应用/restore）、fake LSP 自定义语言的 format/rename；
   Dart 原回归；全量门禁与文档同改。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-25.1 | `code_format` 多语言 | Dart/Go/C/C++/fake 真实格式化；dry_run/read-before-edit/apply/hash/restore；错误/超时 | **已完成** |
| LH-25.2 | `code_rename_preview/apply` 多语言 | Dart/Go 跨文件/C/fake 预览与应用；未读/stale/越界/重叠拒绝；回滚与 restore | **已完成** |
| LH-25.3 | 回归与边界 | 真实 gopls/clangd/fake；Dart 测试期望只随扩展语义更新；无用例删除/弱化；安全路径 | **已完成** |
| LH-25.4 | 收尾 | task card/quality/README/AGENTS/roadmap/architecture/ADR 补记、全量门禁、本地 commit、干净树 | **已完成** |

## 3. 明确不做

- 不把 `code_rename_apply` 扩成任意 WorkspaceEdit 执行器；resource operations
  （create/rename/delete file）仍不支持/不自动应用；多语言 format/rename 不做
  auto-save、watch、后台常驻、格式化全部工作区或跨文件格式化。
- 不改变 Dart analyzer 诊断或既有读写安全规则；不新增依赖/provider/UI 配置/
  自动安装/新 prompt 资产/插件/键鼠自动化。
- 非 Dart `new_name` 只做保守字符检查，不声称完整语言语法校验；server 返回
  error 则如实失败。

## 4. 成本与回滚

- 仅更新 `code_format` / `code_rename_preview` / `code_rename_apply` description
  与 displayName；无新工具/常驻提示/资产；记录源码字符差。回滚为 revert feature
  commit；代码路径按扩展名/注册表选择，未配置 server 时明确 error。
- 所有写路径保持既有显式 edit-mode 工具面与 read-before-edit；dry_run/preview
  只读；原子写入失败必须恢复旧字节且不更新 observed hash。
- 发现权限/依赖/连续失败/需用户决策则记录恢复点并停，不伪造通过。

## 5. 交付结果

- **已落地**：`code_format` 按 path 扩展名选可信 LSP server，真实
  `textDocument/formatting`；dry_run 只读；apply 保留 read-before-edit/hash、写入前
  复核、`_atomicWrite`、read-back、失败恢复、`_originals`/restore_file。
  `code_rename_preview` / `code_rename_apply` 按扩展名多语言化，真实
  `textDocument/rename`（gopls documentChanges/clangd changes）；preview 只读；
  apply 保留所有受影响文件 fresh read/hash、source 查询时 hash、UTF-16 range
  校验/逆序应用、原子写/失败回滚，仍不支持 resource ops/越界写入。无新依赖/
  工具/prompt 资产。
- **安全**：`.dart` new_name 保留严格 Dart 标识符校验；其他语言保守非空/≤200/
  无空白或控制字符，终由 server 语义决定；路径 canonical/symlink containment、
  普通 file URI；preview/dry_run 不写/不改 hash；readonly 工具面不暴露这些代码工具；
  没有新增命令来源/环境/权限。
- **真实证据**：Windows 11 + Dart 3.14.0、gopls v0.23.0、clangd 21.1.8。
  - Go：真实 gopls format preview+apply（messy.go，真实缩进/签名、hash/restore）；
    跨文件 rename `Widget→Gadget` 预览 main.go 5:6-5:12 与 use.go 3:19-3:25，
    未读 source/只读 source 未读 use 都拒绝且不写，两文件 read 后 apply 2 files、
    内容改变、restore_file 两文件回原字节。
  - C：真实 clangd format preview/apply/restore；`add→sum` preview 两处
    7:12-7:15 与 13:31-13:34，read 后 apply 定义+调用、restore 回原字节。
  - fake LSP：`documentFormattingProvider`/`renameProvider` 返回真实子进程
    TextEdit/WorkspaceEdit；自定义语言的 format preview/apply/restore、rename
    preview/apply/restore 均通过；wire log 14 次 didOpen 均携带 languageId/
    initializationOptions。
- **全量门禁**：217 测试通过（domain 38、contracts 2、adapters 133、UI 26、app 18；
  adapters 131→133，+2）、格式 116 文件 0 待改、架构 61 文件 0 违规、
  `flutter analyze` 无问题、`flutter build windows` Release 成功；无模型调用
  （0 tokens）。
- **未验证/限制**：gopls/clangd/fake 覆盖，Rust/Python/TypeScript 仍仅 preset/
  配置路径；resource ops（rename/create/delete file）不支持/不应用；不支持全仓
  格式化/自动保存/后台常驻；其他平台未测；跨文件写失败回滚沿用既有实现，未新增
  确定性 IO 故障注入。
- **回滚**：revert feature commit；Dart 原行为/输出保持。详细见 quality §4.52。
- **本地提交（未 push/tag）**：`a581fb4` — `feat: add multi-language format and
  controlled rename`；本卡收尾文档另见随后 `docs: close LH-25 ...` 提交。
