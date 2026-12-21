# LH-167 编程助手长程任务卡：code_navigation真实LSP fixture清理重试

> 状态：**已完成（2026-12-21）**。仅测试/文档：LH-166全量重试中真实Dart
> signatureHelp测试teardown在原断言已完成后deleteSync目录仍被占用，导致cascade
> PathAccessException。将code_navigation_test 12处direct root teardown改重试helper。

## 1. 改动（仅测试）

- `packages/slh_adapters/test/code/code_navigation_test.dart`：
  - 12处addTearDown direct root.deleteSync改 `_deleteTempTree(root)`；
  - helper最多60×100ms检查存在并递归删除，FileSystemException重试，末尾仍失败
    rethrow；首次成功不延迟；
  - 原已有nested retry20 closure保持；不改真实LSP请求/timeout/断言/生产；
  - 无新依赖/format151/arch80变化。

## 2. 测试

- 定向真实Dart LSP `code_signature_help uses real Dart LSP for active call
  signatures` passed `00:03 +1`；flutter analyze无问题。
- 无新增测试函数：总测试仍**372**（domain49/contracts2/adapters258/UI38/app25）。

## 3. 成本/风险/回滚

- 仅测试teardown；减少失败路径目录占用错误，不掩盖/减断言；最多等6s是清理。
- 不保证OS拒绝或极端高负载所有句柄及时释放/其它平台；历史不稳定§4.198等保留。
- 回滚恢复direct delete与移除helper/docs。

## 4. 交付结果/验证

- 全量：**372测试**通过（domain49/contracts2/adapters258/UI38/app25）、format151、
  架构80文件0违规、`flutter analyze`无问题、Windows Release成功。
- 文档：README/AGENTS/roadmap/quality §4.216/本卡。
- 本地提交（未push/tag）：`<LH167_FEAT_HASH>` —
  `test: harden code navigation temp teardown retries`；随后
  `docs: close LH-167 code navigation teardown batch`。

## 5. 未验证与后续

- 仅Windows本机targeted/full；不能保证极端资源耗尽不再timeout；Windows-first CUA/
  工程深化待续。
