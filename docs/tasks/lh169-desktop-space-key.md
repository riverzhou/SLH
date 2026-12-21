# LH-169 编程助手长程任务卡：desktop_send_key 增加 Space

> 状态：**已完成（2026-12-21）**。既有gated desktop_send_key虚拟键集合新增Space
> （vk32）单键审批消息；真实fixture观察到WM_KEYDOWN Key Space后系统消息循环对
> 空格产生可打印WM_CHAR，验证页面/输入对Space的真实字符效应。

## 1. 生产

- platform/win32_desktop_key.dart mapping新增Space→0x20；其余键/PostMessage
  WM_KEYDOWN0x0100/WM_KEYUP0x0101/显式hwnd/失败false/Windows-only保持。
- observation_tools desktop_send_key description/enum/校验新增Space；仍审批/
  allowlist/窗口身份与最小化重验/无modifiers/文本长度其他路径保持；无新文件/
  依赖/存储/网络/app gate/接口；format151/arch80不变。

## 2. 测试

- fixture WM_KEYDOWN名称映射加0x20→Space。
- 既有真实test desktop_send_key editing/navigation keys序列扩展Space第5键；
  断言审批成功key Space、真实WM_KEYDOWN产生Key Space后TranslateMessage产生
  printable WM_CHAR，所以最终status `Typed   1`（1个空格字符），requests5 last
  actions含press key Space；原四键状态保持；定向passed。
- 无新增test函数，总测试仍372（domain49/contracts2/adapters258/UI38/app25）。

## 3. 成本/风险/回滚

- 仅枚举多一常用可打印键，小R1描述+约6chars；同approval单键不绕过；无新依赖/权限。
- 真实app可忽略或另行处理Space；不保证行为，仅窗口消息/WM_CHAR真实证据。
- 回滚移除platform mapping/enum/校验/fixture/test/docs恢复LH-168。

## 4. 交付结果/验证

- 生产：desktop_send_key含Space真实WM_CHAR证据。
- 全量：**372测试**通过（domain49/contracts2/adapters258/UI38/app25）、format151、
  架构80文件0违规、`flutter analyze`无问题、Windows Release成功。
- 文档：README/AGENTS/roadmap/quality §4.220/本卡。
- 本地提交（未push/tag）：`<LH169_FEAT_HASH>` —
  `feat: add approved Windows Space key`；随后
  `docs: close LH-169 desktop Space key batch`。

## 5. 未验证与后续

- 仅自建Win32 fixture；未验证真实第三方app/焦点控件/Space滚动/按钮激活/IME/
  组合键/全局键盘/其它平台/真实模型A/B；Windows-first CUA待续。
