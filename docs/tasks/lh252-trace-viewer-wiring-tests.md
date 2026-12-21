# LH-252 编程助手长程任务卡：Trace 查看器窄屏与设置入口接线测试

> 状态：**已完成（2026-12-21，仅 test）**。补强 LH-251 app 接线验证：360 宽下
> 只读 trace 对话框正常渲染无溢出；真实 `SlhApp` 设置对话框在没有 loader 时
> 不显示 trace 入口，注入 loader 后显示并可打开对话框+加载摘要。无生产改动。

## 1. 新增/修改测试

- `packages/slh_ui/test/trace_viewer_dialog_test.dart`：把“显式路径加载成功”
  widget test 的测试视口设为 `360×800`、devicePixelRatio1，验证窄屏下
  查看器按钮、对话框、路径输入、只读加载、summary panel 仍无异常（原测试
  已存在，仅加视口设置，不增加测试数）。
- `packages/slh_ui/test/settings_ui_test.dart` 新 +1 widget test：
  1) 以真实 `SlhApp` + `_FakeSettingsBackend` + 显式 override loader=null 打开
     设置对话框：`trace-viewer-button` 不存在；
  2) 同样 override 数量下注入 fake loader，打开设置：按钮存在→打开对话框→
     输入临时路径→点击只读加载→loader收到路径、summary panel 显示、无异常。
  3) 测试 harness 首次第二次 pump 只增加 override 数量触发 Riverpod debug
     assertion（Tried to change the number of overrides）；改为两次均显式传
     backend+traceLoader 两个 override（先 null 再函数）后通过；这是测试 harness
     写法问题，不是生产 UI 故障。
- 定向 UI 相关文件：`trace_viewer_dialog_test.dart` + `settings_ui_test.dart`
  5/5通过；format/analyze修改 test 文件无问题。无新生产/依赖/权限/存储/prompt/
  schema变更；仍只有 widget tests，无真实桌面截图走查。

## 2. 限制、验证与提交

- 仅渲染测试与 async fake loader；不验证真实 Windows 文件对话框/桌面手工交互；
  不涉及 rotation/加密/恢复；仅 Windows。
- 回滚：移除新增设置入口测试/视口改动/本卡即回 LH-251；无迁移。
- 全量待本轮完成后填入。

## 3. 验证与提交

- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture99
  文件0违规、`flutter analyze` 无问题、format191 文件0改；domain89、contracts2、
  adapters303、UI44、app70，总计 **508** 测试；Windows Release 成功（17.6s）。
- 本地提交（未 push/tag）：`047b13a` —
  `test: cover narrow trace viewer and settings entry wiring`；随后 docs 收尾提交。
