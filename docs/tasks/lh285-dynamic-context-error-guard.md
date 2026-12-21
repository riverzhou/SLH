# LH-285 编程助手长程任务卡：CLI 动态上下文失效时 fail-closed 守卫

> 状态：**已完成（2026-12-22，小幅健壮性修复）**。`_ChatSession.ask` 在
> `HarnessPromptAssembler.assemble` 周围新增 `FormatException` 捕获：若已批准
> 能力动态上下文因 store 记录被篡改/变化而失效，写通用 `[上下文错误]` 并返回
> false，不发起该轮模型请求；不泄露原始异常/内容。

## 1. 实现与测试

- `apps/slh_app/bin/slh_chat.dart` `_ChatSession.ask` 保留预算 `StateError` catch，
  新增 `on FormatException` → stderr `[上下文错误] 动态上下文无效或已变更，未发送
  模型请求。` + return false（在创建 cancel/审批/调用 gateway 之前）。
- 扩 `cli_capability_activation_test.dart` 既有 helper 成功用例（无新计数，仍
  app78/总533）：context 获批并生成 combined 后篡改安装 store 的 stored manifest
  为无效 JSON；`context.render` 与 combined 均抛 `FormatException`（证明失效会
  传播至上述 CLI 守卫，不返回旧/部分能力文本）。
- 仅防御空输入/变化异常；无执行/网络/权限/存储/工具注入/新依赖。

## 2. 限制与验证

- 限制：守卫逻辑在私有 `_ChatSession` 内，由编译/analyze与既有真实loopback测试
  覆盖路径，但没有直接子进程注入“会话中途篡改”的自动化用例；无桌面走查。
- 回滚：移除新增 catch/断言/本卡/quality记录即回LH-284；无迁移。
- 全量（默认env，未设SLH_* gates/server路径；单次完整通过）：architecture107
  文件0违规、`flutter analyze`无问题、format207文件0改；domain95、contracts2、
  adapters310、UI48、app78，总计 **533** 测试；Windows Release成功（6.1s）。
- 本地提交（未 push/tag）：`0b17010` —
  `fix: fail closed when capability dynamic context becomes invalid`；随后 docs 收尾提交。

## 3. 提交

（待 docs commit 后填入 hash。）
