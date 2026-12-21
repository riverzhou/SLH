# LH-161 编程助手长程任务卡：project_checks 测试临时目录清理重试与后台job teardown

> 状态：**已完成（2026-12-21）**。仅测试/文档：round96/97的真实失败显示
> project_checks测试超时/断言失败后，teardown直接deleteSync目录可能因Node子进程
> 尚未释放而失败并掩盖原错误。新增重试删除helper和job kill teardown，不修改生产。

## 1. 改动（仅测试）

- `packages/slh_adapters/test/code/project_checks_test.dart`：
  - 5处临时目录teardown改 `_deleteTempTree`：最多60次（每次100ms，约6s）
    检查存在并deleteSync recursive；FileSystemException重试，最终仍失败则rethrow；
    首次成功行为不变。
  - hanging Node真实test在解析jobId后注册addTearDown，通过真实tools
    `bash_job kill` 清理jobId（即使原断言失败/超时也尝试）；正常路径原显式kill保持；
    addTearDown LIFO在目录删除之前运行，减少锁文件残留。
  - 无生产/schema/依赖/权限变化；format151/arch80不变。

## 2. 测试

- 定向 `dart test test/code/project_checks_test.dart -r expanded`：+4 all passed
  （包括real pass/fail evidence + hanging Node background/kill）。
  `flutter analyze`无问题。
- 无新增测试函数：总测试仍**371**（domain49/contracts2/adapters257/UI38/app25）。

## 3. 成本/风险/回滚

- 仅测试teardown；happy path不额外延迟；失败清理最多约6s，避免立即目录占用失败。
- 不能保证OS永不释放/测试timeout强杀前原先断言前jobId不存在的清理；不声称根因彻底
  修复；历史§4.198/§4.199保留。
- 回滚恢复原deleteSync与移除kill teardown/helper/文档。

## 4. 交付结果/验证

- 测试：project checks temp retry helper + job kill teardown，真实file测试+4 passed。
- 全量：**371测试**通过（domain49/contracts2/adapters257/UI38/app25）、format151、
  架构80文件0违规、`flutter analyze`无问题、Windows Release成功。
- 文档：README/AGENTS/roadmap/quality §4.207/本卡。
- 本地提交（未push/tag）：`<LH161_FEAT_HASH>` —
  `test: harden project checks temp and background job teardown`；随后
  `docs: close LH-161 project checks teardown cleanup batch`。

## 5. 未验证与后续

- 仅Windows本机targeted/full；未验证所有失败注入路径/其它平台/持续高负载；
  目标是减少测试fixture清理噪声，不掩盖timeout或强制降低断言；Windows-first CUA/
  工程深化待续。
