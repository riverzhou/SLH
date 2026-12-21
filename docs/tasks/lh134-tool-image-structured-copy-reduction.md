# LH-134 编程助手长程任务卡：gateway 解析 host-only 工具图像避免重复整图复制

> 状态：**已完成（2026-12-21）**。LH-132 `_toolResultImages` 先
> `List<int>.from(bytes)` 再 `MessageImage.fromBytes`（内部又
> `Uint8List.fromList(bytes).asUnmodifiableView()`），每张图/每次事件转换多复制
> 一次高至 16MiB 的截图。改直接传递已校验类型 `Uint8List`/`List<int>`，只保留
> MessageImage 内部规范化复制一次；无行为/接口/权限/依赖变化。

## 1. 修复（`harness_model_gateway.dart`，R1+0/无 schema/依赖）

- `_toolResultImages` 在 `bytes is List` 后明确分支：
  - `bytes is Uint8List` → 直接作为 `List<int> imageBytes`；
  - `bytes is List<int>` → 直接传递；
  - 其他（如 List<dynamic>/坏元素类型）continue 忽略（原 List<int>.from 在
    try 内抛 FormatException/TypeError 被忽略，等效 best-effort忽略）；
  - `MessageImage.fromBytes(imageBytes, name: ...)` 内部仍构造不可变 Uint8List，
    校验 PNG/JPEG/WebP/GIF、≤16MiB、name单行≤255。
- 每张图像解析从 2 次全量复制降为 1 次（仅 MessageImage 内部）；
  原 structured 引用由 adapter 提供，调用方不 mutate。
- 不改 UI/host-only/不重发模型/不写盘；不改 SDK/vendor。

## 2. 测试

- 既有 `harness_model_gateway_test.dart` 19 tests（含 `_ImageReturningTool`
  generic image 与 LH-128 真实 browser screenshot）全过；定向 compact
  `00:01 +19: All tests passed!`。无新增测试函数（测试总数保持 **352**）。

## 3. 成本/风险/回滚

- R1+0；只少一次内存复制；语义与异常项忽略策略保持；图片类型/上限/规范化不变。
- 回滚恢复 `List<int>.from(bytes)`；无迁移/接口变化。

## 4. 交付结果/验证

- 生产：gateway structured 图像解析避免额外整图复制。
- 测试：既有 gateway 19 tests passed。
- 全量：**352 测试**通过（domain49/contracts2/adapters238/UI38/app25）、
  format145、架构75文件0违规、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.167。
- 本地提交（未 push/tag）：`<LH134_FEAT_HASH>` —
  `perf: avoid extra copy when parsing tool images`；随后
  `docs: close LH-134 tool image copy reduction batch`。

## 5. 未验证与后续

- 未做 microbenchmark/内存峰值测量，不声称具体 MiB/延迟收益；不改实际模型
  视觉闭环/其他平台；完整 CUA/工程深化待续。
