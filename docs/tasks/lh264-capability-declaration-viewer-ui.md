# LH-264 编程助手长程任务卡：设置对话框的只读能力声明查看器

> 状态：**已完成（2026-12-22）**。为 ADR0014 的已安装声明提供 app UI 只读查看入口：
> 设置对话框按组合根注入显示“查看能力声明”，手动输入显式 store 目录后只读列出
> id/version/kind/sha256/stored_file_name，始终 enabled=false/executed=false。

## 1. 实现

- 新 UI `capabilities/capability_declaration_loader.dart`：公开
  `CapabilityDeclarationSummary`（id/version/kind/sha256Hex/storedFileName/
  enabled:false/executed:false）与 `CapabilityDeclarationLoader` typedef/
  `capabilityDeclarationLoaderProvider`（默认 null，入口隐藏；UI 无 IO）。
- 新 UI `capability_declaration_dialog.dart`：`SlhCapabilityDeclarationsButton`
  与 `SlhCapabilityDeclarationsDialog`；显式目录 TextField+只读列出按钮；
  空白路径本地报错不调用 loader；loader异常只显示通用错误；成功显示数量与每个
  声明元数据（id/version/kind/sha256/stored/enabled=false/executed=false），
  空列表明确提示；无安装/升级/卸载/启用/执行/写入/上传/原始内容按钮。
- `slh_ui.dart` 导出 loader/dialog；`settings_dialog.dart` 仅在 capability
  loader provider 非 null 时显示入口（与 trace 入口并列，无侵入）。
- app 新 `capability_declaration_loader.dart`：`loadInstalledCapabilityDeclarations`
  调用 `CapabilityManifestInstallStore(Directory(path)).listInstalled()` 映射为
  UI摘要；`main.dart` 两个 ProviderScope 均注入该 loader。

## 2. 测试与限制

- 新 UI `capability_declaration_dialog_test.dart` +3 tests：无loader隐藏；360宽
  输入路径→fake loader→metadata行/sha/enabled=false/executed=false/无异常；
  空白不调用loader/loader异常显示通用error不回显sentinel/无count。
- 新 app `capability_declaration_loader_test.dart` +1 test：真实 temp workspace
  manifest→store安装→loader返回id/version/kind/hash/stored、enabled/executed
  false；不存在store返回空。定向UI3/3、app loader+smoke2/2；format/analyze无问题。
- 限制：只读列表，未提供UI安装/升级/卸载/启用/执行；无真实桌面截图/TTY走查；
  非Windows未验证；仍为禁用声明副本。

## 3. 验证与提交

- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture104
  文件0违规、`flutter analyze` 无问题、format201 文件0改；domain89、contracts2、
  adapters307、UI47、app73，总计 **518** 测试；Windows Release 成功（48.6s）。
- 本地提交（未 push/tag）：`8a6819a` —
  `feat: show installed capability declarations read-only in settings`；随后 docs 收尾提交。

## 4. 提交

（待 docs commit 后填入 hash。）
