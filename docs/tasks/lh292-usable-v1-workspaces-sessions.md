# LH-292 编程助手长程任务卡：可用 v1 的工作区切换与会话持久化（Round 1）

> 状态：**实现/单元/Widget 测试完成，待真实桌面重启与工作区切换验收**（2026-12-22）。
> 用户反馈 v1 Internal RC“只能一个工作区、会话只在内存，这怎么用”，因此把
> 可用 v1 标准提升：可切换多个工作区/最近列表 + 会话本地保存/恢复/列表。

## 1. 本轮落地

- 新 `packages/slh_ui/lib/src/chat/chat_session_store.dart`：
  `PersistedChatSession/Entry/ToolCall/Message/Workspace` 版本1 JSON模型；
  `ChatSessionStore` UI-only接缝 + provider默认null（未注入仍保持旧内存行为）。
  不存密钥、图片、usage、耗时；保存文本/角色/状态/时间/thinking/错误/工具摘要/
  完成历史（用于继续模型上下文）。
- `ChatController` 接入 store+workspaceRoot：
  build异步加载active session；`startNewSession()`创建新记录；
  `openSession(id)`恢复条目和`_completedHistory`；`deleteSession(id)`删除并选中
  剩余或新建；每次`send`结束保存；会话列表/active id/错误暴露到`ChatState`。
  未配置workspace或store=null时不启用，旧内存语义保持。
- `apps/slh_app/lib/src/file_chat_session_store.dart`：
  `%LOCALAPPDATA%\slh_app\chat_sessions.json`，按workspace root保存
  `{version:1,workspaces:{root:{active_session_id,sessions}}}`；复用
  LocalSettingsStore原子写；损坏JSON抛FormatException，controller显示恢复错误且
  不覆盖损坏文件。
- `main.dart` 持久化启动时注入FileChatSessionStore。
- `AppSettingsState.recentWorkspaces` + PersistentAppSettingsBackend读取/保存：
  saveWorkspaceRoot去重、最新优先、最多10个；重启恢复。
- `workspace_switcher_dialog.dart` + SessionPane：
  当前工作区卡片/打开切换按钮；输入/粘贴绝对路径 + 最近工作区按钮；
  store存在时侧栏显示真实会话列表（标题/轮数）、点击切换、删除按钮、加载/错误/
  已保存提示；新会话按钮走持久化。
- 限制（诚实）：当前无原生文件夹选择器（路径输入 + 最近列表）；删除无二次确认；
  会话快照暂不保存图片/usage/耗时/子代理；本地JSON为明文app数据；
  原生桌面真实重启/切换尚未手动验证。

## 2. 自动验证

- 新UI测试4：模型JSON往返；保存重建后继续带历史发送；new/switch/delete+
  两workspace隔离；Widget切换会话和打开workspace对话框加载另一root。
- 新app测试2：FileChatSessionStore跨实例/多workspace恢复+损坏不覆盖；
  backend recentWorkspaces重启保留/去重/排序。
- 同一轮全量质量门实际通过：architecture 110文件0违规、analyze无问题、format
  213文件0改；domain95 / contracts2 / adapters310 / UI52 / app81 = **540**测试；
  Windows Release成功（45.1s，首次编译）。analyze曾报测试unused import，移除后
  再次analyze无问题；未弱化断言。最终代码未再变，待提交后做收尾全量门。

## 3. 后续可恢复队列

1. 在真实桌面用用户工作区跑一次重启恢复与切换验收；修复真实问题。
2. 把工作区/权限入口就近输入区（用户提及 DSH 权限下拉体验）。
3. 可选原生文件夹选择器、删除确认、会话名/字数/用量保存；仅在必要范围。

## 4. 提交

- 实现/测试/文档提交（未 push/tag）：`e37379a` —
  `feat: persist chat sessions and switch remembered workspaces`；随后 docs 收尾提交。
