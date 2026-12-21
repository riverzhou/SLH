# LH-171 编程助手长程任务卡：browser_interact press 增加 PageUp/PageDown

> 状态：**已完成（2026-12-21）**。browser_interact有界press新增PageUp/PageDown
> CDP key down/up vk33/34；仍gated审批/同源/敏感拒绝/1..8动作。

## 1. 生产

- observation_tools description1230→**1239 chars（+9≈2 token本地粗估）**；
  press.key enum/parser whitelist新增PageUp/PageDown；_browserPressKey映射
  key/code同名 vk33/34 text null；其它保持；无新文件/依赖/存储/网络/接口；
  format151/arch80不变。

## 2. 测试

- 既有真实loopback fill-empty/clear测试追加press PageDown在Space之后、填空前；
  真实onkeydown输出`StaticText "Space,PageDown"`；4/4 actions；审批actions含
  press key=PageDown；原value空/click keyfocus/clear redacted0保持；定向passed。
- 无新增test函数：总测试仍372（domain49/contracts2/adapters258/UI38/app25）。

## 3. 成本/风险/回滚

- 小R1描述+9 chars≈2 token本地粗估；单键down/up受审批计划限制；无新权限依赖/
  任意JS/坐标/组合键/三击。
- 实际页面分页/滚动取决于焦点页面；不保证应用行为。
- 回滚移除enum/映射/test动作/文档恢复LH-170。

## 4. 交付结果/验证

- 生产：browser_interact press PageUp/PageDown真实onkeydown证据。
- 全量：**372测试**通过（domain49/contracts2/adapters258/UI38/app25）、format151、
  架构80文件0违规、`flutter analyze`无问题、Windows Release成功。
- 文档：README/AGENTS/roadmap/quality §4.223/本卡。
- 本地提交（未push/tag）：`<LH171_FEAT_HASH>` —
  `feat: add bounded browser PageUp PageDown keys`；随后
  `docs: close LH-171 browser paging keys batch`。

## 5. 未验证与后续

- 仅本机真实headless Chrome/Edge loopback自建页；未验证其它浏览器/平台/第三方/
  IME/组合键/系统键/真实模型A/B；Windows-first CUA/工程深化待续。
