# LH-204 编程助手长程任务卡：CLI 预算校验提前与受控退出

> 状态：**已完成（2026-12-21）**。修复确证的 CLI 配置错误路径：当
> `--max-output-tokens >= --context-window` 时，之前会在创建 gateway/上下文
> manager 后由 `Budget` 抛出未捕获 `ArgumentError`（退出255并打印堆栈，可能留下
> 未关闭资源/未导出 trace）。现在在读取图片、加载代码模式、创建 gateway 前即校验，
> 输出受控中文错误并以退出码64结束。

## 1. 复现与目标

- 复现（修复前）：`dart run apps/slh_app/bin/slh_chat.dart --provider openai
  --model test-model --base-url http://127.0.0.1:1/v1 --context-window 100
  --max-output-tokens 100 'must not send'` 输出
  `Unhandled exception: Invalid argument(s): Output reservation and safety margin
  leave no prompt budget.` 与堆栈，退出255。
- 目标：在任何外部 I/O/gateway 创建前校验同一个 `Budget` 不变量；错误有界可读、
  不回显 secret、不发起模型调用/不创建 trace 文件；合法预算语义完全不变。

## 2. 变更

- `apps/slh_app/lib/src/cli_context_compactor.dart` 新增 `cliBudget`：
  构造 `Budget(contextWindow: contextWindow, maxOutputTokens: maxOutputTokens)`；
  将其中 `ArgumentError` 转成带原域内边界消息的 `FormatException`（不吞校验）。
- `apps/slh_app/bin/slh_chat.dart`：
  - `--help` 返回后立刻调用 `cliBudget(options.contextWindow,
    options.maxOutputTokens)`，捕获 `FormatException` 输出
    `预算配置错误: <message>` 并退出64；之后才做图片读取、code session、trace/
    summary/tool 配置和 gateway 创建；
  - 删除原先 gateway 创建后直接 `Budget(...)` 的未捕获构造，后续 summary manager
    与会话共用提前构造的 `budget`。
- 不改 `Budget` 域规则、上下文窗口默认值、summary/tool/trace 逻辑或退出码约定；
  无新依赖/prompt/tool/存储。

## 3. 测试与真实证据

- `apps/slh_app/test/cli_context_compactor_test.dart` 5→6 tests：新增预算边界用例，
  `maxOutputTokens=100/101` 配 `contextWindow=100` 抛 FormatException 且消息含
  `leave no prompt budget`；`contextWindow=0` 拒绝；有效 `(1000,200)` 剩
  prompt tokens=800；`(1000,0)` 合法剩1000。
- 真实 CLI 探针（修复后）：同时设置 `SLH_TRACE_CAPTURE=1` 与新导出路径，使用同一
  非法参数和不可达端口运行；退出64、stderr 仅
  `预算配置错误: Output reservation and safety margin leave no prompt budget.`、
  stdout 为空、无 `Unhandled exception`、无 trace 文件生成，证明在 gateway/捕获
  创建前失败。app 49→50，总458→**459**；format178/arch91 不变。

## 4. 限制、回滚与提交

- 限制：只处理 CLI `Budget` 不变量这一已确认路径；其他未来配置错误继续逐个以真实
  探针核验。仍只有 Windows 实测；无长期/跨平台证据。
- 回滚：移除 `cliBudget`/调用并恢复原先 `Budget` 构造与测试/文档即回 LH-203；
  无 schema/存储/权限迁移。
- 验证：定向 `cli_context_compactor_test.dart` 6/6 通过、修改文件 `dart analyze`
  无问题；真实非法预算+trace opt-in 探针退出64、stderr 受控、stdout 空、无堆栈、
  无 trace 文件。全量（默认 env）：architecture91 文件0违规、`flutter analyze`
  无问题、format178 文件0改；domain87、contracts2、adapters282（默认 `dart test`
  02:26 通过）、UI38、app50；总计 **459** 测试；Windows Release 成功。
- 本地提交（未 push/tag）：`d6e6bc6` —
  `fix: validate CLI token budget before setup`；随后 docs 收尾提交。
