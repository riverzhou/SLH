# LH-165 编程助手长程任务卡：browser_interact 新增审批后 scroll_down/up(selector)

> 状态：**已完成（2026-12-21）**。按已授权browser_interact方向，新增
> scroll_down(selector)/scroll_up(selector)：对可见 in-viewport目标中心CDP
> Input.dispatchMouseEvent mouseWheel deltaY±120一次；仍审批/同源/敏感拒绝/无JS。

## 1. 生产

- observation_tools description1125→**1214 chars（+89≈22 token本地粗估）**；
  schema action.type enum加scroll_down/scroll_up；selector说明含scroll；
  parser允许type+selector，仍≤200/no ASCII controls/sensitive pattern拒绝；
  descriptor加scroll_down/up selector；新 `_browserScrollSelector(client,selector,
  deltaY)`校验visible/inViewport/finite coords后发送CDP mouseWheel x,y,deltaX0,
  deltaY±120,pointerType mouse；不改任意JS/坐标入口/profile/网络。
- 原1..8动作、审批、每动作180ms后同源检查/跨域停止/timeout/截图仅禁止fill语义
  保持；无新文件/依赖/存储/网络/接口；format151/arch80不变。

## 2. 测试

- controlled_input_tools_test真实loopback/headless页面新增可滚动div#scrollbox
  height60 overflow auto/内层240高，onscroll写p#scrollout `scroll `+scrollTop；
  既有真实审批测试8动作把click#inc换为scroll_down#scrollbox（double_click/Right/
  Backspace/fill/Tab/save保持）；
  断言真实页面可访问性文本出现正scrollTop（`scroll [1-9][0-9]*`），8/8审批，
  actions含scroll_down selector#scrollbox；原double1/ArrowRight,Backspace/saved
  redaction证据保持；定向passed；总测试仍371/format151/arch80。

## 3. 成本/风险/回滚

- 小R1描述+89 chars≈22 token本地粗估；每次滚轮动作受单次调用总审批覆盖的精确
  计划限制；只±120一notch up/down；无横向/速度/多次/CDP拖拽滚动条/任意坐标。
- 风险：实际网页滚动容器/嵌套滚动/平滑滚动/固定header可能不同；不保证app行为。
- 回滚移除enum/parser/descriptor/helper/test页面与动作/文档恢复LH-164。

## 4. 交付结果/验证

- 生产：browser_interact scroll_down/up selector真实真实scrollTop证据。
- 全量：**371测试**通过（domain49/contracts2/adapters257/UI38/app25）、format151、
  架构80文件0违规、`flutter analyze`无问题、Windows Release成功。
- 文档：README/AGENTS/roadmap/quality §4.213/本卡。
- 本地提交（未push/tag）：`<LH165_FEAT_HASH>` —
  `feat: add controlled browser scroll actions`；随后
  `docs: close LH-165 browser scroll actions batch`。

## 5. 未验证与后续

- 仅本机真实headless Chrome/Edge loopback自建页scrollDown一次；未验证其它浏览/
  平台/第三方/嵌套平滑滚动/横向/连续性/真实模型A/B；Windows-first CUA待续。
