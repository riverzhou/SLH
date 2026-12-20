# LH-112 编程助手长程任务卡：审批 handler 清除/替换后迟到批准拒绝

> 状态：**已完成（2026-12-21）**。延续 LH-110 审批等待期间生命周期漏洞：
> handler 被 clearHandler 清除或被 setHandler 替换时，旧 pending handler 迟到
> approved 仍被接受。用表面 generation 校验拒绝 `approval_surface_closed`。

## 1. 漏洞与修复

- 原 broker.request 捕获 `handler` 后 await；只在入口检查 handler 存在；
  `clearHandler` 置空 `_handler`，`setHandler` 替换 `_handler`，但 pending request
  await 后仍未校验表面是否仍是同一个 handler。若 UI 清除/更换 surface 后旧
  handler 迟到 approved，会返回批准并可能执行输入。
- 修复（domain，R1+0/无新 API/依赖）：
  - 新 `_surfaceGeneration` 整数：setHandler 成功设置时++；clearHandler 仅当
    清除的 handler identity 是当前 handler 时置空并++；
  - request 在 `_active=true` 前捕获 `surfaceGeneration`；
  - await handler 后（在 disposed/cancelled 检查之后）检查
    `surfaceGeneration != _surfaceGeneration || !identical(_handler, handler)`
    → denied `approval_surface_closed`；
  - finally `_active=false` 保持；单活动/不缓存审批保持。

## 2. 新 domain 单测

`broker rejects a late approval after its surface handler is cleared`：
- 安装 handler 返回 pending future；request 开始 active=true；
- `clearHandler(handler)`；pending.complete(approved())；
- 结果 approved=false、reason=`approval_surface_closed`、isActive=false、
  hasHandler=false。
- 原 no surface/single-use/overlap/throw/dispose/cancel tests 保持（其中
  dispose/cancel 后迟到批准仍按 LH-110 原因优先）。

## 3. 明确不做

- 不改 UI ChatController/CLI、工具审批后校验/执行、dispose/cancel 语义优先级；
  不新增 timeout/持久化/工具/schema/prompt/依赖。
- 不声称覆盖所有 native 进程退出；仅 domain pending surface identity。

## 4. 成本/风险/回滚

- R1+0；每次 set/clear handler 一次整数++，每次 request await 后比较 generation
  与 identity；忽略开销；无新存储。
- 行为改变：pending 时 surface 被清除/替换后旧 handler 迟到 approved 被拒
  （安全期望）；正常审批等待（handler 不变）不受影响。
- 回滚：移除 generation/handler identity 检查与新测试恢复 LH-111；不建议。

## 5. 交付结果/验证

- 生产：`packages/slh_domain/lib/src/input/input_approval.dart` surface generation/
  handler identity 后置校验。
- 测试：新 domain 单测；定向 input_approval_test 4 tests通过；UI chat_controller
  approval 14 tests保持通过。
- 全量：**333 测试**通过（domain47/contracts2/adapters225/UI34/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 文档：README/AGENTS/roadmap/architecture/quality §4.138。
- 本地提交（未 push/tag）：`<LH112_FEAT_HASH>` —
  `fix: reject late approval after its surface is cleared`；随后
  `docs: close LH-112 approval surface identity batch`。

## 6. 未验证与后续

- 仅 domain 单测；未做真实 UI 在 pending 时程序性 clearHandler/替换 handler 的端到端；
  完整 CUA/工程深化待续。
