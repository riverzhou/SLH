# LH-296 编程助手长程任务卡：项目验证检查插件 + 单条 10 张图片

> 状态：**实现并通过自动验证，真实 app 已加载 1 个验证检查**（2026-12-22）。

## 1. 验证检查插件

- 新 `packages/slh_adapters/lib/src/plugins/verification_check_tool.dart`：
  `VerificationCheckConfig`、`VerificationCheckTool`、
  `createVerificationCheckTools`；每个 enabled 配置生成无参数工具 `verify_<id>`
  （命令/argv 固定在本地配置，模型不能改）。调用先向共享
  `SlhInputApprovalBroker` 逐调用请求（toolName `plugin_check`，显示命令/超时），
  拒绝不执行；批准后 `Process.start(runInShell:false)`、清洗环境、工作区cwd、
  关闭stdin、并行有界捕获stdout/stderr（24k/6k）、超时终止直接进程并报明
  子进程/副作用不保证；原样返回退出码，非0->isError，输出截断提示；
  不做后台执行/自动触发/系统沙箱。
- 新 `apps/slh_app/lib/src/verification_check_loader.dart`：严格
  `slh.check.v1` JSON（id/name/description/command/args≤32/enabled默认false/
  timeout1..300），单文件≤64KiB/≤32文件，坏/重复/未知字段忽略不回显原文；
  `%LOCALAPPDATA%\slh_app\plugins\checks\*.json`；main enabled才创建工具，与MCP
  共享审批broker注入连接；UI插件菜单按工具名前缀显示“验证检查：N个已加载”。
- 自动测试：`verification_check_tool_test.dart` 真实临时Dart脚本验证未审批不执行、
  批准后 exit0 输出、exit3 错误传播、超时清理；app loader测试严格解析/坏文件。
  本机写入 `slh-architecture` 配置后重启，UI菜单真实显示“验证检查：1个已加载”。

## 2. 图片上限 4 → 10

- `MessageImage.maxImagesPerMessage = 10`（统一被消息校验/网关图像解码/UI选择器/
  本地估算引用）；`message_test` 改断言 10 允许、11 拒绝，其他沿用常量测试。
- 现有缩略图确认：待发送附件为 92×70 `Image.memory` 预览+右上角移除按钮
  (`_PendingImagePreview`)；已发送消息也有图片缩略图（conversation_message）。
  未新增图片压缩/裁剪/重排/fullscreen或省内存功能。

## 3. 自动门

- 最终 run：architecture116文件0违规、analyze无问题；domain95/contracts2/
  adapters312/UI55/app87=**551**测试、Windows Release35.7s成功；format检查
  一次因测试文件未格式化失败，`dart format` 后225文件0改（测试/构建早于该纯格式修正）。
- 用户提出的会话级审批/新建工作区入口在 LH-297 处理；仍未发布/未 push/tag。

## 4. 提交

- 提交（未 push/tag）：`dc13f97` —
  `feat: add verification plugins, session approval grants and workspace creation`；随后 docs 收尾提交。
