# LH-170 编程助手长程任务卡：browser_interact press 增加 Space

> 状态：**已完成（2026-12-21）**。browser_interact有界press新增Space：CDP
> keyDown/up key ' ' code Space vk32 text ' '；仍gated审批/同源/敏感拒绝/1..8动作。

## 1. 生产

- observation_tools description1224→**1230 chars（+6≈2 token本地粗估）**；
  press.key enum/parser whitelist新增Space；_browserPressKey映射Space(text' ')；
  其它动作/校验/limit/审批/同源保持；无新文件/依赖/存储/网络/接口；format151/arch80不变。

## 2. 测试

- controlled_input_tools_test真实页面onkeydown将' '日志规范为Space；
  既有真实fill-empty/clear测试增click#keyfocus→press Space→fill#name空三动作：
  断言真实可访问性`StaticText "Space"`、3/3 actions、审批actions含click#keyfocus/
  press key Space/fill redacted0；原value空/realed old absent证据保持，定向passed。
  原真实double/Right/Backspace/scroll/fill Ada测试重跑passed。
- 无新增test函数：总测试仍372（domain49/contracts2/adapters258/UI38/app25）。

## 3. 成本/风险/回滚

- 小R1描述+6 chars≈2 token本地粗估；单个Space keydown/up受同一审批计划限制，
  无任意文本/JS/修饰组合/全局输入/新权限依赖。
- 真实页面Space可滚动/激活按钮/输入空格依页面而定；不保证应用行为。
- 回滚移除enum/映射/test页面规范化/动作扩展/文档恢复LH-169。

## 4. 交付结果/验证

- 生产：browser_interact press Space真实onkeydown证据。
- 全量：**372测试**通过（domain49/contracts2/adapters258/UI38/app25）、format151、
  架构80文件0违规、`flutter analyze`无问题、Windows Release成功。
- 文档：README/AGENTS/roadmap/quality §4.221/本卡。
- 本地提交（未push/tag）：`<LH170_FEAT_HASH>` —
  `feat: allow approved browser Space key press`；随后
  `docs: close LH-170 browser Space key batch`。

## 5. 未验证与后续

- 仅本机真实headless Chrome/Edge loopback自建页；未验证其它浏览器/平台/第三方/
  IME/组合键/系统键/真实模型A/B；Windows-first CUA/工程深化待续。
