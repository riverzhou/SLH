# LH-175 编程助手长程任务卡：browser_interact 新增审批后 hover(selector)

> 状态：**已完成（2026-12-21）**。受控浏览器新增hover：visible/inViewport/
> finite coords后CDP mouseMoved(button none/buttons0/pointerType mouse)到目标中心，
> 无点击/文本/JS；逐调用审批/同源/敏感拒绝/1..8保持；真实mouseover事件证据。

## 1. 生产

- observation_tools description1273→**1290 chars（+17≈4 token本地粗估）**；
  schema type enum/parser/descriptor新hover；parser错误类型同步；selector规则/
  敏感拒绝同现有；新 `_browserHoverSelector` CDP mouseMoved目标中心；其它保持；
  无新文件/依赖/存储/网络/接口/format151/arch80变化。

## 2. 测试

- 真实loopback/headless page新增button#hov onmouseover写`hovered N`；既有真实
  clear/Space/PageDown/scroll_right/right_click测试追加hover#hov共7动作；
  断言真实可访问性`StaticText "hovered 1"`、7/7 actions、审批actions含hover
  selector、原context1/scroll/keys/clear证据保持；定向passed；总测试仍372。

## 3. 成本/风险/回滚

- 小R1描述+17 chars≈4 token本地粗估；hover每动作受同一审批计划限制；无新权限/
  依赖/点击/鼠标全局/JS；真实CSS hover/tooltip/延迟行为取决于页面，不保证app行为。
- 回滚移除enum/parser/descriptor/CDP helper/test页面动作/文档恢复LH-174。

## 4. 交付结果/验证

- 生产：browser_interact hover真实mouseover证据。
- 全量：**372测试**通过（domain49/contracts2/adapters258/UI38/app25）、format151、
  架构80文件0违规、flutter analyze无问题、Windows Release成功。
- 文档：README/AGENTS/roadmap/quality §4.236/本卡。
- 本地提交（未push/tag）：`<LH175_FEAT_HASH>` —
  `feat: add controlled browser hover action`；随后
  `docs: close LH-175 browser hover batch`。

## 5. 未验证与后续

- 仅本机真实headless Chrome/Edge loopback自建按钮；未验证其它浏览器/平台/第三方/
  CSS悬停菜单/延迟tooltip/触屏/真实模型A/B；Windows-first CUA待续。
