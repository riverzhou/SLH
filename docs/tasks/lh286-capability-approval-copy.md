# LH-286 编程助手长程任务卡：能力声明审批的真实专用文案

> 状态：**已完成（2026-12-22，小幅 UX/诚实性修复）**。
> `promptCliInputApproval` 新增可选 heading/note/promptLine（默认文案完全不变）
> 并用能力 helper 专用文案说明“仅创建内存租约，不执行插件、不注入工具”。

## 1. 实现与安全边界

- `apps/slh_app/lib/src/cli_input_approval.dart`：新增命名可选参数
  `heading='输入审批'`/`note='以上输入尚未执行。批准只授权本次调用；拒绝不会发送
  任何输入。'`/`promptLine='输入 y/yes/批准 同意本次调用，其它任意输入或 EOF 拒绝: '`；
  成功/deny/EOF/cancel 判定、输出行结构保持；默认调用与旧测试逐字一致。
- `cli_capability_activation.dart` handler 传 heading `能力声明启用审批`、note说明
  “以上声明尚未启用，也不会自动执行插件代码；批准只创建本次会话的内存租约，
  拒绝/EOF不会启用。”、promptLine “同意启用本次声明”；不回显能力内容/密钥；
  仍只创建声明型内存租约，无执行/注入/网络/工具。

## 2. 测试与限制

- 扩 `cli_capability_activation_test.dart` 成功断言 writes含能力声明启用审批/
  不会自动执行插件代码/同意启用本次声明（无新计数，仍app78/总533）；
  跑 `cli_input_approval_test.dart` 2 tests + capability 4 tests均通过；原有默认
  输入审批文案仍由旧测试覆盖；format/analyze无问题。
- 限制：仅终端文案修正，无真实交互终端子进程完整模型E2E/桌面走查；仅Windows。

## 3. 验证与提交

- 全量（默认env，未设SLH_* gates/server路径；单次完整通过）：architecture107
  文件0违规、`flutter analyze`无问题、format207文件0改；domain95、contracts2、
  adapters310、UI48、app78，总计 **533** 测试；Windows Release成功（4.8s）。
- 本地提交（未 push/tag）：`e48609f` —
  `fix: clarify capability declaration approval terminal copy`；随后 docs 收尾提交。

## 4. 提交

（待 docs commit 后填入 hash。）
