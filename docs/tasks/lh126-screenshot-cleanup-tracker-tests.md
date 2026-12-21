# LH-126 编程助手长程任务卡：截图失败清理逻辑可测化与确定性覆盖

> 状态：**已完成（2026-12-21）**。LH-125 的失败/超时清理原以内嵌闭包存在，
> 只能代码审计；提取为窄 `ScreenshotArtifactTracker` 独立类并新增确定性测试
> （成功保留/失败删除 pending/失败后晚到 record 立即删除/缺失路径容错）。

## 1. 改动

- 新文件 `packages/slh_adapters/lib/src/code/screenshot_artifact_tracker.dart`
  （仅 dart:io，无新包）：
  ```dart
  final class ScreenshotArtifactTracker {
    bool _failed = false;
    String? _pending;
    bool get isFailed => _failed;
    void record(String path) { if (_failed) { _delete(path); } else { _pending = path; } }
    void markFailed() { _failed = true; final path = _pending; _pending = null; if (path != null) _delete(path); }
    static void _delete(String path) { try { final f=File(path); if (f.existsSync()) f.deleteSync(); } on Object {} }
  }
  ```
  record/markFailed 语义与 LH-125 闭包一致；markFailed 终止态，晚到 record 调用
  即删除该 path；每次仅跟踪单一 pending；不扫描目录、不删其他 artifact。
- `observation_tools.dart` 删除内嵌状态/三个闭包，`final screenshotCleanup =
  ScreenshotArtifactTracker();`；onScreenshotSaved: screenshotCleanup.record；
  Timeout/Controlled/Cdp/Object catch 调 screenshotCleanup.markFailed()；
  行为/输出/依赖不变；仅新增内部 import。
- 新 Dart 源文件使架构扫描库文件 74→**75**（0 violations），更新文档基线；
  现有 import 防火墙允许 code 内部 import。

## 2. 新增确定性测试

`screenshot_artifact_tracker_test.dart`（新文件，真实临时文件，非真实 PNG 内容）：
- `successful cleanup tracking keeps its artifact`：record(file) 后文件仍存在、
  isFailed false；
- `failed cleanup tracking removes pending and late artifacts`：
  record(pending)→markFailed→pending 文件删除/isFailed true；
  再创建 late 文件→record(late)→立即删除；
  record(不存在的 path)、再次 markFailed 不抛异常；root 目录为空。
- 原真实 browser_interact screenshot 成功测试重跑 passed；LH-125 真实路径未改。
- 新增2 tests：adapters234→236；总测试344→**346**。

## 3. 成本/风险/回滚

- R1+0；新增小类/helper 文件，无行为/存储/网络/依赖增加；随机/IO 同前。
- 回滚：删除 tracker 文件/tests，恢复 observation_tools 内嵌闭包与 docs 基线，
  回到 LH-125。

## 4. 交付结果/验证

- 生产：独立 ScreenshotArtifactTracker；observation_tools 使用它并保持 LH-125
  失败/超时清理行为。
- 测试：2个 tracker 状态 deterministic tests + 原真实成功截图回归。
- 全量：**346 测试**通过（domain47/contracts2/adapters236/UI36/app25）、
  format145、架构75文件0违规、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.153。
- 本地提交（未 push/tag）：`<LH126_FEAT_HASH>` —
  `test: cover screenshot cleanup tracker states deterministically`；随后
  `docs: close LH-126 screenshot cleanup tracker batch`。

## 5. 未验证与后续

- 测试只用普通临时文件验证路径/状态逻辑，不测试真实 PNG/超时晚到网络竞态；
  未做其他 artifact/平台/真实模型 A/B；完整 CUA/工程深化待续。
