# LH-174 编程助手长程任务卡：browser_interact 新增审批后 right_click(selector)

> 状态：**已完成（2026-12-21）**。受控浏览器新增右键一次点击：CDP
> mousePressed/mouseReleased button right/buttons2→0；visible/inViewport/finite
> 校验/同源/敏感拒绝/1..8审批保持；无任意JS/全局鼠标/禁用context menu逻辑。

## 1. 生产

- observation_tools description1250→**1273 chars（+23≈6 token本地粗估）**；
  schema type enum/parser/descriptor新right_click；selector规则同click/fill；
  parser错误类型message同步；
- 新 `_browserRightClickSelector` visible/inViewport/finite coords校验后CDP
  Input.dispatchMouseEvent pressed button right/buttons2/clickCount1→released
  right/buttons0/clickCount1；其它动作/审批/同源/timeout保持；无新文件/依赖/存储/
  网络/接口/format151/arch80变化。

## 2. 测试

- 真实loopback/headless页面新增button#ctx oncontextmenu preventDefault写
  `context N`；既有真实clear/Space/PageDown/scroll_right测试追加right_click#ctx
  为6动作；断言真实可访问性`StaticText "context 1"`、6/6 actions、审批actions含
  right_click#ctx、原清除/滚动/键证据保持；定向passed。
- 无新增test函数：总测试仍372（domain49/contracts2/adapters258/UI38/app25）。

## 3. 成本/风险/回滚

- 小R1描述+23 chars≈6 token本地粗估；每right-click受同一逐调用审批计划限制；
  无新依赖/存储/权限/任意JS/坐标入口。
- 真实页面context menu/自定义menu事件行为依赖页面；不保证应用行为。
- 回滚移除enum/parser/descriptor/CDP helper/test页面动作/文档恢复LH-173。

## 4. 交付结果/验证

- 生产：browser_interact right_click真实contextmenu事件证据。
- 全量：**372测试**通过（domain49/contracts2/adapters258/UI38/app25）、format151、
  架构80文件0违规、flutter analyze无问题、Windows Release成功。
- 文档：README/AGENTS/roadmap/quality §4.231/本卡。
- 本地提交（未push/tag）：`<LH174_FEAT_HASH>` —
  `feat: add controlled browser right click action`；随后
  `docs: close LH-174 browser right click batch`。

## 5. 未验证与后续

- 仅本机真实headless Chrome/Edge loopback自建按钮；未验证其它浏览器/平台/第三方/
  原生context menu/自定义menu/触屏/修饰点击/真实模型A/B；Windows-first CUA待续。
