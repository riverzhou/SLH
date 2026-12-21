# LH-293 编程助手长程任务卡：可用 v1 工作区/会话闭环验证

> 状态：**自动门+真实桌面重启/切换验收通过（2026-12-22）**；v1 可用版之后按
> 用户新要求加入简单插件系统（见后续任务卡）。

## 1. 修复与 UI

- 发现真实重启时无工作区仍回退内存模式 → ChatController改为只要注入
  ChatSessionStore 就持久化；空workspaceRoot作为“纯聊天”独立桶，可保存/恢复。
- 输入区上方新增 `_ConversationAccessBar`：显示当前工作区/“打开工作区”，
  在旁边打开 WorkspaceSwitcherDialog；右侧 `composer-permission-menu` 下拉
  在“只读分析”与“允许编辑与 bash（显式同意）”间调用既有saveCodeToolSettings，
  重建真实连接，不改权限模型。
- 新增/删除会话的 widget 断言补到真实按钮；空工作区持久化新增controller测试。

## 2. 真实 Windows / 本机验收

- 重新 build Windows Release（最终门8.8s）并用Computer Use打开真实app。
- 无工作区纯聊天：app真实创建`%LOCALAPPDATA%\slh_app\chat_sessions.json`，
  写入workspace=""的独立会话；写入种子会话`重启恢复验证`（1轮，
  `SESSION_SMOKE_SEED`→`种子回复`）后重启，UI恢复该标题/消息/已回复状态，
  usage如实显示未报告。种子由文件写入（窗口键盘输入仍被FOREGROUND_DENIED限制），
  发送后保存链路由controller/file-store自动测试覆盖。
- 设置workspaceRoot=`D:\GitHub\slh`并重启：UI显示工作区slh、0轮本机保存新会话，
  没有串入纯聊天会话；真实点击“打开或切换工作区→关闭工作区”回到纯聊天，恢复
  `重启恢复验证`；再打开对话框点“最近工作区→slh”切回，显示独立slh会话；
  settings recentWorkspaces持久化。

## 3. 自动门

- 最终默认env全量门 ALL_PASS：architecture110文件0违规、analyze无问题、format213
  文件0改、domain95/contracts2/adapters310/UI53/app81=**541**测试、Windows Release
  8.8s成功。（此前一次arch为环境VirtualAlloc快照映射失败，重跑arch通过，
  最终整单再次全绿。）

## 4. 限制 / 后续

- 工作区路径仍为输入/粘贴绝对路径+最近列表，无原生文件夹选择器；删除会话无确认。
- 会话不持久化图片/usage/耗时/子代理；文件本地明文JSON、不写密钥。
- 用户随后要求把简单可用插件系统纳入1.0：三类为Skill工作流包、本地命令工具
  插件（逐调用审批/无shell/超时输出边界）、项目验证检查插件；需先设计新插件
  schema/加载器与UI，默认关闭。

## 5. 提交

- 实现/测试/文档提交（未 push/tag）：`458c920` —
  `fix: persist pure-chat sessions and add composer workspace controls`；随后 docs 收尾提交。
