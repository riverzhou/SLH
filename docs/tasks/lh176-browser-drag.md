# LH-176 编程助手长程任务卡：browser_interact 新增审批后 drag(selector,to_selector)

> 状态：**已完成（2026-12-21）**。受控浏览器新增左键选择器拖拽：scrollIntoView
> 源/目标后用无滚动坐标读取两者visible/inViewport/finite；CDP move/press左/
> 中点move/终点move/release左；无JS/全局鼠标/任意坐标；审批/同源/敏感/1..8保持。

## 1. 生产

- observation_tools description1290→**1318 chars（+28≈7 token本地粗估）**；
  schema type enum/parser/allowed map新增drag：type+selector+to_selector；
  to_selector规则同selector≤200/noASCII控制/sensitive拒绝；selector property说明含drag；
  _ControlledBrowserAction增toSelector；descriptor drag selector=... to_selector=...
- `_browserInspectSelector` optional scrollIntoView=true保持旧调用；新
  `_browserDragSelector`先分别scrollIntoView源/目标，再无滚动读取两者真实
  bounds/inViewport/finite坐标；CDP mouseMoved(no button)→mousePressed left
  buttons1→mouseMoved midpoint buttons1→mouseMoved end buttons1→mouseReleased left
  buttons0；无新文件/依赖/存储/网络/接口；format151/arch80不变。

## 2. 测试

- 真实loopback/headless page body onmouseup检测dragDown写dragged N；新增#dragme
  onmousedown左键设dragDown、#drop目标、#dragout；既有真实clear/keys/scroll/
  right_click/hover测试追加drag#dragme→#drop共8动作；
- 断言真实可访问性`StaticText "dragged 1"`、8/8 actions、审批actions含drag
  selector/to_selector；原context/hover/scroll/keys/clear证据保持；定向passed。
- 初版坐标因分别scrollIntoView后一处陈旧导致未触发，修正为两端滚动后再无滚动
  读取两者坐标，定向passed；无新增test函数总测试仍372。

## 3. 成本/风险/回滚

- 小R1描述+28 chars≈7 token本地粗估；每次drag受同一审批计划/1..8上限；无新权限/
  依赖/全局鼠标/任意坐标/JS/长按/右键拖拽/多点触控。
- 仅一次中点采样不等同真实连续轨迹；HTML5 draggable/DnD、iframe/跨域、重叠动态
  页面/拖拽阈值可能不同；不保证app行为。仅两selectors都在viewport可见。
- 回滚移除enum/parser/toSelector/descriptor/helper/optional-scroll改动/test页面/
  文档恢复LH-175。

## 4. 交付结果/验证

- 生产：browser_interact drag真实mouseup dragged1证据。
- 全量：**372测试**通过（domain49/contracts2/adapters258/UI38/app25）、format151、
  架构80文件0违规、flutter analyze无问题、Windows Release成功。
- 文档：README/AGENTS/roadmap/quality §4.238/本卡。
- 本地提交（未push/tag）：`<LH176_FEAT_HASH>` —
  `feat: add controlled browser drag action`；随后
  `docs: close LH-176 browser drag batch`。

## 5. 未验证与后续

- 仅本机真实headless Chrome/Edge loopback自建div mouse事件；未验证其它浏览器/
  平台/真实第三方/HTML5 DnD/iframe/触屏/连续轨迹/右键/真实模型A/B；Windows-first
  CUA待续。
