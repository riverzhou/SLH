# LH-255 编程助手长程任务卡：C6 受控插件宿主 ADR 草案

> 状态：**已完成（2026-12-21，仅 docs）**。新增 ADR0014 **Proposed**，记录
> 真实插件安装/启用/执行的边界、成本与未决用户确认；不实现或执行任何插件，
> 不新增依赖/权限/存储/生产代码。现有只读 manifest audit/catalog 仍可独立使用。

## 1. 内容与未决门

- `docs/decisions/0014-c6-controlled-plugin-host.md`：背景（ADR0012只读审计
  不等于可信/可运行）、首版建议边界（本地显式包、无市场/自动下载/更新；
  安装与 session/task 级启用分离、默认关闭、禁用零注入/调用/后台；逐次
  真实 surface 审批；隔离/timeout/cancel/budget/进程清理先证明；审计 id/
  version/hash/来源与卸载回滚；签名/未验证声明诚实标注）。
- 需用户接受/修订后实现：是否接受首版范围；是否要求签名或来源白名单；
  允许能力是声明型 prompt/tool 模板还是子进程/FFI/原生 DLL/网络；隔离方案
  （AppContainer/Job Object 等）与失败清理责任；存储/备份/许可证/隐私。
- 不将“用户授权 ABC 自主决定”当成自动接受安全 ADR；在 Proposed 期间不新增
  install/enable/execute 工具，不执行/加载任何插件，不新增依赖。

## 2. 验证与回滚

- 仅文档，无生产/测试/依赖变更；沿用 LH-254 全量通过基线（509 测试/
  adapters304/format191/arch99），不重跑全量门；保持 goal active 等接受/
  后续决定。
- 回滚：移除 ADR0014/本卡/quality记录即回 LH-254；无迁移。

- 文档提交（未 push/tag）：`e951e2f` —
  `docs: draft controlled C6 plugin host ADR`；无生产/测试改动。
