# LH-116 编程助手长程任务卡：browser_interact URL 长度/控制字符审批边界

> 状态：**已完成（2026-12-21）**。发现 browser_interact URL 无长度/控制字符
> 约束，可形成无界审批 request target/多行审批显示；增加 2048 字符上限、拒绝
> ASCII 控制字符、审批 target 再 `_singleLine`，schema maxLength 同步。

## 1. 问题与修复

- 原 `_browserInteract` 只检查非空和 http(s) URL；任意长度/嵌入换行的 URL
  可进入 `SlhInputApprovalRequest.target=uri.toString()`，CLI/UI 审批显示无界、
  换行可伪造额外审批提示行；schema url 也无 maxLength。
- 生产修复（`observation_tools.dart`）：
  - browser_interact schema url 增 `maxLength: 2048`；
  - `_browserInteract` 对 trim 后 URL 拒绝 `length > 2048` 或匹配
    `[\u0000-\u001F\u007F]` 的 ASCII 控制字符，返回
    `browser_interact url must be at most 2048 characters without ASCII control characters.`；
  - approval target 使用 `_singleLine(uri.toString())` 再传给 request。
  - 不改 URL scheme/host 校验、动作/审批/超时/输出/依赖；R1 仅 schema 增加
    maxLength 约17字节、description 不变。

## 2. 回归测试

- `browser_interact validates plan and refuses sensitive actions before approval`
  cases 增加：
  - URL `'http://127.0.0.1/' + ('a'*2048)`（超过2048）→ isError、
    `url must be at most 2048 characters`、approvals0；
  - URL `'http://127.0.0.1/\nspoofed'`（换行控制字符）→ 同错误、approvals0；
- 原有 file URL/空动作/F5/敏感 selector/空 fill/额外字段等 cases 保持。
- 定向 validation test passed；无新测试函数数量（测试 cases 增量）。

## 3. 成本/风险/回滚

- R1：工具 schema 增加 maxLength（约17字节/≈4 token 本地粗估）；默认 gate
  关闭零注入；description 不变。无新依赖/权限/存储。
- 兼容性：正常 HTTP(S) URL ≤2048 无控制字符行为不变；超长/换行 URL 此前可
  进入审批，现在 pre-approval 拒绝（安全期望）。
- 回滚：移除检查/schema maxLength/_singleLine 与新 cases 恢复 LH-115。

## 4. 交付结果/验证

- 生产：`observation_tools.dart` schema maxLength + URL 长度/控制字符校验 +
  approval target singleLine。
- 测试：existing validation test 新两 cases；定向通过。
- 全量：**336 测试**通过（domain47/contracts2/adapters226/UI36/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.142。
- 本地提交（未 push/tag）：`<LH116_FEAT_HASH>` —
  `fix: bound browser interaction URLs before approval`；随后
  `docs: close LH-116 browser URL approval bound batch`。

## 5. 未验证与后续

- 仅 browser_interact（不改 browser_snapshot/diagnostics 等 URL 界限）；未做真实
  UI 超长 target 布局测试/其他平台/真实模型质量 A/B；完整 CUA/工程深化待续。
