# LH-162 编程助手长程任务卡：后台job等待/真实LSP临时目录teardown稳定性加固

> 状态：**已完成（2026-12-21）**。仅测试/文档（生产/schema/依赖不变）：
> round107真实失败中，workspace后台job测试在固定6s等待后仍running、超时失败后
> 可能遗留job；multi_language_lsp Go超时后deleteSync目录被占用。现在用有界轮询/
> kill teardown/重试删除减少测试噪声，不改变生产断言。

## 1. 改动（仅测试/文档）

- `workspace_read_only_tools_test.dart`：
  - setUp/tearDown临时目录删除重试10→60次（约6s）；
  - `bash timeout hands off...`派生jobId后addTearDown真实bash_job kill（失败/超时
    也尝试）；把单次wait_ms6000改为最多40次wait_ms500的有界轮询，直到真实
    completed或到上限，再断言completed/exit0/输出；该测试Timeout30→60s；
  - explicit kill测试同样addTearDown kill同一jobId；
  - 原明确kill、late-marker不存在、status等断言保持。
- `multi_language_lsp_test.dart`：
  - 新 `_deleteTempTree`最多60×100ms重试FileSystemException，最终失败仍rethrow；
    9处direct root teardown改helper；12处addTearDown嵌套闭包改async并await
    root/serverDir的helper；首次成功语义不变。
  - 未改变真实LSP请求次数/超时或断言；Go built-in重跑`00:15 +1 passed`。
- 无生产/依赖/format/arch变化；无新增测试函数，总测试仍371
  （domain49/contracts2/adapters257/UI38/app25）。

## 2. 验证

- 定向workspace两条后台job真实测试：`00:02 +1 passed`与`00:04 +1 passed`；
- 定向multi_language Go built-in：`00:15 +1 passed`；flutter analyze无问题；
- 全量：371 tests通过（domain49/contracts2/adapters257/UI38/app25）、format151、
  架构80文件0违规、flutter analyze无问题、Windows Release成功。
- 文档：README/AGENTS/roadmap/quality §4.209/本卡。

## 3. 成本/风险/回滚

- 仅测试teardown与慢机器等待上限，不降硬断言、不增加生产timeout；happy path
  通常立即完成，失败清理可等待约6s。
- 限制：不能保证极端高负载/OS不释放所有句柄/其它平台；此前真实不稳定§4.198/
  4.199/4.208保留；不声称timeout根因彻底修复。
- 回滚恢复固定wait/30s、原deleteSync与移除kill teardown/docs。

## 4. 交付结果

- 测试：有界job轮询+失败kill teardown+真实LSP目录清理重试。
- 本地提交（未push/tag）：`<LH162_FEAT_HASH>` —
  `test: stabilize background job waits and real LSP cleanup`；随后
  `docs: close LH-162 background and LSP teardown stability batch`。

## 5. 未验证与后续

- 仅Windows真实本机；未做持续压力/其它平台/完整UI真实截图变化；Windows-first CUA/
  工程深化待续，不把稳定性加固当整体完成。
