# LH-172 编程助手长程任务卡：browser_interact 新增横向 scroll_left/right(selector)

> 状态：**已完成（2026-12-21）**。既有垂直scroll_down/up扩展横向
> scroll_left/right：CDP同一mouseWheel，deltaX±120/deltaY0；逐调用审批/同源/
> 敏感拒绝/1..8动作保持；真实页面native scrollLeft证据。

## 1. 生产

- observation_tools description1239→**1250 chars（+11≈3 token本地粗估）**；
  action.type enum/parser/descriptor新scroll_left/scroll_right；helper参数
  deltaX默认0/deltaY默认0发送CDP mouseWheel；垂直调用仍deltaY±120，新增
  left/right deltaX∓120；visible/inViewport/finite coords/审批/同源保持；
  无新文件/依赖/存储/网络/接口/JS调用；format151/arch80不变。

## 2. 测试

- controlled_input_tools_test真实页面#scrollbox width60/内层width240 overflow，
  onscroll写scrollTop与scrollLeft；既有真实fill-empty/clear测试加scroll_right
  #scrollbox，5动作；断言真实可访问性正scrollLeft regex、actions含scroll_right，
  Space,PageDown/clear redacted保持；原真实vertical scroll test正则更新接受
  `scroll 60 0`仍验正scrollTop；两定向passed；无新增test函数总测试仍372。

## 3. 成本/风险/回滚

- 小R1描述+11 chars≈3 token本地粗估；每横向滚轮一次±120 notch受审批计划限制；
  无新权限/依赖/横向自由坐标/连续滚轮/速度/Shift转换。
- 真实网页嵌套/smooth/水平容器行为取决于页面；不保证app行为。
- 回滚移除enum/parser/helper参数/横向调用/test页面与动作/文档恢复LH-171。

## 4. 交付结果/验证

- 生产：browser_interact scroll_left/right真实scrollLeft证据。
- 全量：**372测试**通过（domain49/contracts2/adapters258/UI38/app25）、format151、
  架构80文件0违规、`flutter analyze`无问题、Windows Release成功。
- 文档：README/AGENTS/roadmap/quality §4.225/本卡。
- 本地提交（未push/tag）：`<LH172_FEAT_HASH>` —
  `feat: add controlled browser horizontal scroll actions`；随后
  `docs: close LH-172 browser horizontal scroll batch`。

## 5. 未验证与后续

- 仅本机真实headless Chrome/Edge loopback自建页；未验证其它浏览器/平台/真实第三方/
  嵌套平滑滚动/连续/横向滚轮/触屏/真实模型A/B；Windows-first CUA待续。
