# LH-158 编程助手长程任务卡：CLI composition 对 Windows raw desktop 工具的 gate 回归

> 状态：**已完成（2026-12-21）**。仅测试/文档（生产/schema/prompt/依赖不变）：
> 扩展 app composition回归，确保CLI在有interactive approval但无有效allowlist时
> 不暴露新raw工具；desktopInteract+有效allowlist时暴露全部匹配工具。

## 1. 测试

- `apps/slh_app/test/cli_code_session_test.dart` 既有测试
  `CLI edit and observe modes select v6/v10 tools with explicit gating` 新增：
  - desktopNoAllowlist（desktopInteract:true,无allowlist,hasInteractiveApproval:true）
    codeTools不含 desktop_send_key/desktop_click/desktop_type_text/desktop_drag/
    desktop_scroll；
  - desktopGated（desktopInteract:true,allowlist `notepad.exe, code.exe`）codeTools
    containsAll desktop_interact/desktop_send_key/desktop_click/desktop_type_text/
    desktop_drag/desktop_scroll；原browser_interact不得暴露断言保持。
  - 验证app composition对desktopRawKeys/desktopRawMouse/desktopRawText传gate逻辑；
    不修改生产；通过定向`flutter test test/cli_code_session_test.dart`: +5 passed。
- 无新增test函数，总测试仍**370**（domain49/contracts2/adapters256/UI38/app25）；
  format151、架构80不变。

## 2. 成本/风险/回滚

- 仅测试断言，无R1/schema/权限/依赖变化；不改动用户未提交工作。
- 回滚移除新增断言/testcard/文档恢复LH-157。

## 3. 交付结果/验证

- 测试：CLI raw工具无allowlist零暴露/gated全暴露回归。
- 全量：**370测试**通过（domain49/contracts2/adapters256/UI38/app25）、format151、
  架构80文件0违规、`flutter analyze`无问题、Windows Release成功。
- 文档：README/AGENTS/roadmap/quality §4.203/本卡。
- 本地提交（未push/tag）：`<LH158_FEAT_HASH>` —
  `test: cover CLI gating for Windows raw desktop tools`；随后
  `docs: close LH-158 CLI raw desktop gate test batch`。

## 4. 未验证与后续

- 仅CLI composition测试，不验证真实GUI/第三方app/跨平台/真实模型A/B；chatBootstrap
  由既有auth gate测试+adapters tests覆盖，不宣称端到端新模型质量；Windows-first CUA
  与后续工程深化待续。
