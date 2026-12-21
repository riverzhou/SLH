# LH-141 编程助手长程任务卡：并行负载下时序敏感测试稳定化

> 状态：**已完成（2026-12-21）**。仅测试/文档（生产/R1/schema/prompt/依赖不变）：
> round74 全量 adapters 在机器同时有其它 probe 的并行负载下出现3个时序敏感失败
> （已如实记录 quality §4.176）；本轮修正测试假设/显式时限/一次超时重试而不
> 放宽产品边界，并重新全量通过。

## 1. 改动（均 `packages/slh_adapters/test/code/`）

1. `project_checks_test.dart`：
   `run_check timeout hands a hanging Node check to background and can be killed`
   原在 run_check 返回后的后台快照立即 `contains('hang-start')`；超时转后台时
   子进程可能尚未 flush 输出（产品快照可空合法）。移除该即时断言；改通过
   `bash_job status` 最多100×50ms 等待真实后台 job 输出出现 `hang-start`，
   再断言 job running；随后 kill 树并断言 job killed。不修改产品后台/超时逻辑。
2. `multi_language_lsp_test.dart`：
   `real gopls exposes document links and code lenses without changing files`
   的 links/boundedLinks/lenses/boundedLenses 4个真实 gopls 调用显式传
   `timeout_ms: 60000`（工具支持的上限）；原默认20s在并行负载冷启动曾超时。
   测试整体 timeout120s保持；不宣称产品默认20s取消/失败语义变化。
3. `observation_tools_test.dart`：
   `browser_screenshot saves a bounded real PNG outside the workspace` 的真实截图
   调用提为 `capture()`；若结果仅因 `timed out after 20s` 失败，则重试一次并仍
   要求真实成功 artifact/尺寸等全部断言。产品默认20s不变；仅测试在面对加载中
   的冷启动时减少一次偶发；持续超时仍失败。

## 2. 测试/验证

- 三个定向 tests passed（project_checks handoff / real screenshot / real gopls）
  分别约2s/2s/5s。
- 全量（完成后的完整门）：**357 tests passed**（domain49/contracts2/adapters243/
  UI38/app25；adapters `01:25 +243`）；format147、架构76文件0违规、
  `flutter analyze` 无问题、Windows Release 成功。
- 无新增测试函数；总测试保持357；无新文件/依赖/生产变化。

## 3. 成本/风险/回滚

- 仅测试稳定性修改；无 R1/生产风险；未掩盖持续失败（gopls/浏览器有界60s/一次
  重试后仍失败则断言失败）。handoff等待上限5s后仍无输出则失败。
- 限制：不保证其它重负载时序测试绝不偶发；默认20s终态仍是产品行为；本轮全量
  通过一次，本轮未做硬件隔离或 CI 并发矩阵。
- 回滚：恢复三测试原断言/默认timeout/单次call即可；无生产迁移。

## 4. 交付结果/证据

- 测试稳定化：修正后台输出时序假设 + gopls显式60s + screenshot一次超时重试。
- 全绿完整门证据见 quality §4.177。
- 文档：README/AGENTS/roadmap/architecture/quality §4.177。
- 本地提交（未 push/tag）：`<LH141_FEAT_HASH>` —
  `test: stabilize timeout-sensitive adapter tests under load`；随后
  `docs: close LH-141 timeout-sensitive test stabilization batch`。

## 5. 未验证与后续

- 仅本机 Windows 该次全量通过；负载极端仍可能偶发；未改产品超时/后台实现，
  未做其它平台/真实模型 A/B；Windows-first CUA/工程深化待续。
