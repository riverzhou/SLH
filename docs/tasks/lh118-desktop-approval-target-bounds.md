# LH-118 编程助手长程任务卡：desktop_interact 审批显示字段有界化

> 状态：**已完成（2026-12-21）**。桌面审批 request target 原包含完整窗口标题、
> 进程名及 UIA 元素 name/automation_id/className，可由长标题/自定义 provider
> 造成无界审批显示；新增 `_boundedApprovalField` 单行+截断 clamp（标题200、
> 其它120），并用真实 SetWindowTextW 长标题 5000 字符探针回归。

## 1. 改动（生产 + 测试）

- `observation_tools.dart`：
  - 新 `String _boundedApprovalField(String value, int maxChars)` =
    `_clipObservationText(_singleLine(value), maxChars)`；
  - desktop_interact：
    - allowlist 拒绝错误中的 processName → `_boundedApprovalField(...,120)`；
    - approval target 的 processName → clamp120、window.title → clamp200；
    - actions matched description 的 target.name/automationId/className → 各
      `_boundedApprovalField(...,120)`（type 保持）；
    - approval denied reason → clamp120（短 reason 正常不变）。
  - 原 UIA lookup/action/revalidation/redaction/审批语义不变；无新 schema/prompt/
    dependencies/权限；R1 +0；消息中值截断只是显示安全，不影响 selector 匹配。
  - 顺带把 LH-117 的 `_hasAsciiControl` 正则源码从原始控制字节修正为等价 ASCII
    转义 `[\u0000-\u001F\u007F]`，避免源文件被工具识别为二进制。
- `desktop_input_tools_test.dart` 新真实测试
  `desktop_interact bounds long window titles in approval requests`：
  `_setWindowText(hwnd,'T'*5000)` → broker handler 捕获 request 返回 denied；
  call 得 Input approval denied、request.target.length<400、包含 'T'*200 且不
  包含 'T'*201；UIA tree 无 Invoked（零动作）。

## 2. 成本/风险/回滚

- R1+0；每次审批构造对显示字段做线性单行替换/截断；无存储/网络/依赖。
- 长名称不再显示全量（显示前200/120字符，无省略标记，注明是显示截断非完整值）；
  审批者审核的是有界前缀 + 精确 selector/动作；UIA 实际匹配仍用原完整 selector。
- 回滚：移除 helper/clamp/新测试恢复 LH-117；无迁移。

## 3. 交付结果/验证

- 生产：desktop approval target/actions 显示字段 clamp；helper 源码转义修正。
- 测试：新真实长标题审批 request 测试；定向 desktop_input_tools_test -r expanded
  11 tests全过。
- 全量：**338 测试**通过（domain47/contracts2/adapters228/UI36/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.144。
- 本地提交（未 push/tag）：`<LH118_FEAT_HASH>` —
  `fix: bound desktop approval display fields`；随后
  `docs: close LH-118 desktop approval bounds batch`。

## 4. 未验证与后续

- 仅长 window title 真实探针；UIA 字段超长通过相同 helper 审计覆盖，未单独真
  控件测试；未改其他平台/真实模型 A/B；完整 CUA/工程深化待续。
