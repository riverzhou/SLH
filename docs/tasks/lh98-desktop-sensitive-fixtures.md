# LH-98 编程助手长程任务卡：desktop_interact 敏感/只读/禁用控件测试夹具

> 状态：**已完成（2026-12-21）**。仅测试/文档；补强 LH-96 留下的真实控件
> fail-closed 缺口，不改生产代码/schema/prompt/R1/依赖。

## 1. 目标与改动

1. 扩展临时 Win32 探针 `win32_input_probe_window.dart`：
   - 窗口高度 320→390；`_child` 支持可选 `extraStyle`；
   - 新 `EDIT` password 控件（id/automation_id 105，text `pw-secret`，style
     `ES_PASSWORD=0x20`），前置 STATIC label；
   - 新 `EDIT` read-only 控件（id 106，text `locked`，style `ES_READONLY=0x0800`）；
   - 新 `BUTTON` `Disabled action`（id 107，style `WS_DISABLED=0x08000000`）；
   - 原 `#name` 正常 EDIT id 102 仍唯一；测试选择器改用 `automation_id:'102'`
     （UIA AutomationId 对标准 Win32 控件等于 control id，先前临时检查证实）。
2. 新真实测试 `desktop_interact fails closed for password, read-only and
   disabled targets`：
   - 对 105 `set_value` → 审批前 `Password fields are refused`，approvals=0；
   - 对 106 `set_value` → 批准后平台 `performWin32UiaAction` 读
     `CurrentIsReadOnly` 拒绝，返回 `read-only; no action was performed`，
     approvals=1；
   - 对 disabled BUTTON（name `Disabled action` + control_type Button）invoke →
     审批前 `disabled; no action was performed`，approvals 仍1；
   - 无任何 UI 文本被更改（password/readonly 路径未调用 SetValue）。
3. 说明：尝试添加严格 offscreen 控件时 Win32 UIA 对窗口外子控件未稳定标记
   Offscreen，因此本轮**不**把 offscreen 真实 fixture 计入证据，保留现有代码
   `target.offscreen` fail-closed 与既有只读树 offscreen 标志测试，不新增误导性
   断言；不改生产以绕过该限制。
4. 全量门禁/文档/commit。

## 2. 明确不做

- 不改变 desktop_interact/broker/UIA/allowlist/审批/描述；不新增工具/依赖/
  存储/prompt；不改 browser 测试或已提交 LH-97。
- 不宣称覆盖 offscreen 真实控件、UIA 超时阻塞、自定义 provider、其他应用/
  平台；不把探针临时窗口当真实第三方 E2E。

## 3. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-98.1 | 探针新增 password/readonly/disabled 控件 | UIA 树可见且 automation_id/name 选择唯一，现有真实 invoke/setValue 仍通过 | **已完成** |
| LH-98.2 | 真实 fail-closed 测试 | password 零审批；readOnly 审批1但平台拒绝；disabled 零新增审批；原有拒绝/allowlist/歧义/缺失测试保持 | **已完成** |
| LH-98.3 | 全量门禁/文档 | 321 测试（adapters216）、format143、arch74、analyze/Windows Release；quality §4.124 | **已完成** |

## 4. 成本、风险、回滚

- R1 +0：仅测试 fixture/test/文档；无生产代码/schema/prompt/依赖变化。
- 测试成本：新增一个真实 Windows 探针 test 约1s；临时窗口由 tearDown kill；
  不涉及真实用户窗口/文件/密钥。password/readonly 测试只用测试字符串。
- 回滚：移除探针新增子控件/新 test 即恢复；生产行为无变化。

## 5. 交付结果/验证

- `win32_input_probe_window.dart` 新子控件/`extraStyle`；`desktop_input_tools_test.dart`
  新真实 test 并使用 automation_id 102；临时 debug print 已删除。
- 定向：`desktop_input_tools_test.dart -r expanded` 5 tests 全过。
- 全量：**321 测试**通过（domain45/contracts2/adapters216/UI33/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.124。
- 本地提交（未 push/tag）：`<LH98_FEAT_HASH>` —
  `test: cover desktop input sensitive and read-only targets`；随后
  `docs: close LH-98 desktop sensitive fixture batch`。

## 6. 未验证与后续

- 仅真实 Win32 标准 EDIT/BUTTON 的 password/readOnly/disabled 属性；仍无
  offscreen 真控件 fixture（尝试未稳定标记，未计入）、自定义 provider/真实
  第三方应用、UIA 阻塞超时/跨平台/真实模型质量 A/B；完整 CUA/工程深化待续。
