# LH-173 编程助手长程任务卡：desktop_send_key 增加 PageUp/PageDown/Insert

> 状态：**已完成（2026-12-21）**。gated desktop_send_key虚拟键新增PageUp vk33、
> PageDown vk34、Insert vk45（0x2D）；真实fixture WM_KEYDOWN状态证据；仍单键审批。

## 1. 生产

- platform/win32_desktop_key.dart mapping新增PageUp0x21/PageDown0x22/Insert0x2D；
  observation_tools desktop_send_key description/enum/校验同步；
  逐调用审批/allowlist/窗口身份/最小化重验/无修饰/全局保持；无新文件/依赖/存储/
  网络/app gate/接口；format151/arch80不变。

## 2. 测试

- fixture WM_KEYDOWN名称映射新增PageUp/PageDown/Insert。
- 既有真实editing/navigation keys test扩为8键（原Backspace/Delete/Down/Home/Space
  保持）新增PageUp→Key PageUp6、PageDown→Key PageDown7、Insert→Key Insert8；
  requests8 last actions含press key Insert；定向passed；无新增test函数总测试仍372。

## 3. 成本/风险/回滚

- 小R1描述小幅增加；仍单键PostMessage/审批，无新权限/依赖/组合键/全局。
- 真实app可忽略或按自身语义处理；不保证app行为，仅窗口回调证据。
- 回滚移除三键mapping/enum/校验/fixture/test扩展/文档恢复LH-172。

## 4. 交付结果/验证

- 生产：desktop_send_key增加3常用桌面导航/编辑键。
- 全量：**372测试**通过（domain49/contracts2/adapters258/UI38/app25）、format151、
  架构80文件0违规、`flutter analyze`无问题、Windows Release成功。
- 文档：README/AGENTS/roadmap/quality §4.228/本卡。
- 本地提交（未push/tag）：`<LH173_FEAT_HASH>` —
  `feat: add desktop PageUp PageDown Insert keys`；随后
  `docs: close LH-173 desktop paging keys batch`。

## 5. 未验证与后续

- 仅自建Win32 fixture；未验证真实app/焦点控件/分页/插入模式/IME/组合键/全局/
  其它平台/真实模型A/B；Windows-first CUA待续。
