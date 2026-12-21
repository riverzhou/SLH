# LH-168 编程助手长程任务卡：observation/preset真实测试临时目录清理窗口加固

> 状态：**已完成（2026-12-21）**。仅测试/文档：LH-165后异常记录显示浏览器
> observation超时/rust preset真实LSP测试失败时临时目录清理可能占用。将observation
> teardown retry10→60和preset `_deleteWithRetry`30→60，给刚停止子进程更多释放时间。

## 1. 改动（仅测试）

- observation_tools_test tearDown retry10→60×100ms；direct addTearDown async重试60。
- multi_language_preset_servers_test `_deleteWithRetry`30→60×100ms（仍最终失败throw）。
- 不改生产timeout/断言/依赖/schema/format151/arch80。

## 2. 验证/成本

- flutter analyze无问题；无新增test函数总测试仍372。
- 全量：372 tests通过（domain49/contracts2/adapters258/UI38/app25）、format151、
  架构80文件0违规、flutter analyze无问题、Windows Release成功。
- 仅失败路径清理多等约几秒，不降断言；不保证OS永不拒绝/极端高负载/其它平台。
- 回滚恢复retry数值/原closure与移除文档。

## 3. 交付/提交

- 本地提交（未push/tag）：`<LH168_FEAT_HASH>` —
  `test: extend observation and preset cleanup retries`；随后
  `docs: close LH-168 observation preset cleanup batch`。
- Windows-first CUA/工程深化待续，目标active。
