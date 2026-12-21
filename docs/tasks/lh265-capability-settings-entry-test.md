# LH-265 编程助手长程任务卡：只读能力声明设置入口接线测试

> 状态：**已完成（2026-12-22，仅 test）**。为 LH-264 的只读能力声明 UI 补真实
> `SlhApp` 设置对话框接线回归：无 loader 入口隐藏；注入 loader 显示入口→打开
> 对话框→输入显式 store 路径→调用 fake loader→显示声明元数据/enabled/executed false。

## 1. 测试内容

- 扩展 `packages/slh_ui/test/settings_ui_test.dart` +1 widget test：
  1) `ProviderScope(overrides:[appSettingsBackend, capabilityDeclarationLoaderProvider=null])`
     + `SlhApp` 打开设置：capability-viewer-button 不存在，关闭设置；
  2) 保持 override 数量相同，注入 fake loader（记录 path 并返回 id
     settings.plugin.sample/version2/kind custom/sha abc123/stored abc123.json），
     打开设置→按钮存在→点击→只读能力声明对话框→输入 C:\local\capabilities→
     点击只读列出→loader 收到路径、capability-row-settings.plugin.sample 存在、
     enabled=false/executed=false、无异常。
- 无生产代码改动/新依赖/权限/存储/执行/启用；仍只读声明元数据。

## 2. 限制与验证

- 仅 widget 测试接线，不验证真实 Windows 桌面/文件 store 交互（已有 app loader
  真 store test 和 UI dialog tests 各自覆盖）；未做 TTY/截图走查；仅 Windows。
- 回滚：移除新增 test/本卡/quality记录即回 LH-264；无迁移。
- 全量（默认 env，未设 SLH_* gates/server 路径）：首轮完整门中 adapters 真实
  LSP边界 `waiting for LSP diagnostics is bounded by timeout` 失败（fake server
  stderr Dart VM Out of memory、closed output；其它包通过）；保留原失败、隔离
  重跑该 test 1/1通过、随后默认完整全量门重跑单次通过：architecture104 文件0
  违规、`flutter analyze` 无问题、format201 文件0改；domain89、contracts2、
  adapters307、UI48、app73，总计 **519** 测试；Windows Release 构建成功（6.3s）。
  未弱化断言。
- 本地提交（未 push/tag）：`0770273` —
  `test: cover capability declaration settings entry wiring`；随后 docs 收尾提交。

## 3. 提交

（待 docs commit 后填入 hash。）
